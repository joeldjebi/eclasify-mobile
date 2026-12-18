import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/impact.dart' show Need;
import 'intercession_models.dart';
import 'prayer_models.dart';

/// Accès à l'API des demandes de prière et du mur (voir eclasify-back/docs/prayer-api.md).
class PrayerRepository {
  PrayerRepository(this.api);
  final ApiClient api;

  List<Map<String, dynamic>> _items(Object? raw) =>
      [for (final e in (raw as List?) ?? const []) if (e is Map) Map<String, dynamic>.from(e)];

  Future<List<PrayerChurch>> churches() async {
    final data = await api.get<Map<String, dynamic>>('/me/prayer-requests/churches');
    return _items(data['items']).map(PrayerChurch.fromJson).toList();
  }

  /// Sujets proposés (tous les besoins actifs, même sans message).
  Future<List<PrayerNeed>> needs() async {
    final data = await api.get<Map<String, dynamic>>('/catalog/needs');
    return [
      for (final j in _items(data['items']).map(Need.fromJson))
        if (j.slug.isNotEmpty && j.label.isNotEmpty) PrayerNeed(slug: j.slug, label: j.tabLabel),
    ];
  }

  Future<PrayerSubmitResult> submit(PrayerDraft draft) async =>
      PrayerSubmitResult.fromJson(await api.post<Map<String, dynamic>>('/me/prayer-requests', draft.toJson()));

  Future<CursorPage<PrayerRequest>> mine({String? cursor, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/me/prayer-requests', query: {'cursor': cursor, 'limit': limit});
    return CursorPage(_items(data['items']).map(PrayerRequest.fromJson).toList(), data['nextCursor'] as String?);
  }

  Future<PrayerRequest> one(String id) async => PrayerRequest.fromJson(await api.get<Map<String, dynamic>>('/me/prayer-requests/$id'));

  /// Marque la demande exaucée, avec un témoignage facultatif.
  Future<PrayerRequest> markAnswered(String id, {TestimonyDraft? testimony}) async => PrayerRequest.fromJson(
      await api.post<Map<String, dynamic>>('/me/prayer-requests/$id/answered', testimony == null ? null : {'testimony': testimony.toJson()}));

  /// Historique des prières des intercesseurs, du plus récent au plus ancien (page suivante : [before] = `nextBefore`).
  Future<PrayerLogPage> prayerLog(String id, {String? before, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/me/prayer-requests/$id/prayer-log', query: {'before': before, 'limit': limit});
    return PrayerLogPage(_items(data['items']).map(PrayerLogEntry.fromJson).toList(), data['nextBefore'] as String?);
  }

  Future<PrayerRequest> setNotifyOnPrayer(String id, bool value) async =>
      PrayerRequest.fromJson(await api.patch<Map<String, dynamic>>('/me/prayer-requests/$id/notifications', {'notifyOnPrayer': value}));

  Future<void> createTestimony(String id, TestimonyDraft draft) =>
      api.post<dynamic>('/me/prayer-requests/$id/testimony', draft.toJson());

  Future<void> updateTestimony(String id, TestimonyDraft draft) =>
      api.patch<dynamic>('/me/prayer-requests/$id/testimony', draft.toJson(patch: true));

  Future<void> deleteTestimony(String id) => api.delete<dynamic>('/me/prayer-requests/$id/testimony');

  Future<PrayerRequest> close(String id) async =>
      PrayerRequest.fromJson(await api.post<Map<String, dynamic>>('/me/prayer-requests/$id/close'));

  /// Supprime une demande ; renvoie la date jusqu'à laquelle l'envoi est bloqué (sanction), s'il y en a une.
  /// Des intercesseurs engagés : 409 INTERCESSORS_ACTIVE tant que [confirm] n'est pas vrai.
  Future<DateTime?> delete(String id, {bool confirm = false}) async {
    final data = await api.delete<dynamic>('/me/prayer-requests/$id${confirm ? '?confirm=true' : ''}');
    return data is Map ? DateTime.tryParse('${data['blockedUntil'] ?? ''}')?.toLocal() : null;
  }

  /// Fin de la sanction qui bloque l'envoi de demandes (null : aucune).
  Future<DateTime?> blockedUntil() async {
    final data = await api.get<Map<String, dynamic>>('/me/prayer-requests/eligibility');
    return DateTime.tryParse('${data['blockedUntil'] ?? ''}')?.toLocal();
  }

  /// [scope] `intercessors` : seulement les demandes confiées aux intercesseurs sans église (jamais avec [organizationId]).
  Future<CursorPage<WallPost>> wall({String? organizationId, String? scope, String? cursor, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/prayer-wall',
        query: {'organizationId': organizationId, 'scope': scope, 'cursor': cursor, 'limit': limit});
    return CursorPage(_items(data['items']).map((j) => WallPost.fromJson(j)).toList(), data['nextCursor'] as String?);
  }

  Future<List<WallPost>> myPosts() async {
    final data = await api.get<Map<String, dynamic>>('/prayer-wall/mine');
    return _items(data['items']).map((j) => WallPost.fromJson(j, mine: true)).toList();
  }

  /// « Je prie » : renvoie le nombre de personnes qui prient.
  Future<int> pray(String postId) async {
    final data = await api.post<Map<String, dynamic>>('/prayer-wall/$postId/pray');
    return (data['prayCount'] as num?)?.toInt() ?? 0;
  }

  Future<void> reportPost(String postId, {String? reason}) =>
      api.post<dynamic>('/prayer-wall/$postId/report', {'reason': ?reason});

  Future<void> removePost(String postId) => api.delete<dynamic>('/prayer-wall/$postId');
}

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) => PrayerRepository(ref.read(apiProvider)));
