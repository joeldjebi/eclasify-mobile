import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/seed/seed_result_screen.dart';
import 'package:eclesify/features/seed/seed_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_payments.dart';

/// Frais de service des semences : détail avant paiement (devis), bouton avec le total, reçu, historique.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
  });

  final teaching = Teaching(
    id: 't-1',
    title: 'La grâce qui transforme',
    description: '',
    bibleReferences: const [],
    preacher: Person(id: 'p', name: 'Pasteur'),
    branchId: 'b-1',
    branchName: 'Cocody',
    org: OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'source'),
    mediaKind: 'AUDIO',
  );
  final country = Country(
    iso2: 'CI', name: 'Côte d’Ivoire', phoneCode: '+225', phoneLength: 10, currencySymbol: 'FCFA',
    suggestedAmounts: const [1000, 2000, 10000, 20000], minAmount: 100, maxAmount: 1000000, paymentMethods: const [],
  );

  Future<void> pumpSeed(WidgetTester tester, FakePaymentGateway gateway, {String locale = 'fr'}) async {
    tester.view.physicalSize = const Size(375 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    AppLanguage.debugReset(locale);
    addTearDown(AppLanguage.debugReset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        paymentGatewayProvider.overrideWithValue(gateway),
        countriesProvider.overrideWith((ref) async => [country]),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SeedScreen(teachingId: 't-1', target: teaching),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('PAYER : détail semence, frais, total, bouton avec le total', (tester) async {
    final gateway = FakePaymentGateway();
    await pumpSeed(tester, gateway);
    // Avant le délai anti-rebond : montant seul, bouton au prix
    expect(find.text('Donner 10 000 FCFA'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(gateway.quotes, [10000]);
    expect(find.text('Frais de service'), findsOneWidget);
    expect(find.text('500 FCFA'), findsOneWidget);
    expect(find.text('10 500 FCFA'), findsOneWidget);
    expect(find.textContaining('couvrent le paiement mobile'), findsOneWidget);
    expect(find.text('Donner 10 500 FCFA'), findsOneWidget);
  });

  testWidgets('ORGANIZATION : pas de ligne de frais, total = prix, mention de l’église', (tester) async {
    final gateway = FakePaymentGateway(quoteBearer: 'ORGANIZATION');
    await pumpSeed(tester, gateway);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(const ValueKey('seed-quote')), findsOneWidget);
    expect(find.text('Frais de service'), findsNothing);
    expect(find.text('Les frais sont pris en charge par l’église.'), findsOneWidget);
    expect(find.text('Donner 10 000 FCFA'), findsOneWidget);
  });

  testWidgets('frais payés par le fidèle : pas de ligne de frais, prix, mention de l’opérateur', (tester) async {
    final gateway = FakePaymentGateway(quoteProviderFeesByPayer: true);
    await pumpSeed(tester, gateway);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(const ValueKey('seed-quote')), findsOneWidget);
    expect(find.text('Frais de service'), findsNothing);
    expect(find.text('Des frais de l’opérateur de paiement peuvent s’ajouter sur la page de paiement.'), findsOneWidget);
    expect(find.text('Donner 10 000 FCFA'), findsOneWidget);
  });

  testWidgets('frais payés par le fidèle, en anglais', (tester) async {
    await pumpSeed(tester, FakePaymentGateway(quoteProviderFeesByPayer: true), locale: 'en');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Your payment provider may add a fee on the payment page.'), findsOneWidget);
  });

  testWidgets('sans mention quand les frais de service sont actifs', (tester) async {
    await pumpSeed(tester, FakePaymentGateway());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.textContaining('frais de l’opérateur'), findsNothing);
  });

  testWidgets('devis en échec : montant seul, paiement possible', (tester) async {
    final gateway = FakePaymentGateway(quoteError: ApiException('Réseau', 0));
    await pumpSeed(tester, gateway);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(gateway.quotes, [10000]);
    expect(find.byKey(const ValueKey('seed-quote')), findsNothing);
    expect(find.text('Calcul du total…'), findsNothing);
    expect(find.text('Donner 10 000 FCFA'), findsOneWidget);
  });

  testWidgets('en anglais : libellés traduits', (tester) async {
    await pumpSeed(tester, FakePaymentGateway(), locale: 'en');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Service fee'), findsOneWidget);
    expect(find.text('Give 10,500 FCFA'), findsOneWidget);
  });

  testWidgets('reçu avec frais : semence, frais de service, total payé', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    AppLanguage.debugReset('fr');
    addTearDown(AppLanguage.debugReset);
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs), paymentGatewayProvider.overrideWithValue(FakePaymentGateway())],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SeedResultScreen(seed: FakePaymentGateway.seed('SUCCEEDED', amount: 10000, serviceFee: 500)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Don'), findsOneWidget);
    expect(find.text('10 000 FCFA'), findsOneWidget);
    expect(find.text('Frais de service'), findsOneWidget);
    expect(find.text('500 FCFA'), findsOneWidget);
    expect(find.text('Total payé'), findsOneWidget);
    expect(find.text('10 500 FCFA'), findsOneWidget);
  });

  test('lit les nouveaux champs ; un ancien paiement reste sans frais', () {
    Map<String, dynamic> json(Map<String, dynamic> extra) => {
          'id': 's1', 'reference': 'ECL-1', 'status': 'SUCCEEDED', 'amount': 10000, 'currencySymbol': 'FCFA',
          'createdAt': '2026-12-21T10:00:00.000Z', 'target': {'type': 'TEACHING', 'id': 't', 'title': 'x'},
          'organization': {'id': 'o', 'name': 'Église'}, ...extra,
        };
    final neu = SeedInfo.fromJson(json({'price': 10000, 'serviceFee': 500, 'total': 10500, 'feeBearer': 'PAYER'}));
    expect((neu.amount, neu.serviceFee, neu.paid), (10000, 500, 10500));
    final old = SeedInfo.fromJson(json({'serviceFee': 0, 'total': 10000, 'feeBearer': null}));
    expect((old.serviceFee, old.paid), (0, 10000));
    expect(SeedInfo.fromJson(json({})).paid, 10000);
    final q = SeedQuote.fromJson({'price': 10000, 'serviceFee': 500, 'total': 10500, 'net': 10000, 'feeBearer': 'PAYER', 'currencySymbol': 'FCFA'});
    expect(q.payerPaysFee, isTrue);
  });
}
