import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'history_widgets.dart';

/// Lance l'enseignement et ouvre le lecteur adapté (vidéo ou audio).
void playAndOpen(BuildContext context, WidgetRef ref, Teaching t) => context.openTeaching(ref, t);

/// Carte d'enseignement en rangée horizontale (couverture + titre + église).
class TeachingCard extends ConsumerWidget {
  const TeachingCard({super.key, required this.teaching, this.size = 140});
  final Teaching teaching;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GestureDetector(
        onTap: () => playAndOpen(context, ref, teaching),
        child: SizedBox(
          width: size,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              Cover(seed: teaching.id, imageUrl: teaching.coverUrl, label: teaching.series?.title ?? teaching.title, size: size),
              if (teaching.isVideo) const Positioned(top: 8, left: 8, child: VideoBadge()),
              // Avancement d'écoute (fine barre dorée en bas de la pochette)
              Positioned(left: 6, right: 6, bottom: 6, child: TeachingProgressBar(teachingId: teaching.id)),
            ]),
            const SizedBox(height: 8),
            Text(teaching.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.subheadlineEmphasized),
            const SizedBox(height: 2),
            OrgName(teaching.org.name, acronym: teaching.org.acronym, style: AppText.caption1.secondary),
          ]),
        ),
      );
}

/// Ministère en cercle (« artiste »).
class OrgCircle extends StatelessWidget {
  const OrgCircle({super.key, required this.org, this.size = 104});
  final OrgSummary org;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => context.openOrg(org.slug),
        child: SizedBox(
          width: size,
          child: Column(children: [
            OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: size),
            const SizedBox(height: 8),
            OrgName(org.name, acronym: org.acronym, textAlign: TextAlign.center, style: AppText.footnoteEmphasized),
          ]),
        ),
      );
}

/// Rangée horizontale défilante.
class Shelf extends StatelessWidget {
  const Shelf({super.key, required this.children, required this.height, this.spacing = 14, this.textHeight = 0});
  final List<Widget> children;
  final double height;
  final double spacing;

  /// Part de [height] occupée par du texte : elle grandit avec la taille de texte du téléphone.
  final double textHeight;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height + (MediaQuery.textScalerOf(context).scale(textHeight) - textHeight).clamp(0.0, double.infinity),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: children.length,
          separatorBuilder: (_, _) => SizedBox(width: spacing),
          itemBuilder: (_, i) => children[i],
        ),
      );
}

/// Ligne d'enseignement (liste verticale).
class TeachingRow extends ConsumerWidget {
  const TeachingRow(
      {super.key, required this.teaching, this.leading, this.subtitle, this.subtitlePrefix, this.trailing, this.highlight = false});
  final Teaching teaching;
  final Widget? leading;

  /// Sous-titre libre ; par défaut « [subtitlePrefix]ministère · durée » (sigle si le nom ne tient pas).
  final String? subtitle;
  final String? subtitlePrefix;
  final Widget? trailing;
  final bool highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => playAndOpen(context, ref, teaching),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            ?leading,
            if (leading != null) const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(teaching.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: highlight ? AppText.subheadlineEmphasized.gold : AppText.subheadlineEmphasized),
                const SizedBox(height: 3),
                if (subtitle != null)
                  Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.secondary.tabular)
                else
                  OrgName(
                    teaching.org.name,
                    acronym: teaching.org.acronym,
                    prefix: subtitlePrefix ?? (teaching.isVideo ? 'Vidéo · ' : ''),
                    suffix: ' · ${formatDuration(teaching.durationSec)}',
                    style: AppText.footnote.secondary.tabular,
                  ),
              ]),
            ),
            trailing ?? const Icon(CupertinoIcons.ellipsis, color: AppColors.textSecondary, size: 20),
          ]),
        ),
      );
}

/// Pastille « Vidéo » posée sur une couverture.
class VideoBadge extends StatelessWidget {
  const VideoBadge({super.key});
  @override
  // Pastille posée sur une couverture de taille fixe : elle grandit peu avec la taille du texte.
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Container(
          constraints: const BoxConstraints(minHeight: 22),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(CupertinoIcons.videocam_fill, size: 12, color: AppColors.gold),
            const SizedBox(width: 4),
            Text('Vidéo', style: AppText.caption2Emphasized.gold),
          ]),
        ),
      );
}
