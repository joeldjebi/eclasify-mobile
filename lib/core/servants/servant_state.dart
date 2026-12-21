import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/catalog.dart';
import '../api/models.dart' show Teaching, ThemeInfo;
import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import '../prayer/prayer_state.dart' show PagedState;
import 'servant_channel_models.dart';
import 'servant_models.dart';
import 'servant_repository.dart';

/// Mon profil de serviteur ; `null` sans profil. Sans compte : null, sans appel.
class ServantProfileNotifier extends AsyncNotifier<ServantProfile?> {
  @override
  Future<ServantProfile?> build() async {
    if (ref.watch(meProvider.select((m) => m?.id)) == null) return null;
    ref.watch(appLanguageProvider);
    return ref.read(servantRepositoryProvider).profile();
  }

  Future<ServantProfile> apply(ServantDraft draft) async {
    final p = await ref.read(servantRepositoryProvider).apply(draft);
    if (ref.mounted) {
      state = AsyncData(p);
      ref.invalidate(servantEligibilityProvider);
    }
    return p;
  }

  Future<ServantProfile> save(ServantDraft draft) async {
    final p = await ref.read(servantRepositoryProvider).update(draft);
    if (ref.mounted) state = AsyncData(p);
    return p;
  }

  Future<ServantProfile> requestReactivation() async {
    final p = await ref.read(servantRepositoryProvider).requestReactivation();
    if (ref.mounted) state = AsyncData(p);
    return p;
  }

  /// Recharge depuis l'API (retour d'une notification, identité envoyée…) sans vider l'écran.
  Future<void> reload() async {
    try {
      final p = await ref.read(servantRepositoryProvider).profile();
      if (ref.mounted) state = AsyncData(p);
    } catch (_) {}
  }
}

final servantProfileProvider = AsyncNotifierProvider<ServantProfileNotifier, ServantProfile?>(ServantProfileNotifier.new);

// Statut et visibilité de « Mon espace » : lire `servantProfileProvider.select(...)` plutôt que des
// providers dérivés. Avec Riverpod 3, un provider dérivé dont la source a changé pendant que son écran
// était caché (page ouverte par-dessus) se recalcule au retour, en pleine construction : erreur
// « setState() called during build ». `select` n'a pas ce défaut.

/// Statut de mon profil, s'il est chargé (sinon null).
ServantStatus? servantStatusOf(AsyncValue<ServantProfile?> p) => p.value?.status;

/// L'onglet « Mon espace » est visible seulement pour un profil validé ou suspendu.
bool servantTabVisibleOf(AsyncValue<ServantProfile?> p) => p.value?.status.hasSpace ?? false;

/// Éligibilité (écran « Devenir serviteur »).
final servantEligibilityProvider = FutureProvider.autoDispose<ServantEligibility>((ref) {
  ref.watch(meProvider.select((m) => m?.id));
  return ref.read(servantRepositoryProvider).eligibility();
});

/// Types actifs, pour le choix du type.
final servantTypesProvider = FutureProvider.autoDispose<List<ServantType>>((ref) {
  ref.watch(appLanguageProvider);
  return ref.read(servantRepositoryProvider).types();
});

/// Types qui ont au moins un serviteur validé : les pastilles de l'annuaire.
final servantFilterTypesProvider = FutureProvider.autoDispose<List<ServantType>>((ref) {
  ref.watch(appLanguageProvider);
  return ref.read(servantRepositoryProvider).types(nonEmpty: true);
});

/// Rangée d'Explorer : les premiers serviteurs, pour un type (slug) ou tous (null).
final servantShelfProvider = FutureProvider.autoDispose.family<List<PublicServant>, String?>((ref, type) async {
  ref.watch(appLanguageProvider);
  final r = await ref.read(servantRepositoryProvider).directory(type: type, limit: 10);
  return r.items;
});

/// Page publique (par adresse ou identifiant).
final servantPageProvider = FutureProvider.autoDispose.family<PublicServant, String>((ref, slug) {
  ref.watch(appLanguageProvider);
  ref.watch(meProvider.select((m) => m?.id));
  return ref.read(servantRepositoryProvider).publicPage(slug);
});

// ── « Voir tout » : annuaire paginé avec recherche ──

class ServantQuery {
  const ServantQuery({this.type, this.q = ''});

  /// Adresse fixe du type (« prophete ») ; null : tous.
  final String? type;
  final String q;
  ServantQuery copyWith({Object? type = _keep, String? q}) => ServantQuery(type: identical(type, _keep) ? this.type : type as String?, q: q ?? this.q);
}

const _keep = Object();

/// Recherche et filtre de l'annuaire. Paramètre : le type choisi en ouvrant « Voir tout » (depuis
/// Explorer), posé dès la création du provider (jamais pendant la construction de l'écran).
class ServantQueryNotifier extends Notifier<ServantQuery> {
  ServantQueryNotifier(this.initialType);
  final String? initialType;

