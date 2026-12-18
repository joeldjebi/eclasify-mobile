import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../i18n/i18n.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';
import 'api_client.dart';
import 'pay_channels.dart';

/// Montant au format « 2 000 FCFA » (« 2,000 FCFA » en anglais) ; [decimals] : décimales de la devise du pays.
String formatMoney(num amount, String symbol, {int decimals = 0}) {
  final f = NumberFormat.decimalPattern(AppLanguage.intlLocale)
    ..minimumFractionDigits = decimals
    ..maximumFractionDigits = decimals;
  return '${f.format(amount).replaceAll(' ', ' ')} $symbol';
}

/// Catégories de produits (valeurs de l'API).
const shopCategories = ['BOOK', 'MAGAZINE', 'MUSIC', 'BIBLE', 'CLOTHING', 'OTHER'];

num _n(Object? v) => (v as num?) ?? 0;

/// Produit tel qu'il apparaît dans une grille (carte).
class ShopCard {
  ShopCard({
    required this.id,
    required this.title,
    required this.category,
    this.image,
    this.priceMin,
    this.priceMax,
    this.available = true,
    this.symbol = 'FCFA',
    this.decimals = 0,
    this.orgId = '',
    this.orgName = '',
    this.orgSlug = '',
  });
  final String id;
  final String title;
  final String category;
  final String? image;
  final num? priceMin;
  final num? priceMax;

  /// false : épuisé (aucune variante en stock)
  final bool available;
  final String symbol;
  final int decimals;
  final String orgId;
  final String orgName;
  final String orgSlug;

  /// « 2 000 FCFA » si le prix est unique, sinon le prix de départ.
  bool get hasPriceRange => priceMin != null && priceMax != null && priceMin != priceMax;

  factory ShopCard.fromJson(Map<String, dynamic> j) {
    final org = (j['organization'] as Map<String, dynamic>?) ?? const {};
    return ShopCard(
      id: j['id'] as String,
      title: j['title'] as String,
      category: (j['category'] as String?) ?? 'OTHER',
      image: j['image'] as String?,
      priceMin: j['priceMin'] as num?,
      priceMax: j['priceMax'] as num?,
      available: j['available'] != false,
      symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      decimals: ((j['currencyDecimals'] as num?) ?? 0).toInt(),
      orgId: (org['id'] as String?) ?? '',
      orgName: (org['name'] as String?) ?? '',
      orgSlug: (org['slug'] as String?) ?? '',
    );
  }
}

class ShopList {
  ShopList({required this.items, required this.total});
  final List<ShopCard> items;
  final int total;
}

class ShopVariant {
  ShopVariant({required this.id, required this.name, required this.price, this.available = true});
  final String id;
  final String name;
  final num price;
  final bool available;

  factory ShopVariant.fromJson(Map<String, dynamic> j) => ShopVariant(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        price: _n(j['price']),
        available: j['available'] != false,
      );
}

/// Branche de retrait ayant du stock : [stock] = quantité disponible (plafonnée par l'API) par variante.
class ShopBranch {
  ShopBranch({required this.id, required this.name, this.city, this.address, this.stock = const {}});
  final String id;
  final String name;
  final String? city;
  final String? address;
  final Map<String, int> stock;

  /// « Cocody · Abidjan » ou l'adresse si elle existe.
  String get place => [if (city != null && city!.isNotEmpty) city!, if (address != null && address!.isNotEmpty) address!].join(' · ');

  factory ShopBranch.fromJson(Map<String, dynamic> j) => ShopBranch(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        city: j['city'] as String?,
        address: j['address'] as String?,
        stock: {
          for (final s in (j['stock'] as List? ?? const []))
            (s as Map<String, dynamic>)['variantId'] as String: ((s['available'] as num?) ?? 0).toInt(),
        },
      );
}

class ShopLink {
  ShopLink({required this.id, required this.title});
  final String id;
  final String title;
  factory ShopLink.fromJson(Map<String, dynamic> j) => ShopLink(id: j['id'] as String, title: (j['title'] as String?) ?? '');
}

class ShopProduct {
  ShopProduct({
    required this.card,
    this.description,
    this.images = const [],
    this.maxPerOrder,
    this.variants = const [],
    this.branches = const [],
    this.teachings = const [],
    this.series = const [],
  });
  final ShopCard card;
  final String? description;
  final List<String> images;
  final int? maxPerOrder;
  final List<ShopVariant> variants;
  final List<ShopBranch> branches;
  final List<ShopLink> teachings;
  final List<ShopLink> series;

