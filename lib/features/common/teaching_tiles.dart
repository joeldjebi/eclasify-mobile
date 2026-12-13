import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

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
            ]),
            const SizedBox(height: 8),
            Text(teaching.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(teaching.org.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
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
            OrgAvatar(seed: org.id, name: org.name, imageUrl: org.logoUrl, size: size),
            const SizedBox(height: 8),
            Text(org.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}

/// Rangée horizontale défilante.
class Shelf extends StatelessWidget {
  const Shelf({super.key, required this.children, required this.height, this.spacing = 14});
  final List<Widget> children;
  final double height;
  final double spacing;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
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
  const TeachingRow({super.key, required this.teaching, this.leading, this.subtitle, this.trailing, this.highlight = false});
  final Teaching teaching;
  final Widget? leading;
  final String? subtitle;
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
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: highlight ? AppColors.gold : AppColors.text)),
                const SizedBox(height: 3),
                Text(subtitle ?? '${teaching.isVideo ? 'Vidéo · ' : ''}${teaching.org.name} · ${formatDuration(teaching.durationSec)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subhead),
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
  Widget build(BuildContext context) => Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(999)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.videocam_fill, size: 12, color: AppColors.gold),
          SizedBox(width: 4),
          Text('Vidéo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.gold)),
        ]),
      );
}