  @override
  ServantQuery build() => ServantQuery(type: initialType);
  void set(ServantQuery v) => state = v;
}

final servantQueryProvider = NotifierProvider.autoDispose.family<ServantQueryNotifier, ServantQuery, String?>(ServantQueryNotifier.new);

class ServantDirectoryNotifier extends Notifier<PagedState<PublicServant>> {
  ServantDirectoryNotifier(this.initialType);
  final String? initialType;
  int _generation = 0;

  @override
  PagedState<PublicServant> build() {
    ref.watch(appLanguageProvider);
    final query = ref.watch(servantQueryProvider(initialType));
    final gen = ++_generation;
    Future.microtask(() => _loadFirst(gen, query));
    return const PagedState();
  }

  ServantRepository get _repo => ref.read(servantRepositoryProvider);

  String? _next(int page, int count, int total) => count < total ? '${page + 1}' : null;

  Future<void> _loadFirst(int gen, ServantQuery q) async {
    try {
      final r = await _repo.directory(type: q.type, q: q.q);
      if (!ref.mounted || gen != _generation) return;
      state = PagedState(items: r.items, cursor: r.items.isEmpty ? null : _next(1, r.items.length, r.total), loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.items.isEmpty ? PagedState(loading: false, error: e) : state.copyWith(loading: false, error: null);
    }
  }

  Future<void> refresh() {
    if (state.items.isEmpty) state = const PagedState();
    return _loadFirst(_generation, ref.read(servantQueryProvider(initialType)));
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _generation;
    final page = int.tryParse(state.cursor ?? '') ?? 2;
    state = state.copyWith(loadingMore: true);
    try {
      final q = ref.read(servantQueryProvider(initialType));
      final r = await _repo.directory(type: q.type, q: q.q, page: page);
      if (!ref.mounted || gen != _generation) return;
      final known = state.items.map((i) => i.id).toSet();
      final items = [...state.items, ...r.items.where((i) => !known.contains(i.id))];
      state = state.copyWith(items: items, cursor: r.items.isEmpty ? null : _next(page, items.length, r.total), loadingMore: false);
    } catch (_) {
      if (ref.mounted && gen == _generation) state = state.copyWith(loadingMore: false);
    }
  }
}

final servantDirectoryProvider =
    NotifierProvider.autoDispose.family<ServantDirectoryNotifier, PagedState<PublicServant>, String?>(ServantDirectoryNotifier.new);

// ── Phase 2 : ma chaîne ──

/// État de ma chaîne (peut-on publier, limites, statistiques).
final servantChannelProvider = FutureProvider.autoDispose<ServantChannel>((ref) {
  ref.watch(appLanguageProvider);
  ref.watch(meProvider.select((m) => m?.id));
  return ref.read(servantRepositoryProvider).channel();
});

/// Tous mes messages (brouillons, en traitement, en ligne, échecs, archivés, masqués).
final servantMyTeachingsProvider = FutureProvider.autoDispose<List<ServantTeaching>>((ref) async {
  ref.watch(appLanguageProvider);
  ref.watch(meProvider.select((m) => m?.id));
  return (await ref.read(servantRepositoryProvider).teachings(limit: 100)).items;
});

/// Mes séries et mes podcasts.
final servantMySeriesProvider = FutureProvider.autoDispose<List<ServantSeries>>((ref) {
  ref.watch(appLanguageProvider);
  ref.watch(meProvider.select((m) => m?.id));
  return ref.read(servantRepositoryProvider).mySeries();
});

/// Thèmes avec identifiants, pour ranger un message.
final servantThemesProvider = FutureProvider.autoDispose<List<ThemeInfo>>((ref) {
  ref.watch(appLanguageProvider);
  return ref.read(servantRepositoryProvider).themes();
});

/// Épisodes d'une de mes séries (tous les statuts), dans l'ordre des numéros.
final servantSeriesEpisodesProvider = FutureProvider.autoDispose.family<List<ServantTeaching>, String>((ref, seriesId) {
  ref.watch(appLanguageProvider);
  ref.watch(meProvider.select((m) => m?.id));
  return ref.read(servantRepositoryProvider).seriesEpisodes(seriesId);
});

/// Recharge tout « Mon espace » après un changement (publication, archivage, série…), pages de séries comprises.
void refreshServantSpace(WidgetRef ref) {
  ref.invalidate(servantChannelProvider);
  ref.invalidate(servantMyTeachingsProvider);
  ref.invalidate(servantMySeriesProvider);
  ref.invalidate(servantSeriesEpisodesProvider);
}

/// Messages en ligne d'un serviteur (page publique, fil Abonnements), par identifiant de profil.
final servantPublicTeachingsProvider = FutureProvider.autoDispose.family<List<Teaching>, String>((ref, servantId) async {
  ref.watch(appLanguageProvider);
  return (await ref.read(catalogProvider).teachings(servantId: servantId, limit: 30)).items;
});
