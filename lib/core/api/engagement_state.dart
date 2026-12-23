import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../auth/auth_controller.dart';
import '../push/push_service.dart';
import '../servants/servant_repository.dart';
import '../storage/local_store.dart';
import '../storage/playback_history.dart';
import 'catalog.dart';
import 'engagement.dart';
import 'models.dart';
import '../i18n/i18n.dart';

/// État « J'aime » connu localement d'un enseignement (prioritaire sur celui reçu de l'API).
typedef LikeState = ({bool liked, int? count});

/// « J'aime » du fidèle : mise à jour immédiate (optimiste), puis envoi au serveur.
/// Les enseignements aimés sont aussi gardés sur le téléphone : ils forment l'onglet « Favoris »
/// de la bibliothèque, même tant que la route /me/likes n'est pas en production.
class LikesNotifier extends Notifier<Map<String, LikeState>> {
  static const _key = 'eclesify.likes';

  @override
  Map<String, LikeState> build() => {for (final e in _stored()) e.id: (liked: true, count: null)};

  List<HistoryEntry> _stored() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  bool isLiked(Teaching t) => state[t.id]?.liked ?? t.likedByMe;

  int? count(Teaching t) => state[t.id]?.count ?? t.likeCount;

  Future<void> toggle(Teaching t) async {
    final liked = !isLiked(t);
    final before = count(t);
    final optimistic = before == null ? null : (before + (liked ? 1 : -1)).clamp(0, 1 << 31);
    state = {...state, t.id: (liked: liked, count: optimistic)};
    _saveFavorite(t, liked);
    try {
      final fresh = await ref.read(engagementProvider).setLiked(t.id, liked);
      if (fresh != null) state = {...state, t.id: (liked: liked, count: fresh)};
    } catch (e) {
      // Réseau indisponible : l'état local est gardé et resynchronisé à la prochaine connexion
      debugPrint('J’aime non envoyé : $e');
    }
  }

  /// Fusion avec les J'aime du compte (connexion, autre appareil).
  void mergeServer(List<Teaching> liked) {
    final next = {...state};
    for (final t in liked) {
      next[t.id] = (liked: true, count: t.likeCount);
      _saveFavorite(t, true);
    }
    state = next;
  }

  /// Envoie au serveur les J'aime faits sans réseau ou avant la route /me/likes.
  Future<void> pushLocal() async {
    for (final e in _stored()) {
      await ref.read(engagementProvider).setLiked(e.id, true);
    }
  }

  void _saveFavorite(Teaching t, bool liked) {
    final list = _stored().where((e) => e.id != t.id).toList();
    if (liked) list.insert(0, HistoryEntry.fromTeaching(t, at: DateTime.now()));
    ref.read(prefsProvider).setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }
}

final likesProvider = NotifierProvider<LikesNotifier, Map<String, LikeState>>(LikesNotifier.new);

/// Favoris (enseignements aimés), du plus récent au plus ancien, gardés sur le téléphone.
final favoritesProvider = Provider<List<HistoryEntry>>((ref) {
  ref.watch(likesProvider);
  final raw = ref.read(prefsProvider).getString(LikesNotifier._key);
  if (raw == null) return [];
  return (jsonDecode(raw) as List).map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)).toList();
});

/// Suit ou ne suit plus un ministère (téléphone + compte).
void toggleOrgFollow(WidgetRef ref, OrgSummary org) {
  final notifier = ref.read(followsProvider.notifier);
  final follow = !notifier.isFollowing(org.id);
  notifier.toggle(org);
  // Bon moment pour demander l'autorisation des notifications (directs de l'église suivie)
  if (follow) ref.read(pushProvider).suggestPermission();
  if (ref.read(meProvider) != null) {
    ref.read(engagementProvider).setFollowOrganization(org.id, follow).catchError((Object e) => debugPrint('$e'));
  }
}

/// Suit ou ne suit plus un pasteur (téléphone + compte).
void togglePreacherFollow(WidgetRef ref, Person p) {
  final notifier = ref.read(followedPreachersProvider.notifier);
  final follow = !notifier.isFollowing(p.id);
  notifier.toggle(p);
  if (ref.read(meProvider) != null) {
    ref.read(engagementProvider).setFollowPreacher(p.id, follow).catchError((Object e) => debugPrint('$e'));
  }
}

/// À la connexion : les abonnements et J'aime faits sur le téléphone sont envoyés au compte,
/// puis ceux du compte (autre appareil) sont ajoutés au téléphone.
final engagementSyncProvider = Provider<void>((ref) {
  ref.listen<String?>(meProvider.select((m) => m?.id), (previous, next) async {
    if (next == null || next == previous) return;
    final api = ref.read(engagementProvider);
    try {
      for (final o in ref.read(followsProvider)) {
        await api.setFollowOrganization(o.id, true);
      }
      for (final p in ref.read(followedPreachersProvider)) {
        await api.setFollowPreacher(p.id, true);
      }
      final server = await api.myFollows();
      if (server != null) {
        ref.read(followsProvider.notifier).addAll(server.organizations);
        ref.read(followedPreachersProvider.notifier).addAll(server.preachers);
      }
      await syncFollowedServants(ref.read);
      await ref.read(likesProvider.notifier).pushLocal();
      final liked = await api.myLikes();
      if (liked != null) ref.read(likesProvider.notifier).mergeServer(liked);
      // likedByMe / followedByMe dépendent désormais du compte
      ref.invalidate(recentTeachingsProvider);
    } catch (e) {
      debugPrint('Synchronisation des abonnements : $e');
    }
  }, fireImmediately: true);
});

