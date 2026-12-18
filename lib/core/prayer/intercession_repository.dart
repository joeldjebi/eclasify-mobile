import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'intercession_models.dart';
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
  Future<Intercessor> update({required String bio, String? photoUrl}) async => Intercessor.fromJson(
      await api.patch<Map<String, dynamic>>('/me/intercessor', {'bio': bio.trim(), 'photoUrl': (photoUrl ?? '').trim().isEmpty ? null : photoUrl!.trim()}));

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

  /// Signale un intercesseur qui prie pour ma demande.
  Future<void> report(String intercessorId, String reason) =>
      api.post<dynamic>('/intercessors/$intercessorId/report', {'reason': reason.trim()});
}

final intercessionRepositoryProvider = Provider<IntercessionRepository>((ref) => IntercessionRepository(ref.read(apiProvider)));
