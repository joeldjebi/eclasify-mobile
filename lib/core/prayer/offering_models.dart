// Offrandes directes aux intercesseurs, portefeuille, vérification d'identité et retraits
// (eclasify-back/docs/intercesseurs.md, « Étape 3 »).
//
// L'offrande est un remerciement libre : jamais une condition de la prière. Frais de service payés
// par le fidèle ; l'intercesseur reçoit le montant choisi en entier.

import '../api/pay_channels.dart';
import '../api/payments.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => (v as num?)?.round() ?? 0;

const offeringMessageMax = 280;

/// Devis d'une offrande (`GET /me/prayer-requests/:id/offering-quote`).
class OfferingQuote {
  const OfferingQuote({required this.quote, this.minAmount = 0, this.maxAmount = 0});
  final SeedQuote quote;
  final int minAmount;
  final int maxAmount;

  factory OfferingQuote.fromJson(Map<String, dynamic> j) => OfferingQuote(quote: SeedQuote.fromJson(j), minAmount: _int(j['minAmount']), maxAmount: _int(j['maxAmount']));
}

class OfferingIntercessor {
  const OfferingIntercessor({required this.id, this.displayName = '', this.photoUrl});
  final String id;
  final String displayName;
  final String? photoUrl;
}

/// Une offrande du fidèle (`POST /me/prayer-requests/:id/offerings`, `GET /me/offerings`).
class IntercessorOffering {
  const IntercessorOffering({
    required this.id,
    this.reference = '',
    this.status = 'PENDING',
    this.amount = 0,
    this.serviceFee = 0,
    this.total,
    this.symbol = 'FCFA',
    this.message,
    this.anonymous = false,
    this.createdAt,
    this.paidAt,
    this.paymentUrl,
    this.validationData = const [],
    this.intercessor = const OfferingIntercessor(id: ''),
    this.prayerRequestId,
  });
  final String id;
  final String reference;

  /// INITIATED, PENDING, SUCCEEDED, FAILED, EXPIRED ou REFUNDED
  final String status;
  final int amount;
  final int serviceFee;
  final int? total;
  final String symbol;
  final String? message;
  final bool anonymous;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final String? paymentUrl;
  final List<ValidationItem> validationData;
  final OfferingIntercessor intercessor;
  final String? prayerRequestId;

  int get paid => total ?? amount;
  bool get isPending => status == 'PENDING' || status == 'INITIATED';
  bool get isSuccess => status == 'SUCCEEDED';

