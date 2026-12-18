import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/pay_channels.dart';
import 'package:eclesify/core/api/payments.dart';

/// Paiement des semences factice : réponses du contrat simulées, aucun appel réseau, jamais de vrai FineoPay.
class FakePaymentGateway extends PaymentGateway {
  FakePaymentGateway({this.statuses = const ['PENDING'], this.createError, List<SeedInfo> mineList = const [], this.quoteBearer = 'PAYER', this.quoteError, this.quoteProviderFeesByPayer = false, this.psp = false, this.channelsList = defaultChannels, this.pspNoUrl = false, this.validation = const [], this.badChannel})
      : mine_ = mineList,
        super(ApiClient(TokenStore()));

  /// Statuts renvoyés, dans l'ordre, à chaque interrogation (le dernier se répète).
  final List<String> statuses;
  final Object? createError;
  final List<SeedInfo> mine_;
  final created = <SeedRequest>[];

  /// Devis simulé : 5 % arrondi au franc supérieur ; [quoteBearer] PAYER ou ORGANIZATION ; [quoteError] le fait échouer.
  final String quoteBearer;
  final Object? quoteError;

  /// true : devis du compte où le fidèle paie les frais FineoPay (aucun frais de service, total = prix).
  final bool quoteProviderFeesByPayer;
  final quotes = <int>[];

  /// FineoPay PSP simulé : le devis renvoie `provider` + `channels` ; les frais dépendent du type du canal (carte : 8 %, Mobile Money : 5 %).
  final bool psp;
  final List<PayChannel> channelsList;

  /// PSP : la création ne renvoie pas d'URL mais [validation] (instructions)
  final bool pspNoUrl;
  final List<ValidationItem> validation;

  /// Canal que le devis refuse (400, « canal inconnu »)
  final String? badChannel;
  final quoteChannels = <String?>[];
  static const defaultChannels = [
    PayChannel(code: 'orange_ci', name: 'Orange Money', type: 'mobile_money'),
    PayChannel(code: 'mtn_ci', name: 'MTN MoMo', type: 'mobile_money'),
    PayChannel(code: 'card', name: 'Carte bancaire', type: 'card'),
  ];
  int statusCalls = 0;

  static SeedInfo seed(String status, {String id = 's1', int amount = 5000, int serviceFee = 0, String targetType = 'TEACHING', String? paymentUrl, bool noUrl = false, String? provider, String? channel, List<ValidationItem> validationData = const []}) => SeedInfo(
        id: id,
        reference: 'ECL-AB12CD34-EF56GH78',
        status: status,
        amount: amount,
        serviceFee: serviceFee,
        total: amount + serviceFee,
        symbol: 'FCFA',
        createdAt: DateTime(2026, 12, 21, 10),
        paidAt: status == 'SUCCEEDED' ? DateTime(2026, 12, 21, 10, 1) : null,
        paymentUrl: noUrl ? null : paymentUrl ?? (status == 'PENDING' ? 'https://pay.fineopay.test/c/1' : null),
        targetType: targetType,
        targetId: 't-1',
        targetTitle: 'La grâce qui transforme',
        orgId: 'org-1',
        orgName: 'Église Source de Vie',
        branchName: 'Cocody',
        receiptNumber: status == 'SUCCEEDED' ? 'REC-202612-ABCD2345' : null,
        provider: provider,
        channel: channel,
        validationData: validationData,
      );

  @override
  Future<SeedQuote> quote({required String branchId, required int amount, String? channel}) async {
    quotes.add(amount);
    quoteChannels.add(channel);
    if (quoteError != null) throw quoteError!;
    if (quoteProviderFeesByPayer) return SeedQuote(price: amount, serviceFee: 0, total: amount, net: amount, feeBearer: 'PAYER', providerFeesPaidByPayer: true);
    if (psp) {
      if (channel != null && channel == badChannel) throw ApiException('Moyen de paiement inconnu.', 400);
      final card = channelsList.where((c) => c.code == channel).any((c) => c.isCard);
      final f = (amount * (card ? 0.08 : 0.05)).ceil();
      return SeedQuote(price: amount, serviceFee: f, total: amount + f, net: amount, feeBearer: 'PAYER', provider: providerFineoPsp, channel: channel, channels: channelsList);
    }
    final fee = (amount * 0.05).ceil();
    final payer = quoteBearer == 'PAYER';
    return SeedQuote(price: amount, serviceFee: fee, total: payer ? amount + fee : amount, net: payer ? amount : amount - fee, feeBearer: quoteBearer);
  }

  @override
  Future<SeedInfo> create(SeedRequest request) async {
    created.add(request);
    if (createError != null) throw createError!;
    if (psp) {
      return seed('PENDING', amount: request.amount, provider: providerFineoPsp, channel: request.channel, noUrl: pspNoUrl, validationData: validation);
    }
    return seed('PENDING', amount: request.amount);
  }

  @override
  Future<SeedInfo> status(String id) async {
    final i = statusCalls < statuses.length ? statusCalls : statuses.length - 1;
    statusCalls++;
    return seed(statuses[i], id: id, provider: psp ? providerFineoPsp : null, noUrl: psp && pspNoUrl);
  }

  @override
  Future<List<SeedInfo>> mine({int limit = 50, DateTime? from, DateTime? to}) async => mine_;
}
