import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/my_needs.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/adaptive_blur.dart';
import '../../ui/brand.dart';
import '../../ui/motion.dart';
import '../../ui/logo_refresh.dart';
import '../../ui/page.dart';
import '../../ui/tab_reselect.dart';
import '../../ui/async_fade.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/history_widgets.dart';
import '../common/film_widgets.dart';
import '../common/see_all.dart';
import '../common/teaching_tiles.dart';
import '../explore/theme_icons.dart';
import '../../core/lives/lives_state.dart';
import '../../core/servants/servant_state.dart' show servantPublicTeachingsProvider;
import '../../core/prayer/prayer_state.dart';
import '../live/live_widgets.dart';
import '../profile/avatar.dart';
import '../push/push_reminder_card.dart';
import 'for_you.dart';
import 'needs_section.dart';
import 'prayer_section.dart';
import 'verse_of_the_day.dart';
import '../impact/impact_widgets.dart';
import '../common/page_skeletons.dart';

/// Salutation selon l'heure (« Bonjour » avant 18 h, « Bonsoir » ensuite ; en anglais
/// « Good morning », « Good afternoon », « Good evening »), dans la langue de l'app.
String greeting([DateTime? now, AppLocalizations? l10n]) {
  final t = l10n ?? AppLanguage.l10n;
  final hour = (now ?? DateTime.now()).hour;
  if (hour >= 18) return t.homeGreetingEvening;
  return hour < 12 ? t.homeGreetingMorning : t.homeGreetingAfternoon;
}

/// Enseignements récents des églises et des serviteurs suivis, du plus récent au plus ancien.
final followedFeedProvider = FutureProvider<List<Teaching>>((ref) async {
  final follows = ref.watch(followsProvider);
  final servants = ref.watch(followedServantsProvider);
  final lists = await Future.wait([
    ...follows.map((o) => ref.watch(orgTeachingsProvider(o.id).future)),
    ...servants.map((s) => ref.watch(servantPublicTeachingsProvider(s.id).future)),
  ]);
  final all = lists.expand((l) => l).toList()
    ..sort((a, b) => (b.publishedAt ?? DateTime(0)).compareTo(a.publishedAt ?? DateTime(0)));
  return all;
});

/// Classement court de l'accueil (7 jours, 10 messages).
/// Un message de plus que la rangée n'en montre : s'il existe, la carte « Voir tout » apparaît.
RankingQuery homeRanking(RankingType type) => (type: type, days: 7, theme: null, limit: kShelfMax + 1);

/// Puces de genre (films, documentaires, dramas des ministères) : clé de filtre.
const kGenreFilters = {'films', 'documentaries', 'dramas'};

/// Filtre de l'accueil : Tout, Audio, Vidéo, Films, Documentaires, Dramas ou un thème (slug).
class HomeFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';
  void set(String v) => state = v;
}

final homeFilterProvider = NotifierProvider<HomeFilterNotifier, String>(HomeFilterNotifier.new);