  factory IntercessorOffering.fromJson(Map<String, dynamic> j) {
    final i = j['intercessor'];
    return IntercessorOffering(
      id: (j['id'] as String?) ?? '',
      reference: (j['reference'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'PENDING',
      amount: _int(j['amount']),
      serviceFee: _int(j['serviceFee']),
      total: (j['total'] as num?)?.round(),
      symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      message: j['message'] as String?,
      anonymous: j['anonymous'] == true,
      createdAt: _date(j['createdAt']),
      paidAt: _date(j['paidAt']),
      paymentUrl: j['paymentUrl'] as String?,
      validationData: parseValidation(j['validationData']),
      intercessor: i is Map
          ? OfferingIntercessor(id: (i['id'] as String?) ?? '', displayName: (i['displayName'] as String?) ?? '', photoUrl: i['photoUrl'] as String?)
          : const OfferingIntercessor(id: ''),
      prayerRequestId: j['prayerRequestId'] as String?,
    );
  }
}

/// Corps de `POST /me/prayer-requests/:id/offerings`.
class OfferingRequest {
  const OfferingRequest({required this.intercessorId, required this.amount, this.message, this.anonymous = false, this.channel});
  final String intercessorId;
  final int amount;
  final String? message;
  final bool anonymous;
  final String? channel;

  Map<String, dynamic> toJson() => {
        'intercessorId': intercessorId,
        'amount': amount,
        if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
        'anonymous': anonymous,
        'channel': ?channel,
        'client': 'app',
      };
}

// ── Portefeuille ──

class WalletOffering {
  const WalletOffering({required this.id, this.amount = 0, this.date, this.from = '', this.message, this.needLabel, this.removed = false});
  final String id;
  final int amount;
  final DateTime? date;
  final String from;
  final String? message;
  final String? needLabel;
  final bool removed;

  factory WalletOffering.fromJson(Map<String, dynamic> j) {
    final s = j['subject'];
    final need = s is Map ? s['need'] : null;
    return WalletOffering(
      id: (j['id'] as String?) ?? '',
      amount: _int(j['amount']),
      date: _date(j['date']),
      from: (j['from'] as String?) ?? '',
      message: j['message'] as String?,
      needLabel: need is Map ? need['label'] as String? : null,
      removed: s is Map && s['removed'] == true,
    );
  }
}

class WalletWithdrawal {
  const WalletWithdrawal({required this.id, this.status = 'REQUESTED', this.amount = 0, this.feeAmount = 0, this.netAmount = 0, this.operator = '', this.destination = '', this.reason, this.createdAt, this.paidAt});
  final String id;

  /// REQUESTED, APPROVED, PAID, REJECTED, FAILED, CANCELLED…
  final String status;
  final int amount;
  final int feeAmount;
  final int netAmount;
  final String operator;
  final String destination;
  final String? reason;
  final DateTime? createdAt;
  final DateTime? paidAt;

  bool get canCancel => status == 'REQUESTED';

  factory WalletWithdrawal.fromJson(Map<String, dynamic> j) => WalletWithdrawal(
        id: (j['id'] as String?) ?? '',
        status: (j['status'] as String?) ?? 'REQUESTED',
        amount: _int(j['amount']),
        feeAmount: _int(j['feeAmount']),
        netAmount: _int(j['netAmount']),
        operator: (j['operator'] as String?) ?? '',
        destination: (j['destination'] as String?) ?? '',
        reason: j['reason'] as String?,
        createdAt: _date(j['createdAt']),
        paidAt: _date(j['paidAt']),
      );
}

class IntercessorWallet {
  const IntercessorWallet({
    this.symbol = 'FCFA',
    this.balance = 0,
    this.available = 0,
    this.pending = 0,
    this.totalReceived = 0,
    this.minWithdrawal = 0,
    this.withdrawalFeeRate = 0,
    this.kycStatus,
    this.kycNote,
    this.canWithdraw = false,
    this.withdrawBlock,
    this.hasActiveWithdrawal = false,
    this.offerings = const [],
    this.nextCursor,
    this.withdrawals = const [],
  });
  final String symbol;
  final int balance;
  final int available;
  final int pending;
  final int totalReceived;
  final int minWithdrawal;
  final double withdrawalFeeRate;
  final String? kycStatus;
  final String? kycNote;
  final bool canWithdraw;

  /// NOT_VERIFIED, KYC_REQUIRED, KYC_PENDING ou KYC_REJECTED quand le retrait est impossible.
  final String? withdrawBlock;
  final bool hasActiveWithdrawal;
  final List<WalletOffering> offerings;
  final String? nextCursor;
  final List<WalletWithdrawal> withdrawals;

  factory IntercessorWallet.fromJson(Map<String, dynamic> j) {
    final o = j['offerings'];
    return IntercessorWallet(
      symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      balance: _int(j['balance']),
      available: _int(j['available']),
      pending: _int(j['pending']),
      totalReceived: _int(j['totalReceived']),
      minWithdrawal: _int(j['minWithdrawalAmount']),
      withdrawalFeeRate: (j['withdrawalFeeRate'] as num?)?.toDouble() ?? 0,
      kycStatus: j['kycStatus'] as String?,
      kycNote: j['kycNote'] as String?,
      canWithdraw: j['canWithdraw'] == true,
      withdrawBlock: j['withdrawBlock'] as String?,
      hasActiveWithdrawal: j['hasActiveWithdrawal'] == true,
      offerings: o is Map ? [for (final e in (o['items'] as List? ?? const [])) if (e is Map) WalletOffering.fromJson(Map<String, dynamic>.from(e))] : const [],
      nextCursor: o is Map ? o['nextCursor'] as String? : null,
      withdrawals: [for (final e in (j['withdrawals'] as List? ?? const [])) if (e is Map) WalletWithdrawal.fromJson(Map<String, dynamic>.from(e))],
    );
  }
}

class WithdrawalQuote {
  const WithdrawalQuote({this.amount = 0, this.feeRate = 0, this.fee = 0, this.net = 0, this.available = 0, this.minAmount = 0, this.withdrawBlock, this.symbol = 'FCFA'});
  final int amount;
  final double feeRate;
  final int fee;
  final int net;
  final int available;
  final int minAmount;
  final String? withdrawBlock;
  final String symbol;

  factory WithdrawalQuote.fromJson(Map<String, dynamic> j) => WithdrawalQuote(
        amount: _int(j['amount']),
        feeRate: (j['feeRate'] as num?)?.toDouble() ?? 0,
        fee: _int(j['fee']),
        net: _int(j['net']),
        available: _int(j['available']),
        minAmount: _int(j['minWithdrawalAmount']),
        withdrawBlock: j['withdrawBlock'] as String?,
        symbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      );
}

/// Vérification d'identité : le numéro de pièce est renvoyé masqué, jamais le selfie.
class IntercessorKyc {
  const IntercessorKyc({this.status, this.fullName = '', this.idType, this.idNumber = '', this.hasSelfie = false, this.note});
  final String? status;
  final String fullName;
  final String? idType;
  final String idNumber;
  final bool hasSelfie;
  final String? note;

  bool get verified => status == 'VERIFIED';
  bool get pending => status == 'PENDING';
  bool get rejected => status == 'REJECTED';

  factory IntercessorKyc.fromJson(Map<String, dynamic> j) => IntercessorKyc(
        status: j['status'] as String?,
        fullName: (j['fullName'] as String?) ?? '',
        idType: j['idType'] as String?,
        idNumber: (j['idNumber'] as String?) ?? '',
        hasSelfie: j['hasSelfie'] == true,
        note: j['note'] as String?,
      );
}
