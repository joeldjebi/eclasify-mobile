import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'pay_channels.dart';

/// Demande de semence : un message OU un direct, un montant et un mot facultatif.
/// L'église bénéficiaire est déduite par l'API.
class SeedRequest {
  SeedRequest({this.teachingId, this.liveId, required this.amount, this.message, this.channel});
  final String? teachingId;
  final String? liveId;
  final int amount;
  final String? message;

  /// Moyen de paiement choisi (FineoPay PSP) ; absent avec FineoPay Lien
  final String? channel;

  /// Un enseignement « live-ID » désigne un direct (voir liveSeedTarget).
  factory SeedRequest.forTarget(String targetId, {required int amount, String? message, String? channel}) =>
      targetId.startsWith('live-')
          ? SeedRequest(liveId: targetId.substring(5), amount: amount, message: message, channel: channel)
          : SeedRequest(teachingId: targetId, amount: amount, message: message, channel: channel);

  Map<String, dynamic> toJson() => {
        if (teachingId != null) 'teachingId': teachingId,
        if (liveId != null) 'liveId': liveId,
        'amount': amount,
        if (message != null && message!.isNotEmpty) 'message': message,
        'channel': ?channel,
        'client': 'app',
      };
}

/// Devis des frais de service (`GET /seeds/quote`, public) : prix choisi, frais, total à payer et qui supporte les frais.
class SeedQuote {
  SeedQuote({required this.price, required this.serviceFee, required this.total, required this.net, required this.feeBearer, this.symbol = 'FCFA', this.providerFeesPaidByPayer = false, this.provider, this.channel, this.channels = const []});
  final int price;
  final int serviceFee;

  /// Montant réellement payé par le fidèle (= prix si l'église supporte les frais)
  final int total;
  final int net;

  /// PAYER (le fidèle paie les frais) ou ORGANIZATION (l'église les supporte)
  final String feeBearer;
  final String symbol;

  /// true : le fidèle paie les frais de l'opérateur sur la page de paiement, aucun frais de service (champ absent : false)
  final bool providerFeesPaidByPayer;

  /// FINEOPAY_LINK ou FINEOPAY_PSP (absent d'une API plus ancienne : comme Lien)
  final String? provider;
  final String? channel;
  final List<PayChannel> channels;

  /// Le fidèle choisit son moyen de paiement dans l'app
  bool get isPsp => provider == providerFineoPsp && channels.isNotEmpty;

  bool get payerPaysFee => !providerFeesPaidByPayer && feeBearer == 'PAYER' && serviceFee > 0;
  bool get churchPaysFee => !providerFeesPaidByPayer && feeBearer == 'ORGANIZATION';

  factory SeedQuote.fromJson(Map<String, dynamic> j) => SeedQuote(
        price: (j['price'] as num).round(),
        serviceFee: ((j['serviceFee'] as num?) ?? 0).round(),
        total: (j['total'] as num).round(),
        net: ((j['net'] as num?) ?? j['price'] as num).round(),
        feeBearer: (j['feeBearer'] as String?) ?? 'PAYER',
        symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
        providerFeesPaidByPayer: j['providerFeesPaidByPayer'] == true,
        provider: j['provider'] as String?,
        channel: j['channel'] as String?,
        channels: parseChannels(j['channels']),
      );
}

/// Semence telle que l'API la renvoie (`POST /seeds`, `GET /seeds/:id`, `GET /me/seeds`).
class SeedInfo {
  SeedInfo({
    required this.id,
    required this.reference,
    required this.status,
    required this.amount,
    this.serviceFee = 0,
    this.total,
    required this.symbol,
    required this.createdAt,
    this.paidAt,
    this.paymentUrl,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.orgId,
    required this.orgName,
    this.branchName,
    this.receiptNumber,
    this.provider,
    this.channel,
    this.validationData = const [],
  });

  final String id;
  final String reference;

  /// INITIATED, PENDING, SUCCEEDED, FAILED, EXPIRED ou REFUNDED
  final String status;

  /// Le PRIX de la semence (hors frais de service)
  final int amount;

  /// Frais de service payés en plus par le fidèle (0 pour un ancien paiement ou si l'église les supporte)
  final int serviceFee;

  /// Montant réellement payé ; absent d'une API plus ancienne (alors : le prix)
  final int? total;
  final String symbol;
  final DateTime createdAt;
  final DateTime? paidAt;
  final String? paymentUrl;

