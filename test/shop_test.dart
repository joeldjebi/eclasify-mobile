import 'dart:convert';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/shop.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/org/org_screen.dart';
import 'package:eclesify/features/shop/my_orders_screen.dart';
import 'package:eclesify/features/shop/shop_linked_card.dart';
import 'package:eclesify/features/shop/shop_order_screen.dart';
import 'package:eclesify/features/shop/shop_product_screen.dart';
import 'package:eclesify/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_shop.dart';

/// Boutique côté fidèle : grille et filtres, fiche, achat, commande (code et QR), « Mes achats »,
/// carte « livre de ce message », liens profonds. Aucun service réel.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
  });

  final org = OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'vie');
  final me = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget home,
    FakeShopGateway gateway, {
    Me? user,
    String locale = 'fr',
    Map<String, Object>? prefsInit,
    List<Override> overrides = const [],
    GoRouter? router,
    double scale = 1,
    Size size = const Size(375, 812),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({...?prefsInit});
    final prefs = await SharedPreferences.getInstance();
    AppLanguage.debugReset(locale);
    addTearDown(AppLanguage.debugReset);
    final r = router ??
        GoRouter(routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(path: '/shop/orders/:id', builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!, order: s.extra as ShopOrder?, pollInterval: const Duration(seconds: 1))),
          GoRoute(path: '/shop/products/:id', builder: (_, s) => ShopProductScreen(id: s.pathParameters['id']!)),
          GoRoute(path: '/t/:id', builder: (_, s) => Text('message ${s.pathParameters['id']}')),
          GoRoute(path: '/series/:id', builder: (_, s) => Text('serie ${s.pathParameters['id']}')),
        ]);
    addTearDown(r.dispose);
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      shopGatewayProvider.overrideWithValue(gateway),
      meProvider.overrideWithValue(user),
      ...overrides,
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: r,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      ),
    ));
    await tester.pump();
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  GoRouter routerTo(String location) => GoRouter(initialLocation: location, routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        GoRoute(path: '/shop/orders/:id', builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!, order: s.extra as ShopOrder?, pollInterval: const Duration(seconds: 1))),
        GoRoute(path: '/shop/products/:id', builder: (_, s) => ShopProductScreen(id: s.pathParameters['id']!)),
      ]);

  Map<String, Object> cachedPaid() => {
        ShopOrdersCache.keyFor('u-1'): jsonEncode([FakeShopGateway.sampleOrder('PAID').toJson()]),
      };

  test('lit la commande de l’API et la garde telle quelle (copie locale)', () {
    final o = ShopOrder.fromJson({
      'id': 'o1',
      'number': 42,
      'status': 'PAID',
      'organization': {'id': 'org-1', 'name': 'Église', 'slug': 'vie'},
      'branch': {'id': 'b1', 'name': 'Cocody', 'city': 'Abidjan', 'address': 'Rue 1'},
      'items': [
        {'productId': 'p1', 'productTitle': 'Livre', 'variantName': 'Broché', 'image': null, 'unitPrice': 5000, 'quantity': 2, 'lineTotal': 10000},
      ],
      'total': 10500,
      'serviceFee': 500,
      'currencySymbol': 'FCFA',
      'currencyDecimals': 0,
      'createdAt': '2026-12-21T10:00:00.000Z',
      'pickupCode': 'ABC123',
      'pickupToken': 'o1.tok',
    });
    expect(o.hasPickupCode, isTrue);
    expect(o.branchPlace, 'Abidjan · Rue 1');
    final back = ShopOrder.fromJson(jsonDecode(jsonEncode(o.toJson())) as Map<String, dynamic>);
    expect(back.pickupCode, 'ABC123');
    expect(back.pickupToken, 'o1.tok');
    expect(back.items.single.quantity, 2);
    expect(FakeShopGateway.sampleOrder('PENDING_PAYMENT').hasPickupCode, isFalse);
    expect(FakeShopGateway.sampleOrder('PICKED_UP').hasPickupCode, isFalse);
  });

  group('onglet Boutique d’une église', () {
    List<Override> orgOverrides() => [
          organizationProvider.overrideWith((ref, slug) async => OrgDetail(org: org, branches: [BranchSummary(id: 'b1', name: 'Cocody')], series: [])),
          orgTeachingsProvider.overrideWith((ref, id) async => <Teaching>[]),
          orgMessagesProvider.overrideWith((ref, id) async => <Teaching>[]),
        ];

    testWidgets('grille de produits, filtre par catégorie et recherche', (tester) async {
      final gateway = FakeShopGateway();
      await pump(tester, const OrgScreen(slug: 'vie', initialTab: 'shop'), gateway, overrides: orgOverrides());
      await settle(tester);
      expect(find.text('Boutique'), findsOneWidget);
      expect(find.text('Le livre de la grâce'), findsOneWidget);
      expect(find.text('Bible d’étude'), findsOneWidget);
      expect(find.text('Épuisé'), findsOneWidget);
      expect(find.text('5 000 FCFA'), findsWidgets);
      expect(find.byKey(const ValueKey('shop-chip-BIBLE')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('shop-chip-BIBLE')));
      await settle(tester);
      expect(find.text('Bible d’étude'), findsOneWidget);
      expect(find.text('Le livre de la grâce'), findsNothing);

      await tester.tap(find.text('Tout'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).first, 'T-shirt');
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(find.text('T-shirt Eclesify'), findsOneWidget);
      expect(find.text('Le livre de la grâce'), findsNothing);
      expect(gateway.listCalls.last, (category: null, q: 'T-shirt'));
    });

    testWidgets('prix « à partir de » quand les variantes diffèrent', (tester) async {
      final gateway = FakeShopGateway(cards: [FakeShopGateway.card('p1', 'Livre', 'BOOK', min: 5000, max: 8000)]);
      await pump(tester, const OrgScreen(slug: 'vie', initialTab: 'shop'), gateway, overrides: orgOverrides());
      await settle(tester);
      expect(find.text('À partir de 5 000 FCFA'), findsOneWidget);
    });

    testWidgets('pas d’onglet Boutique quand l’église n’a aucun produit', (tester) async {
      await pump(tester, const OrgScreen(slug: 'vie'), FakeShopGateway(cards: []), overrides: orgOverrides());
      await settle(tester);
      expect(find.text('Boutique'), findsNothing);
      expect(find.text('Messages'), findsOneWidget);
    });
  });

  group('fiche produit', () {
    testWidgets('variante, branche, quantité plafonnée et devis', (tester) async {
      final gateway = FakeShopGateway();
      await pump(tester, const ShopProductScreen(id: 'p1'), gateway, user: me, size: const Size(375, 1800));
      await settle(tester);
      expect(find.text('Le livre de la grâce'), findsOneWidget);
      expect(find.textContaining('Un livre pour grandir'), findsOneWidget);
      expect(find.text('Cocody'), findsOneWidget);
      expect(find.text('Yopougon'), findsOneWidget);
      expect(find.text('Acheter 5 250 FCFA'), findsOneWidget);
      expect(find.text('Frais de service'), findsOneWidget);
      expect(find.text('250 FCFA'), findsOneWidget);

      // Variante « Relié » : seule la branche Cocody en a (2 disponibles)
      await tester.tap(find.byKey(const ValueKey('shop-variant-v2')));
      await settle(tester);
      expect(find.text('Yopougon'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('shop-qty-plus')));
      await tester.tap(find.byKey(const ValueKey('shop-qty-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('shop-qty-plus')), warnIfMissed: false);
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('shop-qty'))).data, '2');
      await settle(tester);
      expect(gateway.quotes.last, (variantId: 'v2', branchId: 'b1', quantity: 2));
      expect(find.text('Acheter 16 800 FCFA'), findsOneWidget);
    });

    testWidgets('mention des frais de l’opérateur quand le fidèle les paie', (tester) async {
      await pump(tester, const ShopProductScreen(id: 'p1'), FakeShopGateway(quoteProviderFees: true), user: me, size: const Size(375, 1800));
      await settle(tester);
      expect(find.textContaining('Des frais de l’opérateur de paiement peuvent s’ajouter'), findsOneWidget);
      expect(find.text('Frais de service'), findsNothing);
      expect(find.text('Acheter 5 000 FCFA'), findsOneWidget);
    });

    testWidgets('acheter : commande créée puis écran d’attente puis résultat', (tester) async {
      final gateway = FakeShopGateway(statuses: ['PENDING_PAYMENT', 'PENDING_PAYMENT', 'PAID']);
      await pump(tester, const SizedBox(), gateway, user: me, router: routerTo('/shop/products/p1'), size: const Size(375, 1800));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-branch-b2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('shop-buy')));
      await settle(tester);
      expect(gateway.created.single, (variantId: 'v1', branchId: 'b2', quantity: 1));
      expect(find.text('Terminez votre paiement'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.text('Commande payée'), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-pickup-code')), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sans compte : invitation à se connecter, aucune commande', (tester) async {
      final gateway = FakeShopGateway();
      await pump(tester, const ShopProductScreen(id: 'p1'), gateway);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-buy')));
      await settle(tester);
      expect(gateway.created, isEmpty);
      expect(find.textContaining('acheter ce produit'), findsOneWidget);
    });

    testWidgets('messages liés cliquables', (tester) async {
      await pump(tester, const ShopProductScreen(id: 'p1'), FakeShopGateway(), user: me);
      await settle(tester);
      await tester.dragUntilVisible(find.text('La grâce qui transforme'), find.byType(ListView).first, const Offset(0, -200));
      await tester.tap(find.text('La grâce qui transforme'));
      await settle(tester);
      expect(find.text('message t-1'), findsOneWidget);
    });
  });

  group('commande', () {
    testWidgets('payée : code en grand, QR = pickupToken brut, retrait et consigne', (tester) async {
      await pump(tester, ShopOrderScreen(orderId: 'o1', order: FakeShopGateway.sampleOrder('PAID')), FakeShopGateway(statuses: ['PAID']), user: me);
      await settle(tester);
      expect(find.text('Commande payée'), findsOneWidget);
      expect(find.text('Commande n° CMD-0042'), findsOneWidget);
      expect(find.text('K7M4Q9'), findsOneWidget);
      expect(tester.widget<PickupQr>(find.byType(PickupQr)).token, 'o1.sig9f2c');
      expect(find.text('Présentez ce code au comptoir de l’église.'), findsOneWidget);
      expect(find.textContaining('Rue des Jardins'), findsOneWidget);
    });

    testWidgets('annulée : message doux, pas de code', (tester) async {
      await pump(tester, const SizedBox(), FakeShopGateway(statuses: ['CANCELLED']), user: me, router: routerTo('/shop/orders/o1'));
      await settle(tester);
      expect(find.text('Commande annulée'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
    });

    testWidgets('hors connexion : la dernière version (code et QR) reste affichée', (tester) async {
      await pump(tester, const SizedBox(), FakeShopGateway(orderError: ApiException('Pas de réseau', 0)), user: me, prefsInit: cachedPaid(), router: routerTo('/shop/orders/o1'));
      await settle(tester);
      expect(find.text('K7M4Q9'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-offline')), findsOneWidget);
    });

    testWidgets('retour de paiement : interroge avec l’id du paiement', (tester) async {
      final gateway = FakeShopGateway(statuses: ['PAID']);
      final router = GoRouter(initialLocation: '/shop-return/pay-9', routes: [
        GoRoute(path: '/shop-return/:id', builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!)),
      ]);
      await pump(tester, const SizedBox(), gateway, user: me, router: router);
      await settle(tester);
      expect(gateway.orderIds.first, 'pay-9');
      expect(find.text('K7M4Q9'), findsOneWidget);
    });
  });

  testWidgets('les routes de l’app : commande, retour de paiement, fiche produit, mes achats', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    addTearDown(router.dispose);
    final paths = <String>{};
    void walk(List<RouteBase> routes, String prefix) {
      for (final r in routes) {
        if (r is GoRoute) {
          final full = r.path.startsWith('/') ? r.path : '$prefix/${r.path}';
          paths.add(full);
          walk(r.routes, full);
        } else {
          walk(r.routes, prefix);
        }
      }
    }

    walk(router.configuration.routes, '');
    expect(paths, containsAll(['/shop/orders/:id', '/shop-return/:id', '/shop/products/:id', '/home/profile/orders']));
  });

  group('Mes achats', () {
    testWidgets('liste, statuts lisibles et pagination par curseur', (tester) async {
      final orders = [
        for (var i = 0; i < 3; i++) FakeShopGateway.sampleOrder(['PAID', 'EXPIRED', 'PICKED_UP'][i], id: 'o$i', number: 'CMD-$i', at: DateTime(2026, 12, 21 - i)),
      ];
      final gateway = FakeShopGateway(mineOrders: orders, pageSize: 2);
      await pump(tester, const MyOrdersScreen(), gateway, user: me);
      await settle(tester);
      expect(find.text('Payée'), findsOneWidget);
      expect(find.text('Expirée'), findsOneWidget);
      expect(find.text('Retirée'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('shop-orders-more')));
      await tester.tap(find.byKey(const ValueKey('shop-orders-more')));
      await settle(tester);
      expect(gateway.mineCursors, [null, '2']);
      expect(find.text('Retirée'), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-orders-more')), findsNothing);
    });

    testWidgets('vide', (tester) async {
      await pump(tester, const MyOrdersScreen(), FakeShopGateway(), user: me);
      await settle(tester);
      expect(find.textContaining('Aucun achat'), findsOneWidget);
    });

    testWidgets('hors connexion : copie locale', (tester) async {
      await pump(tester, const MyOrdersScreen(), FakeShopGateway(orderError: ApiException('Pas de réseau', 0)), user: me, prefsInit: cachedPaid());
      await settle(tester);
      expect(find.text('Payée'), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-orders-offline')), findsOneWidget);
    });
  });

  group('« Le livre de ce message »', () {
    final host = Padding(padding: const EdgeInsets.all(16), child: ShopLinkedCard(teachingId: 't-1'));

    testWidgets('un produit : ligne avec le prix, ouvre la fiche', (tester) async {
      final gateway = FakeShopGateway(linked: [FakeShopGateway.card('p1', 'Le livre de la grâce', 'BOOK')]);
      await pump(tester, host, gateway);
      await settle(tester);
      expect(find.text('📖 Le livre de ce message — 5 000 FCFA'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shop-linked-card')));
      await settle(tester);
      expect(find.byKey(const ValueKey('shop-buy')), findsOneWidget);
    });

    testWidgets('rien à vendre : aucune carte, sans bruit', (tester) async {
      final gateway = FakeShopGateway();
      await pump(tester, host, gateway);
      await settle(tester);
      expect(find.byKey(const ValueKey('shop-linked-card')), findsNothing);
      expect(gateway.teachingCalls, 1);
    });

    testWidgets('échec de l’API : aucune carte', (tester) async {
      await pump(tester, host, _Failing());
      await settle(tester);
      expect(find.byKey(const ValueKey('shop-linked-card')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('plusieurs produits : « Voir la boutique »', (tester) async {
      final gateway = FakeShopGateway(linked: [FakeShopGateway.card('p1', 'A', 'BOOK'), FakeShopGateway.card('p2', 'B', 'BIBLE')]);
      await pump(tester, host, gateway);
      await settle(tester);
      expect(find.text('📖 Voir la boutique'), findsOneWidget);
    });
  });

  testWidgets('textes en anglais', (tester) async {
    await pump(tester, ShopOrderScreen(orderId: 'o1', order: FakeShopGateway.sampleOrder('PAID')), FakeShopGateway(statuses: ['PAID']), user: me, locale: 'en');
    await settle(tester);
    expect(find.text('Order paid'), findsOneWidget);
    expect(find.text('Show this code at the church counter.'), findsOneWidget);
  });

  testWidgets('iPhone SE, très grand texte : aucun débordement', (tester) async {
    await pump(tester, ShopOrderScreen(orderId: 'o1', order: FakeShopGateway.sampleOrder('PAID')), FakeShopGateway(statuses: ['PAID']), user: me, scale: 1.6, size: const Size(320, 568));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await pump(tester, const ShopProductScreen(id: 'p1'), FakeShopGateway(), user: me, scale: 1.6, size: const Size(320, 568));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}

class _Failing extends FakeShopGateway {
  @override
  Future<List<ShopCard>> forTeaching(String teachingId) async => throw ApiException('Réseau indisponible', 0);
}
