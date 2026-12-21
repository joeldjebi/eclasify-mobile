import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/my_needs.dart';
import 'package:eclesify/features/onboarding/welcome_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_impact.dart';

const _servants = [
  ServantRef(id: 'sv-1', slug: 'aime-konan', displayName: 'Aimé Konan', typeName: 'Prophète'),
  ServantRef(id: 'sv-2', slug: 'sarah-diallo', displayName: 'Sarah Diallo', typeName: 'Pasteure'),
];

final _orgs = [
  for (var i = 1; i <= 12; i++)
    OrgSummary(id: 'org-$i', name: 'Église numéro $i de la ville', slug: 'eglise-$i'),
];

late ProviderContainer _container;

Future<void> _pump(WidgetTester tester, Size size, {double textScale = 1, bool startAtNeeds = false}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  _container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    organizationsProvider.overrideWith((ref, q) async => Paginated(items: _orgs, total: _orgs.length)),
    welcomeServantsProvider.overrideWith((ref) async => _servants),
    needsProvider.overrideWith((ref) async => sampleNeeds),
  ]);
  addTearDown(_container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: _container,
    child: MaterialApp.router(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark),
      routerConfig: GoRouter(initialLocation: '/welcome', routes: [
        GoRoute(path: '/welcome', builder: (_, _) => WelcomeScreen(startAtNeeds: startAtNeeds)),
        GoRoute(path: '/home', builder: (_, _) => const Text('accueil')),
      ]),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  for (final (name, size) in [('iPhone SE', Size(375, 667)), ('iPhone 16 Pro Max', Size(440, 956))]) {
    testWidgets('$name : page fixe, 5 églises et « Voir tout », sans débordement', (tester) async {
      await _pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down), findsNothing); // la page ne défile pas
      for (var i = 1; i <= 5; i++) {
        expect(find.text('Église numéro $i de la ville'), findsOneWidget);
      }
      expect(find.text('Église numéro 6 de la ville'), findsNothing);
      expect(find.text('Voir tout'), findsOneWidget);
    });
  }

  testWidgets('grand texte (1.3) sur petit écran : pas de débordement', (tester) async {
    await _pump(tester, const Size(375, 667), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Voir tout » : feuille avec toutes les églises, choix repris sur la page', (tester) async {
    await _pump(tester, const Size(393, 852));
    await tester.tap(find.text('Voir tout'));
    await tester.pumpAndSettle();
    expect(find.text('Toutes les églises'), findsOneWidget);
    final sheet = find.byType(GridView);
    // Les 12 églises sont dans la feuille (y compris les 5 de la page), en défilant
    await tester.scrollUntilVisible(find.descendant(of: sheet, matching: find.text('Église numéro 12 de la ville')), 200,
        scrollable: find.descendant(of: sheet, matching: find.byType(Scrollable)));
    await tester.tap(find.descendant(of: sheet, matching: find.text('Église numéro 12 de la ville')));
    await tester.pump();
    await tester.tap(find.text('Terminé'));
    await tester.pumpAndSettle();
    expect(find.text('Suivre 1 et continuer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aucun choix : « Continuer » reste actif et mène à « Que vivez-vous ? »', (tester) async {
    await _pump(tester, const Size(393, 852));
    expect(find.text('Qui voulez-vous suivre ?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-continue')));
    await tester.pumpAndSettle();
    expect(find.text('Que vivez-vous en ce moment ?'), findsOneWidget);
    expect(find.text('Deuil'), findsOneWidget);
    expect(_container.read(followsProvider), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onglet Serviteurs : suivre sans compte, gardé sur le téléphone et en attente d’envoi', (tester) async {
    await _pump(tester, const Size(393, 852));
    await tester.tap(find.text('Serviteurs'));
    await tester.pumpAndSettle();
    expect(find.text('Aimé Konan'), findsOneWidget);
    expect(find.text('Prophète'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-choice-sv-1')));
    await tester.pump();
    // Une église en plus, depuis l'autre onglet : le compte réunit les deux
    await tester.tap(find.text('Églises'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('welcome-choice-org-1')));
    await tester.pump();
    expect(find.text('Suivre 2 et continuer'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-continue')));
    await tester.pumpAndSettle();
    expect(_container.read(followedServantsProvider).map((s) => s.id), ['sv-1']);
    expect(_container.read(followedServantsProvider.notifier).pending, ['sv-1']);
    expect(_container.read(followsProvider).map((o) => o.id), ['org-1']);
    // Demande d'autorisation des notifications, proposée après un court délai
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('étape 2 : les besoins choisis sont gardés sur le téléphone, puis le démarrage est fini', (tester) async {
    await _pump(tester, const Size(393, 852));
    await tester.tap(find.byKey(const ValueKey('welcome-continue')));
    await tester.pumpAndSettle();
    expect(find.text('Ce choix reste sur votre téléphone. Vous pourrez le changer depuis l’accueil.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-need-famille')));
    await tester.tap(find.byKey(const ValueKey('welcome-need-deuil')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('welcome-start')));
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
    expect(_container.read(myNeedsProvider).slugs, ['famille', 'deuil']);
    expect(_container.read(onboardedProvider), isTrue);
  });

  testWidgets('« Passer » dès la première étape : accueil direct, rien n’est suivi', (tester) async {
    await _pump(tester, const Size(393, 852));
    await tester.tap(find.byKey(const ValueKey('welcome-choice-org-1')));
    await tester.tap(find.byKey(const ValueKey('welcome-skip')));
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
    expect(_container.read(onboardedProvider), isTrue);
    expect(_container.read(followsProvider), isEmpty);
    expect(_container.read(myNeedsProvider).isEmpty, isTrue);
  });

  testWidgets('« Modifier » depuis l’accueil : seulement l’étape des besoins, choix repris', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, const Size(375, 667), startAtNeeds: true);
    expect(find.text('Que vivez-vous en ce moment ?'), findsOneWidget);
    expect(find.text('Qui voulez-vous suivre ?'), findsNothing);
    expect(find.text('Terminé'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
