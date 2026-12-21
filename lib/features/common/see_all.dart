import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement.dart';
import '../../core/api/models.dart';
import '../../router.dart';
import '../../ui/haptics.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../explore/explore_screen.dart' show OrgListTile;
import '../explore/search_screen.dart' show PreacherTile;
import '../home/home_screen.dart' show followedFeedProvider;
import '../library/library_screen.dart' show libraryTabProvider;
import 'teaching_tiles.dart';
import 'page_skeletons.dart';
import '../../core/i18n/i18n.dart';

/// Nombre maximal d'éléments d'une rangée horizontale ; au-delà, une carte « Voir tout » les suit.
const kShelfMax = 10;

/// Éléments affichés dans une rangée : les [kShelfMax] premiers, et si la section en compte plus,
/// une carte « Voir tout » en 11e position ([seeAll] : true).
({List<T> shown, bool seeAll}) capShelf<T>(List<T> items, {int max = kShelfMax}) =>
    items.length > max ? (shown: items.take(max).toList(), seeAll: true) : (shown: items, seeAll: false);

/// Carte « Voir tout » d'une rangée de cartes de prédications (même largeur, image 16:9 ou carrée).
Widget teachingSeeAllCard(bool wide, VoidCallback onTap) {
  final w = shelfCardWidth(wide);
  return SeeAllCard(width: w, height: wide ? w * 9 / 16 : w, onTap: onTap);
}

/// Carte « Voir tout » en fin de rangée, à la taille des cartes de la rangée : tuile arrondie
/// ([width] × [height]) ou ronde ([circle], rangée de pasteurs), flèche dans un cercle,
/// « Voir tout » et le total s'il est connu.
class SeeAllCard extends StatelessWidget {
  const SeeAllCard({super.key, required this.width, this.height, required this.onTap, this.total, this.circle = false});
  final double width;

  /// Hauteur de l'image des cartes voisines (null : la hauteur de la rangée).
  final double? height;
  final VoidCallback onTap;
  final int? total;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: c.background, shape: BoxShape.circle),
      child: Icon(CupertinoIcons.arrow_right, size: 20, color: c.accentText),
    );
    final label = Text(context.l10n.seeAllButton, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.footnoteEmphasized.tint(c.accentText));
    final count = total == null
        ? null
        : Text(formatCount(total!), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.caption1.tint(c.secondaryLabel));
    return Semantics(
      button: true,
      label: total == null ? context.l10n.seeAllButton : context.l10n.seeAllButtonCount(total!),
      excludeSemantics: true,
      child: Pressable(
        key: const ValueKey('see-all-card'),
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: circle
            ? SizedBox(
                width: width + 18,
                child: Column(children: [
                  Container(
                    width: width,
                    height: width,
                    decoration: BoxDecoration(color: c.secondaryBackground, shape: BoxShape.circle),
                    child: Center(child: icon),
                  ),
                  const SizedBox(height: 6),
                  label,
                  ?count,
                ]),
              )
            : Container(
                width: width,
                height: height,
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.sm)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 8), label, ?count]),
                  ),
                ),
              ),
      ),
    );
  }
}

// ── Pages « Voir tout » ─────────────────────────

/// Sections ouvrant une page « Voir tout » générique (les autres mènent aux Classements ou à la
/// Bibliothèque, voir [openSeeAll]).
enum SeeAllKind {
  churches,
  preachers,
  followed,
  series,
  short;

  /// Titre de la page, dans la langue de l'app.
  String get title => switch (this) {
        churches => AppLanguage.l10n.seeAllChurches,
        preachers => AppLanguage.l10n.seeAllPreachers,
        followed => AppLanguage.l10n.seeAllFollowed,
        series => AppLanguage.l10n.seeAllSeries,
        short => AppLanguage.l10n.seeAllShort,
      };

  static SeeAllKind? parse(String v) => values.where((k) => k.name == v).firstOrNull;
}

/// Destination « Voir tout » d'une section de l'accueil (titre ou carte de fin de rangée).
sealed class SeeAllTarget {
  const SeeAllTarget();
}

class SeeAllList extends SeeAllTarget {
  const SeeAllList(this.kind);
  final SeeAllKind kind;
}

