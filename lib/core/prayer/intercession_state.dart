import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import 'intercession_models.dart';
import 'intercession_repository.dart';
import 'prayer_state.dart';

// ── Mon profil d'intercesseur ──

/// Mon profil ; `null` tant que je n'ai pas candidaté. Sans compte : null, sans appel.
class IntercessorProfileNotifier extends AsyncNotifier<Intercessor?> {
  @override
  Future<Intercessor?> build() async {
    if (ref.watch(meProvider.select((m) => m?.id)) == null) return null;
    return ref.read(intercessionRepositoryProvider).profile();
  }

  Future<Intercessor> apply(IntercessorDraft draft) async {
    final p = await ref.read(intercessionRepositoryProvider).apply(draft);
    if (ref.mounted) state = AsyncData(p);
    return p;
  }

  Future<Intercessor> saveProfile({required String bio, String? photoUrl}) async {
    final p = await ref.read(intercessionRepositoryProvider).update(bio: bio, photoUrl: photoUrl);
    if (ref.mounted) state = AsyncData(p);
    return p;
  }
}

final intercessorProfileProvider = AsyncNotifierProvider<IntercessorProfileNotifier, Intercessor?>(IntercessorProfileNotifier.new);

// ── Sujets à porter ──

class SubjectNeedFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? slug) => state = slug;
}

/// Filtre « besoin » des sujets (slug) ; null : tous.
final subjectNeedFilterProvider = NotifierProvider<SubjectNeedFilterNotifier, String?>(SubjectNeedFilterNotifier.new);

class SubjectsNotifier extends Notifier<PagedState<IntercessionSubject>> {
  int _generation = 0;

  @override
  PagedState<IntercessionSubject> build() {
    ref.watch(appLanguageProvider);
    final need = ref.watch(subjectNeedFilterProvider);
    final gen = ++_generation;
    Future.microtask(() => _loadFirst(gen, need));
    return const PagedState();
  }

  IntercessionRepository get _repo => ref.read(intercessionRepositoryProvider);

  Future<void> _loadFirst(int gen, String? need) async {
    try {
      final page = await _repo.subjects(need: need);
      if (!ref.mounted || gen != _generation) return;
      state = PagedState(items: page.items, cursor: page.nextCursor, loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.items.isEmpty ? PagedState(loading: false, error: e) : state.copyWith(loading: false, error: null);
    }
  }

  Future<void> refresh() {
    if (state.items.isEmpty) state = const PagedState();
    return _loadFirst(_generation, ref.read(subjectNeedFilterProvider));
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _generation;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await _repo.subjects(need: ref.read(subjectNeedFilterProvider), cursor: state.cursor);
      if (!ref.mounted || gen != _generation) return;
      final known = state.items.map((s) => s.id).toSet();
      state = state.copyWith(items: [...state.items, ...page.items.where((s) => !known.contains(s.id))], cursor: page.nextCursor, loadingMore: false);
    } catch (_) {
      if (ref.mounted && gen == _generation) state = state.copyWith(loadingMore: false);
    }
  }

  /// Un sujet a gagné (ou perdu) un intercesseur : compteur et « complet » suivent.
  void bump(String id, int delta) {
    state = state.copyWith(items: [
      for (final s in state.items)
        if (s.id == id)
          IntercessionSubject(
            id: s.id,
            text: s.text,
            need: s.need,
            anonymous: s.anonymous,
            displayName: s.displayName,
            prayed: s.prayed,
            committedCount: (s.committedCount + delta).clamp(0, 1 << 30),
            maxIntercessors: s.maxIntercessors,
            full: s.maxIntercessors > 0 && s.committedCount + delta >= s.maxIntercessors,
            answered: s.answered,
            createdAt: s.createdAt,
          )
        else
          s,
    ]);
  }
}

final subjectsProvider = NotifierProvider<SubjectsNotifier, PagedState<IntercessionSubject>>(SubjectsNotifier.new);

// ── Mes engagements ──

class CommitmentsNotifier extends AsyncNotifier<List<IntercessionCommitment>> {
  @override
  Future<List<IntercessionCommitment>> build() async {
    ref.watch(appLanguageProvider);
    if (ref.watch(meProvider.select((m) => m?.id)) == null) return const [];
    return ref.read(intercessionRepositoryProvider).commitments();
  }

  IntercessionRepository get _repo => ref.read(intercessionRepositoryProvider);

  List<IntercessionCommitment> get _items => state.value ?? const [];

  void _replace(IntercessionCommitment c) {
    final items = [..._items];
    final i = items.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      items[i] = c;
    } else {
      items.insert(0, c);
    }
    state = AsyncData(items);
  }

  Future<void> refresh() async {
    try {
      final list = await _repo.commitments();
      if (ref.mounted) state = AsyncData(list);
    } catch (e, st) {
      if (ref.mounted && state.value == null) state = AsyncError(e, st);
    }
  }

  /// « Je vais prier » : l'engagement s'ajoute, le sujet gagne un intercesseur.
  Future<IntercessionCommitment> commit(String requestId, CommitDraft draft) async {
    final c = await _repo.commit(requestId, draft);
    if (!ref.mounted) return c;
    _replace(c);
    if (ref.exists(subjectsProvider)) ref.read(subjectsProvider.notifier).bump(requestId, 1);
    ref.invalidate(intercessorProfileProvider);
    return c;
  }

  Future<IntercessionCommitment> change(String id, CommitDraft draft) async {
    final c = await _repo.updateCommitment(id, draft);
    if (ref.mounted) _replace(c);
    return c;
  }

  Future<void> withdraw(String id) async {
    final old = _items.where((c) => c.id == id).firstOrNull;
    await _repo.withdraw(id);
    if (!ref.mounted) return;
    state = AsyncData(_items.where((c) => c.id != id).toList());
    if (old != null && ref.exists(subjectsProvider)) ref.read(subjectsProvider.notifier).bump(old.subject.id, -1);
  }

  Future<IntercessionCommitment> checkIn(String id, {String? time}) async {
    final c = await _repo.checkIn(id, time: time);
    if (ref.mounted) _replace(c);
    return c;
  }
}

final commitmentsProvider = AsyncNotifierProvider<CommitmentsNotifier, List<IntercessionCommitment>>(CommitmentsNotifier.new);