/// Accueil, comme la maquette : pas de grand titre « Accueil ». En haut, une ligne avatar ·
/// « Bonsoir, Awa » · recherche ; dessous le verset du jour dans une carte fine, puis les puces de
/// filtre. En défilant, une barre translucide et floutée prend le relais (avatar, salutation,
/// recherche) dès que la salutation sort de l'écran.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.debugScroll});

  /// Développement : position de défilement imposée (captures sur simulateur).
  final double? debugScroll;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scroll = ScrollController();
  bool _collapsed = false;

  /// Puces de filtre (Tout, Audio, Vidéo, thèmes) : quand elles passent sous la barre compacte,
  /// une copie reste fixée juste en dessous. Les deux rangées gardent la même position horizontale.
  final _chipsKey = GlobalKey();
  final _chipsInline = ScrollController();
  final _chipsPinnedScroll = ScrollController();
  bool _chipsPinned = false;
  bool _chipsCheckScheduled = false;

  /// Fil de l'accueil (gardé entre deux reconstructions de l'écran).
  _HomeBody? _body;

  /// Hauteur de la barre compacte (sous la barre d'état).
  static const _compactBarHeight = 44.0;

  /// Défilement au-delà duquel la salutation est cachée sous la barre compacte.
  static const _collapseAt = 40.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final c = _scroll.hasClients && _scroll.offset > _collapseAt;
      if (c != _collapsed) setState(() => _collapsed = c);
      // Position des puces lue après la mise en page de cette image (pas celle d'avant)
      if (!_chipsCheckScheduled) {
        _chipsCheckScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _chipsCheckScheduled = false;
          if (mounted) _updateChipsPinned();
        });
      }
    });
    _applyDebugScroll();
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (widget.debugScroll != old.debugScroll) _applyDebugScroll();
  }

  void _applyDebugScroll() {
    final y = widget.debugScroll;
    if (y == null) return;
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(y.clamp(0, _scroll.position.maxScrollExtent));
    });
  }

  /// Les puces sont-elles remontées jusque sous la barre compacte ?
  void _updateChipsPinned() {
    final box = _chipsKey.currentContext?.findRenderObject();
    var pinned = false;
    if (box is RenderBox && box.attached && box.hasSize) {
      final y = box.localToGlobal(Offset.zero).dy;
      pinned = y <= MediaQuery.paddingOf(context).top + _compactBarHeight;
    }
    if (pinned == _chipsPinned) return;
    setState(() => _chipsPinned = pinned);
    // La rangée qui apparaît reprend la position horizontale de celle qui disparaît
    final from = pinned ? _chipsInline : _chipsPinnedScroll;
    final to = pinned ? _chipsPinnedScroll : _chipsInline;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !from.hasClients || !to.hasClients) return;
      to.jumpTo(from.offset.clamp(0.0, to.position.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _chipsInline.dispose();
    _chipsPinnedScroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.read(catalogSeedProvider.notifier).reshuffle();
    ref.invalidate(rankingProvider);
    ref.invalidate(preachersProvider);
    ref.invalidate(themesProvider);
    ref.invalidate(orgTeachingsProvider);
    ref.invalidate(homePoolProvider);
    ref.invalidate(featuredTeachingsProvider);
    ref.invalidate(recentTeachingsProvider);
    ref.invalidate(needsProvider);
    ref.invalidate(needTeachingsProvider);
    ref.invalidate(myNeedsTeachingsProvider);
    ref.invalidate(forYouProvider);
    ref.invalidate(featuredTestimoniesProvider);
    ref.invalidate(prayerHighlightsProvider);
    ref.invalidate(discoverChurchesProvider);
    // Suivi de la demande en cours (bloc Prière)
    if (ref.read(meProvider) != null) ref.read(myPrayersProvider.notifier).refresh().ignore();
    // Directs en cours et à venir rechargés eux aussi
    final lives = ref.read(livesRepositoryProvider).current().then(
          (items) { if (mounted) ref.read(livesProvider.notifier).replaceAll(items); },
          onError: (_) {}, // hors connexion : la liste actuelle est gardée
        );
    await ref.read(homePoolProvider.future).catchError((_) => <Teaching>[]);
    await lives;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final filter = ref.watch(homeFilterProvider);
    // Puces de thème : seulement les thèmes qui ont des messages
    // (thèmes des besoins du fidèle en premier)
    final themes = myThemesFirst(nonEmptyThemes(ref.watch(themesProvider).value ?? const []), ref.watch(myNeedListProvider));
    final verse = verseOfTheDay().inLanguage(l10n.localeName);
    final hi = greeting(null, l10n);
    final hello = me?.firstName != null ? l10n.homeGreetingNamed(hi, me!.firstName!) : hi;
    final top = MediaQuery.paddingOf(context).top;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Symbole · salutation · recherche · avatar (maquette « Blanc épuré »)
        Row(children: [
          const BrandLogo.symbol(height: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              label: hello,
              excludeSemantics: true,
              child: Column(
                key: const ValueKey('home-greeting'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (me?.firstName != null) ...[
                    Text(l10n.homeGreetingLead(hi), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
                    Text(me!.firstName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title2.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4, height: 1.15)),
                  ] else
                    Text(hi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title1.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          RoundIconButton(
            icon: CupertinoIcons.search,
            label: l10n.homeSearch,
            size: 40,
            iconSize: 21,
            onPressed: () => context.go('/explore/search'),
          ),
          const SizedBox(width: 4),
          _ProfileButton(size: 38),
        ]),
        const SizedBox(height: 12),
        // Verset du jour, dans une carte fine (tronqué) : une touche l'ouvre en entier
        Semantics(
          button: true,
          label: l10n.homeVerseSemantics(verse.reference, verse.text),
          hint: l10n.homeVerseHint,
          excludeSemantics: true,
          onTap: () => showVerseSheet(context, verse),
          child: Pressable(
            scale: 0.98,
            onTap: () => showVerseSheet(context, verse),
            child: Container(
              key: const ValueKey('home-verse'),
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: ShapeDecoration(
                color: c.secondaryBackground,
                shape: AppRadius.shape(AppRadius.md),
              ),
              child: Row(children: [
                Icon(CupertinoIcons.book, size: 18, color: c.accentText),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: verse.shortRef, style: AppText.footnote.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                      TextSpan(text: '\u00A0 ${l10n.verseQuoted(verse.text)}', style: AppText.footnote.tint(c.label)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                // Indice : le verset s'ouvre en entier
                Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ]),
    );

    // Puces Films, Documentaires, Dramas : seulement s'il y a quelque chose à montrer
    bool has<T>(AsyncValue<List<T>> v) => !v.hasError && (v.value?.isNotEmpty ?? false);
    final genres = [
      if (has(ref.watch(genreTeachingsProvider('FILM')))) ('films', l10n.homeFilterFilms),
      if (has(ref.watch(genreTeachingsProvider('DOCUMENTARY')))) ('documentaries', l10n.homeFilterDocumentaries),
      if (has(ref.watch(dramasProvider))) ('dramas', l10n.homeFilterDramas),
    ];
    List<Widget> chipItems() => [
        for (final (key, label) in [('all', l10n.homeFilterAll), ('audio', l10n.homeFilterAudio), ('video', l10n.homeFilterVideo), ...genres])
          FilterPill(
            label: label,
            selected: filter == key,
            onTap: () => ref.read(homeFilterProvider.notifier).set(filter == key && kGenreFilters.contains(key) ? 'all' : key),
          ),
        for (final t in themes.take(10))
          FilterPill(
            label: t.name,
            icon: themeIcon(t.iconKey),
            selected: filter == t.slug,
            onTap: () => ref.read(homeFilterProvider.notifier).set(filter == t.slug ? 'all' : t.slug),
          ),
      ];
    final chips = Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: KeyedSubtree(key: _chipsKey, child: ChipsRow(controller: _chipsInline, children: chipItems())),
    );

    // Toucher « Accueil » dans la barre du bas alors qu'on y est : retour en haut, en douceur
    ref.listen<TabReselect?>(tabReselectProvider, (_, next) {
      if (next?.tab == 0) scrollToTop(_scroll);
    });

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(children: [
        CustomScrollView(
          controller: _scroll,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverTopInset(top),
            LogoSliverRefreshControl(onRefresh: _refresh),
            SliverToBoxAdapter(child: header),
            // Directs en cours (rangée « En direct ») et à venir, tout en haut du fil
            const SliverToBoxAdapter(child: HomeLiveSections()),
            // Rappel (tous les 3 jours) tant que les notifications ne sont pas autorisées
            const SliverToBoxAdapter(child: PushReminderSection()),
            SliverToBoxAdapter(child: chips),
            // Même instance tant que le filtre ne change pas : le défilement ne redessine pas le fil
            _body = _body?.filter == filter ? _body! : _HomeBody(key: const ValueKey('home-body'), filter: filter),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 20)),
          ],
        ),
        // Barre compacte, translucide et floutée, quand la salutation est passée sous la barre d'état
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _CompactHomeBar(visible: _collapsed, title: hello, onTop: () => scrollToTop(_scroll), joined: _chipsPinned),
            // Puces de filtre fixées sous la barre compacte pendant le défilement
            if (_chipsPinned)
              _PinnedChipsBar(child: ChipsRow(key: const ValueKey('home-pinned-chips'), controller: _chipsPinnedScroll, children: chipItems())),
          ]),
        ),
      ]),
    );
  }
}

