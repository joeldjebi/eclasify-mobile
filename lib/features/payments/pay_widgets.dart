import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/pay_channels.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../seed/seed_models.dart' show seedPaymentLaunchMode;

const _lastChannelKey = 'pay.last_channel';

/// Dernier moyen de paiement utilisé (préférences locales), à présélectionner s'il est encore proposé.
String? lastPayChannel(WidgetRef ref) {
  try {
    return ref.read(prefsProvider).getString(_lastChannelKey);
  } catch (_) {
    return null;
  }
}

void saveLastPayChannel(WidgetRef ref, String code) {
  try {
    ref.read(prefsProvider).setString(_lastChannelKey, code);
  } catch (_) {}
}

/// Code à présélectionner parmi [channels] (null si le dernier utilisé n'est pas disponible).
String? preselectedChannel(WidgetRef ref, List<PayChannel> channels) {
  final last = lastPayChannel(ref);
  return last != null && channels.any((c) => c.code == last) ? last : null;
}

/// Section « Moyen de paiement » : liste de choix, icône générique par type (Mobile Money / carte).
class ChannelPicker extends StatelessWidget {
  const ChannelPicker({super.key, required this.channels, required this.selected, required this.onSelect, this.enabled = true});
  final List<PayChannel> channels;
  final String? selected;
  final ValueChanged<String> onSelect;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Column(
      key: const ValueKey('pay-channels'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(l10n.payMethodTitle, style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
        ),
        for (final ch in channels)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              button: true,
              selected: ch.code == selected,
              child: GestureDetector(
                key: ValueKey('pay-channel-${ch.code}'),
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? () => onSelect(ch.code) : null,
                child: AnimatedContainer(
                  duration: AppMotion.fade(context, AppMotion.fast),
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.fill,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: ch.code == selected ? c.accentText : c.fill, width: 2),
                  ),
                  child: Row(children: [
                    Icon(ch.isCard ? CupertinoIcons.creditcard : CupertinoIcons.device_phone_portrait, size: 22, color: c.accentText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(ch.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                        if (ch.name.trim().toLowerCase() != (ch.isCard ? l10n.payTypeCard : l10n.payTypeMobileMoney).toLowerCase())
                          Text(ch.isCard ? l10n.payTypeCard : l10n.payTypeMobileMoney, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Icon(ch.code == selected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                        size: 22, color: ch.code == selected ? c.accentText : c.tertiaryLabel),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Instructions de paiement sans page : code USSD mis en valeur (avec « Copier »), lien (« Ouvrir »), texte.
class PaymentInstructions extends StatelessWidget {
  const PaymentInstructions({super.key, required this.items});
  final List<ValidationItem> items;

  static bool _isLink(ValidationItem i) => i.method.toLowerCase() == 'link' || RegExp(r'^https?://', caseSensitive: false).hasMatch(i.data.trim());
  static bool _isCode(ValidationItem i) {
    final m = i.method.toLowerCase();
    return m == 'ussd' || m == 'code' || RegExp(r'^[*#\d]{3,}$').hasMatch(i.data.trim());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      key: const ValueKey('pay-instructions'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.payInstructionsIntro, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        for (final i in items) ...[
          const SizedBox(height: 14),
          if (_isLink(i)) ...[
            Text(l10n.payInstructionLink, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 8),
            SecondaryButton(
              key: const ValueKey('pay-instruction-open'),
              label: l10n.payInstructionOpen,
              height: 46,
              onPressed: () {
                final uri = Uri.tryParse(i.data.trim());
                if (uri != null) launchUrl(uri, mode: seedPaymentLaunchMode);
              },
            ),
          ] else if (_isCode(i)) ...[
            Text(i.method.toLowerCase() == 'ussd' ? l10n.payInstructionUssd : l10n.payInstructionCode, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.opaqueSeparator)),
              child: Row(children: [
                Expanded(
                  child: Text(i.data.trim(), key: const ValueKey('pay-instruction-code'), style: AppText.title2.tabular.copyWith(letterSpacing: 1)),
                ),
                const SizedBox(width: 8),
                CupertinoButton(
                  key: const ValueKey('pay-instruction-copy'),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 44),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: i.data.trim()));
                    showToast(context, l10n.payCopied);
                  },
                  child: Text(l10n.commonCopy, style: AppText.subheadlineEmphasized.tint(c.accentText)),
                ),
              ]),
            ),
          ] else
            Text(i.data.trim(), style: AppText.subheadline.copyWith(height: 1.45)),
        ],
        const SizedBox(height: 14),
        Text(l10n.payInstructionsHint, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.4)),
      ]),
    );
  }
}
