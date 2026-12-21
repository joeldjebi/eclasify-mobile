import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/my_needs.dart';
import 'package:eclesify/features/common/see_all.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/home/for_you.dart';
import 'package:eclesify/features/home/needs_section.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/page.dart';
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/skeleton.dart';
import 'package:eclesify/ui/tab_reselect.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_impact.dart';

// « Pour ce que vous vivez » en onglets (10 cartes au plus, « Voir tout » au-delà) et retour en
// haut en touchant l'onglet de la barre du bas déjà ouvert.

final _org = OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source');

Teaching _t(String id) => Teaching(
      id: id,
      title: 'Message $id',
      bibleReferences: const [],
      publishedAt: DateTime(2026, 11, 28),
      preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: _org,
      durationSec: 1800,
      mediaKind: 'AUDIO',
    );

const _needs = [
  Need(slug: 'deuil', label: 'Je traverse un deuil', shortLabel: 'Deuil', icon: 'heart', themeSlug: 'esperance', teachingCount: 14),
  Need(slug: 'anxiete', label: 'Je suis anxieux', shortLabel: 'Anxiété', icon: 'cloud', themeSlug: 'paix', teachingCount: 3),
  Need(slug: 'famille', label: 'Ma famille', shortLabel: 'Famille', icon: 'family', themeSlug: 'famille-couple', teachingCount: 10),
];

/// Pages simulées de GET /catalog/teachings?theme=…&limit=11 (11 au plus, total réel).
Paginated<Teaching> _page(String slug, int total) =>
    Paginated(items: [for (var i = 1; i <= total.clamp(0, kShelfMax + 1); i++) _t('$slug-$i')], total: total);

final _totals = {'esperance': 14, 'paix': 3, 'famille-couple': 10};

Future<GoRouter> _pumpHome(
  WidgetTester tester, {
  List<Need> needs = _needs,
  Map<String, Completer<Paginated<Teaching>>>? pending,
  List<Override> extra = const [],
  List<Need> Function(List<Need>)? needsOrder,
  Map<String, Object> prefsValues = const {'eclesify.dismissedHomeCards': ['needs']},
}) async {
  await initializeDateFormatting('fr_FR');
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // Carte « Que vivez-vous ? » fermée : seuls les onglets portent les noms des besoins
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(initialLocation: '/home', routes: [
    GoRoute(
      path: '/home',
      builder: (_, _) => Scaffold(
        body: CustomScrollView(slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
          const HomeNeedsSection(),
        ]),
      ),
      routes: [GoRoute(path: 'theme/:slug', builder: (_, s) => Text('page thème ${s.pathParameters['slug']}'))],
    ),
    GoRoute(path: '/welcome', builder: (_, s) => Text('démarrage ${s.uri.queryParameters['step']}')),
  ]);
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...impactOverrides(impact: FakeImpactRepository(needsItems: needs), needsOrder: needsOrder),
    needTeachingsProvider.overrideWith((ref, slug) {
      final p = pending?[slug];
      return p != null ? p.future : Future.value(_page(slug, _totals[slug] ?? 0));
    }),
    ...extra,
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), routerConfig: router),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return router;
}

/// Toucher un élément d'une rangée horizontale (onglet, carte) après l'avoir fait défiler à l'écran.
Future<void> _tapInRow(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
}

