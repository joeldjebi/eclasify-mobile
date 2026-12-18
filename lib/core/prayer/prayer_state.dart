import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import '../storage/local_store.dart';
import 'intercession_models.dart';
import 'prayer_models.dart';
import 'prayer_repository.dart';

/// Liste paginée par curseur : chargement initial, « charger la suite », erreur.
class PagedState<T> {
  const PagedState({this.items = const [], this.cursor, this.loading = true, this.loadingMore = false, this.error});
  final List<T> items;
  final String? cursor;

  /// Premier chargement en cours (squelette).
  final bool loading;
  final bool loadingMore;

  /// Erreur du premier chargement (« Réessayer ») ; null sinon.
  final Object? error;

  bool get hasMore => cursor != null;

  PagedState<T> copyWith({List<T>? items, Object? cursor = _keep, bool? loading, bool? loadingMore, Object? error = _keep}) => PagedState(
        items: items ?? this.items,
        cursor: identical(cursor, _keep) ? this.cursor : cursor as String?,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        error: identical(error, _keep) ? this.error : error,
      );

  static const _keep = Object();
}

// ── Églises et sujets du formulaire ──

/// Églises que le fidèle peut prier (suivies et vérifiées) ; vide sans compte.
final prayerChurchesProvider = FutureProvider.autoDispose<List<PrayerChurch>>((ref) async {
  ref.watch(appLanguageProvider);
  if (ref.watch(meProvider.select((m) => m?.id)) == null) return const [];
  return ref.read(prayerRepositoryProvider).churches();
});

/// Sujets proposés dans le formulaire. Indisponibles : seulement « Autre » (pas de blocage).
final prayerNeedsProvider = FutureProvider.autoDispose<List<PrayerNeed>>((ref) async {
  ref.watch(appLanguageProvider);
  try {
    return await ref.read(prayerRepositoryProvider).needs();
  } catch (_) {
    return const [];
  }
});

/// Fin de la sanction qui bloque l'envoi (null : aucune, ou indisponible : l'API tranchera à l'envoi).
final prayerBlockedUntilProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  if (ref.watch(meProvider.select((m) => m?.id)) == null) return null;
  try {
    final until = await ref.read(prayerRepositoryProvider).blockedUntil();
    return until != null && until.isAfter(DateTime.now()) ? until : null;
  } catch (_) {
    return null;
  }
});

// ── Mes demandes ──

class MyPrayersNotifier extends Notifier<PagedState<PrayerRequest>> {
  int _generation = 0;

  @override
  PagedState<PrayerRequest> build() {
    ref.watch(appLanguageProvider);
    final signedIn = ref.watch(meProvider.select((m) => m?.id)) != null;
    final gen = ++_generation;
    if (!signedIn) return const PagedState(loading: false);
    Future.microtask(() => _loadFirst(gen));
    return const PagedState();
  }

  PrayerRepository get _repo => ref.read(prayerRepositoryProvider);

  Future<void> _loadFirst(int gen) async {
    try {
      final page = await _repo.mine();
      if (!ref.mounted || gen != _generation) return;
      state = PagedState(items: page.items, cursor: page.nextCursor, loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      // Liste déjà affichée : on la garde ; sinon « Réessayer »
      state = state.items.isEmpty ? PagedState(loading: false, error: e) : state.copyWith(loading: false, error: null);
    }
  }

  /// Tirer pour actualiser, « Réessayer », ou rattrapage après un événement temps réel.
  Future<void> refresh() {
    if (state.items.isEmpty) state = const PagedState();
    return _loadFirst(_generation);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _generation;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await _repo.mine(cursor: state.cursor);
      if (!ref.mounted || gen != _generation) return;
      final known = state.items.map((r) => r.id).toSet();
      state = state.copyWith(
        items: [...state.items, ...page.items.where((r) => !known.contains(r.id))],
        cursor: page.nextCursor,
        loadingMore: false,
      );
    } catch (_) {
      if (ref.mounted && gen == _generation) state = state.copyWith(loadingMore: false);
    }
  }

  PrayerRequest? byId(String id) => state.items.where((r) => r.id == id).firstOrNull;

