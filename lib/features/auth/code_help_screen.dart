import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/back_scaffold.dart';
import '../../ui/countdown.dart';
import '../../ui/tokens.dart';
import '../../core/i18n/i18n.dart';

/// Paramètres de « Code non reçu » : numéro concerné et moment où le renvoi redevient possible
/// (délai `retryAfterSec` renvoyé par l'API).
class CodeHelpArgs {
  const CodeHelpArgs({this.phone, this.resendAt});
  final String? phone;
  final DateTime? resendAt;
}

/// Résultat renvoyé à l'écran précédent quand le fidèle choisit « Renvoyer le SMS ».
const codeHelpResend = 'resend';

/// « Mot de passe oublié » des fidèles : il n'y a pas de mot de passe, seulement un code SMS.
/// Ouvert avec `context.push<String>('/login-help', extra: CodeHelpArgs(...))` : renvoie
/// [codeHelpResend] si un nouveau SMS doit être demandé.
class CodeHelpScreen extends StatefulWidget {
  const CodeHelpScreen({super.key, this.phone, this.resendAt});
  final String? phone;
  final DateTime? resendAt;
  @override
  State<CodeHelpScreen> createState() => _CodeHelpScreenState();
}

class _CodeHelpScreenState extends State<CodeHelpScreen> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    // Depuis le profil (« Aide et contact ») il n'y a pas de code en cours : pas de renvoi ici
    final canResendHere = widget.phone != null;
    return Countdown(
      until: widget.resendAt,
      builder: (context, left) {
        final l10n = context.l10n;
        final options = [
          (
            id: 'sms',
            tag: 'SMS',
            title: l10n.codeHelpResendSms,
            desc: !canResendHere
                ? l10n.codeHelpResendFromLogin
                : left > 0
                    ? l10n.codeHelpAvailableIn(formatCountdown(left))
                    : l10n.codeHelpResendSameNumber,
            disabled: canResendHere && left > 0,
            done: '',
          ),
          (
            id: 'voice',
            tag: l10n.codeHelpVoiceTag,
            title: l10n.codeHelpVoiceTitle,
            desc: l10n.codeHelpVoiceDesc,
            disabled: false,
            done: l10n.codeHelpVoiceUnavailable,
          ),
          (
            id: 'mail',
            tag: '@',
            title: l10n.codeHelpEmailTitle,
            desc: l10n.codeHelpEmailDesc,
            disabled: false,
            done: '',
          ),
          (
            id: 'edit',
            tag: '07',
            title: l10n.codeHelpCheckNumberTitle,
            desc: l10n.codeHelpCheckNumberDesc,
            disabled: false,
            done: '',
          ),
        ];
        final picked = options.where((o) => o.id == _picked).firstOrNull;
        return BackScaffold(
          title: l10n.codeHelpTitle,
          lead: widget.phone == null
              ? l10n.codeHelpLead
              : l10n.codeHelpLeadWithPhone(widget.phone!),
          bottom: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.card)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.codeHelpLostNumber, style: AppText.subheadline.tint(context.colors.secondaryLabel)),
              CupertinoButton(
                padding: const EdgeInsets.only(top: 6),
                minimumSize: const Size(0, 0),
                onPressed: () => context.push('/recover'),
                child: Text(l10n.codeHelpChangedNumber, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
              ),
            ]),
          ),
          children: [
            for (final o in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  button: true,
                  enabled: !o.disabled,
                  child: GestureDetector(
                    onTap: o.disabled
                        ? null
                        : () {
                            switch (o.id) {
                              case 'sms':
                                context.pop(canResendHere ? codeHelpResend : null);
                              case 'edit':
                                context.pop();
                              case 'mail':
                                context.push('/recover');
                              default:
                                setState(() => _picked = o.id);
                            }
                          },
                    child: Opacity(
                      opacity: o.disabled ? 0.55 : 1,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 72),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: context.colors.secondaryBackground,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(color: _picked == o.id ? context.colors.accentText : Colors.transparent, width: 2),
                        ),
                        child: Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: context.colors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(o.tag, style: AppText.caption1Emphasized.tint(context.colors.accentText).tabular),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                              const SizedBox(height: 3),
                              Text(o.desc, style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.4).tabular),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            if (picked != null && picked.done.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(CupertinoIcons.info_circle, size: 18, color: context.colors.accentText),
                  const SizedBox(width: 8),
                  Expanded(child: Text(picked.done, style: AppText.subheadlineEmphasized.tint(context.colors.accentText))),
                ]),
              ),
          ],
        );
      },
    );
  }
}
