import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'models.dart';

/// Accès au catalogue public (aucune connexion requise).
class CatalogRepository {
  CatalogRepository(this.api);
  final ApiClient api;

  Future<List<Country>> countries() async {
    final data = await api.get<List<dynamic>>('/countries');
    return data.map((c) => Country.fromJson(c as Map<String, dynamic>)).toList();
  }

  Future<Paginated<OrgSummary>> organizations({String? search, int limit = 30}) async {
    final data = await api.get<Map<String, dynamic>>('/catalog/organizations', query: {'search': search, 'limit': limit});
    return Paginated(
      items: (data['items'] as List).map((o) => OrgSummary.fromJson(o as Map<String, dynamic>)).toList(),
      total: data['total'] as int,
    );
  }

  Future<OrgDetail> organization(String slug) async =>
      OrgDetail.fromJson(await api.get<Map<String, dynamic>>('/catalog/organizations/$slug'));

  Future<Paginated<Teaching>> teachings({String? organizationId, String? seriesId, String? search, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/catalog/teachings', query: {
      'organizationId': organizationId,
      'seriesId': seriesId,
      'search': search,
      'limit': limit,
    });
    return Paginated(
      items: (data['items'] as List).map((t) => Teaching.fromJson(t as Map<String, dynamic>)).toList(),
      total: data['total'] as int,
    );
  }

  /// Détail avec lien d'écoute (streamUrl).
  Future<Teaching> teaching(String id) async =>
      Teaching.fromJson(await api.get<Map<String, dynamic>>('/catalog/teachings/$id'));

  Future<SeriesDetail> series(String id) async =>
      SeriesDetail.fromJson(await api.get<Map<String, dynamic>>('/catalog/series/$id'));

  Future<void> recordListen(String teachingId, int seconds) =>
      api.post<dynamic>('/catalog/teachings/$teachingId/listens', {'secondsListened': seconds});
}

final catalogProvider = Provider((ref) => CatalogRepository(ref.read(apiProvider)));

final countriesProvider = FutureProvider((ref) => ref.read(catalogProvider).countries());

final organizationsProvider = FutureProvider.family<Paginated<OrgSummary>, String?>(
  (ref, search) => ref.read(catalogProvider).organizations(search: search),
);

final organizationProvider = FutureProvider.family<OrgDetail, String>(
  (ref, slug) => ref.read(catalogProvider).organization(slug),
);

final recentTeachingsProvider = FutureProvider(
  (ref) async => (await ref.read(catalogProvider).teachings(limit: 10)).items,
);

final orgTeachingsProvider = FutureProvider.family<List<Teaching>, String>(
  (ref, orgId) async => (await ref.read(catalogProvider).teachings(organizationId: orgId, limit: 10)).items,
);

final seriesProvider = FutureProvider.family<SeriesDetail, String>(
  (ref, id) => ref.read(catalogProvider).series(id),
);

final searchTeachingsProvider = FutureProvider.family<List<Teaching>, String>(
  (ref, q) async => (await ref.read(catalogProvider).teachings(search: q, limit: 20)).items,
);
