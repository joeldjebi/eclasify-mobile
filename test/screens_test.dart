import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/common/history_widgets.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/ui/page.dart' show SliverSection;
import 'package:eclesify/features/library/library_screen.dart';
import 'package:eclesify/features/org/org_screen.dart';
import 'package:eclesify/features/preacher/preacher_screen.dart';
import 'package:eclesify/features/profile/profile_screen.dart';
import 'package:eclesify/features/rankings/rankings_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fake_impact.dart';
import 'package:eclesify/features/impact/all_testimonies_screen.dart';
import 'package:eclesify/features/impact/impact_widgets.dart';

// Écrans de la refonte (Accueil, Classements, Pasteur, Église, Explorer, Bibliothèque, Profil) :
// rendu sans débordement en clair et en sombre, texte 1× et 1,6×, sur un téléphone de 375 px ;
// thème clair / sombre et bannière du haut.

const _longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
final _org = OrgSummary(
    id: 'org-1', name: 'Ministère International de la Parole de Vie et de la Restauration', slug: 'vie', acronym: 'MIPVR', followerCount: 12800);
final _preacher = Person(id: 'p-1', name: 'Jean-Baptiste Kouassi-N’Guessan', title: 'Pasteur principal');

Teaching _t(String id, {String kind = 'AUDIO', int likes = 0, int? dur = 2580, int? rank}) => Teaching(
      id: id,
      title: '$_longTitle $id',
      bibleReferences: const [],
      publishedAt: DateTime.now().subtract(const Duration(days: 3)),
      preacher: _preacher,
      series: SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: _org,
      durationSec: dur,
      mediaKind: kind,
      likeCount: likes,
      listenCount: 1234,
      rank: rank,
    );

final _teachings = [
  for (var i = 1; i <= 8; i++) _t('t-$i', kind: i.isEven ? 'VIDEO' : 'AUDIO', likes: i * 10, dur: i == 3 ? 420 : 2580, rank: i),
];
final _preachers = [
  Preacher(id: 'p-1', name: _preacher.fullName, title: 'Pasteur principal', churches: [_org], followerCount: 12800, teachingCount: 146),
  Preacher(id: 'p-2', name: 'Grâce Bamba', churches: [_org], followerCount: 950, teachingCount: 12),
];

/// Engagement sans réseau (les routes répondent « indisponible »).
class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
  @override
  Future<int?> setLiked(String teachingId, bool liked) async => null;
  @override
  Future<void> setFollowOrganization(String orgId, bool follow) async {}
  @override
  Future<void> setFollowPreacher(String preacherId, bool follow) async {}
}

