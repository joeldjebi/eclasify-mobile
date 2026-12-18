import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Appel d'un numéro (remplacé dans les tests).
final phoneLauncherProvider = Provider<Future<bool> Function(String phone)>((_) => (phone) async {
      final uri = Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), ''));
      try {
        return await launchUrl(uri);
      } catch (_) {
        return false;
      }
    });

/// Message d'aide, doux, quand la demande évoque une grande détresse (`distress`).
///
/// Les numéros viennent du pays du fidèle (saisis par le Super Admin) et se touchent pour appeler.
/// L'app n'en invente aucun : sans numéro, elle conseille d'appeler les urgences locales ou une
/// personne de confiance.
class DistressHelpCard extends ConsumerWidget {
  const DistressHelpCard({super.key, required this.lines});
  final List<HelpLine> lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey('distress-help'),
        padding: const EdgeInsets.all(16),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(CupertinoIcons.heart_fill, size: 20, color: c.accentText),
            const SizedBox(width: 8),
            Expanded(child: Semantics(header: true, child: Text(l10n.prayerDistressTitle, style: AppText.headline))),
          ]),
          const SizedBox(height: 8),
          Text(l10n.prayerDistressText, style: AppText.subheadline.copyWith(height: 1.45)),
          const SizedBox(height: 10),
          if (lines.isEmpty)
            Text(l10n.prayerDistressNone, key: const ValueKey('distress-none'), style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45))
          else ...[
            Text(l10n.prayerDistressLines, style: AppText.subheadline.tint(c.secondaryLabel)),
            const SizedBox(height: 8),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  button: true,
                  label: l10n.prayerDistressCall(line.label, line.phone),
                  excludeSemantics: true,
                  child: Pressable(
                    onTap: () => ref.read(phoneLauncherProvider)(line.phone),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.md)),
                      child: Row(children: [
                        Icon(CupertinoIcons.phone_fill, size: 18, color: c.accentText),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(l10n.prayerDistressCall(line.label, line.phone),
                              maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(c.accentText)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}

/// Pastille de statut d'une demande (Reçue, L'église a prié, Exaucée, Close).
class PrayerStatusPill extends StatelessWidget {
  const PrayerStatusPill(this.status, {super.key});
  final PrayerStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final answered = status == PrayerStatus.answered;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(color: answered ? c.accent : c.background, shape: StadiumBorder(side: BorderSide(color: answered ? c.accent : c.separator))),
      child: Text(status.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption1Emphasized.tint(answered ? c.onAccent : c.label)),
    );
  }
}

/// Date courte (« 12 déc. »), avec l'année si ce n'est pas l'année en cours.
String prayerDate(BuildContext context, DateTime date) {
  final locale = context.intlLocale;
  final f = date.year == DateTime.now().year ? DateFormat.MMMd(locale) : DateFormat.yMMMd(locale);
  return f.format(date);
}

/// Date complète (« 12 janvier 2027 »).
String prayerFullDate(BuildContext context, DateTime date) => DateFormat.yMMMMd(context.intlLocale).format(date);

/// Libellé du statut d'une publication du mur vue par son auteur.
String wallStatusLabel(AppLocalizations l10n, PrayerWallLink post, {bool noChurch = false}) {
  if (post.hidden) return l10n.prayerPostHidden;
  return switch (post.status) {
    WallStatus.pending => noChurch ? l10n.prayerPostPendingEclesify : l10n.prayerPostPending,
    WallStatus.approved => l10n.prayerPostApproved,
    WallStatus.rejected => l10n.prayerPostRejected,
  };
}

/// Zone de saisie sobre (même style que les témoignages).
class PrayerTextField extends StatelessWidget {
  const PrayerTextField({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.maxLength,
    this.onChanged,
    this.minLines = 4,
  });
  final TextEditingController controller;
  final String placeholder;
  final int maxLength;
  final ValueChanged<String>? onChanged;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CupertinoTextField(
        controller: controller,
        placeholder: placeholder,
        minLines: minLines,
        maxLines: 10,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
        onChanged: onChanged,
        padding: const EdgeInsets.all(12),
        style: AppText.body.tint(c.label),
        placeholderStyle: AppText.body.tint(c.tertiaryLabel),
        decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
      ),
      const SizedBox(height: 6),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, v, _) => Align(
          alignment: Alignment.centerRight,
          child: Semantics(
            label: context.l10n.prayerCounterSemantics(v.text.length, maxLength),
            excludeSemantics: true,
            child: Text(context.l10n.prayerCounter(v.text.length, maxLength),
                key: ValueKey('counter-$maxLength'), style: AppText.caption1.tint(c.secondaryLabel).tabular),
          ),
        ),
      ),
    ]);
  }
}

/// Chargement d'une liste de cartes de prière.
class PrayerListSkeleton extends StatelessWidget {
  const PrayerListSkeleton({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            for (var i = 0; i < count; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: ShapeDecoration(color: context.colors.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SkeletonText(style: AppText.subheadlineEmphasized, widthFactor: 0.5),
                    const SizedBox(height: 8),
                    SkeletonText(style: AppText.subheadline, lines: 3),
                    const SizedBox(height: 12),
                    const SkeletonBox(width: 120, height: 32, radius: 999),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
