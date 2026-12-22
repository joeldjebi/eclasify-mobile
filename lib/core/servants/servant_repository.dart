import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../storage/captured_file.dart';
import '../api/models.dart' show ServantRef, ThemeInfo;
import 'servant_channel_models.dart';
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
  Future<ServantIdentity> submitKyc({required String fullName, String? idType, required String idNumber, required String selfiePath}) async {
    final res = await api.upload<Map<String, dynamic>>('/me/servant/kyc', selfiePath,
        contentType: 'image/jpeg',
        fileField: 'selfie',
        fields: {'fullName': fullName.trim(), if ((idType ?? '').trim().isNotEmpty) 'idType': idType!.trim(), 'idNumber': idNumber.trim()});
    // Envoyé : le selfie ne reste pas sur le téléphone
    await discardCapturedFile(selfiePath);
    return ServantIdentity.fromJson(res);
  }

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

  /// Serviteurs validés que je suis (tous appareils confondus), du plus récent au plus ancien.
  Future<List<ServantRef>> following() async {
    final out = <ServantRef>[];
    for (var page = 1; page <= 10; page++) {
      final data = await api.get<Map<String, dynamic>>('/me/servants/following', query: {'page': page, 'limit': 100});
      final items = _items(data['items']);
      out.addAll([for (final e in items) ?ServantRef.from(e)]);
      final total = (data['total'] as num?)?.toInt() ?? 0;
      if (items.length < 100 || out.length >= total) break;
    }
    return out;
  }

  Future<ServantFollowResult> follow(String id) async => _follow(await api.post<Map<String, dynamic>>('/servants/$id/follow'));

  Future<ServantFollowResult> unfollow(String id) async => _follow(await api.delete<Map<String, dynamic>>('/servants/$id/follow'));

  ServantFollowResult _follow(Map<String, dynamic> j) => ServantFollowResult(following: j['following'] == true, followers: (j['followers'] as num?)?.toInt() ?? 0);

  Future<void> report(String id, String reason) => api.post<dynamic>('/servants/$id/report', {'reason': reason.trim()});

  // ── Phase 2 : ma chaîne (publier depuis l'app) ──

  /// État de ma chaîne : puis-je publier, limites d'envoi, statistiques.
  Future<ServantChannel> channel() async => ServantChannel.fromJson(await api.get<Map<String, dynamic>>('/me/servant/channel'));

  /// Envoie un fichier (audio, vidéo ou pochette) ; [onProgress] de 0 à 1.
  Future<ServantMedia> uploadMedia(ServantMediaKind kind, String path, {required String contentType, void Function(double progress)? onProgress}) async =>
      ServantMedia.fromJson(await api.upload<Map<String, dynamic>>('/me/servant/media', path, contentType: contentType, fields: {'kind': kind.api}, onProgress: onProgress));

  /// Suivi du traitement d'un fichier : PROCESSING → READY ou FAILED.
  Future<ServantMedia> media(String id) async => ServantMedia.fromJson(await api.get<Map<String, dynamic>>('/me/servant/media/$id'));

  /// Thèmes proposés pour ranger un message (avec identifiants).
  Future<List<ThemeInfo>> themes() async {
    final data = await api.get<dynamic>('/catalog/themes');
    final list = data is Map ? data['items'] : data;
    return [for (final t in _items(list)) if (t['id'] is String) ThemeInfo.fromJson(t)];
  }

  /// Mes messages (tous les statuts) ; [status] `DRAFT|PUBLISHED|ARCHIVED`.
  Future<({List<ServantTeaching> items, int total})> teachings({String? status, String? seriesId, int page = 1, int limit = 50}) async {
    final data = await api.get<Map<String, dynamic>>('/me/servant/teachings', query: {'status': status, 'seriesId': seriesId, 'page': page, 'limit': limit});
    return (items: _items(data['items']).map(ServantTeaching.fromJson).toList(), total: (data['total'] as num?)?.toInt() ?? 0);
  }

  Future<ServantTeaching> createTeaching(ServantTeachingInput input) async =>
      ServantTeaching.fromJson(await api.post<Map<String, dynamic>>('/me/servant/teachings', input.toJson()));

  /// Modifie un message ; seuls les champs donnés changent. [coverId] et [seriesId] : [clearCover] / [clearSeries]
  /// les retirent.
  Future<ServantTeaching> updateTeaching(String id,
      {String? title, String? description, String? language, List<String>? themeIds, String? coverId, bool clearCover = false, String? seriesId, bool clearSeries = false, bool? commentsEnabled}) async {
    final body = <String, dynamic>{
      'title': ?title?.trim(),
      'description': ?description?.trim(),
      'language': ?language,
      'themeIds': ?themeIds,
      if (clearCover) 'coverId': null else 'coverId': ?coverId,
      if (clearSeries) 'seriesId': null else 'seriesId': ?seriesId,
      'commentsEnabled': ?commentsEnabled,
    };
    return ServantTeaching.fromJson(await api.patch<Map<String, dynamic>>('/me/servant/teachings/$id', body));
  }

  Future<ServantTeaching> publishTeaching(String id) async => ServantTeaching.fromJson(await api.post<Map<String, dynamic>>('/me/servant/teachings/$id/publish'));

  Future<ServantTeaching> archiveTeaching(String id) async => ServantTeaching.fromJson(await api.post<Map<String, dynamic>>('/me/servant/teachings/$id/archive'));

  /// Supprime un brouillon (les autres : 400).
  Future<void> deleteTeaching(String id) => api.delete<dynamic>('/me/servant/teachings/$id');

  Future<List<ServantSeries>> mySeries({String? type}) async {
    final data = await api.get<dynamic>('/me/servant/series', query: {'type': type});
    final list = data is Map ? data['items'] : data;
    return _items(list).map(ServantSeries.fromJson).toList();
  }

  Future<ServantSeries> createSeries({required String type, required String title, String? description, String? language, String? coverId}) async =>
      ServantSeries.fromJson(await api.post<Map<String, dynamic>>('/me/servant/series', {
        'type': type,
        'title': title.trim(),
        if ((description ?? '').trim().isNotEmpty) 'description': description!.trim(),
        'language': ?language,
        'coverId': ?coverId,
      }));

  Future<ServantSeries> updateSeries(String id, {String? title, String? description, String? language, String? coverId}) async => ServantSeries.fromJson(await api.patch<Map<String, dynamic>>(
      '/me/servant/series/$id', {'title': ?title?.trim(), 'description': ?description?.trim(), 'language': ?language, 'coverId': ?coverId}));

  /// Tous les épisodes de ma série (brouillons, en ligne, archivés), dans l'ordre.
  Future<List<ServantTeaching>> seriesEpisodes(String seriesId) async {
    final r = await teachings(seriesId: seriesId, limit: 100);
    final list = [...r.items]..sort((a, b) => (a.episodeNumber ?? 1 << 30).compareTo(b.episodeNumber ?? 1 << 30));
    return list;
  }

  /// Nouvel ordre : TOUS les épisodes de la série, du 1er au dernier.
  Future<void> reorderEpisodes(String seriesId, List<String> teachingIds) =>
      api.patch<dynamic>('/me/servant/series/$seriesId/episodes', {'teachingIds': teachingIds});

  /// Publie d'un coup les brouillons de la série (ceux de [teachingIds], sinon tous) ; renvoie le nombre publié.
  Future<int> publishSeries(String seriesId, {List<String>? teachingIds}) async {
    final r = await api.post<Map<String, dynamic>>('/me/servant/series/$seriesId/publish', {'teachingIds': ?teachingIds});
    return (r['published'] as num?)?.toInt() ?? 0;
  }

  /// Supprime une série ou un podcast vide (sinon 400).
  Future<void> deleteSeries(String id) => api.delete<dynamic>('/me/servant/series/$id');
}

final servantRepositoryProvider = Provider<ServantRepository>((ref) => ServantRepository(ref.read(apiProvider)));