  /// Ajoute (ou remplace) une demande en tête de liste.
  void upsert(PrayerRequest r) {
    final i = state.items.indexWhere((x) => x.id == r.id);
    final items = [...state.items];
    if (i >= 0) {
      items[i] = r;
    } else {
      items.insert(0, r);
    }
    state = state.copyWith(items: items);
  }

  Future<PrayerRequest> markAnswered(String id, {TestimonyDraft? testimony}) async {
    final r = await _repo.markAnswered(id, testimony: testimony);
    if (ref.mounted) upsert(r);
    return r;
  }

  /// Écrit, modifie ou supprime mon témoignage, puis relit la demande.
  Future<void> writeTestimony(String id, TestimonyDraft draft, {required bool update}) async {
    if (update) {
      await _repo.updateTestimony(id, draft);
    } else {
      await _repo.createTestimony(id, draft);
    }
    await _reload(id);
  }

  /// « Me notifier à chaque prière » : tout de suite à l'écran ; en cas d'échec, retour arrière et erreur relancée.
  Future<void> setNotify(String id, bool value) async {
    final old = byId(id);
    if (old == null || old.notifyOnPrayer == value) return;
    upsert(old.copyWith(notifyOnPrayer: value));
    try {
      final r = await _repo.setNotifyOnPrayer(id, value);
      if (ref.mounted) upsert(r);
    } catch (_) {
      if (ref.mounted) upsert(old);
      rethrow;
    }
  }

  Future<void> deleteTestimony(String id) async {
    await _repo.deleteTestimony(id);
    await _reload(id);
  }

  Future<void> _reload(String id) async {
    final r = await _repo.one(id);
    if (ref.mounted) upsert(r);
  }

  Future<PrayerRequest> close(String id) async {
    final r = await _repo.close(id);
    if (ref.mounted) upsert(r);
    return r;
  }

  Future<DateTime?> delete(String id, {bool confirm = false}) async {
    final blocked = await _repo.delete(id, confirm: confirm);
    if (!ref.mounted) return blocked;
    state = state.copyWith(items: state.items.where((r) => r.id != id).toList());
    if (blocked != null) ref.invalidate(prayerBlockedUntilProvider);
    return blocked;
  }

  /// La publication du mur liée à une demande a été retirée.
  void wallPostRemoved(String postId) {
    state = state.copyWith(items: [
      for (final r in state.items) r.wallPost?.id == postId ? r.copyWith(dropWallPost: true) : r,
    ]);
  }

  /// Compteur du mur mis à jour (temps réel).
  void wallCount(String postId, int count) {
    state = state.copyWith(items: [
      for (final r in state.items) r.wallPost?.id == postId ? r.copyWith(wallPost: r.wallPost!.copyWith(prayCount: count)) : r,
    ]);
  }
}

final myPrayersProvider = NotifierProvider<MyPrayersNotifier, PagedState<PrayerRequest>>(MyPrayersNotifier.new);

/// Une de mes demandes, ouverte par une notification alors que la liste n'est pas chargée.
final prayerRequestProvider = FutureProvider.autoDispose.family<PrayerRequest, String>((ref, id) async {
  final known = ref.read(myPrayersProvider).items.where((r) => r.id == id).firstOrNull;
  if (known != null) return known;
  final r = await ref.read(prayerRepositoryProvider).one(id);
  if (ref.mounted) ref.read(myPrayersProvider.notifier).upsert(r);
  return r;
});

// ── Mur de prière ──

enum WallFilter { all, myChurch, intercessors, mine }

class WallFilterNotifier extends Notifier<WallFilter> {
  @override
  WallFilter build() => WallFilter.all;
  void set(WallFilter f) => state = f;
}

final wallFilterProvider = NotifierProvider<WallFilterNotifier, WallFilter>(WallFilterNotifier.new);

/// « Mon église » du filtre : la première église suivie (comme dans le Profil).
final wallMyChurchProvider = Provider<String?>((ref) => ref.watch(followsProvider.select((f) => f.firstOrNull?.id)));

