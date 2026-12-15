// Fonctions d'engagement de la refonte : classements, pasteurs, thèmes, « J'aime »,
// abonnements et partages suivis.
//
// Contrat de l'API (eclasify-back, modules engagement / themes / preachers) :
//   GET    /catalog/themes?nonEmpty=true           → [{slug, name, iconKey, teachingCount}] (thèmes non vides)
//   GET    /catalog/teachings?theme=&preacherId=   → {items, total} (likeCount, likedByMe, themes)
//   GET    /catalog/rankings?type=trending|most_liked|most_shared|rising&days=7&limit&theme
//                                                  → {items: [teaching + rank + metrics]}
//   GET    /catalog/preachers                      → {items: [pasteur]} ou [pasteur]
//   GET    /catalog/preachers/:id                  → pasteur + teachings + series
//   POST   /catalog/teachings/:id/shares {channel} → {code, url}
//   PUT/DELETE /me/likes/:teachingId ; GET /me/likes
//   PUT/DELETE /me/follows/preachers/:id ; PUT/DELETE /me/follows/organizations/:id ; GET /me/follows
//
// Tant qu'une route n'est pas en production (404) ou qu'un paramètre est refusé (400), chaque
// méthode se replie sur le catalogue existant (classement provisoire, pasteurs déduits des
// enseignements, thèmes par défaut, J'aime gardés sur le téléphone). Tout est regroupé ici pour
// s'ajuster facilement au contrat définitif.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import 'api_client.dart';
import 'catalog.dart';
import 'models.dart';

/// Classements proposés.
enum RankingType {
  trending('trending'),
  mostLiked('most_liked'),
  mostShared('most_shared'),
  rising('rising');

  const RankingType(this.api);
  final String api;

  /// Libellé dans la langue de l'app.
  String get label => switch (this) {
        trending => AppLanguage.l10n.rankingTrending,
        mostLiked => AppLanguage.l10n.rankingMostLiked,
        mostShared => AppLanguage.l10n.rankingMostShared,
        rising => AppLanguage.l10n.rankingRising,
      };
}

/// Résultat d'un classement ; [provisional] : calculé par l'app faute de route de classement.
class RankingResult {
  RankingResult(this.items, {this.provisional = false});
  final List<Teaching> items;
  final bool provisional;
}

/// Paramètres d'un classement (clé de cache des fournisseurs).
typedef RankingQuery = ({RankingType type, int days, String? theme, int limit});

/// Canal d'un partage (statistiques des partages ouverts).
enum ShareChannel { whatsapp, facebook, copy, other }

/// Thèmes par défaut (mêmes slugs que l'API) si la route des thèmes n'est pas disponible,
/// nommés dans la langue de l'app.
List<ThemeInfo> get defaultThemes {
  final l10n = AppLanguage.l10n;
  return [
    ThemeInfo(slug: 'foi', name: l10n.themeDefaultFaith, iconKey: 'faith'),
    ThemeInfo(slug: 'priere', name: l10n.themeDefaultPrayer, iconKey: 'prayer'),
    ThemeInfo(slug: 'famille-couple', name: l10n.themeDefaultFamily, iconKey: 'family'),
    ThemeInfo(slug: 'guerison-delivrance', name: l10n.themeDefaultHealing, iconKey: 'healing'),
    ThemeInfo(slug: 'finances-travail', name: l10n.themeDefaultFinance, iconKey: 'finance'),
    ThemeInfo(slug: 'jeunesse', name: l10n.themeDefaultYouth, iconKey: 'youth'),
    ThemeInfo(slug: 'louange-adoration', name: l10n.themeDefaultWorship, iconKey: 'worship'),
    ThemeInfo(slug: 'evangelisation', name: l10n.themeDefaultEvangelism, iconKey: 'evangelism'),
    ThemeInfo(slug: 'saint-esprit', name: l10n.themeDefaultHolySpirit, iconKey: 'holy-spirit'),
    ThemeInfo(slug: 'esperance-consolation', name: l10n.themeDefaultHope, iconKey: 'hope'),
    ThemeInfo(slug: 'sagesse', name: l10n.themeDefaultWisdom, iconKey: 'wisdom'),
    ThemeInfo(slug: 'vie-chretienne', name: l10n.themeDefaultChristianLife, iconKey: 'christian-life'),
  ];
}

/// Thèmes qui ont au moins un message (nombre inconnu : gardé).
List<ThemeInfo> nonEmptyThemes(Iterable<ThemeInfo> themes) => [for (final t in themes) if ((t.count ?? 1) > 0) t];

/// La route ou le paramètre n'existe pas (encore) sur ce serveur.
bool isUnsupported(Object e) => e is ApiException && (e.status == 404 || e.status == 400 || e.status == 405);