/// Fil de l'accueil (ou résultats d'une puce de thème), à part de l'écran : il ne se redessine que
/// si son contenu change, pas quand la barre du haut se replie au défilement.
class _HomeBody extends ConsumerWidget {
  const _HomeBody({super.key, required this.filter});
  final String filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<Teaching> media(List<Teaching> list) => switch (filter) {
          'audio' => list.where((t) => !t.isVideo).toList(),
          'video' => list.where((t) => t.isVideo).toList(),
          _ => list,
        };
    if (kGenreFilters.contains(filter)) return SliverMainAxisGroup(slivers: _genreResults(context, ref, filter));
    final themeSlug = (filter == 'all' || filter == 'audio' || filter == 'video') ? null : filter;
    return SliverMainAxisGroup(
      slivers: themeSlug != null ? _themeResults(context, ref, themeSlug) : _feed(context, ref, media),
    );
  }

  /// Puce Films, Documentaires ou Dramas : toutes les affiches en grille.
  List<Widget> _genreResults(BuildContext context, WidgetRef ref, String key) {
    final AsyncValue<List<FilmItem>> list = switch (key) {
      'dramas' => ref.watch(dramasProvider).whenData((l) => [for (final d in l) (teaching: null, drama: d)]),
      _ => ref
          .watch(genreTeachingsProvider(key == 'films' ? 'FILM' : 'DOCUMENTARY'))
          .whenData((l) => [for (final t in l) (teaching: t, drama: null)]),
    };
    return [
      list.whenSliver(
        loading: () => const SliverToBoxAdapter(child: TeachingListSkeleton()),
        error: (e, _) => SliverToBoxAdapter(
            child: ErrorView(error: e, onRetry: () {
          ref.invalidate(genreTeachingsProvider);
          ref.invalidate(dramasProvider);
        })),
        data: (items) => items.isEmpty
            ? SliverToBoxAdapter(
                child: EmptyState(
                    icon: CupertinoIcons.film, title: context.l10n.homeGenreEmptyTitle, message: context.l10n.homeGenreEmptyMessage))
            : SliverToBoxAdapter(child: PosterGrid(key: ValueKey('home-genre-$key'), items: items)),
      ),
    ];
  }

  /// Puce de thème sélectionnée : les messages du thème en liste compacte.
  List<Widget> _themeResults(BuildContext context, WidgetRef ref, String slug) {
    final list = ref.watch(themeTeachingsProvider(slug));
    return [
      list.whenSliver(
        loading: () => const SliverToBoxAdapter(child: TeachingListSkeleton()),
        error: (e, _) => SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(themeTeachingsProvider(slug)))),
        data: (items) => items.isEmpty
            ? SliverToBoxAdapter(
                child: EmptyState(
                    icon: CupertinoIcons.square_stack_3d_up,
                    title: context.l10n.homeThemeEmptyTitle,
                    message: context.l10n.homeThemeEmptyMessage))
            : SliverList.list(children: [for (final t in items) TeachingRow(teaching: t)]),
      ),
    ];
  }

  List<Widget> _feed(BuildContext context, WidgetRef ref, List<Teaching> Function(List<Teaching>) media) {
    final l10n = context.l10n;
    final follows = ref.watch(followsProvider);
    final followsAnyone = follows.isNotEmpty || ref.watch(followedServantsProvider).isNotEmpty;
    final trending = ref.watch(rankingProvider(homeRanking(RankingType.trending)));
    final pool = ref.watch(homePoolProvider);
    final testimonies = (ref.watch(featuredTestimoniesProvider).value ?? const <TestimonyPublic>[])
        .where((t) => t.teaching == null || media([t.teaching!]).isNotEmpty)
        .toList();
    // « Nouveautés de vos abonnements » dès qu'il suit une église ou un serviteur (même sans compte),
    // sinon « Nouveautés »
    final followed = followsAnyone ? ref.watch(followedFeedProvider) : null;
    // Seuls les messages écoutés jusqu'au bout comptent ici : pas de nouveau dessin à chaque
    // sauvegarde de la position (toutes les 5 s pendant l'écoute)
    ref.watch(playbackHistoryProvider.select(completedSignature));
    final history = ref.read(playbackHistoryProvider);
    final dismissed = ref.watch(dismissedHomeCardsProvider);
    final latest = followed == null ? ref.watch(recentTeachingsProvider) : null;
    // Découvrir : jamais une église déjà suivie
    final followedIds = {for (final o in follows) o.id};
    final churches = [for (final o in ref.watch(discoverChurchesProvider).value ?? const <OrgSummary>[]) if (!followedIds.contains(o.id)) o];
    // « Églises et serviteurs pour vous » dès qu'au moins un publie sur les besoins du fidèle ;
    // sinon « Découvrir une église » (sélection du jour)
    final hasDiscoverForYou = (ref.watch(discoverForYouProvider).value ?? const []).any((d) => d.tag != null);
    // À la une : sélection de l'équipe Eclesify (Super Admin), sous les directs
    final featured = media(ref.watch(featuredTeachingsProvider).value ?? const <Teaching>[]);
    // Films et séries : des vidéos, cachés avec la puce Audio
    final filmItems = filter == 'audio' ? const <FilmItem>[] : ref.watch(filmItemsProvider);

    final loading = trending.isLoading && pool.isLoading;
    // Chargement initial : squelette du fil (mêmes cartes, mêmes titres de section)
    if (loading) return const [SliverToBoxAdapter(child: HomeFeedSkeleton())];
    if (trending.hasError && pool.hasError) {
      return [
        SliverToBoxAdapter(
          child: ErrorView(error: pool.error!, onRetry: () {
            ref.invalidate(rankingProvider);
            ref.invalidate(homePoolProvider);
          }),
        ),
      ];
    }

    final trendItems = media(trending.value?.items ?? const []);
    final all = media(pool.value ?? const []);
    final short = listenedLast(all.where(isShortTeaching).toList(), history);
    // Séries et podcasts : une carte par série (pochette de son premier épisode)
    final series = <String, (SeriesSummary, Teaching)>{};
    for (final t in pool.value ?? const <Teaching>[]) {
      final s = t.series;
      // Les dramas ont leur propre rangée (Films et séries)
      if (s != null && !s.isDrama) series.putIfAbsent(s.id, () => (s, t));
    }
    // Déjà écoutés jusqu'au bout : après les autres
    // Abonnements : un message de chacun avant un deuxième de qui que ce soit, ordre tiré au hasard
    // à chaque visite (« Voir tout » garde l'ordre chronologique)
    final news = followed != null
        ? followedShelf(media(followed.value ?? const []),
            seed: subSeed(ref.watch(catalogSeedProvider), 'abonnements'), now: DateTime.now(), history: history)
        : listenedLast(media(latest?.value ?? const []), history);
    // Pas deux fois le même message dans deux rangées voisines : les courts messages écartent ceux
    // de « Nouveautés » (s'il en reste assez pour une rangée)
    final newsIds = {for (final t in news.take(kShelfMax)) t.id};
    final shortRow = short.where((t) => !newsIds.contains(t.id)).toList();
    final shortShown = shortRow.length >= 3 ? shortRow : short;

    Widget section(String title, Widget child, {VoidCallback? onAction, String? subtitle}) => SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionTitle(title, compact: true, onAction: onAction, subtitle: subtitle),
            ),
            child,
          ]),
        );

    return [
      const SliverToBoxAdapter(child: ResumeShelf()),
      // Abonnements d'abord ; sans abonnement, la carte « Suivez vos églises et serviteurs »
      if (followed != null && news.isNotEmpty)
        section(
                l10n.homeNewsFollowed,
                // Rangée de cartes (10 au plus, puis « Voir tout ») : moins haute que des lignes
                _cards(news, () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.followed))),
                onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.followed)),
              ),
      if (!followsAnyone && !dismissed.contains(DismissedHomeCardsNotifier.follow)) const SliverToBoxAdapter(child: FollowCatchUpCard()),
      // Pour vous : besoins choisis et églises écoutées
      SliverToBoxAdapter(child: ForYouShelf(filter: media)),
      if (featured.isNotEmpty)
        section(
          l10n.homeFeatured,
          featured.length == 1
              ? Padding(
                  key: const ValueKey('home-featured'),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FeaturedCard(teaching: featured.first, label: _featuredLabel(l10n, featured.first)),
                )
              : SingleChildScrollView(
                  key: const ValueKey('home-featured'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  // Cartes de même hauteur (la plus haute fixe la rangée)
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final (i, t) in featured.take(kShelfMax).indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 48).clamp(260.0, 420.0),
                          child: FeaturedCard(teaching: t, label: _featuredLabel(l10n, t)),
                        ),
                      ],
                    ]),
                  ),
                ),
        ),
      // Films, documentaires et dramas des ministères (rien tant qu'il n'y en a pas)
      if (filmItems.isNotEmpty) section(l10n.homeFilms, const FilmsShelf(), subtitle: l10n.homeFilmsSubtitle),
      // Prière : demande de prière et témoignages de prières exaucées
      const SliverToBoxAdapter(child: HomePrayerSection()),
      // Pour ce que vous vivez : un onglet par besoin (ceux du fidèle d'abord), ses messages dessous
      const HomeNeedsSection(key: ValueKey('home-needs-section')),
      // Ce message a touché des vies : témoignages publiés (rien tant qu'il n'y en a pas)
      if (testimonies.isNotEmpty)
        section(
          l10n.homeTestimonies,
          SingleChildScrollView(
            key: const ValueKey('home-testimonies'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // Cartes de même hauteur (la plus haute fixe la rangée)
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, t) in testimonies.take(kShelfMax).indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  FeaturedTestimonyCard(testimony: t, width: (MediaQuery.sizeOf(context).width - 56).clamp(240.0, 320.0)),
                ],
                // 10 cartes au plus ; s'il y en a davantage, la 11e est « Voir tout »
                if (testimonies.length > kShelfMax) ...[
                  const SizedBox(width: 12),
                  SeeAllCard(key: const ValueKey('home-testimonies-see-all'), width: 120, onTap: () => context.push('/testimonies')),
                ],
              ]),
            ),
          ),
          subtitle: l10n.homeTestimoniesSubtitle,
        ),
      if (followed == null && news.isNotEmpty) section(l10n.homeNews, _cards(news, () {})),
      if (series.isNotEmpty)
        section(
          l10n.homeSeries,
          Builder(builder: (_) {
            final row = capShelf(series.values.toList());
            return Shelf(
              seeAll: row.seeAll
                  ? SeeAllCard(width: 140, height: 140, onTap: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.series)))
                  : null,
              children: [
                for (final (s, t) in row.shown)
                  SeriesCard(
                    series: SeriesSummary(id: s.id, title: s.title, type: s.type, coverUrl: t.coverUrl),
                    subtitle: '${t.preacher.fullName} · ${l10n.homeSeriesKind(s.isPodcast ? 'podcast' : 'series')}',
                  ),
              ],
            );
          }),
          onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.series)),
        ),
      if (shortShown.isNotEmpty)
        section(
          l10n.homeShort,
          _cards(shortShown, () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.short))),
          onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.short)),
        ),
      // Églises et serviteurs pour vous (besoins du fidèle), à défaut la sélection du jour ; jamais ceux
      // qu'il suit déjà
      if (hasDiscoverForYou)
        SliverToBoxAdapter(
          child: DiscoverForYouShelf(onSeeAll: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.churches))),
        )
      else if (churches.isNotEmpty)
        section(
          l10n.homeDiscoverChurches,
          Shelf(
            key: const ValueKey('home-discover-churches'),
            spacing: 8,
            children: [for (final o in churches) OrgCircle(org: o)],
          ),
          onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.churches)),
          subtitle: l10n.homeDiscoverChurchesSubtitle,
        ),
      // Tendances : une seule rangée, discrète, en bas (les classements vivent dans Explorer)
      if (trendItems.isNotEmpty)
        section(
          l10n.homeTrending,
          Builder(builder: (_) {
            // Même format pour toute la rangée (carré si audio et vidéo s'y mélangent)
            final row = capShelf(trendItems);
            final wide = wideRow(row.shown);
            return Shelf(
              seeAll: row.seeAll ? teachingSeeAllCard(wide, () => openSeeAll(context, ref, const SeeAllRanking(RankingType.trending))) : null,
              children: [
                for (var i = 0; i < row.shown.length; i++)
                  RankCard(teaching: row.shown[i], rank: row.shown[i].rank ?? i + 1, wide: wide, width: shelfCardWidth(wide)),
              ],
            );
          }),
          onAction: () => openSeeAll(context, ref, const SeeAllRanking(RankingType.trending)),
          subtitle: l10n.homeTrendingSubtitle,
        ),
    ];
  }
}

