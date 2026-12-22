import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/spinner.dart';
import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../auth/code_help_screen.dart';
import '../../ui/back_scaffold.dart';
import '../../ui/code_fields.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../core/i18n/i18n.dart';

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
      title: context.l10n.loginChangeNumber,
      lead: context.l10n.phoneChangeLead,
      bottom: _sentTo == null
          ? PrimaryButton(
              label: context.l10n.loginGetCode,
              loading: _busy,
              onPressed: () => _run(() async {
                final sent = await auth.requestPhoneChange(_country, phoneDigits(_phone.text));
                setState(() => _sent = sent);
              }),
            )
          : null,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(context.l10n.phoneChangeCurrent, style: AppText.footnote.tint(context.colors.secondaryLabel)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(me?.phone ?? context.l10n.profileNoPhone,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tabular),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.xl),
        if (_sentTo == null) ...[
          Text(context.l10n.recoverNewNumberLabel, style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
          const SizedBox(height: 10),
          PhoneField(country: _country, onCountry: (c) => setState(() => _country = c), controller: _phone),
          const SizedBox(height: 10),
          Text(context.l10n.phoneChangeHint,
              style: AppText.footnote.tint(context.colors.tertiaryLabel).copyWith(height: 1.45)),
        ] else ...[
          Text.rich(
            TextSpan(children: [
              TextSpan(text: context.l10n.phoneChangeCodeSentTo),
              TextSpan(text: _sentTo, style: AppText.subheadlineEmphasized.tabular),
            ]),
            style: AppText.subheadline.tint(context.colors.secondaryLabel),
          ),
          const SizedBox(height: 14),
          CodeInput(
            key: ValueKey(_sent),
            length: _sent!.codeLength,
            onCompleted: (code) => _run(() async {
              await auth.confirmPhoneChange(_country, phoneDigits(_phone.text), code);
              if (context.mounted) {
                showToast(context, context.l10n.phoneChangeConfirmed);
                context.pop();
              }
            }),
          ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: AppSpinner()),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => _sent = null),
                child: Text(context.l10n.phoneChangeEditNumber, style: AppText.subheadlineEmphasized),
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
                      final sent = await auth.requestPhoneChange(_country, phoneDigits(_phone.text));
                      setState(() => _sent = sent);
                    });
                  }
                },
                child: Text(context.l10n.loginCodeNotReceived, textAlign: TextAlign.end, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
              ),
            ),
          ]),
        ],
        if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
      ],
    );
  }
}