class SeeAllRanking extends SeeAllTarget {
  const SeeAllRanking(this.type);
  final RankingType type;
}

class SeeAllRecents extends SeeAllTarget {
  const SeeAllRecents();
}

/// Ouvre la page « Voir tout » d'une section (le titre-lien et la carte jouent déjà le retour haptique).
void openSeeAll(BuildContext context, WidgetRef ref, SeeAllTarget target) {
  switch (target) {
    case SeeAllList(:final kind):
      context.openSeeAll(kind);
    case SeeAllRanking(:final type):
      context.openRankings(ref, type);
    case SeeAllRecents():
      ref.read(libraryTabProvider.notifier).set('recent');
      context.go('/library');
  }
}

/// Lot d'éléments chargé par une page « Voir tout ».
typedef PageChunk<T> = ({List<T> items, bool hasMore});

/// Chargeur d'une page (à partir de 1).
typedef PageLoader<T> = Future<PageChunk<T>> Function(int page);

/// Page « Voir tout » générique : grand titre, lignes compactes, défilement infini (la page
/// suivante se charge à l'approche du bas) et tirer pour actualiser.
class PagedListScreen<T> extends StatefulWidget {
  const PagedListScreen({super.key, required this.title, required this.loader, required this.itemBuilder, this.emptyTitle});
  final String title;
  final PageLoader<T> loader;
  final Widget Function(BuildContext context, T item) itemBuilder;
  /// Titre de l'état vide (par défaut « Rien pour le moment »).
  final String? emptyTitle;

  @override
  State<PagedListScreen<T>> createState() => _PagedListScreenState<T>();
}

class _PagedListScreenState<T> extends State<PagedListScreen<T>> {
  final _scroll = ScrollController();
  final _items = <T>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  /// Numéro de génération : une actualisation ignore les réponses des chargements précédents.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final chunk = await widget.loader(_page + 1);
      if (!mounted || gen != _generation) return;
      setState(() {
        _page++;
        _items.addAll(chunk.items);
        _hasMore = chunk.hasMore;
        _loading = false;
      });
      // Page trop courte pour défiler : on charge la suite tout de suite
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.position.maxScrollExtent <= 0) _loadMore();
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    _generation++;
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _loading = false;
      _error = null;
    });
    await _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final Widget tail;
    if (_error != null) {
      tail = ErrorView(error: _error!, onRetry: _loadMore);
    } else if (_loading) {
      // Première page : squelette de la liste ; pages suivantes : petite roue en bas
      tail = _items.isEmpty
          ? const TeachingListSkeleton(count: 8)
          : const Padding(padding: EdgeInsets.only(top: 12, bottom: 12), child: LoadingView());
    } else if (_items.isEmpty) {
      tail = EmptyState(icon: CupertinoIcons.square_stack_3d_up, title: widget.emptyTitle ?? context.l10n.seeAllEmptyDefault);
    } else {
      tail = const SizedBox(height: 12);
    }
    return LargeTitlePage(
      title: widget.title,
      controller: _scroll,
      onRefresh: () async {
        Haptics.light();
        await _refresh();
      },
      slivers: [
        SliverList.builder(itemCount: _items.length, itemBuilder: (context, i) => widget.itemBuilder(context, _items[i])),
        SliverToBoxAdapter(child: tail),
      ],
    );
  }
}

/// Taille des lots des pages « Voir tout ».
const _pageSize = 30;

/// Parcourt le catalogue page par page (ordre aléatoire de la visite, le même d'une page à
/// l'autre) et garde ce que [keep] retient : les messages courts et les séries ne sont pas
/// filtrables côté API.
PageLoader<R> _catalogScan<R>(WidgetRef ref, Iterable<R> Function(List<Teaching> page) keep) {
  var next = 1;
  return (page) async {
    if (page == 1) next = 1;
    final catalog = ref.read(catalogProvider);
    final seed = subSeed(ref.read(catalogSeedProvider), 'voir-tout');
    // Plusieurs pages du catalogue si besoin, pour ne pas rendre un lot vide
    for (var i = 0; i < 5; i++) {
      final p = await catalog.teachings(page: next, limit: 50, seed: seed);
      next++;
      final more = next <= (p.total / 50).ceil();
      final kept = keep(p.items).toList();
      if (kept.isNotEmpty || !more) return (items: kept, hasMore: more);
    }
    return (items: <R>[], hasMore: true);
  };
}

