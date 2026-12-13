import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/code_fields.dart';
import '../../ui/countdown.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'code_help_screen.dart';

/// Connexion par numéro + code SMS (pas de mot de passe).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  String _country = 'CI';
  CodeSent? _sent;
  String? get _sentTo => _sent?.phone;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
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
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Nouveau code au même numéro (le délai retryAfterSec repart de zéro).
  Future<void> _resend() => _run(() async {
        final sent = await ref.read(authProvider.notifier).requestCode(_country, _phone.text);
        setState(() => _sent = sent);
        if (mounted) showBanner(context, 'Nouveau code envoyé au ${sent.phone}.', kind: BannerKind.success);
      });

  @override
  Widget build(BuildContext context) {
    final auth = ref.read(authProvider.notifier);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [context.colors.accentSoft, context.colors.background], stops: [0, 0.45]),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => context.pop(),
                  child: Text('Plus tard', style: AppText.bodyEmphasized.tint(context.colors.secondaryLabel)),
                ),
              ),
              const SizedBox(height: 40),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: context.colors.accent, borderRadius: BorderRadius.circular(16)),
                  child: Icon(CupertinoIcons.book_fill, color: context.colors.onAccent, size: 32),
                ),
              ),
              const SizedBox(height: 28),
              const Text('Écoutez la Parole, où que vous soyez.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
              const SizedBox(height: 12),
              Text('Connectez-vous pour suivre vos églises, télécharger les enseignements et semer.',
                  style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
              const SizedBox(height: 36),
              if (_sentTo == null) ...[
                Text('Numéro de téléphone', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
                const SizedBox(height: 10),
                PhoneField(country: _country, onCountry: (c) => setState(() => _country = c), controller: _phone),
                if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
                const SizedBox(height: 20),
                GoldButton(
                  label: 'Recevoir un code',
                  loading: _busy,
                  onPressed: () => _run(() async {
                    final sent = await auth.requestCode(_country, _phone.text);
                    setState(() => _sent = sent);
                  }),
                ),
                Center(
                  child: CupertinoButton(
                    onPressed: () => context.pop(),
                    child: Text('Continuer sans compte', style: AppText.bodyEmphasized),
                  ),
                ),
              ] else ...[
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Code envoyé par SMS au '),
                    TextSpan(text: _sentTo, style: AppText.subheadlineEmphasized.tabular),
                  ]),
                  style: AppText.subheadline.tint(context.colors.secondaryLabel),
                ),
                const SizedBox(height: 14),
                CodeInput(
                  key: ValueKey(_sent),
                  length: _sent!.codeLength,
                  onCompleted: (code) => _run(() async {
                    final cancelled = await auth.verifyCode(_country, _phone.text, code);
                    if (cancelled) {
                      showBanner(null, 'Bon retour ! La suppression de votre compte a été annulée.',
                          kind: BannerKind.success, duration: const Duration(seconds: 5));
                    }
                    if (context.mounted) context.pop();
                  }),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: CupertinoActivityIndicator()),
                if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
                const SizedBox(height: 8),
                Countdown(
                  until: _sent!.resendAt,
                  builder: (context, left) => CupertinoButton(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    onPressed: left > 0 || _busy ? null : _resend,
                    child: Text(
                      left > 0 ? 'Renvoyer le code dans ${formatCountdown(left)}' : 'Renvoyer le code',
                      style: AppText.subheadlineEmphasized
                          .tint(left > 0 ? context.colors.tertiaryLabel : context.colors.accentText)
                          .tabular,
                    ),
                  ),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() {
                        _sent = null;
                        _error = null;
                      }),
                      child: Text('Changer de numéro', style: AppText.subheadlineEmphasized),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () async {
                        final result = await context.push<String>('/login-help',
                            extra: CodeHelpArgs(phone: _sentTo, resendAt: _sent?.resendAt));
                        if (result == codeHelpResend) await _resend();
                      },
                      child: Text('Code non reçu ?', textAlign: TextAlign.end, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: 40),
              Text(
                'En continuant, vous acceptez les conditions d’utilisation et la politique de confidentialité d’Eclesify.',
                textAlign: TextAlign.center,
                style: AppText.caption1.tint(context.colors.tertiaryLabel).copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
