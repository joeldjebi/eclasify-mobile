import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'servant_models.dart';

/// Accès à l'API des serviteurs de Dieu (voir docs/16-serviteurs.md).
class ServantRepository {
  ServantRepository(this.api);
  final ApiClient api;

  List<Map<String, dynamic>> _items(Object? raw) =>
      [for (final e in (raw as List?) ?? const []) if (e is Map) Map<String, dynamic>.from(e)];

  Future<ServantEligibility> eligibility() async => ServantEligibility.fromJson(await api.get<Map<String, dynamic>>('/me/servant/eligibility'));

  /// Mon profil ; null si je n'ai pas de profil (404).
  Future<ServantProfile?> profile() async {
    try {
      return ServantProfile.fromJson(await api.get<Map<String, dynamic>>('/me/servant'));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<ServantProfile> apply(ServantDraft draft) async =>
      ServantProfile.fromJson(await api.post<Map<String, dynamic>>('/me/servant', draft.toApplyJson()));

  /// Nom ou type modifié : le profil repasse en vérification (page masquée).
  Future<ServantProfile> update(ServantDraft draft) async =>
      ServantProfile.fromJson(await api.patch<Map<String, dynamic>>('/me/servant', draft.toPatchJson()));

  Future<ServantProfile> requestReactivation() async =>
      ServantProfile.fromJson(await api.post<Map<String, dynamic>>('/me/servant/reactivation'));

  Future<ServantIdentity> kyc() async => ServantIdentity.fromJson(await api.get<Map<String, dynamic>>('/me/servant/kyc'));

  /// Envoie la pièce et le selfie (JPEG, PNG ou WebP, 5 Mo au plus) en multipart.
  Future<ServantIdentity> submitKyc({required String fullName, String? idType, required String idNumber, required String selfiePath}) async =>
      ServantIdentity.fromJson(await api.upload<Map<String, dynamic>>('/me/servant/kyc', selfiePath,
          contentType: 'image/jpeg',
          fileField: 'selfie',
          fields: {'fullName': fullName.trim(), if ((idType ?? '').trim().isNotEmpty) 'idType': idType!.trim(), 'idNumber': idNumber.trim()}));

  /// Types actifs, dans l'ordre ; [nonEmpty] : seulement ceux qui ont un serviteur validé.
  Future<List<ServantType>> types({bool nonEmpty = false}) async {
    final data = await api.get<dynamic>('/servant-types', query: {'nonEmpty': nonEmpty ? true : null});
    final list = data is Map ? data['items'] : data;
    return _items(list).map(ServantType.fromJson).toList();
  }

  /// Annuaire des serviteurs validés (page [page] à partir de 1).
  Future<({List<PublicServant> items, int total})> directory({String? type, String? q, int page = 1, int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/servants', query: {
      'type': (type ?? '').isEmpty ? null : type,
      'q': (q ?? '').trim().isEmpty ? null : q!.trim(),
      'page': page,
      'limit': limit,
    });
    return (items: _items(data['items']).map(PublicServant.fromJson).toList(), total: (data['total'] as num?)?.toInt() ?? 0);
  }

  Future<PublicServant> publicPage(String slugOrId) async =>
      PublicServant.fromJson(await api.get<Map<String, dynamic>>('/servants/${Uri.encodeComponent(slugOrId)}'));

  Future<ServantFollowResult> follow(String id) async => _follow(await api.post<Map<String, dynamic>>('/servants/$id/follow'));

  Future<ServantFollowResult> unfollow(String id) async => _follow(await api.delete<Map<String, dynamic>>('/servants/$id/follow'));

  ServantFollowResult _follow(Map<String, dynamic> j) => ServantFollowResult(following: j['following'] == true, followers: (j['followers'] as num?)?.toInt() ?? 0);

  Future<void> report(String id, String reason) => api.post<dynamic>('/servants/$id/report', {'reason': reason.trim()});
}

final servantRepositoryProvider = Provider<ServantRepository>((ref) => ServantRepository(ref.read(apiProvider)));