/// Abonnements du fidèle côté serveur.
class ServerFollows {
  ServerFollows({required this.organizations, required this.preachers});
  final List<OrgSummary> organizations;
  final List<Person> preachers;
}

class EngagementRepository {
  EngagementRepository(this.api, this.catalog);
  final ApiClient api;
  final CatalogRepository catalog;

  /// Routes constatées absentes pendant cette session (on ne les rappelle plus).
  final _missing = <String>{};

  bool supports(String feature) => !_missing.contains(feature);

  Future<T?> _try<T>(String feature, Future<T> Function() run) async {
    if (_missing.contains(feature)) return null;
    try {
      return await run();
    } catch (e) {
      if (isUnsupported(e)) {
        _missing.add(feature);
        return null;
      }
      rethrow;
    }
  }

  static List<dynamic> _items(Object? data) => switch (data) {
        final List<dynamic> l => l,
        final Map<String, dynamic> m => (m['items'] as List?) ?? const [],
        _ => const [],
      };

  /// Réservoir d'enseignements récents pour les replis (classements, pasteurs).
  Future<List<Teaching>> _pool({String? theme}) async =>
      (await catalog.teachings(limit: 100, theme: theme)).items;

  // ── Thèmes ──

  /// Thèmes qui ont au moins un message publié et visible (filtre de l'API, repris ici par
  /// sécurité). Thèmes par défaut seulement si la route n'existe pas sur ce serveur.
  Future<List<ThemeInfo>> themes() async {
    final list = await _try('themes', () async {
      final data = await api.get<dynamic>('/catalog/themes', query: {'nonEmpty': 'true'});
      return _items(data).map((t) => ThemeInfo.fromJson(t as Map<String, dynamic>)).toList();
    });
    return list == null ? defaultThemes : nonEmptyThemes(list);
  }

  /// Messages d'un thème ; sans filtre « theme » côté serveur, recherche par nom du thème.
  /// [seed] : ordre aléatoire stable de la visite (sans graine : les plus récents d'abord).
  Future<List<Teaching>> themeTeachings(ThemeInfo theme, {int limit = 50, String? seed}) async {
    final filtered = await _try('themeFilter', () async => (await catalog.teachings(theme: theme.slug, limit: limit, seed: seed)).items);
    if (filtered != null) return filtered;
    final word = theme.name.split(RegExp(r'[ &]')).first;
    return (await catalog.teachings(search: word, limit: limit)).items;
  }

  // ── Classements ──

  Future<RankingResult> rankings(RankingQuery q) async {
    final ranked = await _try('rankings', () async {
      final data = await api.get<dynamic>('/catalog/rankings', query: {
        'type': q.type.api,
        'days': q.days,
        'limit': q.limit,
        'theme': q.theme,
      });
      final items = _items(data).map((e) {
        final m = e as Map<String, dynamic>;
        // Élément « enseignement + rang », ou {rank, teaching, metrics}
        if (m['teaching'] is Map<String, dynamic>) {
          return Teaching.fromJson({...m['teaching'] as Map<String, dynamic>, 'rank': m['rank'], 'metrics': m['metrics']});
        }
        return Teaching.fromJson(m);
      }).toList();
      return RankingResult([
        for (var i = 0; i < items.length; i++) items[i].rank == null ? items[i].ranked(i + 1) : items[i],
      ]);
    });
    if (ranked != null && ranked.items.isNotEmpty) return ranked;
    // Route absente, ou pas encore assez d'écoutes qualifiées sur la période (plateforme qui
    // démarre) : classement provisoire, signalé comme tel à l'écran
    final pool = await _fallbackPool(q.theme);
    if (ranked != null && q.theme != null && !pool.any((t) => t.themes.any((x) => x.slug == q.theme))) return ranked;
    return RankingResult(_provisionalRanking(q, pool), provisional: true);
  }

  Future<List<Teaching>> _fallbackPool(String? theme) async {
    if (theme == null) return _pool();
    final filtered = await _try('themeFilter', () => _pool(theme: theme));
    if (filtered != null) return filtered;
    final all = await _pool();
    final withThemes = all.where((t) => t.themes.any((x) => x.slug == theme)).toList();
    return withThemes.isEmpty ? all : withThemes;
  }