/// Serviteurs suivis : ceux choisis sans compte sont envoyés, puis la liste du compte remplace la copie
/// du téléphone (un échec la laisse telle quelle).
Future<void> syncFollowedServants(T Function<T>(ProviderListenable<T>) read) async {
  try {
    // Serviteurs suivis avant la connexion (écran de démarrage) : enregistrés sur le compte
    final notifier = read(followedServantsProvider.notifier);
    final waiting = notifier.pending;
    if (waiting.isNotEmpty) {
      for (final id in waiting) {
        try {
          await read(servantRepositoryProvider).follow(id);
        } catch (e) {
          debugPrint('Abonnement au serviteur $id : $e');
        }
      }
      notifier.clearPending();
    }
    final list = await read(servantRepositoryProvider).following();
    read(followedServantsProvider.notifier).replaceAll(list);
  } catch (e) {
    debugPrint('Synchronisation des serviteurs suivis : $e');
  }
}

/// « Tirer pour actualiser » de la Bibliothèque : reprend les abonnements et J'aime du compte
/// (faits sur un autre appareil). Sans connexion, tout est déjà sur le téléphone.
Future<void> refreshLibrary(WidgetRef ref) async {
  if (ref.read(meProvider) == null) return;
  final api = ref.read(engagementProvider);
  try {
    final server = await api.myFollows();
    if (server != null) {
      ref.read(followsProvider.notifier).addAll(server.organizations);
      ref.read(followedPreachersProvider.notifier).addAll(server.preachers);
    }
    await syncFollowedServants(ref.read);
    final liked = await api.myLikes();
    if (liked != null) ref.read(likesProvider.notifier).mergeServer(liked);
  } catch (e) {
    debugPrint('Actualisation de la bibliothèque : $e');
  }
}

// ── Fournisseurs du catalogue enrichi (accueil, classements, pasteurs, thèmes) ──

/// Thèmes de besoin (API, sinon thèmes par défaut).
final themesProvider = FutureProvider<List<ThemeInfo>>((ref) {
  ref.watch(appLanguageProvider); // noms des thèmes traduits par l'API
  return ref.read(engagementProvider).themes();
});

/// Thème par slug (pour les pages de thème ouvertes par lien).
final themeBySlugProvider = FutureProvider.family<ThemeInfo, String>((ref, slug) async {
  final all = await ref.watch(themesProvider.future);
  return all.firstWhere((t) => t.slug == slug, orElse: () => ThemeInfo(slug: slug, name: slug));
});

/// Messages d'un thème.
final themeTeachingsProvider = FutureProvider.family<List<Teaching>, String>((ref, slug) async {
  final theme = await ref.watch(themeBySlugProvider(slug).future);
  // Messages d'un thème : ordre aléatoire de la visite (stable pendant celle-ci)
  final list = await ref.read(engagementProvider).themeTeachings(theme, seed: subSeed(ref.watch(catalogSeedProvider), 'theme-$slug'));
  ref.read(playbackHistoryProvider.notifier).refreshFrom(list);
  return list;
});

/// Classement (tendances, plus aimés, plus partagés, en progression).
final rankingProvider = FutureProvider.family<RankingResult, RankingQuery>((ref, q) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final r = await ref.read(engagementProvider).rankings(q);
  ref.read(playbackHistoryProvider.notifier).refreshFrom(r.items);
  return r;
});

/// Pasteurs à découvrir.
final preachersProvider = FutureProvider<List<Preacher>>((ref) {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  // Pasteurs à découvrir : ordre aléatoire de la visite
  return ref.read(engagementProvider).preachers(seed: subSeed(ref.watch(catalogSeedProvider), 'pasteurs'));
});

/// Page d'un pasteur.
final preacherProvider = FutureProvider.family<PreacherDetail, String>((ref, id) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final detail = await ref.read(engagementProvider).preacher(id);
  // « Derniers messages » : ordre par date conservé ; ses séries tournent à chaque visite
  final seed = subSeed(ref.watch(catalogSeedProvider), 'series');
  final d = PreacherDetail(
      preacher: detail.preacher, teachings: detail.teachings, series: shuffleBySeed(detail.series, seed, (s) => s.id));
  // Abonnement fait depuis un autre appareil : repris sur ce téléphone
  if (d.preacher.followedByMe ?? false) ref.read(followedPreachersProvider.notifier).addAll([d.preacher.asPerson]);
  ref.read(playbackHistoryProvider.notifier).refreshFrom(d.teachings);
  return d;
});

/// Réservoir des messages récents de l'accueil (étagères « Courts messages », « Séries »…).
final homePoolProvider = FutureProvider<List<Teaching>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final list = (await ref.read(catalogProvider).teachings(
          limit: 60, seed: ref.watch(catalogSeedProvider), onFresh: () {
        try {
          ref.invalidateSelf();
        } catch (_) {}
      }))
      .items;
  ref.read(playbackHistoryProvider.notifier).refreshFrom(list);
  return list;
});

/// Pasteurs trouvés par la recherche.
final searchPreachersProvider = FutureProvider.family<List<Preacher>, String>(
    (ref, q) => ref.read(engagementProvider).preachers(search: q, limit: 20));

/// Recherches récentes (les 8 dernières), gardées sur le téléphone.
class RecentSearchesNotifier extends Notifier<List<String>> {
  static const _key = 'eclesify.recentSearches';
  @override
  List<String> build() => ref.read(prefsProvider).getStringList(_key) ?? [];

  void add(String q) {
    final v = q.trim();
    if (v.length < 2) return;
    state = [v, ...state.where((e) => e.toLowerCase() != v.toLowerCase())].take(8).toList();
    ref.read(prefsProvider).setStringList(_key, state);
  }

  void clear() {
    state = [];
    ref.read(prefsProvider).remove(_key);
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearchesNotifier, List<String>>(RecentSearchesNotifier.new);
