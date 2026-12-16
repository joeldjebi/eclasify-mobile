import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/seed/seed_models.dart';
import 'package:eclesify/features/seed/seed_pending_screen.dart';
import 'package:eclesify/features/seed/seed_result_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'fake_payments.dart';

/// Semence FineoPay : requête, lecture de la réponse, attente puis résultat (jamais de vrai appel).
void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
  });

  test('la requête désigne un message ou un direct, sans moyen de paiement', () {
    expect(SeedRequest.forTarget('t-1', amount: 2000, message: 'Merci').toJson(), {'teachingId': 't-1', 'amount': 2000, 'message': 'Merci', 'client': 'app'});
    expect(SeedRequest.forTarget('live-abc', amount: 500).toJson(), {'liveId': 'abc', 'amount': 500, 'client': 'app'});
  });

  test('lit la semence de l’API (reçu, statut)', () {
    final s = SeedInfo.fromJson({
      'id': 's1',
      'reference': 'ECL-1',
      'status': 'SUCCEEDED',
      'amount': 5000,
      'currencySymbol': 'FCFA',
      'createdAt': '2026-12-21T10:00:00.000Z',
      'paidAt': '2026-12-21T10:01:00.000Z',
      'paymentUrl': null,
      'target': {'type': 'LIVE', 'id': 'l1', 'title': 'Culte'},
      'organization': {'id': 'o1', 'name': 'Église'},
      'branch': {'id': 'b1', 'name': 'Cocody'},
      'receipt': {'number': 'REC-202612-AAAA1111'},
    });
    expect(s.isSuccess, isTrue);
    expect(s.isPending, isFalse);
    expect(s.receiptNumber, 'REC-202612-AAAA1111');
    expect(s.retryTargetId, 'live-l1');
    expect(FakePaymentGateway.seed('EXPIRED').isFailure, isTrue);
    expect(FakePaymentGateway.seed('INITIATED').isPending, isTrue);
  });

  Future<void> pump(WidgetTester tester, Widget home, FakePaymentGateway gateway, {String locale = 'fr'}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    AppLanguage.debugReset(locale);
    addTearDown(AppLanguage.debugReset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, state) => home),
      GoRoute(path: '/seed-result', builder: (context, s) => SeedResultScreen(seed: s.extra as SeedInfo)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs), paymentGatewayProvider.overrideWithValue(gateway)],
      child: MaterialApp.router(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.pump();
  }

  testWidgets('attente : interroge le statut puis ouvre le reçu au succès', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final gateway = FakePaymentGateway(statuses: ['PENDING', 'PENDING', 'SUCCEEDED']);
    await pump(tester, SeedPendingScreen(seedId: 's1', seed: FakePaymentGateway.seed('PENDING'), pollInterval: const Duration(seconds: 1)), gateway);
    expect(find.text('Terminez votre paiement'), findsOneWidget);
    expect(find.text('Rouvrir la page de paiement'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(gateway.statusCalls, 3);
    expect(find.text('Merci, votre semence est reçue'), findsOneWidget);
    expect(find.text('REC-202612-ABCD2345'), findsOneWidget);
  });

  testWidgets('échec : message doux et « Réessayer », en anglais', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pump(tester, SeedResultScreen(seed: FakePaymentGateway.seed('EXPIRED')), FakePaymentGateway(), locale: 'en');
    expect(find.textContaining('The request expired.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('une erreur passagère n’interrompt pas l’attente', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final gateway = _FlakyGateway();
    await pump(tester, SeedPendingScreen(seedId: 's1', seed: FakePaymentGateway.seed('PENDING'), pollInterval: const Duration(seconds: 1)), gateway);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Merci, votre semence est reçue'), findsOneWidget);
  });

  test('paiement hors de l’app (Safari) sur iOS, navigateur intégré sur Android', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(seedPaymentLaunchMode, LaunchMode.externalApplication);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(seedPaymentLaunchMode, LaunchMode.inAppBrowserView);
  });
}

class _FlakyGateway extends FakePaymentGateway {
  int n = 0;
  @override
  Future<SeedInfo> status(String id) async {
    if (n++ == 0) throw ApiException('Réseau indisponible', 0);
    return FakePaymentGateway.seed('SUCCEEDED', id: id);
  }
}
