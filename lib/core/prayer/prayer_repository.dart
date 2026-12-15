import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/impact.dart' show Need;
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

  Future<PrayerRequest> markAnswered(String id) async =>
      PrayerRequest.fromJson(await api.post<Map<String, dynamic>>('/me/prayer-requests/$id/answered'));

  Future<PrayerRequest> close(String id) async =>
      PrayerRequest.fromJson(await api.post<Map<String, dynamic>>('/me/prayer-requests/$id/close'));

  Future<void> delete(String id) => api.delete<dynamic>('/me/prayer-requests/$id');

  Future<CursorPage<WallPost>> wall({String? organizationId, String? cursor, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/prayer-wall',
        query: {'organizationId': organizationId, 'cursor': cursor, 'limit': limit});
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