/// Classement en rangée (Explorer › Classements) : « Les plus aimés », « Les plus partagés »,
/// « En progression ». Rien si le classement est vide.
class RankingShelf extends ConsumerWidget {
  const RankingShelf({super.key, required this.title, required this.type});
  final String title;
  final RankingType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = ref.watch(rankingProvider(homeRanking(type))).value?.items ?? const <Teaching>[];
    if (raw.isEmpty) return const SizedBox.shrink();
    final target = SeeAllRanking(type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionTitle(title, compact: true, onAction: () => openSeeAll(context, ref, target)),
        ),
        // « Voir tout » si le classement a plus de 10 messages
        _cards(raw, () => openSeeAll(context, ref, target), more: raw.length > kShelfMax),
      ]),
    );
  }
}

/// Rangée de cartes de même taille : 16:9 si la rangée ne contient que des vidéos, sinon carrée.
/// 10 cartes au plus ; s'il y en a davantage, une carte « Voir tout » ([onSeeAll]) les suit.
Widget _cards(List<Teaching> items, VoidCallback onSeeAll, {bool more = false}) {
  final row = capShelf(items);
  final wide = wideRow(row.shown);
  return Shelf(
    seeAll: row.seeAll || more ? teachingSeeAllCard(wide, onSeeAll) : null,
    children: [for (final t in row.shown) TeachingCard(teaching: t, wide: wide, width: shelfCardWidth(wide))],
  );
}

