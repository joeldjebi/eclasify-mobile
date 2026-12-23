import 'dart:math';

import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver, WidgetsFlutterBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_store.dart';
import '../storage/playback_history.dart';

import 'api_client.dart';
import 'models.dart';
import '../i18n/i18n.dart';

/// Accès au catalogue public (aucune connexion requise).
/// Réponse de la route de téléchargement pour une langue donnée.
class DownloadVersion {
  const DownloadVersion({this.url, this.size, this.total});
  final String? url;
  final int? size;
  final int? total;
}

class CatalogRepository {
  CatalogRepository(this.api);
  final ApiClient api;

  /// Avec [onFresh] : lecture « copie d'abord » ([ApiClient.getCacheFirst]) ; sinon appel direct.
  Future<T> _get<T>(String path, {Map<String, dynamic>? query, void Function()? onFresh}) => onFresh == null
      ? api.get<T>(path, query: query)
      : api.getCacheFirst<T>(path, query: query, onFresh: onFresh);

  /// Messages mis en avant par l'équipe Eclesify (Super Admin) : `GET /catalog/featured`
  /// → `{ hero, heroes: [Teaching], collections }`. On prend `heroes` (repli : `hero`).
  Future<List<Teaching>> featured({void Function()? onFresh}) async {
    final j = await _get<Map<String, dynamic>>('/catalog/featured', onFresh: onFresh);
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
  Future<Paginated<OrgSummary>> organizations(
      {String? search, String? seed, int page = 1, int limit = 30, void Function()? onFresh}) async {
    final data = await _get<Map<String, dynamic>>('/catalog/organizations',
        query: {'search': search, 'seed': seed, 'page': page, 'limit': limit}, onFresh: onFresh);
    return Paginated(
      items: (data['items'] as List).map((o) => OrgSummary.fromJson(o as Map<String, dynamic>)).toList(),
      total: data['total'] as int,
    );
  }

  /// [seed] : séries du ministère en ordre aléatoire stable.
  Future<OrgDetail> organization(String slug, {String? seed, void Function()? onFresh}) async => OrgDetail.fromJson(
      await _get<Map<String, dynamic>>('/catalog/organizations/$slug', query: {'seed': seed}, onFresh: onFresh));

  /// [seed] : ordre aléatoire stable (sans graine : les plus récents d'abord).
  /// [language] (« fr », « en ») : messages de cette langue seulement (null : toutes les langues).
  /// [theme] (slug) et [preacherId] : filtres ajoutés avec la refonte (refusés par une API plus ancienne).
  Future<Paginated<Teaching>> teachings(
      {String? organizationId,
      String? seriesId,
      String? preacherId,
      String? servantId,
      String? theme,
      String? search,
      String? seed,
      String? language,
      String? genre,
      int page = 1,
      int limit = 20,
      void Function()? onFresh}) async {
    final data = await _get<Map<String, dynamic>>('/catalog/teachings', onFresh: onFresh, query: {
      if (page > 1) 'page': page,
      'organizationId': organizationId,
      'seriesId': seriesId,
      'preacherId': preacherId,
      'servantId': servantId,
      'theme': theme,
      'search': search,
      'seed': seed,
      'language': language,
      'genre': genre,
      'limit': limit,
    });
    return Paginated(
      items: (data['items'] as List).map((t) => Teaching.fromJson(t as Map<String, dynamic>)).toList(),
      total: data['total'] as int,
    );
  }

  /// Signale un message (motif de 3 à 500 caractères) : 409 s'il est déjà signalé par cette personne.
  Future<void> reportTeaching(String id, String reason) => api.post<dynamic>('/catalog/teachings/$id/report', {'reason': reason.trim()});

  /// Détail avec lien d'écoute (streamUrl).
  Future<Teaching> teaching(String id) async =>
      Teaching.fromJson(await api.get<Map<String, dynamic>>('/catalog/teachings/$id'));

  /// Séries visibles d'un type (ex : DRAMA), avec au moins un épisode visible : `GET /catalog/series`.
  Future<List<SeriesSummary>> seriesList(
      {required String type, String? seed, int limit = 20, void Function()? onFresh}) async {
    final data = await _get<Map<String, dynamic>>('/catalog/series',
        query: {'type': type, 'seed': seed, 'limit': limit}, onFresh: onFresh);
    return [for (final s in data['items'] as List) SeriesSummary.fromJson(s as Map<String, dynamic>)];
  }

  Future<SeriesDetail> series(String id, {void Function()? onFresh}) async =>
      SeriesDetail.fromJson(await _get<Map<String, dynamic>>('/catalog/series/$id', onFresh: onFresh));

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

  /// Téléchargement d'une version doublée : la route accepte `language` et renvoie le fichier de cette
  /// langue (`downloadUrl` ou `streamUrl`, avec `downloadSize`) en plus du total. Null : pas de version
  /// dans cette langue (API plus ancienne, réseau) : l'appelant télécharge l'original.
  Future<DownloadVersion?> downloadVersion(String teachingId, String language, {String? deviceId}) async {
    try {
      final data = await api.post<dynamic>('/catalog/teachings/$teachingId/downloads', {'language': language, 'deviceId': ?deviceId});
      if (data is! Map) return null;
      final url = (data['downloadUrl'] ?? data['streamUrl']) as String?;
      return DownloadVersion(
        url: url == null || url.isEmpty ? null : url,
        size: (data['downloadSize'] as num?)?.toInt(),
        total: (data['downloadCount'] as num?)?.toInt(),
      );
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

/// Absence de l'app au-delà de laquelle une nouvelle visite commence (nouvelle graine).
const catalogSeedIdleLimit = Duration(minutes: 30);

/// Horloge de la graine (remplacée dans les tests).
final catalogSeedClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Graine de l'ordre aléatoire des listes de découverte (ministères, séries, messages, pasteurs,
/// « À la une »…). Une nouvelle graine à chaque ouverture de l'app : au démarrage à froid, au
/// retour au premier plan après plus de 30 minutes d'absence, et quand on tire pour actualiser
/// l'accueil ou Explorer. Pendant une même visite elle ne change pas : la pagination et le retour
/// sur une page gardent le même ordre sous les yeux du fidèle. Tout fournisseur de liste de
/// découverte la surveille ([Ref.watch]) et se recharge donc quand elle change.
class CatalogSeedNotifier extends Notifier<String> with WidgetsBindingObserver {
  static final _random = Random();

  static String _next() => List.generate(12, (_) => _random.nextInt(36).toRadixString(36)).join();

  DateTime? _leftAt;

  @override
  String build() {
    WidgetsFlutterBinding.ensureInitialized();
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _next();
  }

  /// Nouvel ordre aléatoire (les listes qui en dépendent se rechargent).
  void reshuffle() => state = _next();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => onLifecycle(state);

  /// Retour au premier plan après [catalogSeedIdleLimit] d'absence : nouvelle visite, nouvel ordre.
  /// (`inactive` — appel entrant, fenêtre système — n'est pas une absence.)
  void onLifecycle(AppLifecycleState next) {
    final now = ref.read(catalogSeedClockProvider)();
    switch (next) {
      case AppLifecycleState.paused || AppLifecycleState.hidden || AppLifecycleState.detached:
        _leftAt ??= now;
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (left != null && now.difference(left) > catalogSeedIdleLimit) reshuffle();
      case AppLifecycleState.inactive:
        break;
    }
  }
}

final catalogSeedProvider = NotifierProvider<CatalogSeedNotifier, String>(CatalogSeedNotifier.new);

/// Sous-graine propre à une liste (« needs-esperance », « eglises »…) : deux listes d'une même
/// page ne suivent pas le même ordre, mais chacune reste stable pendant la visite. Au plus 64
/// caractères, le maximum accepté par l'API.
String subSeed(String seed, String name) {
  final s = '$seed-$name'.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  return s.length <= 64 ? s : s.substring(0, 64);
}

int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// Décalage circulaire déterminé par la graine : l'ordre relatif est conservé, seul l'élément de
/// départ change (« À la une » : l'ordre voulu par le Super Admin reste celui du défilement).
List<T> rotateBySeed<T>(List<T> items, String seed) {
  if (items.length < 2) return items;
  final start = _fnv('rotate:$seed') % items.length;
  return [...items.sublist(start), ...items.sublist(0, start)];
}

/// Mélange stable (même graine, même ordre) d'une liste courte reçue de l'API (séries d'un pasteur…).
List<T> shuffleBySeed<T>(List<T> items, String seed, String Function(T) key) {
  final out = [...items]..sort((a, b) => key(a).compareTo(key(b)));
  final rand = Random(_fnv(seed));
  for (var i = out.length - 1; i > 0; i--) {
    final j = rand.nextInt(i + 1);
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

/// Ministères vérifiés : ordre aléatoire sans recherche, alphabétique avec une recherche.
final organizationsProvider = FutureProvider.family<Paginated<OrgSummary>, String?>((ref, search) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final browsing = search == null || search.isEmpty;
  final seed = browsing ? ref.watch(catalogSeedProvider) : null;
  final page = await ref
      .read(catalogProvider)
      .organizations(search: search, seed: seed, onFresh: browsing ? _reloadWhenFresh(ref) : null);
  ref.read(followsProvider.notifier).refreshFrom(page.items);
  return page;
});

final organizationProvider = FutureProvider.family<OrgDetail, String>((ref, slug) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final detail = await ref
      .read(catalogProvider)
      .organization(slug, seed: ref.watch(catalogSeedProvider), onFresh: _reloadWhenFresh(ref));
  ref.read(followsProvider.notifier).refreshFrom([detail.org]);
  return detail;
});

/// Recharge le fournisseur quand la version du serveur arrive après la copie du téléphone
/// ([ApiClient.getCacheFirst]). Fournisseur déjà libéré : rien à faire.
void Function() _reloadWhenFresh(Ref ref) => () {
      try {
        ref.invalidateSelf();
      } catch (_) {}
    };

/// Rafraîchit les pochettes (liens signés qui expirent) des enseignements de l'historique d'écoute.
List<Teaching> _refreshHistory(Ref ref, List<Teaching> fresh) {
  ref.read(playbackHistoryProvider.notifier).refreshFrom(fresh);
  return fresh;
}

/// « À la une » : sélection de l'équipe Eclesify (vide si rien n'est mis en avant). Les éléments
/// gardent l'ordre voulu ; le premier affiché change à chaque visite (décalage circulaire par la graine).
final featuredTeachingsProvider = FutureProvider<List<Teaching>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final seed = ref.watch(catalogSeedProvider);
  // Ordre choisi par le Super Admin conservé ; seul le premier montré tourne à chaque visite
  return _refreshHistory(ref, rotateBySeed(await ref.read(catalogProvider).featured(onFresh: _reloadWhenFresh(ref)), seed));
});

final recentTeachingsProvider = FutureProvider((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(limit: 10, onFresh: _reloadWhenFresh(ref))).items);
});