void main() {
  testWidgets('un onglet par besoin (libellé court), le premier choisi', (tester) async {
    await _pumpHome(tester);
    expect(find.text('Pour ce que vous vivez'), findsOneWidget);
    expect(find.byType(NeedTab), findsNWidgets(3));
    for (final label in ['Deuil', 'Anxiété', 'Famille']) {
      expect(find.text(label), findsOneWidget);
    }
    final first = tester.widget<NeedTab>(find.byType(NeedTab).first);
    expect(first.selected, isTrue);
    expect(find.text('Message esperance-1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordre des thèmes : celui du mélange, le premier onglet choisi', (tester) async {
    await _pumpHome(tester, needsOrder: (needs) => needs.reversed.toList());
    final tabs = tester.widgetList<NeedTab>(find.byType(NeedTab)).toList();
    expect([for (final t in tabs) t.need.tabLabel], ['Famille', 'Anxiété', 'Deuil']);
    expect(tabs.first.selected, isTrue);
  });

  test('ordre des thèmes par défaut : mêmes thèmes, ordre aléatoire', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final shuffle = container.read(needsOrderProvider);
    final input = [for (var i = 0; i < 12; i++) Need(slug: 'n$i', label: 'N$i', shortLabel: 'N$i', icon: 'cloud', themeSlug: 't$i')];
    final orders = {for (var k = 0; k < 8; k++) shuffle(input).map((n) => n.slug).join(',')};
    expect(orders.length, greaterThan(1));
    expect(shuffle(input).map((n) => n.slug).toSet(), input.map((n) => n.slug).toSet());
  });

  testWidgets('plus de 10 messages : 10 cartes puis « Voir tout » vers la page du thème', (tester) async {
    final router = await _pumpHome(tester);
    expect(find.byType(TeachingCard), findsNWidgets(kShelfMax));
    expect(find.text('Message esperance-11'), findsNothing);
    final seeAll = find.byKey(const ValueKey('need-see-all'));
    expect(seeAll, findsOneWidget);
    // Le total est affiché sur la carte
    expect(find.descendant(of: seeAll, matching: find.text('14')), findsOneWidget);
    await _tapInRow(tester, seeAll);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/home/theme/esperance');
    expect(find.text('page thème esperance'), findsOneWidget);
  });

  testWidgets('10 messages exactement ou moins : pas de « Voir tout »', (tester) async {
    await _pumpHome(tester);
    await _tapInRow(tester, find.text('Famille'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(TeachingCard), findsNWidgets(10));
    expect(find.byKey(const ValueKey('need-see-all')), findsNothing);
    await _tapInRow(tester, find.text('Anxiété'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(TeachingCard), findsNWidgets(3));
    expect(find.text('Message paix-1'), findsWidgets);
    expect(find.byKey(const ValueKey('need-see-all')), findsNothing);
    expect(tester.widget<NeedTab>(find.widgetWithText(NeedTab, 'Anxiété')).selected, isTrue);
  });

  testWidgets('changer d’onglet : squelette de même hauteur pendant le chargement, la page ne saute pas', (tester) async {
    final paix = Completer<Paginated<Teaching>>();
    await _pumpHome(tester, pending: {'paix': paix});
    final section = find.byKey(const ValueKey('home-needs'));
    final before = tester.getSize(section).height;
    await _tapInRow(tester, find.text('Anxiété'));
    await tester.pump();
    expect(find.byKey(const ValueKey('need-shelf-loading')), findsOneWidget);
    expect(find.byType(Skeleton), findsOneWidget);
    expect(tester.getSize(section).height, moreOrLessEquals(before, epsilon: 2));
    paix.complete(_page('paix', 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(TeachingCard), findsNWidgets(3));
    expect(tester.getSize(section).height, moreOrLessEquals(before, epsilon: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('onglet sans message (ancienne API) : message sobre ; aucun besoin : section masquée', (tester) async {
    await _pumpHome(tester, needs: const [Need(slug: 'doute', label: 'Je doute', shortLabel: 'Doute', themeSlug: 'vide')]);
    expect(find.text('Pas encore de message pour ce besoin.'), findsOneWidget);
    expect(find.byType(TeachingCard), findsNothing);
  });

  testWidgets('aucun besoin non vide : la section disparaît', (tester) async {
    await _pumpHome(tester, needs: const []);
    expect(find.text('Pour ce que vous vivez'), findsNothing);
    expect(find.byType(NeedTab), findsNothing);
  });

  test('besoins : teachingCount lu, besoins vides écartés par sécurité', () {
    final n = Need.fromJson({'slug': 'deuil', 'label': 'Je traverse un deuil', 'shortLabel': 'Deuil', 'themeSlug': 'esperance', 'teachingCount': 4});
    expect(n.teachingCount, 4);
    expect(n.tabLabel, 'Deuil');
    expect(const Need(slug: 'x', label: 'Libellé long', themeSlug: 't').tabLabel, 'Libellé long');
  });

  group('retour en haut avec la barre du bas', () {
    GoRouter shellRouter() => GoRouter(
          navigatorKey: rootNavigatorKey,
          initialLocation: '/home',
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (_, _, shell) => AppShell(shell: shell),
              branches: [
                StatefulShellBranch(routes: [
                  GoRoute(
                    path: '/home',
                    builder: (_, _) => const _LongTab(tab: 0, label: 'accueil'),
                    routes: [GoRoute(path: 'sub', builder: (_, _) => const Text('sous-page'))],
                  ),
                ]),
                for (final (i, tab) in ['explore', 'trends', 'library'].indexed)
                  StatefulShellBranch(routes: [GoRoute(path: '/$tab', builder: (_, _) => _LongTab(tab: i + 1, label: tab))]),
              ],
            ),
          ],
        );

    Future<GoRouter> pumpShell(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), ...impactOverrides()]);
      addTearDown(container.dispose);
      final router = shellRouter();
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), routerConfig: router),
      ));
      await tester.pumpAndSettle();
      return router;
    }

    double offset(WidgetTester tester) =>
        tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('tab-accueil'), skipOffstage: false), matching: find.byType(Scrollable, skipOffstage: false)).first).position.pixels;

    testWidgets('« Accueil » touché sur l’accueil : la page remonte en haut, en douceur', (tester) async {
      await pumpShell(tester);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(offset(tester), greaterThan(1000));
      await tester.tap(find.bySemanticsLabel('Accueil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      // Animation en cours : ni en bas, ni déjà en haut
      final mid = offset(tester);
      expect(mid, greaterThan(0));
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
    });

    testWidgets('autres onglets : même comportement (Explorer)', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.bySemanticsLabel('Explorer'));
      await tester.pumpAndSettle();
      final list = find.byKey(const ValueKey('tab-explore'));
      await tester.drag(list, const Offset(0, -2000));
      await tester.pumpAndSettle();
      double y() => tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position.pixels;
      expect(y(), greaterThan(800));
      await tester.tap(find.bySemanticsLabel('Explorer'));
      await tester.pumpAndSettle();
      expect(y(), 0);
    });

    testWidgets('sur une sous-page : l’onglet ramène d’abord à sa racine, sans défiler', (tester) async {
      final router = await pumpShell(tester);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -2500));
      await tester.pumpAndSettle();
      final scrolled = offset(tester);
      router.push('/home/sub');
      await tester.pumpAndSettle();
      expect(find.text('sous-page'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Accueil'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/home');
      expect(offset(tester), scrolled);
    });
  });

  _personalizationTests();
}

