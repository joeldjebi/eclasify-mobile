import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/pay_channels.dart';
import 'package:eclesify/core/api/shop.dart';

/// Boutique factice : réponses du contrat simulées, aucun appel réseau, jamais de vrai FineoPay.
class FakeShopGateway extends ShopGateway {
  FakeShopGateway({
    List<ShopCard>? cards,
    ShopProduct? product,
    this.statuses = const ['PENDING_PAYMENT'],
    this.orderError,
    this.createError,
    this.quoteProviderFees = false,
    this.linked = const [],
    List<ShopOrder>? mineOrders,
    this.pageSize = 20,
    this.psp = false,
    this.channelsList = defaultChannels,
    this.pspNoUrl = false,
    this.validation = const [],
  })  : cards = cards ?? [card('p1', 'Le livre de la grâce', 'BOOK'), card('p2', 'Bible d’étude', 'BIBLE'), card('p3', 'T-shirt Eclesify', 'CLOTHING', available: false)],
        sample = product ?? sampleProduct(),
        mineOrders = mineOrders ?? [],
        super(ApiClient(TokenStore()));

  final List<ShopCard> cards;
  final ShopProduct sample;

  /// États renvoyés, dans l'ordre, à chaque lecture d'une commande (le dernier se répète).
  final List<String> statuses;
  final Object? orderError;
  final Object? createError;
  final bool quoteProviderFees;
  final List<ShopCard> linked;
  final List<ShopOrder> mineOrders;
  final int pageSize;

  /// FineoPay PSP simulé : le devis renvoie `provider` + `channels` ; frais selon le type du canal (carte 8 %, Mobile Money 5 %).
  final bool psp;
  final List<PayChannel> channelsList;

  /// PSP : la création ne renvoie pas d'URL mais [validation] (instructions)
  final bool pspNoUrl;
  final List<ValidationItem> validation;
  final quoteChannels = <String?>[];
  static const defaultChannels = [
    PayChannel(code: 'orange_ci', name: 'Orange Money', type: 'mobile_money'),
    PayChannel(code: 'mtn_ci', name: 'MTN MoMo', type: 'mobile_money'),
    PayChannel(code: 'card', name: 'Carte bancaire', type: 'card'),
  ];

  final created = <({String variantId, String branchId, int quantity})>[];
  final createdChannels = <String?>[];
  final quotes = <({String variantId, String branchId, int quantity})>[];
  final listCalls = <({String? category, String q})>[];
  final orderIds = <String>[];
  int orderCalls = 0;
  int teachingCalls = 0;
  final mineCursors = <String?>[];

  static ShopCard card(String id, String title, String category, {bool available = true, num min = 5000, num max = 5000}) => ShopCard(
        id: id,
        title: title,
        category: category,
        priceMin: min,
        priceMax: max,
        available: available,
        orgId: 'org-1',
        orgName: 'Église Source de Vie',
        orgSlug: 'vie',
      );

  static ShopProduct sampleProduct() => ShopProduct(
        card: card('p1', 'Le livre de la grâce', 'BOOK', min: 5000, max: 8000),
        description: 'Un livre pour grandir dans la grâce, avec des études pour chaque semaine.',
        maxPerOrder: 5,
        variants: [ShopVariant(id: 'v1', name: 'Broché', price: 5000), ShopVariant(id: 'v2', name: 'Relié', price: 8000)],
        branches: [
          ShopBranch(id: 'b1', name: 'Cocody', city: 'Abidjan', address: 'Rue des Jardins', stock: {'v1': 12, 'v2': 2}),
          ShopBranch(id: 'b2', name: 'Yopougon', city: 'Abidjan', stock: {'v1': 3}),
        ],
        teachings: [ShopLink(id: 't-1', title: 'La grâce qui transforme')],
        series: [ShopLink(id: 's-1', title: 'Les fondements de la foi')],
      );

