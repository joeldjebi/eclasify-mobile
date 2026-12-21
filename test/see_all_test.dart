import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/see_all.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eclesify/core/lives/lives_state.dart';
import 'package:eclesify/core/servants/servant_repository.dart';

import 'fake_lives.dart';
import 'fake_servants.dart';
import 'fake_impact.dart';

// Rangées horizontales de l'accueil : 10 éléments au plus ; au-delà, une carte « Voir tout » en
// 11e position. Chaque titre de section est un lien « Titre › » vers la page « Voir tout ».

final _org = OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source');

Teaching _t(int i, {int dur = 300}) => Teaching(
      id: 't-$i',
      title: 'Message $i',
      bibleReferences: const [],
      publishedAt: DateTime.now().subtract(Duration(days: i)),
      preacher: Person(id: 'p-1', name: 'Grâce Bamba'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: _org,
      durationSec: dur,
      listenCount: 1200 + i,
    );

List<Preacher> _preachers(int n) => [for (var i = 0; i < n; i++) Preacher(id: 'p-$i', name: 'Pasteur $i', churches: [_org])];

class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
}

/// Accueil dans un routeur minimal ; les pages « Voir tout » sont remplacées par un repère.
Future<GoRouter> _pumpHome(WidgetTester tester,
    {required int count, double scale = 1.0, Brightness brightness = Brightness.light, Widget screen = const HomeScreen(), List<OrgSummary> churches = const []}) async {
  tester.view.physicalSize = const Size(375, 812) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final items = [for (var i = 1; i <= count; i++) _t(i)];
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...impactOverrides(churches: churches),
    meProvider.overrideWithValue(null),
    homePoolProvider.overrideWith((ref) async => items),
    rankingProvider.overrideWith((ref, q) async => RankingResult(items.take(q.limit).toList())),
    preachersProvider.overrideWith((ref) async => _preachers(count)),
    engagementProvider.overrideWith((ref) => _OfflineEngagement()),
    themesProvider.overrideWith((ref) async => defaultThemes),
    // Tirer pour rafraîchir recharge aussi les directs : pas d'appel réseau dans les tests
    livesRepositoryProvider.overrideWithValue(FakeLivesRepository()),
    // Aucun serviteur validé : la section « Serviteurs de Dieu » d'Explorer reste masquée
    servantRepositoryProvider.overrideWithValue(FakeServantRepository(filterTypes: const [])),
    organizationsProvider.overrideWith((ref, q) async => Paginated(items: [_org], total: 1)),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(navigatorKey: rootNavigatorKey, initialLocation: '/home', routes: [
    GoRoute(path: '/home', builder: (_, _) => screen, routes: [
      GoRoute(path: 'all/:kind', builder: (_, s) => Scaffold(body: Text('voir-tout ${s.pathParameters['kind']}'))),
    ]),
    GoRoute(path: '/trends', builder: (_, _) => const Scaffold(body: Text('classements'))),
  ]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      routerConfig: router,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return router;
}

/// Cartes « Voir tout » construites (en parcourant toute la page).
Future<int> _seeAllCards(WidgetTester tester) async {
  final seen = <Element>{};
  for (var i = 0; i < 12; i++) {
    seen.addAll(find.byKey(const ValueKey('see-all-card'), skipOffstage: false).evaluate());
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -350), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 80));
  }
  return seen.length;
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  // Au milieu de l'écran (hors de la barre compacte du haut)
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 250));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('capShelf : 10 éléments au plus, « Voir tout » seulement au-delà', () {
    final eleven = capShelf(List.generate(11, (i) => i));
    expect(eleven.shown, List.generate(10, (i) => i));
    expect(eleven.seeAll, isTrue);
    final ten = capShelf(List.generate(10, (i) => i));
    expect(ten.shown.length, 10);
    expect(ten.seeAll, isFalse);
    expect(capShelf(<int>[]).seeAll, isFalse);
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, AppTextScale.max]) {
      testWidgets('plus de 10 éléments : 10 cartes puis « Voir tout » dans chaque rangée (${brightness.name}, $scale×)', (tester) async {
        await _pumpHome(tester, count: 15, scale: scale, brightness: brightness);
        // Accueil : Courts messages et Tendances (en bas)
        expect(await _seeAllCards(tester), 2);
        expect(tester.takeException(), isNull);
        // Explorer : Pasteurs, puis les classements venus de l'accueil (plus aimés, plus
        // partagés, en progression)
        await _pumpHome(tester, count: 15, scale: scale, brightness: brightness, screen: const ExploreScreen());
        expect(await _seeAllCards(tester), 4);
        expect(tester.takeException(), isNull);
        // Démonter Explorer et laisser Riverpod libérer ses providers « autoDispose » (serviteurs)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('10 éléments ou moins : aucune carte « Voir tout », titres toujours cliquables', (tester) async {
    await _pumpHome(tester, count: 10);
    expect(await _seeAllCards(tester), 0);
    final trends = find.byKey(const ValueKey('section-link-Tendances'));
    await _scrollTo(tester, trends);
    expect(trends, findsOneWidget);
  });

  testWidgets('une rangée montre au plus 10 cartes de prédication', (tester) async {
    await _pumpHome(tester, count: 15);
    final short = find.byKey(const ValueKey('section-link-Courts messages (< 10 min)'));
    await _scrollTo(tester, short);
    final section = find.ancestor(of: short, matching: find.byType(Column)).at(1);
    expect(find.descendant(of: section, matching: find.byType(TeachingCard), skipOffstage: false), findsNWidgets(10));
    expect(find.descendant(of: section, matching: find.byKey(const ValueKey('see-all-card')), skipOffstage: false), findsOneWidget);
  });

  testWidgets('« Voir tout » et le titre-lien ouvrent la page « Voir tout » de la section', (tester) async {
    final router = await _pumpHome(tester, count: 15);
    String location() => router.routerDelegate.currentConfiguration.last.matchedLocation;

    // Titre-lien de la rangée « Tendances » (en bas) : vers les classements
    final trends = find.byKey(const ValueKey('section-link-Tendances'));
    await _scrollTo(tester, trends);
    await tester.tap(trends);
    await tester.pumpAndSettle();
    expect(find.text('classements'), findsOneWidget);
    router.go('/home');
    await tester.pumpAndSettle();

    // Carte « Voir tout » de la rangée « Courts messages » (11e position)
    final short = find.byKey(const ValueKey('section-link-Courts messages (< 10 min)'));
    await _scrollTo(tester, short);
    final section = find.ancestor(of: short, matching: find.byType(Column)).at(1);
    final card = find.descendant(of: section, matching: find.byKey(const ValueKey('see-all-card')), skipOffstage: false);
    await tester.dragUntilVisible(card, find.descendant(of: section, matching: find.byType(SingleChildScrollView)), const Offset(-300, 0));
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(location(), '/home/all/short');
    expect(find.text('voir-tout short'), findsOneWidget);
  });

  testWidgets('« Découvrir une église » : titre-lien vers toutes les églises, comme les autres sections', (tester) async {
    final router = await _pumpHome(tester, count: 3, churches: [_org]);
    final link = find.byKey(const ValueKey('section-link-Découvrir une église'));
    await _scrollTo(tester, link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation, '/home/all/churches');
    expect(SeeAllKind.parse('churches'), SeeAllKind.churches);
  });

  testWidgets('Tendances : rang petit, posé sur la pochette (plus de grand chiffre à côté)', (tester) async {
    await _pumpHome(tester, count: 5);
    final trends = find.byKey(const ValueKey('section-link-Tendances'));
    await _scrollTo(tester, trends);
    for (final rank in [1, 2, 3]) {
      final badge = find.byKey(ValueKey('rank-badge-$rank'), skipOffstage: false);
      expect(badge, findsOneWidget);
      // Dans la pochette, collé à son coin haut gauche
      final thumb = find.ancestor(of: badge, matching: find.byType(TeachingThumb));
      expect(thumb, findsOneWidget);
      expect(tester.getTopLeft(badge), tester.getTopLeft(thumb));
      expect(tester.getSize(badge).height, lessThan(30));
    }
  });

  testWidgets('page « Voir tout » : premier lot, puis la suite au défilement, jusqu’à la fin', (tester) async {
    tester.view.physicalSize = const Size(375, 812) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final asked = <int>[];
    await tester.pumpWidget(MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(Brightness.light),
      home: PagedListScreen<int>(
        title: 'Courts messages',
        loader: (page) async {
          asked.add(page);
          return (items: [for (var i = 0; i < 20; i++) (page - 1) * 20 + i], hasMore: page < 2);
        },
        itemBuilder: (_, i) => SizedBox(height: 60, child: Text('ligne $i')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('ligne 0'), findsOneWidget);
    expect(asked, [1]);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(asked, [1, 2]);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('ligne 39'), findsOneWidget);
    expect(asked, [1, 2]); // plus rien à charger
  });
}