  /// Branches où la variante [variantId] est en stock.
  List<ShopBranch> branchesFor(String variantId) => [for (final b in branches) if ((b.stock[variantId] ?? 0) > 0) b];

  factory ShopProduct.fromJson(Map<String, dynamic> j) => ShopProduct(
        card: ShopCard.fromJson(j),
        description: j['description'] as String?,
        images: [for (final i in (j['images'] as List? ?? const [])) i as String],
        maxPerOrder: (j['maxPerOrder'] as num?)?.toInt(),
        variants: [for (final v in (j['variants'] as List? ?? const [])) ShopVariant.fromJson(v as Map<String, dynamic>)],
        branches: [for (final b in (j['branches'] as List? ?? const [])) ShopBranch.fromJson(b as Map<String, dynamic>)],
        teachings: [for (final t in (j['teachings'] as List? ?? const [])) ShopLink.fromJson(t as Map<String, dynamic>)],
        series: [for (final s in (j['series'] as List? ?? const [])) ShopLink.fromJson(s as Map<String, dynamic>)],
      );
}

/// Devis (`GET /shop/quote`) : prix, frais de service, total.
class ShopQuote {
  ShopQuote({
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    required this.serviceFee,
    required this.total,
    this.feeBearer = 'PAYER',
    this.providerFeesPaidByPayer = false,
    this.symbol = 'FCFA',
    this.decimals = 0,
    this.provider,
    this.channel,
    this.channels = const [],
  });
  final int quantity;
  final num unitPrice;
  final num subtotal;
  final num serviceFee;
  final num total;
  final String feeBearer;

  /// true : le fidèle paie les frais de l'opérateur sur la page de paiement (aucun frais de service)
  final bool providerFeesPaidByPayer;
  final String symbol;
  final int decimals;
  final String? provider;
  final String? channel;
  final List<PayChannel> channels;

  /// Le client choisit son moyen de paiement dans l'app (FineoPay PSP)
  bool get isPsp => provider == providerFineoPsp && channels.isNotEmpty;

  bool get payerPaysFee => !providerFeesPaidByPayer && serviceFee > 0;

  factory ShopQuote.fromJson(Map<String, dynamic> j) => ShopQuote(
        quantity: ((j['quantity'] as num?) ?? 1).toInt(),
        unitPrice: _n(j['unitPrice']),
        subtotal: _n(j['subtotal']),
        serviceFee: _n(j['serviceFee']),
        total: _n(j['total']),
        feeBearer: (j['feeBearer'] as String?) ?? 'PAYER',
        providerFeesPaidByPayer: j['providerFeesPaidByPayer'] == true,
        symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
        decimals: ((j['currencyDecimals'] as num?) ?? 0).toInt(),
        provider: j['provider'] as String?,
        channel: j['channel'] as String?,
        channels: parseChannels(j['channels']),
      );
}

class ShopOrderItem {
  ShopOrderItem({this.productId, required this.productTitle, this.variantName, this.image, required this.unitPrice, required this.quantity, required this.lineTotal});
  final String? productId;
  final String productTitle;
  final String? variantName;
  final String? image;
  final num unitPrice;
  final int quantity;
  final num lineTotal;

  String get label => variantName == null || variantName!.isEmpty ? productTitle : '$productTitle ($variantName)';

  factory ShopOrderItem.fromJson(Map<String, dynamic> j) => ShopOrderItem(
        productId: j['productId'] as String?,
        productTitle: (j['productTitle'] as String?) ?? '',
        variantName: j['variantName'] as String?,
        image: j['image'] as String?,
        unitPrice: _n(j['unitPrice']),
        quantity: ((j['quantity'] as num?) ?? 1).toInt(),
        lineTotal: _n(j['lineTotal']),
      );
}

/// Commande de l'acheteur (`POST /shop/orders`, `GET /shop/orders/:id`, `GET /me/shop/orders`).
/// [pickupCode] et [pickupToken] (contenu du QR) n'existent que payée ou prête.
class ShopOrder {
  ShopOrder({
    required this.id,
    required this.number,
    required this.status,
    required this.orgName,
    this.orgSlug = '',
    this.branchName,
    this.branchPlace = '',
    this.items = const [],
    required this.total,
    this.serviceFee = 0,
    this.symbol = 'FCFA',
    this.decimals = 0,
    this.checkoutUrl,
    this.reservedUntil,
    required this.createdAt,
    this.paidAt,
    this.pickupCode,
    this.pickupToken,
    this.provider,
    this.channel,
    this.validationData = const [],
  });
  final String id;
  final String number;