/// Racine d'onglet longue (comme Explorer, Tendances, Bibliothèque) : LargeTitlePage.
class _LongTab extends StatelessWidget {
  const _LongTab({required this.tab, required this.label});
  final int tab;
  final String label;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: ValueKey('tab-$label'),
        child: tab == 0
            ? _HomeLike(label: label)
            : LargeTitlePage(
                title: label,
                reselectTab: tab,
                slivers: [SliverList.list(children: [for (var i = 0; i < 80; i++) SizedBox(height: 60, child: Text('$label $i'))])],
              ),
      );
}

/// Accueil simplifié : son propre ScrollController, à l'écoute du re-toucher (comme HomeScreen).
class _HomeLike extends ConsumerStatefulWidget {
  const _HomeLike({required this.label});
  final String label;
  @override
  ConsumerState<_HomeLike> createState() => _HomeLikeState();
}

class _HomeLikeState extends ConsumerState<_HomeLike> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TabReselect?>(tabReselectProvider, (_, next) {
      if (next?.tab == 0) scrollToTop(_scroll);
    });
    return CustomScrollView(controller: _scroll, slivers: [
      SliverList.list(children: [for (var i = 0; i < 80; i++) SizedBox(height: 60, child: Text('${widget.label} $i'))]),
    ]);
  }

}

/// Accueil personnalisé : besoins choisis, carte « Que vivez-vous ? », question des 30 jours, « Pour vous ».
void _personalizationTests() {
  testWidgets('besoins choisis : leurs onglets d’abord, le premier ouvert, « Modifier » vers l’étape des besoins', (tester) async {
    final router = await _pumpHome(tester, prefsValues: {
      'eclesify.myNeeds': '{"slugs":["famille","anxiete"],"chosenAt":"${DateTime.now().toIso8601String()}"}',
    });
    final tabs = tester.widgetList<NeedTab>(find.byType(NeedTab)).toList();
    expect([for (final t in tabs) t.need.tabLabel], ['Famille', 'Anxiété', 'Deuil']);
    expect(tabs.first.selected, isTrue);
    // Pas de question des 30 jours, pas de carte « Que vivez-vous ? »
    expect(find.byKey(const ValueKey('home-needs-review')), findsNothing);
    expect(find.byKey(const ValueKey('home-needs-card')), findsNothing);
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/welcome?step=needs');
  });

  testWidgets('aucun besoin choisi : carte « Que vivez-vous ? », un toucher ajoute le besoin', (tester) async {
    await _pumpHome(tester, prefsValues: const {});
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeNeedsSection)));
    expect(find.byKey(const ValueKey('home-needs-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-needs-card-anxiete')));
    await tester.pump();
    expect(container.read(myNeedsProvider).slugs, ['anxiete']);
    expect(find.byKey(const ValueKey('home-needs-card')), findsNothing);
    expect(tester.widget<NeedTab>(find.byType(NeedTab).first).need.slug, 'anxiete');
  });

  testWidgets('30 jours après le choix : « Vivez-vous toujours ceci ? », « Oui, toujours » la fait disparaître', (tester) async {
    await _pumpHome(tester, prefsValues: {
      'eclesify.myNeeds': '{"slugs":["deuil"],"chosenAt":"${DateTime.now().subtract(const Duration(days: 31)).toIso8601String()}"}',
    });
    expect(find.byKey(const ValueKey('home-needs-review')), findsOneWidget);
    expect(find.text('Vivez-vous toujours ceci ?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-needs-review-keep')));
    await tester.pump();
    expect(find.byKey(const ValueKey('home-needs-review')), findsNothing);
  });

  testWidgets('« Pour vous » : messages du besoin choisi avec leur raison, sans ceux déjà écoutés', (tester) async {
    await _pumpHome(tester, prefsValues: {
      'eclesify.myNeeds': '{"slugs":["deuil"],"chosenAt":"${DateTime.now().toIso8601String()}"}',
    }, extra: [
      myNeedsTeachingsProvider.overrideWith((ref) async => [
            for (var i = 1; i <= 3; i++) (teaching: _t('pv-$i'), need: _needs.first),
          ]),
    ]);
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeNeedsSection)));
    final items = await container.read(forYouProvider.future);
    expect(items.map((x) => x.teaching.id), ['pv-1', 'pv-2', 'pv-3']);
    expect(items.first.reason, 'Vous vivez : Deuil');
  });
}