/// Page « Voir tout » d'une section de l'accueil.
class SeeAllScreen extends ConsumerStatefulWidget {
  const SeeAllScreen({super.key, required this.kind});
  final SeeAllKind kind;

  @override
  ConsumerState<SeeAllScreen> createState() => _SeeAllScreenState();
}

class _SeeAllScreenState extends ConsumerState<SeeAllScreen> {
  final _seenSeries = <String>{};

  @override
  Widget build(BuildContext context) {
    switch (widget.kind) {
      case SeeAllKind.churches:
        // Églises vérifiées, ordre aléatoire stable d'une page à l'autre
        final seed = subSeed(ref.read(catalogSeedProvider), 'eglises');
        return PagedListScreen<OrgSummary>(
          title: widget.kind.title,
          emptyTitle: context.l10n.seeAllEmptyChurches,
          loader: (page) async {
            final p = await ref.read(catalogProvider).organizations(seed: seed, page: page, limit: _pageSize);
            return (items: p.items, hasMore: p.items.length == _pageSize && page * _pageSize < p.total);
          },
          itemBuilder: (_, o) => OrgListTile(org: o),
        );
      case SeeAllKind.preachers:
        final seed = subSeed(ref.read(catalogSeedProvider), 'pasteurs');
        return PagedListScreen<Preacher>(
          title: widget.kind.title,
          emptyTitle: context.l10n.seeAllEmptyPreachers,
          loader: (page) async {
            final p = await ref.read(engagementProvider).preachersPage(page: page, limit: _pageSize, seed: seed);
            return (items: p.items, hasMore: p.items.length == _pageSize && page * _pageSize < p.total);
          },
          itemBuilder: (_, p) => PreacherTile(preacher: p),
        );
      case SeeAllKind.followed:
        return PagedListScreen<Teaching>(
          title: widget.kind.title,
          emptyTitle: context.l10n.seeAllEmptyFollowed,
          loader: (page) async {
            if (page == 1) ref.invalidate(followedFeedProvider);
            final all = await ref.read(followedFeedProvider.future);
            final items = all.skip((page - 1) * _pageSize).take(_pageSize).toList();
            return (items: items, hasMore: page * _pageSize < all.length);
          },
          itemBuilder: (_, t) => TeachingRow(teaching: t),
        );
      case SeeAllKind.short:
        return PagedListScreen<Teaching>(
          title: context.l10n.seeAllShortTitle,
          emptyTitle: context.l10n.seeAllEmptyShort,
          loader: _catalogScan(ref, (page) => page.where(isShortTeaching)),
          itemBuilder: (_, t) => TeachingRow(teaching: t),
        );
      case SeeAllKind.series:
        return PagedListScreen<Teaching>(
          title: widget.kind.title,
          emptyTitle: context.l10n.seeAllEmptySeries,
          loader: (page) {
            if (page == 1) _seenSeries.clear();
            // Une ligne par série (son épisode le plus récent), sans doublon d'une page à l'autre
            return _catalogScan<Teaching>(ref, (items) => items.where((t) => t.series != null && _seenSeries.add(t.series!.id)))(page);
          },
          itemBuilder: (context, t) => _SeriesRow(teaching: t),
        );
    }
  }
}

/// Message court : moins de 10 minutes.
bool isShortTeaching(Teaching t) => (t.durationSec ?? 0) > 0 && t.durationSec! < 600;

/// Ligne d'une série : pochette, titre, pasteur · Série/Podcast ; ouvre la série.
class _SeriesRow extends StatelessWidget {
  const _SeriesRow({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = teaching.series!;
    return Semantics(
      button: true,
      label: '${s.title}, ${s.isPodcast ? context.l10n.uiPodcastLower : context.l10n.uiSeriesLower}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () => context.openSeries(s.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Row(children: [
            Cover(seed: s.id, imageUrl: teaching.coverUrl, label: s.title, size: 64, radius: AppRadius.sm, fontSize: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                Text('${teaching.preacher.fullName} · ${s.isPodcast ? context.l10n.uiPodcast : context.l10n.uiSeries}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
              ]),
            ),
            Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
          ]),
        ),
      ),
    );
  }
}