/// Films ou documentaires (genre FILM, DOCUMENTARY) : ordre aléatoire de la visite. Une API plus
/// ancienne refuse le filtre : la rangée et la puce restent cachées.
final genreTeachingsProvider = FutureProvider.family<List<Teaching>, String>((ref, genre) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final seed = subSeed(ref.watch(catalogSeedProvider), 'genre-$genre');
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(genre: genre, limit: 30, seed: seed, onFresh: _reloadWhenFresh(ref))).items);
});

/// Dramas (séries vidéo de fiction des ministères) : ordre aléatoire de la visite.
final dramasProvider = FutureProvider<List<SeriesSummary>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return ref.read(catalogProvider).seriesList(
      type: 'DRAMA', seed: subSeed(ref.watch(catalogSeedProvider), 'dramas'), limit: 30, onFresh: _reloadWhenFresh(ref));
});

final orgTeachingsProvider = FutureProvider.family<List<Teaching>, String>((ref, orgId) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(organizationId: orgId, limit: 30, onFresh: _reloadWhenFresh(ref))).items);
});

/// Messages de la page d'une église (onglet Messages) : ordre aléatoire de la visite, pour que
/// les fidèles ne voient pas toujours les mêmes en premier. [orgTeachingsProvider] garde l'ordre
/// par date (dernier message de l'en-tête, « Nouveautés de vos églises »).
final orgMessagesProvider = FutureProvider.family<List<Teaching>, String>((ref, orgId) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final seed = subSeed(ref.watch(catalogSeedProvider), 'org');
  return _refreshHistory(ref, (await ref.read(catalogProvider).teachings(organizationId: orgId, limit: 30, seed: seed, onFresh: _reloadWhenFresh(ref))).items);
});

final seriesProvider = FutureProvider.family<SeriesDetail, String>((ref, id) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final series = await ref.read(catalogProvider).series(id, onFresh: _reloadWhenFresh(ref));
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