Future<ProviderContainer> _pump(WidgetTester tester, Widget home,
    {double scale = AppTextScale.max,
    Brightness brightness = Brightness.dark,
    void Function(ProviderContainer)? setup,
    Size size = const Size(375, 812),
    Me? me,
    List<Override> extra = const [],
    List<Override>? impact}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final ranking = RankingResult(_teachings);
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...?impact,
    if (impact == null)
      ...impactOverrides(
        impact: FakeImpactRepository(needsItems: sampleNeeds, featuredItems: [for (final t in _teachings.take(3)) sampleTestimony('tm-${t.id}', teaching: t)]),
        churches: [_org],
        recent: _teachings),
    meProvider.overrideWithValue(me),
    homePoolProvider.overrideWith((ref) async => _teachings),
    rankingProvider.overrideWith((ref, q) async => ranking),
    preachersProvider.overrideWith((ref) async => _preachers),
    // Pas de réseau dans les tests : J'aime et abonnements restent locaux
    engagementProvider.overrideWith((ref) => _OfflineEngagement()),
    themesProvider.overrideWith((ref) async => defaultThemes),
    organizationsProvider.overrideWith((ref, q) async => Paginated(items: [_org], total: 1)),
    orgTeachingsProvider.overrideWith((ref, id) async => _teachings),
    organizationProvider.overrideWith((ref, slug) async => OrgDetail(
          org: _org,
          branches: [BranchSummary(id: 'b-1', name: 'Cocody', city: 'Abidjan'), BranchSummary(id: 'b-2', name: 'Yopougon', parentId: 'b-1')],
          series: [SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES')],
          preachers: [_preacher],
        )),
    preacherProvider.overrideWith((ref, id) async => PreacherDetail(
          preacher: _preachers.first,
          teachings: _teachings,
          series: [SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES')],
        )),
    ...extra,
  ]);
  addTearDown(container.dispose);
  setup?.call(container);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final screens = <String, Widget>{
    'Accueil': const HomeScreen(),
    'Classements': const RankingsScreen(),
    'Pasteur': const PreacherScreen(id: 'p-1'),
    'Église': const OrgScreen(slug: 'vie'),
    'Explorer': const ExploreScreen(),
    'Bibliothèque': const LibraryScreen(),
    'Profil': const ProfileScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, AppTextScale.max]) {
        testWidgets('$name : sans débordement (${brightness.name}, $scale×)', (tester) async {
          await _pump(tester, screen, scale: scale, brightness: brightness);
          // Fait défiler toute la page pour construire chaque section
          final scrollable = find.byType(Scrollable).first;
          for (var i = 0; i < 6; i++) {
            await tester.drag(scrollable, const Offset(0, -500), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 100));
          }
          await _done(tester);
        });
      }
    }
  }


  // ── Accueil : en-tête de la maquette ──

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, AppTextScale.max]) {
      testWidgets('Accueil : en-tête de la maquette (symbole · salutation · recherche · avatar, verset, puces) (${brightness.name}, $scale×)', (tester) async {
        await _pump(tester, const HomeScreen(), scale: scale, brightness: brightness);
        // Pas de grand titre « Accueil » : la salutation est le titre de la page
        expect(find.text('Accueil'), findsNothing);
        final greeting = tester.getRect(find.byKey(const ValueKey('home-greeting')));
        final avatar = tester.getRect(find.bySemanticsLabel('Mon profil').first);
        final search = tester.getRect(find.bySemanticsLabel('Rechercher').first);
        final verse = tester.getRect(find.byKey(const ValueKey('home-verse')));
        final chip = tester.getRect(find.text('Tout'));
        // Une seule ligne en haut de l'écran : symbole, salutation, recherche puis avatar à droite
        expect(greeting.top, lessThan(40));
        expect((avatar.center.dy - greeting.center.dy).abs(), lessThan(4));
        expect((search.center.dy - greeting.center.dy).abs(), lessThan(4));
        expect(search.left, greaterThanOrEqualTo(greeting.right));
        expect(avatar.left, greaterThanOrEqualTo(search.right));
        // Verset dans sa carte, puis les puces
        expect(verse.top, greaterThan(greeting.bottom));
        expect(chip.top, greaterThan(verse.bottom));
        if (scale == 1.0) expect(verse.height, closeTo(40, 1));
        // La barre compacte n'apparaît qu'après défilement
        double bar() => tester.widget<AnimatedOpacity>(find.byKey(const ValueKey('home-compact-bar'))).opacity;
        expect(bar(), 0);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(bar(), 1);
        await tester.pump(); // image suivante : la position des puces est relue après la mise en page
        // Les puces restent fixées juste sous la barre compacte
        final pinned = find.byKey(const ValueKey('home-pinned-chips'));
        expect(pinned, findsOneWidget);
        final barRect = tester.getRect(find.byKey(const ValueKey('home-compact-bar')));
        expect(tester.getRect(pinned).top, closeTo(barRect.bottom, 4));
        // Elles restent utilisables : « Audio » filtre le fil
        await tester.tap(find.descendant(of: pinned, matching: find.text('Audio')));
        await tester.pump();
        final container = ProviderScope.containerOf(tester.element(pinned));
        expect(container.read(homeFilterProvider), 'audio');
        // Retour en haut : la copie fixée disparaît
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(pinned, findsNothing);
        await _done(tester);
      });
    }
  }

  // ── Étagères : cartes de même taille dans une rangée ──

  /// Regroupe les rectangles par rangée (même haut d'écran) et vérifie qu'ils ont tous la même taille.
  void expectEqualRows(WidgetTester tester, Finder cards, {required String what, int minRows = 1}) {
    final rows = <int, List<Rect>>{};
    for (final e in cards.evaluate()) {
      final r = tester.getRect(find.byWidget(e.widget).first);
      rows.putIfAbsent(r.top.round(), () => []).add(r);
    }
    expect(rows.length, greaterThanOrEqualTo(minRows), reason: what);
    for (final row in rows.values) {
      for (final r in row) {
        expect(r.size.width, closeTo(row.first.size.width, 0.01), reason: '$what : largeur');
        expect(r.size.height, closeTo(row.first.size.height, 0.01), reason: '$what : hauteur');
      }
    }
  }

  for (final scale in [1.0, AppTextScale.max]) {
    testWidgets('Accueil : rangées mixtes audio + vidéo, cartes et pochettes de même taille ($scale×)', (tester) async {
      // Écran très haut : toutes les sections sont construites d'un coup
      final history = [
        for (final t in _teachings.take(4))
          HistoryEntry.fromTeaching(t, at: DateTime(2026, 12, 1), positionSec: 300, durationSec: t.isVideo ? 600 : 2580),
      ];
      await _pump(tester, const HomeScreen(),
          scale: scale, size: const Size(375, 5200), extra: [continueListeningProvider.overrideWithValue(history)]);
      await tester.pump(const Duration(milliseconds: 100));
      // Les rangées mélangent bien audio et vidéo
      final cards = find.byType(TeachingCard);
      final kinds = cards.evaluate().map((e) => (e.widget as TeachingCard).teaching.isVideo).toSet();
      expect(kinds, {true, false});
      // Rangée mixte → pochettes carrées pour tous ; même largeur, même hauteur de carte
      for (final e in cards.evaluate()) {
        final card = e.widget as TeachingCard;
        expect(card.wide, isFalse, reason: card.teaching.id);
      }
      expectEqualRows(tester, cards, what: 'cartes d’étagère', minRows: 2);
      expectEqualRows(tester, find.byType(TeachingThumb), what: 'pochettes', minRows: 2);
      expectEqualRows(tester, find.byType(RankCard), what: 'tendances');
      // « Reprendre la lecture » : audio et vidéo, mêmes cartes
      expect(find.byType(ResumeCard), findsNWidgets(4));
      expectEqualRows(tester, find.byType(ResumeCard), what: 'reprendre la lecture');
      await _done(tester);
    });
  }

  testWidgets('rangée 100 % vidéo : 16:9 pour toutes les cartes ; titres réservés sur 2 lignes', (tester) async {
    final videos = [_t('v-1', kind: 'VIDEO'), _t('v-2', kind: 'VIDEO')];
    final short = Teaching(
      id: 'v-3',
      title: 'Court',
      bibleReferences: const [],
      preacher: _preacher,
      branchId: 'b-1',
      branchName: 'Cocody',
      org: _org,
      durationSec: 300,
      mediaKind: 'VIDEO',
    );
    final all = [...videos, short];
    expect(wideRow(all), isTrue);
    expect(wideRow([...all, _t('a-1')]), isFalse);
    await _pump(
      tester,
      Scaffold(body: Shelf(children: [for (final t in all) TeachingCard(teaching: t, wide: wideRow(all), width: shelfCardWidth(true))])),
      scale: 1,
    );
    expectEqualRows(tester, find.byType(TeachingCard), what: 'cartes vidéo');
    final thumb = tester.getSize(find.byType(TeachingThumb).first);
    expect(thumb.width / thumb.height, closeTo(16 / 9, 0.02));
    await _done(tester);
  });

  testWidgets('Accueil : « Nouveautés de vos abonnements » en rangée de cartes, pas en lignes', (tester) async {
    await _pump(tester, const HomeScreen(),
        scale: 1, size: const Size(375, 6000), setup: (c) => c.read(followsProvider.notifier).toggle(_org));
    await tester.pump(const Duration(milliseconds: 100));
    final section = find.ancestor(of: find.text('Nouveautés de vos abonnements'), matching: find.byType(SliverSection));
    expect(section, findsOneWidget);
    expect(find.descendant(of: section, matching: find.byType(TeachingCard)), findsWidgets);
    expect(find.descendant(of: section, matching: find.byType(TeachingRow)), findsNothing);
    expect(find.descendant(of: section, matching: find.byType(TeachingCard)).evaluate().length, lessThanOrEqualTo(10));
  });

  testWidgets('Accueil : sections dans l’ordre (impact avant popularité), cartes d’étagère, chiffres de classement', (tester) async {
    final history = [
      for (final t in _teachings.take(2)) HistoryEntry.fromTeaching(t, at: DateTime(2026, 12, 1), positionSec: 300, durationSec: 2580),
    ];
    // Écran très haut : toutes les sections sont construites d'un coup
    await _pump(tester, const HomeScreen(),
        scale: 1,
        size: const Size(375, 6000),
        extra: [
          continueListeningProvider.overrideWithValue(history),
          // Deux messages mis en avant par le Super Admin
          featuredTeachingsProvider.overrideWith((ref) async => _teachings.take(2).toList()),
        ]);
    await tester.pump(const Duration(milliseconds: 100));
    // En-tête de la maquette : salutation (pas de grand titre « Accueil »), verset, puces
    expect(find.byKey(const ValueKey('home-greeting')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-verse')), findsOneWidget);
    expect(find.text('Tout'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Vidéo'), findsOneWidget);
    // Ordre : verset · Reprendre · À la une · Pour ce que vous vivez · témoignages · Nouveautés ·
    // Séries · Découvrir une église · Tendances (une seule rangée, en bas)
    double top(String text) => tester.getRect(find.text(text).first).top;
    final order = [
      'Reprendre la lecture',
      'À la une',
      'Pour ce que vous vivez',
      'Ce message a touché des vies',
      'Nouveautés',
      'Séries & podcasts',
      'Découvrir une église',
      'Tendances',
    ];
    expect(top(order.first), greaterThan(tester.getRect(find.byKey(const ValueKey('home-verse'))).bottom));
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])), reason: '${order[i]} après ${order[i - 1]}');
    }
    // Les classements de popularité ont quitté l'accueil (ils sont dans Explorer)
    for (final gone in ['Les plus aimés', 'Les plus partagés', 'En progression', 'Pasteurs à découvrir', 'Tendances cette semaine']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    // « À la une » : les deux messages choisis par le Super Admin, juste sous le verset (et les directs)
    expect(find.textContaining('À LA UNE'), findsNWidgets(2));
    // Besoins (pastilles) et témoignages (carrousel)
    expect(find.bySemanticsLabel('Je traverse un deuil'), findsOneWidget);
    expect(find.byType(FeaturedTestimonyCard), findsNWidgets(3));
    // Rang « 2 » en grand dans Tendances
    expect(find.text('2'), findsWidgets);
    // Filtre Vidéo : les messages audio disparaissent des étagères
    await tester.tap(find.text('Vidéo'));
    await tester.pump();
    expect(find.text('$_longTitle t-3'), findsNothing);
    await _done(tester);
  });

  testWidgets('Accueil : « Ce message a touché des vies », 10 cartes au plus puis « Voir tout »', (tester) async {
    final many = [for (var i = 0; i < 11; i++) sampleTestimony('tm-$i', teaching: _teachings[i % _teachings.length])];
    await _pump(tester, const HomeScreen(),
        scale: 1,
        size: const Size(375, 6000),
        impact: impactOverrides(impact: FakeImpactRepository(needsItems: sampleNeeds, featuredItems: many), churches: [_org], recent: _teachings));
    await tester.pump(const Duration(milliseconds: 100));
    final row = find.byKey(const ValueKey('home-testimonies'));
    expect(find.descendant(of: row, matching: find.byType(FeaturedTestimonyCard)), findsNWidgets(10));
    expect(find.byKey(const ValueKey('home-testimonies-see-all')), findsOneWidget);
    await _done(tester);
  });

  testWidgets('« Voir tout » des témoignages : tous, page suivante en défilant', (tester) async {
    final fake = FakeImpactRepository()
      ..allPages = [
        [for (var i = 0; i < 20; i++) sampleTestimony('p1-$i', teaching: _teachings[i % _teachings.length])],
        [for (var i = 0; i < 3; i++) sampleTestimony('p2-$i', teaching: _teachings[i % _teachings.length])],
      ];
    await _pump(tester, const AllTestimoniesScreen(), scale: 1, impact: impactOverrides(impact: fake));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ce message a touché des vies'), findsOneWidget);
    expect(find.byKey(const ValueKey('all-testimony-p1-0')), findsOneWidget);
    expect(fake.allCursors, [null]);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('all-testimony-p2-2')), 500, scrollable: find.byType(Scrollable).last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.allCursors, [null, '1']);
    await _done(tester);
  });

  testWidgets('« Voir tout » des témoignages : liste vide, phrase claire', (tester) async {
    await _pump(tester, const AllTestimoniesScreen(), scale: 1, impact: impactOverrides(impact: FakeImpactRepository()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Aucun témoignage publié pour le moment.'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('Accueil : sections vides masquées (pas encore de témoignage ni de besoin)', (tester) async {
    await _pump(tester, const HomeScreen(), scale: 1, size: const Size(375, 6000), impact: impactOverrides(recent: _teachings));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Pour ce que vous vivez'), findsNothing);
    expect(find.text('Ce message a touché des vies'), findsNothing);
    expect(find.text('Découvrir une église'), findsNothing);
    expect(find.text('À la une'), findsNothing);
    expect(find.text('Tendances'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('Explorer : classements venus de l’accueil (plus aimés, plus partagés, en progression)', (tester) async {
    await _pump(tester, const ExploreScreen(), scale: 1, size: const Size(375, 4000));
    await tester.pump(const Duration(milliseconds: 100));
    for (final title in ['Les plus aimés', 'Les plus partagés', 'En progression']) {
      expect(find.byKey(ValueKey('section-link-$title')), findsOneWidget, reason: title);
    }
    await _done(tester);
  });

  testWidgets('Classements : segments et filtres 7 j / 30 j', (tester) async {
    final c = await _pump(tester, const RankingsScreen(), scale: 1);
    expect(find.text('Tendances'), findsOneWidget);
    expect(find.text('Plus aimés'), findsOneWidget);
    expect(find.text('7 j'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    await tester.tap(find.text('Plus aimés'));
    await tester.pump();
    expect(c.read(rankingTypeProvider), RankingType.mostLiked);
    await _done(tester);
  });

  testWidgets('Pasteur : en-tête façon chaîne, onglets, abonnés', (tester) async {
    await _pump(tester, const PreacherScreen(id: 'p-1'), scale: 1);
    expect(find.text(_preacher.fullName), findsWidgets);
    expect(find.text('Pasteur principal'), findsOneWidget);
    expect(find.textContaining('12,8 k abonnés'), findsOneWidget);
    expect(find.text('Suivre'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Séries'), findsOneWidget);
    expect(find.text('À propos'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('Bibliothèque : Favoris et Téléchargés (taille)', (tester) async {
    final c = await _pump(tester, const LibraryScreen(), scale: 1, me: Me(id: 'u-1', firstName: 'Awa'), setup: (c) {
      c.read(prefsProvider).setString('eclesify.downloads.u-1',
          '{"t-1":{"id":"t-1","path":"/x","title":"Message hors ligne","orgName":"MIPVR","preacher":"Grâce","durationSec":1200,"sizeBytes":18874368}}');
    });
    await c.read(likesProvider.notifier).toggle(_teachings.first);
    c.read(libraryTabProvider.notifier).set('favorites');
    await tester.pump();
    expect(find.text('$_longTitle t-1'), findsOneWidget);
    c.read(libraryTabProvider.notifier).set('downloads');
    await tester.pump();
    expect(c.read(downloadsProvider), hasLength(1));
    expect(find.textContaining('18 Mo'), findsWidgets);
    await _done(tester);
  });

  testWidgets('Profil : apparence Automatique / Clair / Sombre, mémorisée', (tester) async {
    final c = await _pump(tester, const ProfileScreen(), scale: 1);
    expect(c.read(themeModeProvider), ThemeMode.system);
    // Apparence : dans « Préférences », plus bas dans la page
    await tester.scrollUntilVisible(find.text('Clair'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clair'));
    await tester.pump();
    expect(c.read(themeModeProvider), ThemeMode.light);
    expect(c.read(prefsProvider).getString('eclesify.appearance'), 'light');
    expect(find.text('Wi-Fi uniquement'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('thème clair et sombre : couleurs sémantiques résolues', (tester) async {
    late AppPalette light;
    late AppPalette dark;
    await _pump(tester, Builder(builder: (context) {
      light = context.colors;
      return const SizedBox();
    }), brightness: Brightness.light);
    expect(light.background, const Color(0xFFFFFFFF));
    expect(light.accent, const Color(0xFF2563EB));
    expect(light.accentText, const Color(0xFF1D4ED8));
    await _pump(tester, Builder(builder: (context) {
      dark = context.colors;
      return const SizedBox();
    }));
    await tester.pumpAndSettle();
    expect(dark.background, const Color(0xFF0F1115));
    expect(dark.accent, const Color(0xFF8AB4FF));
    await _done(tester);
  });

  testWidgets('bannière en haut : apparaît sous la barre d’état, action, disparition', (tester) async {
    var undone = false;
    await _pump(tester, Builder(builder: (context) {
      return Scaffold(
        body: Center(
          child: CupertinoButton(
            child: const Text('Montrer'),
            onPressed: () => showBanner(context, 'Lecture arrêtée', action: 'Annuler', onAction: () => undone = true),
          ),
        ),
      );
    }));
    await tester.tap(find.text('Montrer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Lecture arrêtée'), findsOneWidget);
    final top = tester.getRect(find.text('Lecture arrêtée')).top;
    expect(top, inInclusiveRange(0, 120));
    await tester.tap(find.text('Annuler'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(undone, isTrue);
    expect(find.text('Lecture arrêtée'), findsNothing);
    // Disparition automatique (~3 s)
    showToast(tester.element(find.text('Montrer')), 'Lien copié.', kind: BannerKind.success);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Lien copié.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Lien copié.'), findsNothing);
    await _done(tester);
  });

  test('formats : compteurs et dates à la française', () {
    expect(formatCount(950), '950');
    expect(formatCount(1234), '1,2 k');
    expect(formatCount(12800), '12,8 k');
    expect(formatCount(2500000), '2,5 M');
    final now = DateTime(2026, 12, 13, 12);
    expect(formatAgo(now.subtract(const Duration(days: 3)), now: now), 'il y a 3 j');
    expect(formatAgo(now.subtract(const Duration(hours: 5)), now: now), 'il y a 5 h');
    expect(formatBytes(18874368), '18 Mo');
    expect(qualifyingThresholdSec(120), 30);
    expect(qualifyingThresholdSec(2400), 600);
    expect(qualifyingThresholdSec(1200), 300);
  });

  test('historique : entrée minimale pour les favoris', () {
    final e = HistoryEntry.fromTeaching(_teachings.first, at: DateTime(2026));
    expect(HistoryEntry.fromJson(e.toJson()).title, e.title);
  });
}
