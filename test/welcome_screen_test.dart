import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/onboarding/welcome_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _orgs = [
  for (var i = 1; i <= 12; i++)
    OrgSummary(id: 'org-$i', name: 'Église numéro $i de la ville', slug: 'eglise-$i'),
];

Future<void> _pump(WidgetTester tester, Size size, {double textScale = 1}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      organizationsProvider.overrideWith((ref, q) async => Paginated(items: _orgs, total: _orgs.length)),
    ],
    child: MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark),
      home: const WelcomeScreen(),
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
    expect(find.text('Suivre 1 église et continuer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