  /// Classement calculé par l'app (en attendant la route) : J'aime quand ils existent, puis
  /// les messages les plus récents de la période.
  List<Teaching> _provisionalRanking(RankingQuery q, List<Teaching> pool) {
    final since = DateTime.now().subtract(Duration(days: q.days));
    final recent = pool.where((t) => t.publishedAt == null || t.publishedAt!.isAfter(since)).toList();
    final list = [...(recent.length >= 3 ? recent : pool)];
    int likes(Teaching t) => t.likeCount ?? 0;
    int date(Teaching a, Teaching b) => (b.publishedAt ?? DateTime(0)).compareTo(a.publishedAt ?? DateTime(0));
    switch (q.type) {
      case RankingType.trending:
        list.sort((a, b) => likes(b) != likes(a) ? likes(b) - likes(a) : date(a, b));
      case RankingType.mostLiked:
        list.sort((a, b) => likes(b) != likes(a) ? likes(b) - likes(a) : date(a, b));
      case RankingType.mostShared:
        list.sort((a, b) => (b.periodOpenedShares ?? b.shareCount ?? 0) != (a.periodOpenedShares ?? a.shareCount ?? 0)
            ? (b.periodOpenedShares ?? b.shareCount ?? 0) - (a.periodOpenedShares ?? a.shareCount ?? 0)
            : date(a, b));
      case RankingType.rising:
        // Les plus récents d'abord : ils sont « en progression » par construction
        list.sort(date);
    }
    final top = list.take(q.limit).toList();
    return [for (var i = 0; i < top.length; i++) top[i].ranked(i + 1)];
  }

  // ── Pasteurs ──

  /// [seed] : ordre aléatoire stable de la visite (sans graine : ordre habituel de l'API).
  Future<List<Preacher>> preachers({int limit = 30, String? search, String? seed}) async {
    final list = await _try('preachers', () async {
      final data = await api.get<dynamic>('/catalog/preachers', query: {'limit': limit, 'search': search, 'seed': seed});
      return _items(data).map((p) => Preacher.fromJson(p as Map<String, dynamic>)).toList();
    });
    if (list != null) return list;
    final byPreacher = <String, List<Teaching>>{};
    final q = search?.toLowerCase().trim();
    for (final t in await _pool()) {
      if (q != null && q.isNotEmpty && !t.preacher.fullName.toLowerCase().contains(q)) continue;
      if (t.preacher.id.isEmpty) continue;
      byPreacher.putIfAbsent(t.preacher.id, () => []).add(t);
    }
    final derived = byPreacher.values.map(Preacher.fromTeachings).toList()
      ..sort((a, b) => (b.teachingCount ?? 0).compareTo(a.teachingCount ?? 0));
    return derived.take(limit).toList();
  }

  /// Page [page] de tous les pasteurs (« Voir tout »), ordre aléatoire stable avec [seed].
  Future<Paginated<Preacher>> preachersPage({int page = 1, int limit = 30, String? seed}) async {
    final data = await api.get<dynamic>('/catalog/preachers', query: {'page': page, 'limit': limit, 'seed': seed});
    final items = _items(data).map((p) => Preacher.fromJson(p as Map<String, dynamic>)).toList();
    final total = data is Map<String, dynamic> ? (data['total'] as num?)?.toInt() : null;
    return Paginated(items: items, total: total ?? items.length);
  }

  Future<PreacherDetail> preacher(String id) async {
    final detail = await _try('preachers', () async {
      final data = await api.get<Map<String, dynamic>>('/catalog/preachers/$id');
      final d = PreacherDetail.fromJson(data);
      if (d.teachings.isNotEmpty) return d;
      // Profil seul : messages via le filtre « preacherId » du catalogue
      final items = (await catalog.teachings(preacherId: id, limit: 50)).items;
      return PreacherDetail(preacher: d.preacher, teachings: items, series: d.series.isEmpty ? _seriesOf(items) : d.series);
    });
    if (detail != null) return detail;
    final byFilter = await _try('preacherFilter', () async => (await catalog.teachings(preacherId: id, limit: 50)).items);
    final teachings = byFilter ?? (await _pool()).where((t) => t.preacher.id == id).toList();
    if (teachings.isEmpty) throw ApiException(AppLanguage.l10n.errorPastorNotFound, 404);
    return PreacherDetail(preacher: Preacher.fromTeachings(teachings), teachings: teachings, series: _seriesOf(teachings));
  }

  static List<SeriesSummary> _seriesOf(List<Teaching> list) =>
      {for (final t in list) if (t.series != null) t.series!.id: t.series!}.values.toList();

  // ── J'aime ──

  /// Renvoie le nombre de J'aime à jour si l'API le donne ; null si la route n'existe pas encore.
  Future<int?> setLiked(String teachingId, bool liked) async {
    final res = await _try('likes', () async {
      final data = liked ? await api.put<dynamic>('/me/likes/$teachingId') : await api.delete<dynamic>('/me/likes/$teachingId');
      return data is Map<String, dynamic> ? ((data['likeCount'] as num?)?.toInt() ?? -1) : -1;
    });
    if (res == null) return null;
    return res < 0 ? null : res;
  }

  bool get likesOnServer => supports('likes');