/// Rangée de pasteurs en cercles (10 au plus, puis « Voir tout » vers la liste de tous les pasteurs).
Widget preacherShelf(BuildContext context, WidgetRef ref, List<Preacher> preachers) {
  final row = capShelf(preachers);
  return Shelf(
    spacing: 8,
    seeAll: row.seeAll ? SeeAllCard(width: 72, circle: true, onTap: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.preachers))) : null,
    children: [for (final p in row.shown) PreacherCircle(preacher: p)],
  );
}

/// Photo de profil (vers le profil).
class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: context.l10n.homeMyProfile,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: context.openProfile,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(child: MyAvatar(size: size)),
          ),
        ),
      );
}

/// Barre compacte de l'accueil (après défilement) : verre flouté sous la barre d'état, avatar,
/// salutation au centre, recherche. Une touche sur la salutation remonte en haut.
class _CompactHomeBar extends StatelessWidget {
  const _CompactHomeBar({required this.visible, required this.title, required this.onTop, this.joined = false});
  final bool visible;
  final String title;
  final VoidCallback onTop;

  /// Les puces fixées suivent juste en dessous : pas de trait de séparation entre les deux.
  final bool joined;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        key: const ValueKey('home-compact-bar'),
        opacity: visible ? 1 : 0,
        duration: AppMotion.fade(context, AppMotion.normal),
        child: ClipRect(
          child: AdaptiveBlur(
              decoration: (fill) => BoxDecoration(
                color: fill,
                border: joined ? null : Border(bottom: BorderSide(color: c.separator, width: 0.5)),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: top),
                child: SizedBox(
                  height: 44,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Row(children: [
                      const SizedBox(width: 10),
                      const _ProfileButton(size: 28),
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: context.l10n.homeBackToTop,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onTop,
                            child: Center(
                              // Symbole Eclesify discret devant la salutation.
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const BrandLogo.symbol(height: 18),
                                const SizedBox(width: 7),
                                Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: () => context.go('/explore/search'),
                        child: Icon(CupertinoIcons.search, size: 21, color: c.label, semanticLabel: context.l10n.homeSearch),
                      ),
                      const SizedBox(width: 10),
                    ]),
                  ),
                ),
              ),
          ),
        ),
      ),
    );
  }
}

/// Rangée de puces fixée sous la barre compacte : même verre flouté, trait en bas.
class _PinnedChipsBar extends StatelessWidget {
  const _PinnedChipsBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRect(
      child: AdaptiveBlur(
        decoration: (fill) => BoxDecoration(color: fill, border: Border(bottom: BorderSide(color: c.separator, width: 0.5))),
        child: Padding(padding: const EdgeInsets.only(top: 2, bottom: 10), child: child),
      ),
    );
  }
}

/// Étiquette de la carte « À la une » (avec le type de série s'il y en a une).
String _featuredLabel(AppLocalizations l10n, Teaching t) =>
    l10n.homeFeaturedLabel(t.series == null ? 'none' : (t.series!.isPodcast ? 'podcast' : 'series'));