  /// TEACHING, LIVE ou ORGANIZATION
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String orgId;
  final String orgName;
  final String? branchName;
  final String? receiptNumber;
  final String? provider;
  final String? channel;

  /// Instructions de paiement (FineoPay PSP, sans page de paiement) : code USSD, « validez sur votre téléphone »…
  final List<ValidationItem> validationData;

  /// Total payé par le fidèle.
  int get paid => total ?? amount;

  bool get isPending => status == 'PENDING' || status == 'INITIATED';
  bool get isSuccess => status == 'SUCCEEDED';
  bool get isFailure => !isPending && !isSuccess;

  /// Identifiant à renvoyer à l'écran de semence pour réessayer (« live-ID » pour un direct).
  String get retryTargetId => targetType == 'LIVE' ? 'live-$targetId' : targetId;

  factory SeedInfo.fromJson(Map<String, dynamic> j) {
    final target = j['target'] as Map<String, dynamic>;
    final org = j['organization'] as Map<String, dynamic>;
    final receipt = j['receipt'] as Map<String, dynamic>?;
    return SeedInfo(
      id: j['id'] as String,
      reference: j['reference'] as String,
      status: j['status'] as String,
      amount: ((j['price'] ?? j['amount']) as num).round(),
      serviceFee: ((j['serviceFee'] as num?) ?? 0).round(),
      total: (j['total'] as num?)?.round(),
      symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      createdAt: DateTime.parse(j['createdAt'] as String),
      paidAt: j['paidAt'] == null ? null : DateTime.parse(j['paidAt'] as String),
      paymentUrl: j['paymentUrl'] as String?,
      targetType: target['type'] as String,
      targetId: target['id'] as String,
      targetTitle: target['title'] as String,
      orgId: org['id'] as String,
      orgName: org['name'] as String,
      branchName: (j['branch'] as Map<String, dynamic>?)?['name'] as String?,
      receiptNumber: receipt?['number'] as String?,
      provider: j['provider'] as String?,
      channel: j['channel'] as String?,
      validationData: parseValidation(j['validationData']),
    );
  }
}

/// Paiement des semences par FineoPay.
///
/// Sur iOS, la règle 3.2.1(vi) d'Apple impose que le don se fasse hors de l'app : l'API renvoie
/// l'adresse de la page de paiement, que l'app ouvre dans le navigateur intégré (Safari) ; la
/// carte et le mobile money se choisissent là-bas. Aucune donnée de paiement ne passe par l'app.
class PaymentGateway {
  PaymentGateway(this.api);
  final ApiClient api;

  /// Crée la semence côté API ; la réponse contient `paymentUrl`.
  Future<SeedInfo> create(SeedRequest request) async =>
      SeedInfo.fromJson(await api.post<Map<String, dynamic>>('/seeds', request.toJson()));

  /// Devis des frais de service pour un prix donné (public). Peut échouer : l'appelant ne doit jamais bloquer dessus.
  Future<SeedQuote> quote({required String branchId, required int amount, String? channel}) async => SeedQuote.fromJson(
      await api.get<Map<String, dynamic>>('/seeds/quote', query: {'branchId': branchId, 'amount': amount, 'type': 'SEED', 'channel': ?channel}));

  /// Statut d'une semence (à interroger après le retour du paiement).
  Future<SeedInfo> status(String id) async => SeedInfo.fromJson(await api.get<Map<String, dynamic>>('/seeds/$id'));

  /// « Mes semences » : les plus récentes d'abord. [from] (inclus) et [to] (exclu) limitent à une
  /// période (le serveur filtre ; toutes les pages de la période sont lues pour un total exact).
  Future<List<SeedInfo>> mine({int limit = 50, DateTime? from, DateTime? to}) async {
    final out = <SeedInfo>[];
    String? cursor;
    for (var page = 0; page < 20; page++) {
      final j = await api.get<Map<String, dynamic>>('/me/seeds', query: {
        'limit': limit,
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'cursor': ?cursor,
      });
      out.addAll((j['items'] as List).map((e) => SeedInfo.fromJson(e as Map<String, dynamic>)));
      cursor = j['nextCursor'] as String?;
      if (cursor == null || (from == null && to == null)) break;
    }
    return out;
  }
}

final paymentGatewayProvider = Provider((ref) => PaymentGateway(ref.read(apiProvider)));