  /// Enseignements aimés (null si la route n'existe pas encore).
  Future<List<Teaching>?> myLikes() => _try('likes', () async {
        final data = await api.get<dynamic>('/me/likes', query: {'limit': 100});
        return _items(data).map((e) {
          final m = e as Map<String, dynamic>;
          return Teaching.fromJson((m['teaching'] as Map<String, dynamic>?) ?? m);
        }).toList();
      });

  // ── Abonnements ──

  Future<void> setFollowOrganization(String orgId, bool follow) async {
    await _try<bool>('follows', () async {
      follow ? await api.put<dynamic>('/me/follows/organizations/$orgId') : await api.delete<dynamic>('/me/follows/organizations/$orgId');
      return true;
    });
  }

  Future<void> setFollowPreacher(String preacherId, bool follow) async {
    await _try<bool>('follows', () async {
      follow ? await api.put<dynamic>('/me/follows/preachers/$preacherId') : await api.delete<dynamic>('/me/follows/preachers/$preacherId');
      return true;
    });
  }

  Future<ServerFollows?> myFollows() => _try('follows', () async {
        final data = await api.get<Map<String, dynamic>>('/me/follows');
        List<dynamic> list(String key) => (data[key] as List?) ?? const [];
        Map<String, dynamic> inner(Object? e, String key) {
          final m = e as Map<String, dynamic>;
          return (m[key] as Map<String, dynamic>?) ?? m;
        }

        return ServerFollows(
          organizations: list('organizations').map((e) => OrgSummary.fromJson(inner(e, 'organization'))).toList(),
          preachers: list('preachers').map((e) => Person.fromJson(inner(e, 'preacher'))).toList(),
        );
      });

  // ── Partages ──

  /// Lien de partage suivi d'une série ou d'un podcast ; null si l'API ne le propose pas encore
  /// (le texte part alors avec le lien profond de la série).
  Future<ShareLink?> createSeriesShare(String seriesId, ShareChannel channel, {String? deviceId}) => _try('seriesShares', () async {
        final data = await api.post<Map<String, dynamic>>(
            '/catalog/series/$seriesId/shares', {'channel': channel.name, 'deviceId': ?deviceId});
        return ShareLink(url: data['url'] as String, code: data['code'] as String?);
      });

  /// Lien de partage suivi ; null si la route n'existe pas encore (le texte part sans lien).
  Future<ShareLink?> createShare(String teachingId, ShareChannel channel, {String? deviceId}) => _try('shares', () async {
        final data = await api.post<Map<String, dynamic>>(
            '/catalog/teachings/$teachingId/shares', {'channel': channel.name, 'deviceId': ?deviceId});
        return ShareLink(url: data['url'] as String, code: data['code'] as String?);
      });
}

extension ShareResolve on EngagementRepository {
  /// Lien de partage ouvert dans l'app : l'ouverture est comptée (si elle ne vient pas de
  /// l'auteur du partage) ; renvoie l'identifiant de l'enseignement.
  Future<String?> resolveShare(String code, {String? deviceId}) async {
    final data = await api.get<Map<String, dynamic>>('/share/$code', query: {'deviceId': deviceId});
    return data['teachingId'] as String?;
  }

  /// Comme [resolveShare], pour un message comme pour une série : renvoie la page de l'app à
  /// ouvrir (`/t/<id>` ou `/series/<id>`), ou null si le lien est inconnu.
  Future<String?> resolveShareRoute(String code, {String? deviceId}) async {
    final data = await api.get<Map<String, dynamic>>('/share/$code', query: {'deviceId': deviceId});
    final teachingId = data['teachingId'] as String?;
    if (teachingId != null) return '/t/$teachingId';
    final seriesId = data['seriesId'] as String?;
    return seriesId == null ? null : '/series/$seriesId';
  }

  /// Écoute qualifiée d'un fidèle sans compte (≥ 25 % de la durée, plafonné à 10 min, 30 s min.).
  Future<void> qualifyListen(String teachingId, int positionSec, String deviceId) async {
    try {
      await api.post<dynamic>('/catalog/teachings/$teachingId/listens/qualify', {'positionSec': positionSec, 'deviceId': deviceId});
    } catch (_) {
      // Route absente (API plus ancienne) ou réseau : l'écoute brute reste envoyée en fin de lecture
    }
  }
}

/// Position (s) à partir de laquelle une écoute est qualifiée : 25 % de la durée, plafonnée à
/// 10 min, au moins 30 s (ou toute la durée si plus courte). Même règle que le serveur.
int qualifyingThresholdSec(int? durationSec) {
  if (durationSec == null || durationSec <= 0) return 600;
  final quarter = (durationSec * 0.25).ceil();
  final floor = durationSec < 30 ? durationSec : 30;
  final t = quarter > floor ? quarter : floor;
  return t > 600 ? 600 : t;
}

final engagementProvider = Provider((ref) => EngagementRepository(ref.read(apiProvider), ref.read(catalogProvider)));