  /// PENDING_PAYMENT, PAID, READY, PICKED_UP, CANCELLED ou EXPIRED
  final String status;
  final String orgName;
  final String orgSlug;
  final String? branchName;

  /// Ville et adresse de la branche de retrait
  final String branchPlace;
  final List<ShopOrderItem> items;
  final num total;
  final num serviceFee;
  final String symbol;
  final int decimals;
  final String? checkoutUrl;
  final DateTime? reservedUntil;
  final DateTime createdAt;
  final DateTime? paidAt;
  final String? pickupCode;
  final String? pickupToken;
  final String? provider;
  final String? channel;

  /// Instructions de paiement (FineoPay PSP, sans page de paiement)
  final List<ValidationItem> validationData;

  bool get isPending => status == 'PENDING_PAYMENT';
  bool get isPaid => status == 'PAID' || status == 'READY' || status == 'PICKED_UP';

  /// Code et QR à montrer au comptoir (payée ou prête seulement).
  bool get hasPickupCode => (status == 'PAID' || status == 'READY') && pickupCode != null && pickupCode!.isNotEmpty;

  String money(num v) => formatMoney(v, symbol, decimals: decimals);

  factory ShopOrder.fromJson(Map<String, dynamic> j) {
    final branch = j['branch'] as Map<String, dynamic>?;
    final org = (j['organization'] as Map<String, dynamic>?) ?? const {};
    DateTime? date(String k) => j[k] == null ? null : DateTime.tryParse(j[k] as String);
    return ShopOrder(
      id: j['id'] as String,
      number: '${j['number'] ?? ''}',
      status: j['status'] as String,
      orgName: (org['name'] as String?) ?? '',
      orgSlug: (org['slug'] as String?) ?? '',
      branchName: branch?['name'] as String?,
      branchPlace: [
        for (final k in ['city', 'address']) if ((branch?[k] as String?)?.isNotEmpty ?? false) branch![k] as String,
      ].join(' · '),
      items: [for (final i in (j['items'] as List? ?? const [])) ShopOrderItem.fromJson(i as Map<String, dynamic>)],
      total: _n(j['total']),
      serviceFee: _n(j['serviceFee']),
      symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      decimals: ((j['currencyDecimals'] as num?) ?? 0).toInt(),
      checkoutUrl: j['checkoutUrl'] as String?,
      reservedUntil: date('reservedUntil'),
      createdAt: date('createdAt') ?? DateTime.now(),
      paidAt: date('paidAt'),
      pickupCode: j['pickupCode'] as String?,
      pickupToken: j['pickupToken'] as String?,
      provider: j['provider'] as String?,
      channel: j['channel'] as String?,
      validationData: parseValidation(j['validationData']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'status': status,
        'organization': {'name': orgName, 'slug': orgSlug},
        'branch': branchName == null ? null : {'name': branchName, 'address': branchPlace},
        'items': [
          for (final i in items)
            {'productId': i.productId, 'productTitle': i.productTitle, 'variantName': i.variantName, 'image': i.image, 'unitPrice': i.unitPrice, 'quantity': i.quantity, 'lineTotal': i.lineTotal},
        ],
        'total': total,
        'serviceFee': serviceFee,
        'currencySymbol': symbol,
        'currencyDecimals': decimals,
        'checkoutUrl': checkoutUrl,
        'reservedUntil': reservedUntil?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'paidAt': paidAt?.toIso8601String(),
        'pickupCode': pickupCode,
        'pickupToken': pickupToken,
      };
}

class ShopOrdersPage {
  ShopOrdersPage({required this.items, this.nextCursor});
  final List<ShopOrder> items;
  final String? nextCursor;
}

/// Boutique : catalogue public, devis, commandes (paiement FineoPay) et « Mes achats ».
class ShopGateway {
  ShopGateway(this.api);
  final ApiClient api;

  Future<ShopList> list(String slug, {String? category, String q = '', int page = 1, int limit = 40}) async {
    final j = await api.get<Map<String, dynamic>>('/shop/organizations/$slug/products', query: {
      'category': category,
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'page': page,
      'limit': limit,
    });
    return ShopList(
      items: [for (final e in (j['items'] as List)) ShopCard.fromJson(e as Map<String, dynamic>)],
      total: ((j['total'] as num?) ?? 0).toInt(),
    );
  }

  Future<ShopProduct> product(String id) async => ShopProduct.fromJson(await api.get<Map<String, dynamic>>('/shop/products/$id'));

  Future<List<ShopCard>> forTeaching(String teachingId) async => _cards(await api.get<Map<String, dynamic>>('/shop/teachings/$teachingId/products'));

  Future<List<ShopCard>> forSeries(String seriesId) async => _cards(await api.get<Map<String, dynamic>>('/shop/series/$seriesId/products'));

  List<ShopCard> _cards(Map<String, dynamic> j) => [for (final e in (j['items'] as List? ?? const [])) ShopCard.fromJson(e as Map<String, dynamic>)];

  /// Devis (public). Peut échouer : l'appelant ne doit jamais bloquer dessus.
  Future<ShopQuote> quote({required String variantId, required String branchId, required int quantity, String? channel}) async =>
      ShopQuote.fromJson(await api.get<Map<String, dynamic>>('/shop/quote', query: {'variantId': variantId, 'branchId': branchId, 'quantity': quantity, 'channel': ?channel}));

  /// Crée la commande (stock réservé 30 minutes) ; la réponse contient `checkoutUrl`.
  Future<ShopOrder> createOrder({required String variantId, required String branchId, required int quantity, String? channel}) async =>
      ShopOrder.fromJson(await api.post<Map<String, dynamic>>('/shop/orders', {'variantId': variantId, 'branchId': branchId, 'quantity': quantity, 'channel': ?channel, 'client': 'app'}));

  /// État d'une commande ; [id] : identifiant de la commande ou du paiement (lien de retour).
  Future<ShopOrder> order(String id) async => ShopOrder.fromJson(await api.get<Map<String, dynamic>>('/shop/orders/$id'));

  Future<ShopOrdersPage> mine({int limit = 20, String? cursor}) async {
    final j = await api.get<Map<String, dynamic>>('/me/shop/orders', query: {'limit': limit, 'cursor': cursor});
    return ShopOrdersPage(
      items: [for (final e in (j['items'] as List)) ShopOrder.fromJson(e as Map<String, dynamic>)],
      nextCursor: j['nextCursor'] as String?,
    );
  }
}

final shopGatewayProvider = Provider((ref) => ShopGateway(ref.read(apiProvider)));

/// Requête de la grille d'une église : catégorie et recherche.
typedef ShopQuery = (String slug, String? category, String q);

final orgShopProvider = FutureProvider.family<ShopList, ShopQuery>((ref, query) {
  ref.watch(appLanguageProvider);
  return ref.read(shopGatewayProvider).list(query.$1, category: query.$2, q: query.$3);
});

/// Nombre de produits visibles d'une église (sans filtre) : l'onglet Boutique n'existe que s'il y en a.
final orgShopCountProvider = Provider.family<int, String>((ref, slug) => ref.watch(orgShopProvider((slug, null, ''))).value?.total ?? 0);

final shopProductProvider = FutureProvider.family<ShopProduct, String>((ref, id) {
  ref.watch(appLanguageProvider);
  return ref.read(shopGatewayProvider).product(id);
});

/// Produits liés à un enseignement ; vide (sans bruit) si l'API n'a rien ou échoue.
final teachingProductsProvider = FutureProvider.family<List<ShopCard>, String>((ref, teachingId) async {
  try {
    return await ref.read(shopGatewayProvider).forTeaching(teachingId);
  } catch (_) {
    return const <ShopCard>[];
  }
});

/// Dernières commandes de l'acheteur gardées sur le téléphone (par compte) : le code de retrait et
/// le QR restent affichables sans connexion. Mise à jour à chaque lecture de commande réussie.
class ShopOrdersCache extends Notifier<Map<String, ShopOrder>> {
  static const maxKept = 40;

  late String _key;

  static String keyFor(String? userId) => AccountData.key(AccountData.shopOrders, userId);

  @override
  Map<String, ShopOrder> build() {
    _key = keyFor(ref.watch(accountScopeProvider));
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return {};
    try {
      return {
        for (final e in (jsonDecode(raw) as List)) ShopOrder.fromJson(e as Map<String, dynamic>).id: ShopOrder.fromJson(e),
      };
    } catch (_) {
      return {};
    }
  }

  /// Commandes gardées, les plus récentes d'abord.
  List<ShopOrder> get all => (state.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  void save(Iterable<ShopOrder> orders) {
    final next = {...state, for (final o in orders) o.id: o};
    final kept = (next.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt))).take(maxKept);
    state = {for (final o in kept) o.id: o};
    ref.read(prefsProvider).setString(_key, jsonEncode([for (final o in state.values) o.toJson()]));
  }
}

final shopOrdersCacheProvider = NotifierProvider<ShopOrdersCache, Map<String, ShopOrder>>(ShopOrdersCache.new);

/// Message lisible d'une erreur d'API, sinon [fallback].
String shopErrorMessage(Object e, String fallback) => e is ApiException ? e.message : fallback;
