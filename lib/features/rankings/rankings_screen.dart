import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/engagement.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/page.dart';
import '../../ui/async_fade.dart';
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
  final l10n = AppLanguage.l10n;
  final parts = switch (type) {
    RankingType.trending => [if ((t.periodListeners ?? 0) > 0) l10n.rankingsMetricTrending(n(t.periodListeners))],
    RankingType.mostLiked => [if ((t.likeCount ?? 0) > 0) l10n.rankingsMetricLikes(n(t.likeCount))],
    RankingType.mostShared => [if ((t.periodOpenedShares ?? t.shareCount ?? 0) > 0) l10n.rankingsMetricShares(n(t.periodOpenedShares ?? t.shareCount))],
    RankingType.rising => [if ((t.periodListeners ?? 0) > 0) l10n.rankingsMetricRising(n(t.periodListeners))],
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
    final l10n = context.l10n;
    final picked = await showCupertinoModalPopup<Object>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(l10n.rankingsTheme),
        actions: [
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, 'all'), child: Text(l10n.rankingsAllThemes)),
          for (final t in themes) CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, t), child: Text(t.name)),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
      ),
    );
    if (picked == null) return;
    setState(() => _theme = picked is ThemeInfo ? picked : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final type = ref.watch(rankingTypeProvider);
    final themes = ref.watch(themesProvider).value ?? defaultThemes;
    final query = (type: type, days: _days, theme: _theme?.slug, limit: 50);
    final result = ref.watch(rankingProvider(query));

    // Titre, segments et filtres fixes ; seul le classement défile
    return FixedHeaderPage(
      largeTitle: l10n.rankingsTitle,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Text(l10n.rankingsSubtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
      ),
      tabs: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Segmented<RankingType>(
              value: type,
              segments: {for (final t in RankingType.values) t: t.label},
              onChanged: (t) => ref.read(rankingTypeProvider.notifier).set(t),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ChipsRow(
              children: [
                FilterPill(label: l10n.rankingsDays(7), selected: _days == 7, onTap: () => setState(() => _days = 7)),
                FilterPill(label: l10n.rankingsDays(30), selected: _days == 30, onTap: () => setState(() => _days = 30)),
                FilterPill(
                  label: _theme == null ? l10n.rankingsThemeAll : '${_theme!.name} ▾',
                  icon: _theme == null ? null : themeIcon(_theme!.iconKey),
                  selected: _theme != null,
                  onTap: () => _pickTheme(themes),
                ),
                for (final (k, l) in [('all', l10n.rankingsMediaAll), ('audio', l10n.rankingsMediaAudio), ('video', l10n.rankingsMediaVideo)])
                  FilterPill(label: l, selected: _media == k, onTap: () => setState(() => _media = k)),
              ],
            ),
          ),
        ],
      ),
      body: PinnedScrollBody(
        // Un classement = une liste (sa position est gardée)
        key: ValueKey('rankings-${type.name}'),
        storageKey: 'rankings-${type.name}',
        reselectTab: 2,
        onRefresh: () async {
          ref.invalidate(rankingProvider(query));
          await ref.read(rankingProvider(query).future).catchError((_) => RankingResult(const []));
        },
        slivers: [
          ...result.whenSlivers(
            loading: () => [const SliverToBoxAdapter(child: TeachingListSkeleton(count: 8, ranked: true))],
            error: (e, _) => [
              SliverToBoxAdapter(
                child: ErrorView(error: e, onRetry: () => ref.invalidate(rankingProvider(query))),
              ),
            ],
            data: (r) {
              final items = r.items.where((t) => _media == 'all' || (_media == 'video') == t.isVideo).toList();
              if (items.isEmpty) {
                return [
                  SliverToBoxAdapter(
                    child: EmptyState(icon: CupertinoIcons.chart_bar_alt_fill, title: l10n.rankingsEmpty, message: l10n.rankingsEmptyMessage),
                  ),
                ];
              }
              return [
                SliverList.list(
                  children: [
                    for (var i = 0; i < items.length; i++) RankRow(teaching: items[i], rank: items[i].rank ?? i + 1, metric: rankingMetric(type, items[i])),
                  ],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Text(r.provisional ? l10n.rankingsProvisional : l10n.rankingsFootnote, style: AppText.caption1.tint(c.tertiaryLabel)),
                  ),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
