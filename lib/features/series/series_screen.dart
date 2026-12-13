import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/player/downloads.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';

class SeriesScreen extends ConsumerWidget {
  const SeriesScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(seriesProvider(id));
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: series.when(
        loading: () => const LoadingView(),
        error: (e, _) => SafeArea(child: ErrorView(error: e, onRetry: () => ref.invalidate(seriesProvider(id)))),
        data: (s) {
          final color = AppColors.coverFor(s.series.id);
          final followed = ref.watch(followedSeriesProvider).any((e) => e.id == s.series.id);
          final totalSec = s.teachings.fold<int>(0, (a, t) => a + (t.durationSec ?? 0));
          final history = ref.watch(playbackHistoryProvider);
          HistoryEntry? entryOf(String id) => history.where((e) => e.id == id).firstOrNull;
          final top = MediaQuery.paddingOf(context).top;

          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color, Color.lerp(color, AppColors.bg, 0.65)!, AppColors.bg],
                stops: const [0, 0.3, 0.55],
              ),
            ),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, top + 8, 16, MediaQuery.paddingOf(context).bottom + 16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: RoundIconButton(icon: CupertinoIcons.chevron_back, label: 'Retour', onPressed: () => context.pop()),
                ),
                const SizedBox(height: 14),
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 36, offset: const Offset(0, 14))]),
                    child: Cover(seed: s.series.id, imageUrl: s.coverUrl, label: s.series.title, size: 200, fontSize: 24),
                  ),
                ),
                const SizedBox(height: 18),
                Text(s.series.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title1),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => context.openOrg(s.org.slug),
                  child: Row(children: [
                    OrgAvatar(seed: s.org.id, name: s.org.name, acronym: s.org.acronym, imageUrl: s.org.logoUrl, size: 24),
                    const SizedBox(width: 8),
                    Flexible(child: OrgName(s.org.name, acronym: s.org.acronym, style: AppText.subheadlineEmphasized)),
                  ]),
                ),
                const SizedBox(height: 6),
                Text(
                  '${s.series.isPodcast ? 'Podcast' : 'Série'} · ${s.teachings.length} épisode${s.teachings.length > 1 ? 's' : ''}'
                  '${totalSec > 0 ? ' · ${formatDuration(totalSec)}' : ''}',
                  style: AppText.footnote.secondary.tabular,
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: Row(children: [
                      Flexible(
                        child: FollowButton(
                          following: followed,
                          labelOn: 'Série suivie',
                          labelOff: 'Suivre la série',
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
                      ),
                      const SizedBox(width: 14),
                      RoundIconButton(
                        icon: CupertinoIcons.arrow_down_circle,
                        label: 'Tout télécharger',
                        background: Colors.transparent,
                        iconSize: 30,
                        onPressed: () async {
                          if (!await requireLogin(context, ref, reason: 'télécharger cette série')) return;
                          if (context.mounted) showToast(context, 'Téléchargement de ${s.teachings.length} épisodes…');
                          for (final t in s.teachings) {
                            await ref.read(downloadsProvider.notifier).download(t);
                          }
                          if (context.mounted) showToast(context, 'Série disponible hors ligne.');
                        },
                      ),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    button: true,
                    label: 'Écouter la série',
                    child: GestureDetector(
                      onTap: () {
                        if (s.teachings.isNotEmpty) playAndOpen(context, ref, s.teachings.first);
                      },
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                        child: const Icon(CupertinoIcons.play_fill, color: AppColors.bg, size: 24),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                for (var i = 0; i < s.teachings.length; i++)
                  Builder(builder: (_) {
                    final t = s.teachings[i];
                    final entry = entryOf(t.id);
                    final done = entry?.completed ?? false;
                    final progress = entry?.progress ?? 0.0;
                    return TeachingRow(
                      teaching: t,
                      subtitle: [
                        if (t.publishedAt != null) '${t.publishedAt!.day}/${t.publishedAt!.month}',
                        formatDuration(t.durationSec),
                        if (done) 'terminé' else if (entry != null && entry.inProgress) entry.statusLabel.toLowerCase(),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      leading: null,
                      trailing: !done && progress > 0
                          ? SizedBox(width: 60, child: ThinProgress(value: progress))
                          : const Icon(CupertinoIcons.ellipsis, color: AppColors.textSecondary, size: 20),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