  static ShopOrder sampleOrder(String status, {String id = 'o1', int total = 5250, String number = 'CMD-0042', DateTime? at, bool noUrl = false, List<ValidationItem> validation = const []}) => ShopOrder(
        id: id,
        number: number,
        status: status,
        orgName: 'Église Source de Vie',
        orgSlug: 'vie',
        branchName: 'Cocody',
        branchPlace: 'Abidjan · Rue des Jardins',
        items: [ShopOrderItem(productId: 'p1', productTitle: 'Le livre de la grâce', variantName: 'Broché', unitPrice: 5000, quantity: 1, lineTotal: 5000)],
        total: total,
        serviceFee: 250,
        createdAt: at ?? DateTime(2026, 12, 21, 10),
        paidAt: status == 'PAID' || status == 'READY' || status == 'PICKED_UP' ? DateTime(2026, 12, 21, 10, 1) : null,
        checkoutUrl: status == 'PENDING_PAYMENT' && !noUrl ? 'https://pay.fineopay.test/c/9' : null,
        validationData: validation,
        reservedUntil: status == 'PENDING_PAYMENT' ? DateTime(2026, 12, 21, 10, 30) : null,
        pickupCode: status == 'PAID' || status == 'READY' ? 'K7M4Q9' : null,
        pickupToken: status == 'PAID' || status == 'READY' ? 'o1.sig9f2c' : null,
      );

  @override
  Future<ShopList> list(String slug, {String? category, String q = '', int page = 1, int limit = 40}) async {
    listCalls.add((category: category, q: q));
    final items = [
      for (final c in cards)
        if ((category == null || c.category == category) && (q.isEmpty || c.title.toLowerCase().contains(q.toLowerCase()))) c,
    ];
    return ShopList(items: items, total: items.length);
  }

  @override
  Future<ShopProduct> product(String id) async => sample;

  @override
  Future<List<ShopCard>> forTeaching(String teachingId) async {
    teachingCalls++;
    return linked;
  }

  @override
  Future<ShopQuote> quote({required String variantId, required String branchId, required int quantity, String? channel}) async {
    quoteChannels.add(channel);
    quotes.add((variantId: variantId, branchId: branchId, quantity: quantity));
    final unit = variantId == 'v2' ? 8000 : 5000;
    if (psp) {
      final card = channelsList.where((c) => c.code == channel).any((c) => c.isCard);
      final f = (unit * quantity * (card ? 0.08 : 0.05)).ceil();
      return ShopQuote(quantity: quantity, unitPrice: unit, subtotal: unit * quantity, serviceFee: f, total: unit * quantity + f, provider: providerFineoPsp, channel: channel, channels: channelsList);
    }
    if (quoteProviderFees) {
      return ShopQuote(quantity: quantity, unitPrice: unit, subtotal: unit * quantity, serviceFee: 0, total: unit * quantity, providerFeesPaidByPayer: true);
    }
    final fee = (unit * quantity * 0.05).ceil();
    return ShopQuote(quantity: quantity, unitPrice: unit, subtotal: unit * quantity, serviceFee: fee, total: unit * quantity + fee);
  }

  @override
  Future<ShopOrder> createOrder({required String variantId, required String branchId, required int quantity, String? channel}) async {
    created.add((variantId: variantId, branchId: branchId, quantity: quantity));
    createdChannels.add(channel);
    if (createError != null) throw createError!;
    return sampleOrder('PENDING_PAYMENT', noUrl: psp && pspNoUrl, validation: psp ? validation : const []);
  }

  @override
  Future<ShopOrder> order(String id) async {
    orderIds.add(id);
    if (orderError != null) throw orderError!;
    final i = orderCalls < statuses.length ? orderCalls : statuses.length - 1;
    orderCalls++;
    return sampleOrder(statuses[i], noUrl: psp && pspNoUrl);
  }

  @override
  Future<ShopOrdersPage> mine({int limit = 20, String? cursor}) async {
    mineCursors.add(cursor);
    if (orderError != null) throw orderError!;
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, mineOrders.length);
    return ShopOrdersPage(items: mineOrders.sublist(start, end), nextCursor: end < mineOrders.length ? '$end' : null);
  }
}
