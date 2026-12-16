import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/profile/my_seeds_screen.dart';
import 'package:eclesify/features/push/push_reminder_card.dart';
import 'package:eclesify/features/seed/seed_models.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_payments.dart';

Widget app(Widget child, {double scale = 1}) => ProviderScope(
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
        home: child,
      ),
    );

/// Hors connexion : la synchronisation échoue et la copie locale est conservée.
class OfflineGateway extends FakePaymentGateway {
  @override
  Future<List<SeedInfo>> mine({int limit = 50, DateTime? from, DateTime? to}) async => throw Exception('hors connexion');
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('InsetRow : valeur et chevron collés à droite, sans débordement (texte $scale×)', (tester) async {
      tester.view.physicalSize = const Size(390, 800) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
        Scaffold(
          body: InsetGroup(children: [
            InsetRow(icon: CupertinoIcons.leaf_arrow_circlepath, title: 'Mes semences', value: 'Reçus', onTap: () {}),
            InsetRow(icon: CupertinoIcons.globe, title: 'Langue', value: 'Automatique', onTap: () {}),
            InsetRow(icon: CupertinoIcons.person, title: 'Sans valeur', onTap: () {}),
            InsetRow(title: 'Mon église', value: 'Une église au nom vraiment très très long pour la ligne', onTap: () {}),
          ]),
        ),
        scale: scale,
      ));
      expect(tester.takeException(), isNull);
      final group = tester.getRect(find.byType(InsetRow).first);
      // Chevron : collé au bord droit de la ligne (16 px de marge), pour toutes les lignes
      final chevrons = find.byIcon(CupertinoIcons.chevron_forward);
      expect(chevrons, findsNWidgets(4));
      for (final e in chevrons.evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        expect(group.right - r.right, closeTo(16, 1.5));
      }
      // Valeur « Reçus » : juste à gauche du chevron, pas au milieu
      final value = tester.getRect(find.text('Reçus'));
      final chevron = tester.getRect(chevrons.first);
      expect(chevron.left - value.right, lessThan(12));
      expect(value.center.dx, greaterThan(group.center.dx));
      // Valeur trop longue : tronquée, le titre reste lisible
      expect(tester.getRect(find.text('Mon église')).width, greaterThan(40));
    });
  }

  testWidgets('Mes semences : fond opaque (jamais transparent pendant la transition)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('PROFIL'))),
      GoRoute(path: '/seeds', builder: (_, _) => const MySeedsScreen()),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs), paymentGatewayProvider.overrideWithValue(FakePaymentGateway())],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
      ),
    ));
    router.push('/seeds');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200)); // en pleine transition
    expect(find.byType(MySeedsScreen), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.descendant(of: find.byType(MySeedsScreen), matching: find.byType(Scaffold)));
    expect(scaffold.backgroundColor, isNotNull);
    expect(scaffold.backgroundColor!.a, 1);
  });

  testWidgets('Mes semences : uniquement le mois en cours', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    SeedRecord rec(String title, DateTime at, int amount) => SeedRecord(
        reference: title, title: title, orgName: 'Église', seed: 'o', amount: amount, symbol: 'FCFA', method: 'x', at: at, success: true);
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), paymentGatewayProvider.overrideWithValue(OfflineGateway())]);
    addTearDown(container.dispose);
    container.read(seedsProvider.notifier)
      ..add(rec('Ce mois', DateTime(now.year, now.month, 1, 8), 1000))
      ..add(rec('Mois dernier', DateTime(now.year, now.month, 1).subtract(const Duration(days: 1)), 5000));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: const MySeedsScreen(),
      ),
    ));
    await tester.pump();
    expect(find.text('Ce mois'), findsOneWidget);
    expect(find.text('Mois dernier'), findsNothing);
    expect(find.textContaining('Total semé en'), findsOneWidget);
    expect(find.textContaining('${now.year}'), findsWidgets);
  });

  test('bornes du mois (fuseau de l’appareil)', () {
    final (from, to) = monthBounds(DateTime(2026, 12, 16));
    expect(from, DateTime(2026, 12));
    expect(to, DateTime(2027));
  });

  testWidgets('carte de relance : texte, « Activer » et « Plus tard », sans débordement en grand texte', (tester) async {
    tester.view.physicalSize = const Size(320, 700) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    var enabled = 0, later = 0;
    await tester.pumpWidget(app(
      Scaffold(body: PushReminderCard(onEnable: () => enabled++, onLater: () => later++)),
      scale: 2,
    ));
    final ex = tester.takeException();
    if (ex != null) debugPrint('EX: $ex');
    expect(ex, isNull);
    expect(find.textContaining('Activez les notifications pour ne rien manquer'), findsOneWidget);
    await tester.tap(find.text('Activer'));
    await tester.tap(find.text('Plus tard'));
    expect((enabled, later), (1, 1));
  });
}
