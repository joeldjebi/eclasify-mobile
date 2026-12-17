import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/payments.dart';

/// Paiement des semences factice : réponses du contrat simulées, aucun appel réseau, jamais de vrai FineoPay.
class FakePaymentGateway extends PaymentGateway {
  FakePaymentGateway({this.statuses = const ['PENDING'], this.createError, List<SeedInfo> mineList = const [], this.quoteBearer = 'PAYER', this.quoteError, this.quoteProviderFeesByPayer = false})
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
  int statusCalls = 0;

  static SeedInfo seed(String status, {String id = 's1', int amount = 5000, int serviceFee = 0, String targetType = 'TEACHING', String? paymentUrl}) => SeedInfo(
        id: id,
        reference: 'ECL-AB12CD34-EF56GH78',
        status: status,
        amount: amount,
        serviceFee: serviceFee,
        total: amount + serviceFee,
        symbol: 'FCFA',
        createdAt: DateTime(2026, 12, 21, 10),
        paidAt: status == 'SUCCEEDED' ? DateTime(2026, 12, 21, 10, 1) : null,
        paymentUrl: paymentUrl ?? (status == 'PENDING' ? 'https://pay.fineopay.test/c/1' : null),
        targetType: targetType,
        targetId: 't-1',
        targetTitle: 'La grâce qui transforme',
        orgId: 'org-1',
        orgName: 'Église Source de Vie',
        branchName: 'Cocody',
        receiptNumber: status == 'SUCCEEDED' ? 'REC-202612-ABCD2345' : null,
      );

  @override
  Future<SeedQuote> quote({required String branchId, required int amount}) async {
    quotes.add(amount);
    if (quoteError != null) throw quoteError!;
    if (quoteProviderFeesByPayer) return SeedQuote(price: amount, serviceFee: 0, total: amount, net: amount, feeBearer: 'PAYER', providerFeesPaidByPayer: true);
    final fee = (amount * 0.05).ceil();
    final payer = quoteBearer == 'PAYER';
    return SeedQuote(price: amount, serviceFee: fee, total: payer ? amount + fee : amount, net: payer ? amount : amount - fee, feeBearer: quoteBearer);
  }

  @override
  Future<SeedInfo> create(SeedRequest request) async {
    created.add(request);
    if (createError != null) throw createError!;
    return seed('PENDING', amount: request.amount);
  }

  @override
  Future<SeedInfo> status(String id) async {
    final i = statusCalls < statuses.length ? statusCalls : statuses.length - 1;
    statusCalls++;
    return seed(statuses[i], id: id);
  }

  @override
  Future<List<SeedInfo>> mine({int limit = 50, DateTime? from, DateTime? to}) async => mine_;
}
