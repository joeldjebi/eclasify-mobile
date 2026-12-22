import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../storage/captured_file.dart';
import 'intercession_models.dart';
import 'offering_models.dart';
import 'prayer_models.dart';

/// Accès à l'API des intercesseurs (voir eclasify-back/docs/intercesseurs.md).
class IntercessionRepository {
  IntercessionRepository(this.api);
  final ApiClient api;

  List<Map<String, dynamic>> _items(Object? raw) =>
      [for (final e in (raw as List?) ?? const []) if (e is Map) Map<String, dynamic>.from(e)];

  /// Mon profil d'intercesseur ; null si je n'ai pas encore candidaté (404).
  Future<Intercessor?> profile() async {
    try {
      return Intercessor.fromJson(await api.get<Map<String, dynamic>>('/me/intercessor'));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<Intercessor> apply(IntercessorDraft draft) async =>
      Intercessor.fromJson(await api.post<Map<String, dynamic>>('/me/intercessor', draft.toJson()));

  /// Modifie la présentation (une candidature refusée corrigée repasse « en attente »).
  Future<Intercessor> update({required String bio}) async => Intercessor.fromJson(
      await api.patch<Map<String, dynamic>>('/me/intercessor', {'bio': bio.trim()}));

  Future<CursorPage<IntercessionSubject>> subjects({String? need, String? cursor, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/intercession/requests', query: {'need': need, 'cursor': cursor, 'limit': limit});
    return CursorPage(_items(data['items']).map(IntercessionSubject.fromJson).toList(), data['nextCursor'] as String?);
  }

  Future<IntercessionCommitment> commit(String requestId, CommitDraft draft) async => IntercessionCommitment.fromJson(
      await api.post<Map<String, dynamic>>('/intercession/requests/$requestId/commit', draft.toJson()));

  Future<List<IntercessionCommitment>> commitments() async {
    final data = await api.get<Map<String, dynamic>>('/intercession/commitments');
    return _items(data['items']).map(IntercessionCommitment.fromJson).toList();
  }

  Future<IntercessionCommitment> updateCommitment(String id, CommitDraft draft) async => IntercessionCommitment.fromJson(
      await api.patch<Map<String, dynamic>>('/intercession/commitments/$id', draft.toJson(patch: true)));

  Future<void> withdraw(String id) => api.delete<dynamic>('/intercession/commitments/$id');

  /// Pointe un créneau ([time] « HH:mm ») ; sans heure, l'API choisit le créneau du jour le plus récent.
  Future<IntercessionCommitment> checkIn(String id, {String? time}) async => IntercessionCommitment.fromJson(
      await api.post<Map<String, dynamic>>('/intercession/commitments/$id/check-in', {'time': ?time}));

  /// Annuaire public (page [page] à partir de 1).
  Future<({List<PublicIntercessor> items, int total})> directory({String? q, String sort = 'answered', int page = 1, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/intercessors', query: {'q': (q ?? '').trim().isEmpty ? null : q!.trim(), 'sort': sort, 'page': page, 'limit': limit});
    return (items: _items(data['items']).map(PublicIntercessor.fromJson).toList(), total: (data['total'] as num?)?.toInt() ?? 0);
  }

  Future<PublicIntercessorDetail> publicProfile(String id) async {
    final data = await api.get<Map<String, dynamic>>('/intercessors/$id');
    final t = data['testimonies'];
    return PublicIntercessorDetail(
      profile: PublicIntercessor.fromJson(data),
      testimonies: t is Map ? _items(t['items']).map(PublicTestimony.fromJson).toList() : const [],
      nextCursor: t is Map ? t['nextCursor'] as String? : null,
    );
  }

  /// Bloc « Prière » de l'accueil (public).
  Future<PrayerHighlights> highlights() async =>
      PrayerHighlights.fromJson(await api.get<Map<String, dynamic>>('/intercessors/highlights'));

  /// « Voir tout » des prières exaucées de l'accueil (public), du plus récent au plus ancien.
  Future<({List<HighlightTestimony> items, int total})> answeredTestimonies({int page = 1, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/prayer-testimonies', query: {'page': page, 'limit': limit});
    return (items: _items(data['items']).map(HighlightTestimony.fromJson).toList(), total: (data['total'] as num?)?.toInt() ?? 0);
  }

  Future<CursorPage<PublicTestimony>> publicTestimonies(String id, {String? cursor, int limit = 10}) async {
    final data = await api.get<Map<String, dynamic>>('/intercessors/$id/testimonies', query: {'cursor': cursor, 'limit': limit});
    return CursorPage(_items(data['items']).map(PublicTestimony.fromJson).toList(), data['nextCursor'] as String?);
  }

  // ── Offrandes (côté fidèle) ──

  Future<OfferingQuote> offeringQuote(String requestId, {required String intercessorId, required int amount, String? channel}) async =>
      OfferingQuote.fromJson(await api.get<Map<String, dynamic>>('/me/prayer-requests/$requestId/offering-quote',
          query: {'intercessorId': intercessorId, 'amount': amount, 'channel': channel}));

  Future<IntercessorOffering> createOffering(String requestId, OfferingRequest request) async =>
      IntercessorOffering.fromJson(await api.post<Map<String, dynamic>>('/me/prayer-requests/$requestId/offerings', request.toJson()));

  Future<IntercessorOffering> offering(String id) async => IntercessorOffering.fromJson(await api.get<Map<String, dynamic>>('/me/offerings/$id'));

  Future<CursorPage<IntercessorOffering>> myOfferings({String? cursor, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/me/offerings', query: {'cursor': cursor, 'limit': limit});
    return CursorPage(_items(data['items']).map(IntercessorOffering.fromJson).toList(), data['nextCursor'] as String?);
  }

  // ── Portefeuille, identité, retraits (côté intercesseur) ──

  Future<IntercessorWallet> wallet({String? cursor}) async =>
      IntercessorWallet.fromJson(await api.get<Map<String, dynamic>>('/me/intercessor/wallet', query: {'cursor': cursor, 'limit': 20}));

  Future<IntercessorKyc> kyc() async => IntercessorKyc.fromJson(await api.get<Map<String, dynamic>>('/me/intercessor/kyc'));

  /// Envoie l'identité et le selfie (JPEG, 5 Mo au plus) en multipart.
  Future<IntercessorKyc> submitKyc({required String fullName, String? idType, required String idNumber, required String selfiePath}) async {
    final res = await api.upload<Map<String, dynamic>>('/me/intercessor/kyc', selfiePath,
        contentType: 'image/jpeg',
        fileField: 'selfie',
        fields: {'fullName': fullName.trim(), if ((idType ?? '').trim().isNotEmpty) 'idType': idType!.trim(), 'idNumber': idNumber.trim()});
    // Envoyé : le selfie ne reste pas sur le téléphone
    await discardCapturedFile(selfiePath);
    return IntercessorKyc.fromJson(res);
  }

  Future<WithdrawalQuote> withdrawalQuote(int amount) async =>
      WithdrawalQuote.fromJson(await api.get<Map<String, dynamic>>('/me/intercessor/withdrawals/quote', query: {'amount': amount}));

  Future<WalletWithdrawal> requestWithdrawal({required int amount, required String phone, required String operator}) async => WalletWithdrawal.fromJson(
      await api.post<Map<String, dynamic>>('/me/intercessor/withdrawals', {'amount': amount, 'phone': phone, 'operator': operator}));

  Future<void> cancelWithdrawal(String id) => api.delete<dynamic>('/me/intercessor/withdrawals/$id');

  /// Signale un intercesseur qui prie pour ma demande.
  Future<void> report(String intercessorId, String reason) =>
      api.post<dynamic>('/intercessors/$intercessorId/report', {'reason': reason.trim()});
}

final intercessionRepositoryProvider = Provider<IntercessionRepository>((ref) => IntercessionRepository(ref.read(apiProvider)));
