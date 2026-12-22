import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/page.dart';
import '../../ui/async_fade.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/teaching_tiles.dart';
import 'theme_icons.dart';
import '../common/page_skeletons.dart';

/// Messages d'un thème de besoin : statistiques (messages, pasteurs, séries), filtre de format,
/// liste compacte.
class ThemeScreen extends ConsumerStatefulWidget {
  const ThemeScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends ConsumerState<ThemeScreen> {
  String _media = 'all';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final theme = ref.watch(themeBySlugProvider(widget.slug)).value;
    final list = ref.watch(themeTeachingsProvider(widget.slug));
    return LargeTitlePage(
      title: theme?.name ?? '',
      previousPageTitle: context.l10n.themeBackExplore,
      onRefresh: () async {
        ref.invalidate(themeTeachingsProvider(widget.slug));
        await ref.read(themeTeachingsProvider(widget.slug).future).catchError((_) => <Teaching>[]);
      },
      slivers: [
        ...list.whenSlivers(
          loading: () => [const SliverToBoxAdapter(child: TeachingListSkeleton(count: 8))],
          error: (e, _) => [SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(themeTeachingsProvider(widget.slug))))],
          data: (all) {
            final items = all.where((t) => _media == 'all' || (_media == 'video') == t.isVideo).toList();
            final preachers = all.map((t) => t.preacher.id).toSet().length;
            final series = all.map((t) => t.series?.id).whereType<String>().toSet().length;
            return [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: ShapeDecoration(color: themeTint(widget.slug), shape: AppRadius.shape(8)),
                      child: Icon(themeIcon(theme?.iconKey), size: 18, color: AppColors.onMedia),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        [
                          l10n.themeStatsMessages(all.length),
                          l10n.themeStatsPastors(preachers),
                          if (series > 0) l10n.themeStatsSeries(series),
                        ].join(' · '),
                        style: AppText.footnote.tint(c.secondaryLabel).tabular,
                      ),
                    ),
                  ]),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ChipsRow(children: [
                    for (final (k, l) in [('all', l10n.homeFilterAll), ('audio', l10n.homeFilterAudio), ('video', l10n.homeFilterVideo)])
                      FilterPill(label: l, selected: _media == k, onTap: () => setState(() => _media = k)),
                  ]),
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: CupertinoIcons.square_stack_3d_up,
                    title: l10n.homeThemeEmptyTitle,
                    message: l10n.themeEmptyMessage,
                  ),
                )
              else
                SliverList.list(children: [for (final t in items) TeachingRow(teaching: t)]),
            ];
          },
        ),
      ],
    );
  }
}

/// Formats : audio, vidéo, séries & podcasts, courts messages (< 10 min).
enum CatalogFormat {
  audio,
  video,
  series,
  short;

  /// Nom du format (langue de l'app).
  String get label {
    final l10n = AppLanguage.l10n;
    return switch (this) {
      audio => l10n.homeFilterAudio,
      video => l10n.homeFilterVideo,
      series => l10n.themeFormatSeries,
      short => l10n.themeFormatShort,
    };
  }

  static CatalogFormat parse(String v) => values.firstWhere((f) => f.name == v, orElse: () => audio);
}

/// Messages du catalogue pour un format, dans l'ordre aléatoire de la visite.
final formatTeachingsProvider = FutureProvider.family<List<Teaching>, CatalogFormat>((ref, f) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final list = (await ref.read(catalogProvider).teachings(limit: 100, seed: subSeed(ref.watch(catalogSeedProvider), 'format'))).items;
  return switch (f) {
    CatalogFormat.audio => list.where((t) => !t.isVideo).toList(),
    CatalogFormat.video => list.where((t) => t.isVideo).toList(),
    CatalogFormat.short => list.where((t) => (t.durationSec ?? 0) > 0 && t.durationSec! < 600).toList(),
    CatalogFormat.series => list.where((t) => t.series != null).toList(),
  };
});

class FormatScreen extends ConsumerWidget {
  const FormatScreen({super.key, required this.format});
  final CatalogFormat format;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(formatTeachingsProvider(format));
    final width = MediaQuery.sizeOf(context).width;
    return LargeTitlePage(
      title: format.label,
      previousPageTitle: context.l10n.themeBackExplore,
      onRefresh: () async {
        ref.invalidate(formatTeachingsProvider(format));
        await ref.read(formatTeachingsProvider(format).future).catchError((_) => <Teaching>[]);
      },
      slivers: [
        list.whenSliver(
          loading: () => const SliverToBoxAdapter(child: TeachingListSkeleton(count: 8)),
          error: (e, _) => SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(formatTeachingsProvider(format)))),
          data: (items) {
            if (items.isEmpty) {
              return SliverToBoxAdapter(
                  child: EmptyState(icon: CupertinoIcons.square_stack_3d_up, title: context.l10n.themeFormatEmpty));
            }
            if (format == CatalogFormat.series) {
              final series = <String, (SeriesSummary, Teaching)>{};
              for (final t in items) {
                series.putIfAbsent(t.series!.id, () => (t.series!, t));
              }
              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Wrap(spacing: 12, runSpacing: 16, children: [
                    for (final (s, t) in series.values)
                      SeriesCard(
                        width: (width - 44) / 2,
                        series: SeriesSummary(id: s.id, title: s.title, type: s.type, coverUrl: t.coverUrl),
                        subtitle: '${t.preacher.fullName} · ${context.l10n.homeSeriesKind(s.isPodcast ? 'podcast' : 'series')}',
                      ),
                  ]),
                ),
              );
            }
            return SliverList.list(children: [for (final t in items) TeachingRow(teaching: t)]);
          },
        ),
      ],
    );
  }
}
