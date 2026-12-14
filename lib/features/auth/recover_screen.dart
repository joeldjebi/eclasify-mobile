import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/back_scaffold.dart';
import '../../ui/code_fields.dart';
import '../../ui/countdown.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

enum _Step { email, emailCode, phone, phoneCode }

/// Récupération du compte après un changement de numéro, grâce à l'e-mail de secours :
/// e-mail → code reçu par e-mail → nouveau numéro → code SMS → connecté.
class RecoverScreen extends ConsumerStatefulWidget {
  const RecoverScreen({super.key});
  @override
  ConsumerState<RecoverScreen> createState() => _RecoverScreenState();
}

class _RecoverScreenState extends ConsumerState<RecoverScreen> {
  _Step _step = _Step.email;
  final _email = TextEditingController();
  final _phone = TextEditingController();
  String _country = 'CI';
  String _emailCode = '';
  DateTime? _emailResendAt;
  CodeSent? _sms;
  bool _busy = false;
  String? _error;

  /// Code e-mail : 6 chiffres (fixé par l'API).
  static const _emailCodeLength = 6;

  AuthController get _auth => ref.read(authProvider.notifier);

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 429 || e.status == null) {
        showToast(context, e.message, kind: BannerKind.notice);
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _emailValue => _email.text.trim().toLowerCase();

  Future<void> _sendEmail({bool again = false}) => _run(() async {
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_emailValue)) {
          setState(() => _error = 'Saisissez une adresse e-mail valide.');
          return;
        }
        final wait = await _auth.requestRecovery(_emailValue);
        setState(() {
          _emailResendAt = DateTime.now().add(Duration(seconds: wait));
          _step = _Step.emailCode;
        });
        if (again && mounted) showToast(context, 'Nouvel e-mail envoyé.', kind: BannerKind.success);
      });

  Future<void> _checkEmailCode(String code) => _run(() async {
        await _auth.checkRecovery(_emailValue, code);
        setState(() {
          _emailCode = code;
          _step = _Step.phone;
        });
      });

  Future<void> _sendSms() => _run(() async {
        final sent = await _auth.requestCode(_country, _phone.text);
        setState(() {
          _sms = sent;
          _step = _Step.phoneCode;
        });
      });

  Future<void> _finish(String phoneCode) => _run(() async {
        await _auth.completeRecovery(
          email: _emailValue,
          code: _emailCode,
          country: _country,
          phone: _phone.text,
          phoneCode: phoneCode,
        );
        if (!mounted) return;
        showToast(context, 'Compte récupéré : votre nouveau numéro est enregistré.', kind: BannerKind.success);
        context.go('/home');
      });

  void _back() {
    setState(() {
      _error = null;
      _step = switch (_step) {
        _Step.email => _Step.email,
        _Step.emailCode => _Step.email,
        _Step.phone => _Step.emailCode,
        _Step.phoneCode => _Step.phone,
      };
    });
  }

  int get _bar => switch (_step) {
        _Step.email => 1,
        _Step.emailCode => 2,
        _ => 3,
      };

  @override
  Widget build(BuildContext context) {
    final masked = _maskEmail(_emailValue);
    final (title, lead) = switch (_step) {
      _Step.email => ('Récupérer mon compte', 'Saisissez l’e-mail de secours ajouté à votre profil. Nous y enverrons un code.'),
      _Step.emailCode => ('Vérifiez vos e-mails', 'Saisissez le code envoyé à $masked. Il est valable 15 minutes.'),
      _Step.phone => ('Votre nouveau numéro', 'Il remplacera l’ancien pour vous connecter.'),
      _Step.phoneCode => ('Code SMS', 'Saisissez le code envoyé au ${_sms?.phone ?? 'nouveau numéro'}.'),
    };
    return PopScope(
      canPop: _step == _Step.email,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: BackScaffold(
        // Clé par étape : chaque étape repart du haut de la page
        key: ValueKey(_step),
        onBack: _step == _Step.email ? null : _back,
        title: title,
        lead: lead,
        bottom: _bottom(context),
        children: [
          Semantics(
            label: 'Étape $_bar sur 3',
            child: Row(children: [
              for (var i = 1; i <= 3; i++) ...[
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                        color: i <= _bar ? context.colors.accentText : context.colors.fill, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                if (i < 3) const SizedBox(width: 6),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          Text('Étape $_bar sur 3', style: AppText.caption1.tint(context.colors.tertiaryLabel)),
          const SizedBox(height: 18),
          ..._body(context),
          if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
          if (_busy && (_step == _Step.emailCode || _step == _Step.phoneCode))
            const Padding(padding: EdgeInsets.only(top: 16), child: CupertinoActivityIndicator()),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context) => switch (_step) {
        _Step.email => [
            Text('E-mail de secours', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendEmail(),
              placeholder: 'awa@exemple.com',
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              style: AppText.calloutEmphasized,
              placeholderStyle: AppText.callout.tint(context.colors.tertiaryLabel),
              decoration: BoxDecoration(
                  color: context.colors.fill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.accentText, width: 2)),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
              child: Text(
                'Pas d’e-mail de secours ? Contactez le support : nous vérifierons votre identité avec votre église.',
                style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
              ),
            ),
          ],
        _Step.emailCode => [
            CodeInput(
              key: ValueKey(_emailResendAt),
              length: _emailCodeLength,
              onChanged: (_) => setState(() => _error = null),
              onCompleted: _checkEmailCode,
            ),
            Countdown(
              until: _emailResendAt,
              builder: (context, left) => CupertinoButton(
                padding: const EdgeInsets.only(top: 8),
                alignment: Alignment.centerLeft,
                onPressed: left > 0 || _busy ? null : () => _sendEmail(again: true),
                child: Text(
                  left > 0 ? 'Renvoyer l’e-mail dans ${formatCountdown(left)}' : 'Renvoyer l’e-mail',
                  style: AppText.subheadlineEmphasized.tint(left > 0 ? context.colors.tertiaryLabel : context.colors.accentText).tabular,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text('Rien reçu ? Regardez dans les courriers indésirables, ou vérifiez l’adresse saisie.',
                style: AppText.footnote.tint(context.colors.tertiaryLabel).copyWith(height: 1.45)),
          ],
        _Step.phone => [
            Text('Nouveau numéro', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
            const SizedBox(height: 10),
            PhoneField(country: _country, onCountry: (c) => setState(() => _country = c), controller: _phone),
            const SizedBox(height: 10),
            Text('Un dernier code SMS confirmera ce numéro. Vous retrouverez ensuite vos églises, téléchargements et semences.',
                style: AppText.footnote.tint(context.colors.tertiaryLabel).copyWith(height: 1.45)),
          ],
        _Step.phoneCode => [
            CodeInput(
              key: ValueKey(_sms),
              length: _sms?.codeLength ?? 4,
              onChanged: (_) => setState(() => _error = null),
              onCompleted: _finish,
            ),
            Countdown(
              until: _sms?.resendAt,
              builder: (context, left) => CupertinoButton(
                padding: const EdgeInsets.only(top: 8),
                alignment: Alignment.centerLeft,
                onPressed: left > 0 || _busy ? null : _sendSms,
                child: Text(
                  left > 0 ? 'Renvoyer le SMS dans ${formatCountdown(left)}' : 'Renvoyer le SMS',
                  style: AppText.subheadlineEmphasized.tint(left > 0 ? context.colors.tertiaryLabel : context.colors.accentText).tabular,
                ),
              ),
            ),
          ],
      };

  Widget? _bottom(BuildContext context) => switch (_step) {
        _Step.email => PrimaryButton(label: 'Recevoir un code par e-mail', loading: _busy, onPressed: _sendEmail),
        _Step.phone => PrimaryButton(label: 'Recevoir un code SMS', loading: _busy, onPressed: _sendSms),
        _ => null,
      };
}

/// « awa@exemple.com » → « a•••@exemple.com ».
String _maskEmail(String email) {
  final at = email.indexOf('@');
  if (at < 1) return email;
  return '${email.substring(0, 1)}•••${email.substring(at)}';
}