class PrayerWallNotifier extends Notifier<PagedState<WallPost>> {
  int _generation = 0;
  final _praying = <String>{};

  @override
  PagedState<WallPost> build() {
    ref.watch(appLanguageProvider);
    final signedIn = ref.watch(meProvider.select((m) => m?.id)) != null;
    var filter = ref.watch(wallFilterProvider);
    final church = ref.watch(wallMyChurchProvider);
    if (filter == WallFilter.mine && !signedIn) filter = WallFilter.all;
    final gen = ++_generation;
    Future.microtask(() => _loadFirst(gen, filter, church));
    return const PagedState();
  }

  WallFilter get _filter {
    final f = ref.read(wallFilterProvider);
    return f == WallFilter.mine && ref.read(meProvider) == null ? WallFilter.all : f;
  }

  PrayerRepository get _repo => ref.read(prayerRepositoryProvider);

  Future<CursorPage<WallPost>> _fetch(WallFilter filter, String? church, String? cursor) async {
    if (filter == WallFilter.mine) return CursorPage(await _repo.myPosts(), null);
    return _repo.wall(
      organizationId: filter == WallFilter.myChurch ? church : null,
      scope: filter == WallFilter.intercessors ? 'intercessors' : null,
      cursor: cursor,
    );
  }

  Future<void> _loadFirst(int gen, WallFilter filter, String? church) async {
    try {
      final page = await _fetch(filter, church, null);
      if (!ref.mounted || gen != _generation) return;
      state = PagedState(items: page.items, cursor: page.nextCursor, loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.items.isEmpty ? PagedState(loading: false, error: e) : state.copyWith(loading: false, error: null);
    }
  }

  Future<void> refresh() {
    if (state.items.isEmpty) state = const PagedState();
    return _loadFirst(_generation, _filter, ref.read(wallMyChurchProvider));
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _generation;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await _fetch(_filter, ref.read(wallMyChurchProvider), state.cursor);
      if (!ref.mounted || gen != _generation) return;
      final known = state.items.map((p) => p.id).toSet();
      state = state.copyWith(
        items: [...state.items, ...page.items.where((p) => !known.contains(p.id))],
        cursor: page.nextCursor,
        loadingMore: false,
      );
    } catch (_) {
      if (ref.mounted && gen == _generation) state = state.copyWith(loadingMore: false);
    }
  }

  void _update(String id, WallPost Function(WallPost) change) {
    state = state.copyWith(items: [for (final p in state.items) p.id == id ? change(p) : p]);
  }

  /// « Je prie 🙏 » : le compteur monte tout de suite à l'écran ; si l'envoi échoue, il revient en
  /// arrière et l'erreur est relancée. Rejouer ne change rien (une fois par fidèle).
  Future<void> pray(String id) async {
    final post = state.items.where((p) => p.id == id).firstOrNull;
    if (post == null || post.mine || post.prayedByMe || !_praying.add(id)) return;
    _update(id, (p) => p.copyWith(prayedByMe: true, prayCount: p.prayCount + 1));
    try {
      final count = await _repo.pray(id);
      if (ref.mounted) _update(id, (p) => p.copyWith(prayedByMe: true, prayCount: count));
    } catch (_) {
      if (ref.mounted) _update(id, (p) => p.copyWith(prayedByMe: post.prayedByMe, prayCount: post.prayCount));
      rethrow;
    } finally {
      _praying.remove(id);
    }
  }

  Future<void> report(String id) => _repo.reportPost(id);

  /// Retire ma publication du mur.
  Future<void> remove(String id) async {
    await _repo.removePost(id);
    if (!ref.mounted) return;
    state = state.copyWith(items: state.items.where((p) => p.id != id).toList());
    ref.read(myPrayersProvider.notifier).wallPostRemoved(id);
  }

  /// Compteur reçu en temps réel (`prayer.wall.prayed`).
  void applyCount(String postId, int count) => _update(postId, (p) => p.copyWith(prayCount: count));
}

final prayerWallProvider = NotifierProvider<PrayerWallNotifier, PagedState<WallPost>>(PrayerWallNotifier.new);
