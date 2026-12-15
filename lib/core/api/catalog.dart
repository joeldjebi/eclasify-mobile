import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_store.dart';
import '../storage/playback_history.dart';

import 'api_client.dart';
import 'models.dart';
import '../i18n/i18n.dart';

/// Accès au catalogue public (aucune connexion requise).
class CatalogRepository {
  CatalogRepository(this.api);
  final ApiClient api;

  /// Messages mis en avant par l'équipe Eclesify (Super Admin) : `GET /catalog/featured`
  /// → `{ hero, heroes: [Teaching], collections }`. On prend `heroes` (repli : `hero`).
  Future<List<Teaching>> featured() async {
    final j = await api.get<Map<String, dynamic>>('/catalog/featured');
    final raw = j['heroes'] is List ? j['heroes'] as List : (j['hero'] is Map ? [j['hero']] : const []);
    final out = <Teaching>[];
    for (final t in raw) {
      if (t is! Map<String, dynamic>) continue;
      try {
        out.add(Teaching.fromJson(t));
      } catch (_) {
        // Élément illisible : ignoré plutôt que de masquer toute la sélection
      }
    }
    return out;
  }

  Future<List<Country>> countries() async {
    final data = await api.get<List<dynamic>>('/countries');
    return data.map((c) => Country.fromJson(c as Map<String, dynamic>)).toList();
  }

  /// [seed] : ordre aléatoire stable d'une page à l'autre (sans graine : ordre alphabétique).
  Future<Paginated<OrgSummary>> organizations({String? search, String? seed, int limit = 30}) async {
    final data = await api.get<Map<String, dynamic>>('/catalog/organizations',
        query: {'search': search, 'seed': seed, 'limit': limit});
    return Paginated(
      items: (data['items'] as List).map((o) => OrgSummary.fromJson(o as Map<String, dynamic>)).toList(),
      total: data['total'] as int,
    );
  }

  /// [seed] : séries du ministère en ordre aléatoire stable.
  Future<OrgDetail> organization(String slug, {String? seed}) async =>
      OrgDetail.fromJson(await api.get<Map<String, dynamic>>('/catalog/organizations/$slug', query: {'seed': seed}));

