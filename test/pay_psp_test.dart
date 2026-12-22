import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/pay_channels.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/core/api/shop.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/seed/seed_pending_screen.dart';
import 'package:eclesify/features/seed/seed_result_screen.dart';
import 'package:eclesify/features/seed/seed_screen.dart';
import 'package:eclesify/features/shop/shop_order_screen.dart';
import 'package:eclesify/features/shop/shop_product_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'fake_payments.dart';
import 'fake_shop.dart';

class _Launcher extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;
  final launched = <String>[];
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

/// FineoPay PSP côté app : choix du moyen de paiement (semence et boutique), instructions sans page de paiement.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
  });

  final me = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');
  final teaching = Teaching(
    id: 't-1', title: 'La grâce qui transforme', description: '', bibleReferences: const [], preacher: Person(id: 'p', name: 'Pasteur'),
    branchId: 'b-1', branchName: 'Cocody', org: OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'source'), mediaKind: 'AUDIO',
  );
  final country = Country(
    iso2: 'CI', name: 'Côte d’Ivoire', phoneCode: '+225', phoneLength: 10, currencySymbol: 'FCFA',
    suggestedAmounts: const [1000, 2000, 10000, 20000], minAmount: 100, maxAmount: 1000000, paymentMethods: const [],
  );
  const ussd = [ValidationItem(method: 'ussd', data: '*144*4*1#')];

  late _Launcher launcher;
  late SharedPreferences prefs;
  setUp(() => launcher = _Launcher());

  Future<void> pumpApp(WidgetTester tester, Widget home, List<Override> overrides, {Map<String, Object> init = const {}, String locale = 'fr', double scale = 1, Size size = const Size(375, 1500)}) async {
    UrlLauncherPlatform.instance = launcher;
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(init);
    prefs = await SharedPreferences.getInstance();
    AppLanguage.debugReset(locale);
    addTearDown(AppLanguage.debugReset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      GoRoute(path: '/seed-pending', builder: (_, s) => SeedPendingScreen(seedId: (s.extra as dynamic).seed.id, seed: (s.extra as dynamic).seed, pollInterval: const Duration(seconds: 1))),
      GoRoute(path: '/seed-result', builder: (_, s) => SeedResultScreen(seed: s.extra as SeedInfo)),
      GoRoute(path: '/shop/orders/:id', builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!, order: s.extra as ShopOrder?, pollInterval: const Duration(seconds: 1))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs), meProvider.overrideWithValue(me), ...overrides],
      child: MaterialApp.router(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  Future<void> pumpSeed(WidgetTester tester, FakePaymentGateway g, {Map<String, Object> init = const {}, double scale = 1, Size size = const Size(375, 1500)}) =>
      pumpApp(tester, SeedScreen(teachingId: 't-1', target: teaching),
          [paymentGatewayProvider.overrideWithValue(g), countriesProvider.overrideWith((ref) async => [country])],
          init: init, scale: scale, size: size);

  Future<void> quoted(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  bool enabled(WidgetTester tester, Finder label) => tester.widget<CupertinoButton>(find.ancestor(of: label, matching: find.byType(CupertinoButton)).first).onPressed != null;

  bool buyEnabled(WidgetTester tester) =>
      tester.widget<CupertinoButton>(find.descendant(of: find.byKey(const ValueKey('shop-buy')), matching: find.byType(CupertinoButton))).onPressed != null;
  String buyText(WidgetTester tester) =>
      tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('shop-buy')), matching: find.byType(Text))).data!.replaceAll(RegExp(r'\s'), ' ');

  group('semence', () {
    testWidgets('FineoPay Lien : aucun sélecteur, parcours inchangé', (tester) async {
      final g = FakePaymentGateway();
      await pumpSeed(tester, g);
      await quoted(tester);
      expect(find.byKey(const ValueKey('pay-channels')), findsNothing);
      expect(find.byKey(const ValueKey('pay-choose-hint')), findsNothing);
      expect(g.quoteChannels, [null]);
      expect(enabled(tester, find.text('Donner 10 500 FCFA')), isTrue);
    });

    testWidgets('PSP : sélecteur, bouton désactivé, devis relancé avec le canal', (tester) async {
      final g = FakePaymentGateway(psp: true);
      await pumpSeed(tester, g);
      await quoted(tester);
      expect(find.byKey(const ValueKey('pay-channels')), findsOneWidget);
      expect(find.text('Orange Money'), findsOneWidget);
      expect(find.text('Carte bancaire'), findsWidgets);
      expect(find.text('Choisissez un moyen de paiement'), findsOneWidget);
      expect(enabled(tester, find.text('Donner 10 500 FCFA')), isFalse);
      await tester.tap(find.byKey(const ValueKey('pay-channel-card')));
      await tester.pump();
      await quoted(tester);
      expect(g.quoteChannels, [null, 'card']);
      expect(find.text('Choisissez un moyen de paiement'), findsNothing);
      // Carte : 8 % de frais
      expect(find.text('Donner 10 800 FCFA'), findsOneWidget);
      expect(enabled(tester, find.text('Donner 10 800 FCFA')), isTrue);
      await tester.tap(find.byKey(const ValueKey('pay-channel-mtn_ci')));
      await tester.pump();
      await quoted(tester);
      expect(g.quoteChannels, [null, 'card', 'mtn_ci']);
      expect(find.text('Donner 10 500 FCFA'), findsOneWidget);
    });

    testWidgets('PSP : présélection du dernier canal utilisé', (tester) async {
      final g = FakePaymentGateway(psp: true);
      await pumpSeed(tester, g, init: {'pay.last_channel': 'mtn_ci'});
      await quoted(tester);
      await quoted(tester);
      expect(g.quoteChannels, [null, 'mtn_ci']);
      expect(find.text('Choisissez un moyen de paiement'), findsNothing);
      expect(enabled(tester, find.text('Donner 10 500 FCFA')), isTrue);
    });

    testWidgets('PSP : dernier canal indisponible, pas de présélection', (tester) async {
      final g = FakePaymentGateway(psp: true);
      await pumpSeed(tester, g, init: {'pay.last_channel': 'inconnu'});
      await quoted(tester);
      await quoted(tester);
      expect(g.quoteChannels, [null]);
      expect(find.text('Choisissez un moyen de paiement'), findsOneWidget);
    });

    testWidgets('PSP : création avec le canal, URL présente -> page de paiement ouverte', (tester) async {
      final g = FakePaymentGateway(psp: true);
      await pumpSeed(tester, g);
      await quoted(tester);
      await tester.tap(find.byKey(const ValueKey('pay-channel-card')));
      await tester.pump();
      await quoted(tester);
      await tester.tap(find.text('Donner 10 800 FCFA'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(g.created.single.channel, 'card');
      expect(g.created.single.toJson()['channel'], 'card');
      expect(launcher.launched, ['https://pay.fineopay.test/c/1']);
      expect(prefs.getString('pay.last_channel'), 'card');
      expect(find.text('Terminez votre paiement'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Lien : la requête ne contient pas de channel', (tester) async {
      final g = FakePaymentGateway();
      await pumpSeed(tester, g);
      await quoted(tester);
      await tester.tap(find.text('Donner 10 500 FCFA'));
      await tester.pump();
      await tester.pump();
      expect(g.created.single.channel, isNull);
      expect(g.created.single.toJson().containsKey('channel'), isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('PSP : pas d’URL, instructions (code, Copier) puis résultat', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final g = FakePaymentGateway(psp: true, pspNoUrl: true, validation: ussd, statuses: ['PENDING', 'PENDING', 'SUCCEEDED']);
      await pumpSeed(tester, g, init: {'pay.last_channel': 'orange_ci'});
      await quoted(tester);
      await quoted(tester);
      await tester.tap(find.text('Donner 10 500 FCFA'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(launcher.launched, isEmpty);
      expect(find.text('Validez le paiement'), findsOneWidget);
      expect(find.byKey(const ValueKey('pay-instruction-code')), findsOneWidget);
      expect(find.text('*144*4*1#'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pay-instruction-copy')));
      await tester.pump();
      expect(copied, '*144*4*1#');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(g.statusCalls, greaterThanOrEqualTo(1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Merci, votre don est reçu'), findsOneWidget);
    });

    testWidgets('instructions : lien ouvert avec « Ouvrir », texte simple, « Vérifier maintenant » après 3 min', (tester) async {
      final seed = FakePaymentGateway.seed('PENDING', noUrl: true, provider: providerFineoPsp, validationData: const [
        ValidationItem(method: 'link', data: 'https://valider.test/x'),
        ValidationItem(method: 'message', data: 'Validez sur votre téléphone.'),
      ]);
      final g = FakePaymentGateway(psp: true, pspNoUrl: true);
      await pumpApp(tester, SeedPendingScreen(seedId: 's1', seed: seed, pollInterval: const Duration(seconds: 1)), [paymentGatewayProvider.overrideWithValue(g)]);
      expect(find.text('Validez sur votre téléphone.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('pay-instruction-open')));
      await tester.tap(find.byKey(const ValueKey('pay-instruction-open')));
      await tester.pump();
      expect(launcher.launched, ['https://valider.test/x']);
      for (var i = 0; i < 61; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.text('Vérifier maintenant'), findsOneWidget);
      final calls = g.statusCalls;
      await tester.tap(find.text('Vérifier maintenant'));
      await tester.pump();
      expect(g.statusCalls, calls + 1);
      // Les instructions restent affichées malgré un statut sans validationData
      expect(find.byKey(const ValueKey('pay-instructions')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('erreur 400 à la création : message lisible, saisie conservée', (tester) async {
      final g = FakePaymentGateway(psp: true, createError: ApiException('Ce moyen de paiement n’est pas disponible.', 400));
      await pumpSeed(tester, g, init: {'pay.last_channel': 'card'});
      await quoted(tester);
      await quoted(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('seed-add-word')));
      await tester.tap(find.byKey(const ValueKey('seed-add-word')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byKey(const ValueKey('seed-message')), 'Merci Seigneur');
      await tester.tap(find.text('Donner 10 800 FCFA'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('pay-error')), findsOneWidget);
      expect(find.text('Ce moyen de paiement n’est pas disponible.'), findsWidgets);
      expect(find.text('Merci Seigneur'), findsOneWidget);
      expect(enabled(tester, find.text('Donner 10 800 FCFA')), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('erreur 503 : PSP non configurée', (tester) async {
      final g = FakePaymentGateway(psp: true, createError: ApiException('Paiement indisponible pour le moment.', 503));
      await pumpSeed(tester, g, init: {'pay.last_channel': 'card'});
      await quoted(tester);
      await quoted(tester);
      await tester.tap(find.text('Donner 10 800 FCFA'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Paiement indisponible pour le moment.'), findsWidgets);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('canal refusé par le devis (400) : retiré, nouveau choix demandé', (tester) async {
      final g = FakePaymentGateway(psp: true, badChannel: 'card');
      await pumpSeed(tester, g, init: {'pay.last_channel': 'card'});
      await quoted(tester);
      await quoted(tester);
      await quoted(tester);
      expect(find.text('Choisissez un moyen de paiement'), findsOneWidget);
      expect(g.quoteChannels.first, isNull);
      expect(g.quoteChannels, contains('card'));
    });

    testWidgets('iPhone SE, grand texte : aucun débordement', (tester) async {
      final g = FakePaymentGateway(psp: true);
      await pumpSeed(tester, g, scale: 1.3, size: const Size(320, 568));
      await quoted(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('boutique', () {
    Future<void> pumpShop(WidgetTester tester, FakeShopGateway g, {Map<String, Object> init = const {}, String locale = 'fr'}) =>
        pumpApp(tester, const ShopProductScreen(id: 'p1'), [shopGatewayProvider.overrideWithValue(g)], init: init, locale: locale, size: const Size(375, 1800));

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('Lien : aucun sélecteur', (tester) async {
      final g = FakeShopGateway();
      await pumpShop(tester, g);
      await settle(tester);
      expect(find.byKey(const ValueKey('pay-channels')), findsNothing);
      expect(g.quoteChannels, [null]);
      expect(buyEnabled(tester), isTrue);
    });

    testWidgets('PSP : bouton désactivé, devis relancé, création avec channel', (tester) async {
      final g = FakeShopGateway(psp: true);
      await pumpShop(tester, g);
      await settle(tester);
      expect(find.byKey(const ValueKey('pay-channels')), findsOneWidget);
      expect(find.text('Choisissez un moyen de paiement'), findsOneWidget);
      expect(buyEnabled(tester), isFalse);
      await tester.tap(find.byKey(const ValueKey('pay-channel-card')));
      await tester.pump();
      await settle(tester);
      expect(g.quoteChannels, [null, 'card']);
      expect(buyText(tester), 'Acheter 5 400 FCFA');
      await tester.tap(find.byKey(const ValueKey('shop-buy')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(g.createdChannels, ['card']);
      expect(launcher.launched, ['https://pay.fineopay.test/c/9']);
      expect(prefs.getString('pay.last_channel'), 'card');
      expect(find.text('Terminez votre paiement'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('PSP : présélection du dernier canal', (tester) async {
      final g = FakeShopGateway(psp: true);
      await pumpShop(tester, g, init: {'pay.last_channel': 'orange_ci'});
      await settle(tester);
      expect(g.quoteChannels, [null, 'orange_ci']);
      expect(buyEnabled(tester), isTrue);
    });

    testWidgets('PSP : pas d’URL, instructions puis commande payée', (tester) async {
      final g = FakeShopGateway(psp: true, pspNoUrl: true, validation: ussd, statuses: ['PENDING_PAYMENT', 'PENDING_PAYMENT', 'PAID']);
      await pumpShop(tester, g, init: {'pay.last_channel': 'orange_ci'});
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-buy')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(launcher.launched, isEmpty);
      expect(find.text('Validez le paiement'), findsOneWidget);
      expect(find.text('*144*4*1#'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.text('Commande payée'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('erreur à la création : message lisible, achat possible à nouveau', (tester) async {
      final g = FakeShopGateway(psp: true, createError: ApiException('Choisissez un moyen de paiement.', 400));
      await pumpShop(tester, g, init: {'pay.last_channel': 'orange_ci'});
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-buy')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('pay-error')), findsOneWidget);
      expect(buyEnabled(tester), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('anglais', (tester) async {
      await pumpShop(tester, FakeShopGateway(psp: true), locale: 'en');
      await settle(tester);
      expect(find.text('Payment method'), findsOneWidget);
      expect(find.text('Choose a payment method'), findsOneWidget);
    });
  });
}
