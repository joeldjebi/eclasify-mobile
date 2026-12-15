import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/engagement.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../ui/haptics.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/teaching_tiles.dart';
import '../explore/theme_icons.dart';
import '../common/page_skeletons.dart';

/// Classement affiché dans l'onglet Tendances (choisi aussi depuis l'accueil, « Tout voir »).
class RankingTypeNotifier extends Notifier<RankingType> {
  @override
  RankingType build() => RankingType.trending;
  void set(RankingType t) => state = t;
}

final rankingTypeProvider = NotifierProvider<RankingTypeNotifier, RankingType>(RankingTypeNotifier.new);

/// Mesure affichée sous un message classé, selon le classement.
String rankingMetric(RankingType type, Teaching t) {
  String n(int? v) => formatCount(v ?? 0);
  final parts = switch (type) {
    RankingType.trending => [if ((t.periodListeners ?? 0) > 0) '${n(t.periodListeners)} auditeurs qualifiés'],
    RankingType.mostLiked => [if ((t.likeCount ?? 0) > 0) '♥ ${n(t.likeCount)} J’aime'],
    RankingType.mostShared => [if ((t.periodOpenedShares ?? t.shareCount ?? 0) > 0) '↗ ${n(t.periodOpenedShares ?? t.shareCount)} partages ouverts'],
    RankingType.rising => [if ((t.periodListeners ?? 0) > 0) '▲ ${n(t.periodListeners)} auditeurs cette semaine'],
  };
  return [...parts, formatAgo(t.publishedAt)].where((s) => s.isNotEmpty).join(' · ');
}

/// Classements : Tendances / Plus aimés / Plus partagés / En progression, sur 7 ou 30 jours,
/// par thème et par type de média.
class RankingsScreen extends ConsumerStatefulWidget {
  const RankingsScreen({super.key});
  @override
  ConsumerState<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends ConsumerState<RankingsScreen> {
  int _days = 7;
  ThemeInfo? _theme;
  String _media = 'all';

  Future<void> _pickTheme(List<ThemeInfo> themes) async {
    Haptics.selection();
    final picked = await showCupertinoModalPopup<Object>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => CupertinoActionSheet(
        title: const Text('Thème'),
        actions: [
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, 'all'), child: const Text('Tous les thèmes')),
          for (final t in themes)
            CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, t), child: Text(t.name)),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(sheet), child: const Text('Annuler')),
      ),
    );
    if (picked == null) return;
    setState(() => _theme = picked is ThemeInfo ? picked : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = ref.watch(rankingTypeProvider);
    final themes = ref.watch(themesProvider).value ?? defaultThemes;
    final query = (type: type, days: _days, theme: _theme?.slug, limit: 50);
    final result = ref.watch(rankingProvider(query));

    return LargeTitlePage(
      reselectTab: 2,
      title: 'Classements',
      onRefresh: () async {
        ref.invalidate(rankingProvider(query));
        await ref.read(rankingProvider(query).future).catchError((_) => RankingResult(const []));
      },
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Auditeurs uniques qualifiés, J’aime et partages ouverts',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
              const SizedBox(height: 12),
              Segmented<RankingType>(
                value: type,
                segments: {for (final t in RankingType.values) t: t.label},
                onChanged: (t) => ref.read(rankingTypeProvider.notifier).set(t),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChipsRow(children: [
              FilterPill(label: '7 j', selected: _days == 7, onTap: () => setState(() => _days = 7)),
              FilterPill(label: '30 j', selected: _days == 30, onTap: () => setState(() => _days = 30)),
              FilterPill(
                label: _theme == null ? 'Thème : Tout ▾' : '${_theme!.name} ▾',
                icon: _theme == null ? null : themeIcon(_theme!.iconKey),
                selected: _theme != null,
                onTap: () => _pickTheme(themes),
              ),
              for (final (k, l) in [('all', 'Audio + vidéo'), ('audio', 'Audio'), ('video', 'Vidéo')])
                FilterPill(label: l, selected: _media == k, onTap: () => setState(() => _media = k)),
            ]),
          ),
        ),
        ...result.when(
          loading: () => [const SliverToBoxAdapter(child: TeachingListSkeleton(count: 8, ranked: true))],
          error: (e, _) => [SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(rankingProvider(query))))],
          data: (r) {
            final items = r.items
                .where((t) => _media == 'all' || (_media == 'video') == t.isVideo)
                .toList();
            if (items.isEmpty) {
              return [
                const SliverToBoxAdapter(
                  child: EmptyState(
                    icon: CupertinoIcons.chart_bar_alt_fill,
                    title: 'Pas encore de classement',
                    message: 'Aucun message ne correspond à ces filtres pour cette période.',
                  ),
                ),
              ];
            }
            return [
              SliverList.list(children: [
                for (var i = 0; i < items.length; i++)
                  RankRow(teaching: items[i], rank: items[i].rank ?? i + 1, metric: rankingMetric(type, items[i])),
              ]),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(
                    r.provisional
                        ? 'Classement provisoire, établi sur les messages récents : les mesures d’écoute arrivent avec la prochaine mise à jour du serveur.'
                        : 'Une écoute compte si plus de 25 % du message ou 10 min sont écoutés · un compte = une écoute par message · partages comptés s’ils sont ouverts par quelqu’un d’autre.',
                    style: AppText.caption1.tint(c.tertiaryLabel),
                  ),
                ),
              ),
            ];
          },
        ),
      ],
    );
  }
}