  /// [seed] : ordre aléatoire stable (sans graine : les plus récents d'abord).
  /// [language] (« fr », « en ») : messages de cette langue seulement (null : toutes les langues).
  /// [theme] (slug) et [preacherId] : filtres ajoutés avec la refonte (refusés par une API plus ancienne).
  Future<Paginated<Teaching>> teachings(
      {String? organizationId,
      String? seriesId,
      String? preacherId,
      String? theme,
      String? search,
      String? seed,
      String? language,
      int page = 1,
      int limit = 20}) async {
    final data = await api.get<Map<String, dynamic>>('/catalog/teachings', query: {
      if (page > 1) 'page': page,
      'organizationId': organizationId,
      'seriesId': seriesId,
      'preacherId': preacherId,
      'theme': theme,
      'search': search,
      'seed': seed,
      'language': language,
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

  /// Signale un téléchargement hors ligne réussi : le serveur le compte une fois par personne
  /// (compte, sinon appareil) et renvoie le nouveau total (null : API plus ancienne, hors ligne).
  Future<int?> recordDownload(String teachingId, {String? deviceId}) async {
    try {
      final data = await api.post<dynamic>('/catalog/teachings/$teachingId/downloads', {'deviceId': ?deviceId});
      return data is Map ? (data['downloadCount'] as num?)?.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  bool _legacyListens = false;

  /// Écoute (statistiques) ; avec [positionSec] et [deviceId], le serveur compte aussi une
  /// écoute qualifiée (≥ 25 % ou ≥ 10 min, une par appareil et par jour). Une API plus ancienne
  /// refuse ces champs : on renvoie alors la durée seule.
  Future<void> recordListen(String teachingId, int seconds, {int? positionSec, String? deviceId}) async {
    final path = '/catalog/teachings/$teachingId/listens';
    if (_legacyListens || positionSec == null) {
      await api.post<dynamic>(path, {'secondsListened': seconds});
      return;
    }
    try {
      await api.post<dynamic>(path, {'secondsListened': seconds, 'positionSec': positionSec, 'deviceId': ?deviceId});
    } on ApiException catch (e) {
      if (e.status != 400) rethrow;
      _legacyListens = true;
      await api.post<dynamic>(path, {'secondsListened': seconds});
    }
  }
}

final catalogProvider = Provider((ref) => CatalogRepository(ref.read(apiProvider)));

final countriesProvider = FutureProvider((ref) {
  ref.watch(appLanguageProvider); // noms des pays traduits par l'API
  return ref.read(catalogProvider).countries();
});

/// Graine de l'ordre aléatoire des listes publiques (ministères, séries, enseignements sans recherche) :
/// tirée au lancement de l'app et à chaque « tirer pour actualiser ». La même graine garde le même
/// ordre d'une page à l'autre.
class CatalogSeedNotifier extends Notifier<String> {
  static final _random = Random();

  static String _next() => List.generate(12, (_) => _random.nextInt(36).toRadixString(36)).join();

  @override
  String build() => _next();

  /// Nouvel ordre aléatoire (les listes qui en dépendent se rechargent).
  void reshuffle() => state = _next();
}

final catalogSeedProvider = NotifierProvider<CatalogSeedNotifier, String>(CatalogSeedNotifier.new);

/// Ministères vérifiés : ordre aléatoire sans recherche, alphabétique avec une recherche.
final organizationsProvider = FutureProvider.family<Paginated<OrgSummary>, String?>((ref, search) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final browsing = search == null || search.isEmpty;
  final seed = browsing ? ref.watch(catalogSeedProvider) : null;
  final page = await ref.read(catalogProvider).organizations(search: search, seed: seed);
  ref.read(followsProvider.notifier).refreshFrom(page.items);
  return page;
});

final organizationProvider = FutureProvider.family<OrgDetail, String>((ref, slug) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final detail = await ref.read(catalogProvider).organization(slug, seed: ref.watch(catalogSeedProvider));
  ref.read(followsProvider.notifier).refreshFrom([detail.org]);
  return detail;
});

/// Rafraîchit les pochettes (liens signés qui expirent) des enseignements de l'historique d'écoute.
List<Teaching> _refreshHistory(Ref ref, List<Teaching> fresh) {
  ref.read(playbackHistoryProvider.notifier).refreshFrom(fresh);
  return fresh;
}

/// « À la une » : sélection de l'équipe Eclesify (vide si rien n'est mis en avant).
final featuredTeachingsProvider = FutureProvider<List<Teaching>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return _refreshHistory(ref, await ref.read(catalogProvider).featured());
});

final recentTeachingsProvider = FutureProvider((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(limit: 10)).items);
});

final orgTeachingsProvider = FutureProvider.family<List<Teaching>, String>((ref, orgId) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(organizationId: orgId, limit: 30)).items);
});

final seriesProvider = FutureProvider.family<SeriesDetail, String>((ref, id) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final series = await ref.read(catalogProvider).series(id);
  _refreshHistory(ref, series.teachings);
  return series;
});

/// Filtre de langue des messages (Explorer, recherche) : null = toutes les langues.
class ContentLanguageFilterNotifier extends Notifier<String?> {
  static const _key = 'eclesify.contentLanguage';

  @override
  String? build() => switch (ref.read(prefsProvider).getString(_key)) { final v? when appLanguages.contains(v) => v, _ => null };

  void set(String? language) {
    state = language;
    final prefs = ref.read(prefsProvider);
    language == null ? prefs.remove(_key) : prefs.setString(_key, language);
  }
}

final contentLanguageFilterProvider =
    NotifierProvider<ContentLanguageFilterNotifier, String?>(ContentLanguageFilterNotifier.new);

/// Recherche d'enseignements ; sans texte saisi, une sélection en ordre aléatoire.
/// Filtrée par la langue choisie ([contentLanguageFilterProvider]).
final searchTeachingsProvider = FutureProvider.family<List<Teaching>, String>((ref, q) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final seed = q.isEmpty ? ref.watch(catalogSeedProvider) : null;
  final language = ref.watch(contentLanguageFilterProvider);
  return _refreshHistory(
      ref, (await ref.read(catalogProvider).teachings(search: q, seed: seed, language: language, limit: 20)).items);
});
