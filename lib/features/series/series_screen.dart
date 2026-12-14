import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/player/downloads.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';
import '../common/page_skeletons.dart';

/// Série ou podcast : pochette, église, épisodes (avec avancement), Lire, Suivre, Tout télécharger.
class SeriesScreen extends ConsumerWidget {
  const SeriesScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final series = ref.watch(seriesProvider(id));
    return series.when(
      loading: () => const ChannelPage(title: 'Série', header: ChannelSkeleton(kind: ChannelKind.series), slivers: []),
      error: (e, _) => ChannelPage(
        title: 'Série',
        header: ErrorView(error: e, onRetry: () => ref.invalidate(seriesProvider(id))),
        slivers: const [],
      ),
      data: (s) {
        final followed = ref.watch(followedSeriesProvider).any((e) => e.id == s.series.id);
        final totalSec = s.teachings.fold<int>(0, (a, t) => a + (t.durationSec ?? 0));
        final history = ref.watch(playbackHistoryProvider);
        HistoryEntry? entryOf(String id) => history.where((e) => e.id == id).firstOrNull;
        // Reprise : premier épisode commencé et non terminé, sinon le premier
        final resume = s.teachings.where((t) => entryOf(t.id)?.inProgress ?? false).firstOrNull;
        final first = resume ?? s.teachings.firstOrNull;
        final size = (MediaQuery.sizeOf(context).width * 0.52).clamp(140.0, 220.0);
        return ChannelPage(
          title: s.series.title,
          onRefresh: () async {
            ref.invalidate(seriesProvider(id));
            await ref.read(seriesProvider(id).future).catchError((_) => s);
          },
          header: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppRadius.shape(AppRadius.md),
                  shadows: [BoxShadow(color: c.shadow, blurRadius: 30, offset: const Offset(0, 12))],
                ),
                child: Cover(seed: s.series.id, imageUrl: s.coverUrl, label: s.series.title, size: size, radius: AppRadius.md, fontSize: 22),
              ),
              const SizedBox(height: 16),
              Text(s.series.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppText.title2.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Pressable(
                onTap: () => context.openOrg(s.org.slug),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  OrgAvatar(seed: s.org.id, name: s.org.name, acronym: s.org.acronym, imageUrl: s.org.logoUrl, size: 22),
                  const SizedBox(width: 6),
                  Flexible(child: OrgName(s.org.name, acronym: s.org.acronym, style: AppText.subheadline.tint(c.accentText))),
                  const SizedBox(width: 3),
                  const VerifiedBadge(size: 13),
                ]),
              ),
              const SizedBox(height: 4),
              Text(
                '${s.series.isPodcast ? 'Podcast' : 'Série'} · ${s.teachings.length} épisode${s.teachings.length > 1 ? 's' : ''}'
                '${totalSec > 0 ? ' · ${formatDuration(totalSec)}' : ''}',
                style: AppText.footnote.tint(c.secondaryLabel).tabular,
              ),
              if (s.description != null && s.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(s.description!, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: PrimaryButton(
                    height: 44,
                    icon: CupertinoIcons.play_fill,
                    label: resume != null ? 'Reprendre' : 'Lire',
                    onPressed: first == null ? null : () => playAndOpen(context, ref, first),
                  ),
                ),
                const SizedBox(width: 10),
                FollowButton(
                  following: followed,
                  labelOn: 'Suivie',
                  labelOff: 'Suivre',
                  onPressed: () async {
                    if (!followed && !await requireLogin(context, ref, reason: 'suivre cette série')) return;
                    ref.read(followedSeriesProvider.notifier).toggle(StoredItem(
                          id: s.series.id,
                          title: s.series.title,
                          subtitle: '${s.series.isPodcast ? 'Podcast' : 'Série'} · ${s.org.name}',
                          seed: s.series.id,
                        ));
                  },
                ),
                RoundIconButton(
                  icon: CupertinoIcons.arrow_down_circle,
                  label: 'Tout télécharger',
                  size: 44,
                  iconSize: 22,
                  onPressed: () async {
                    if (!await requireLogin(context, ref, reason: 'télécharger cette série')) return;
                    if (context.mounted) showToast(context, 'Téléchargement de ${s.teachings.length} épisodes…');
                    for (final t in s.teachings) {
                      await ref.read(downloadsProvider.notifier).download(t);
                    }
                    if (context.mounted) showToast(context, 'Série disponible hors ligne.', kind: BannerKind.success);
                  },
                ),
              ]),
            ]),
          ),
          slivers: [
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Hairline(indent: 0))),
            SliverList.list(children: [
              for (final t in s.teachings)
                Builder(builder: (_) {
                  final entry = entryOf(t.id);
                  final done = entry?.completed ?? false;
                  return TeachingRow(
                    teaching: t,
                    highlight: resume?.id == t.id,
                    subtitle: [
                      if (t.episodeNumber != null) 'Ép. ${t.episodeNumber}',
                      formatAgo(t.publishedAt),
                      formatDuration(t.durationSec),
                      if (done) 'terminé' else if (entry != null && entry.inProgress) entry.statusLabel.toLowerCase(),
                    ].where((e) => e.isNotEmpty).join(' · '),
                  );
                }),
            ]),
          ],
        );
      },
    );
  }
}
