import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../auth/code_help_screen.dart';
import '../../ui/back_scaffold.dart';
import '../../ui/code_fields.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

class PhoneChangeScreen extends ConsumerStatefulWidget {
  const PhoneChangeScreen({super.key});
  @override
  ConsumerState<PhoneChangeScreen> createState() => _PhoneChangeScreenState();
}

class _PhoneChangeScreenState extends ConsumerState<PhoneChangeScreen> {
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

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final auth = ref.read(authProvider.notifier);
    return BackScaffold(
      title: 'Changer de numéro',
      lead: 'Vos églises suivies, vos téléchargements et vos semences restent sur votre compte.',
      bottom: _sentTo == null
          ? PrimaryButton(
              label: 'Recevoir un code',
              loading: _busy,
              onPressed: () => _run(() async {
                final sent = await auth.requestPhoneChange(_country, _phone.text);
                setState(() => _sent = sent);
              }),
            )
          : null,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Numéro actuel', style: AppText.footnote.tint(context.colors.secondaryLabel)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(me?.phone ?? 'Aucun',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tabular),
            ),
          ]),
        ),
        const SizedBox(height: 22),
        if (_sentTo == null) ...[
          Text('Nouveau numéro', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
          const SizedBox(height: 10),
          PhoneField(country: _country, onCountry: (c) => setState(() => _country = c), controller: _phone),
          const SizedBox(height: 10),
          Text('Un code va être envoyé par SMS à ce nouveau numéro pour vérifier qu’il vous appartient.',
              style: AppText.footnote.tint(context.colors.tertiaryLabel).copyWith(height: 1.45)),
        ] else ...[
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Code envoyé au '),
              TextSpan(text: _sentTo, style: AppText.subheadlineEmphasized.tabular),
            ]),
            style: AppText.subheadline.tint(context.colors.secondaryLabel),
          ),
          const SizedBox(height: 14),
          CodeInput(
            key: ValueKey(_sent),
            length: _sent!.codeLength,
            onCompleted: (code) => _run(() async {
              await auth.confirmPhoneChange(_country, _phone.text, code);
              if (context.mounted) {
                showToast(context, 'Nouveau numéro confirmé.');
                context.pop();
              }
            }),
          ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: CupertinoActivityIndicator()),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => _sent = null),
                child: Text('Modifier le numéro', style: AppText.subheadlineEmphasized),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () async {
                  final result = await context.push<String>('/login-help', extra: CodeHelpArgs(phone: _sentTo, resendAt: _sent?.resendAt));
                  if (result == codeHelpResend) {
                    await _run(() async {
                      final sent = await auth.requestPhoneChange(_country, _phone.text);
                      setState(() => _sent = sent);
                    });
                  }
                },
                child: Text('Code non reçu ?', textAlign: TextAlign.end, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
              ),
            ),
          ]),
        ],
        if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
      ],
    );
  }
}
