import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'live_models.dart';

/// Accès REST aux directs (voir le contrat dans live_models.dart).
class LivesRepository {
  LivesRepository(this.api);
  final ApiClient api;

  Future<List<LivePublic>> list({LiveStatus? status}) async =>
      LivePublic.listFrom(await api.get<dynamic>('/lives', query: {'status': status?.api}));

  Future<LivePublic> byId(String id) async => LivePublic.fromJson(await api.get<Map<String, dynamic>>('/lives/$id'));

  /// Directs en cours et à venir (deux appels en parallèle).
  Future<List<LivePublic>> current() async {
    final lists = await Future.wait([list(status: LiveStatus.live), list(status: LiveStatus.scheduled)]);
    return [...lists[0], ...lists[1]];
  }
}

final livesRepositoryProvider = Provider((ref) => LivesRepository(ref.read(apiProvider)));

/// Directs connus de l'app : en cours et à venir (les directs terminés en sont retirés).
class LivesState {
  const LivesState({this.byId = const {}, this.loaded = false, this.ended = const {}});
  final Map<String, LivePublic> byId;

  /// Directs terminés (ou supprimés) depuis le lancement : leur écran l'indique.
  final Set<String> ended;

  /// La liste a été chargée au moins une fois (sinon on s'en remet au `isLive` du catalogue).
  final bool loaded;

  /// En cours, le plus récent d'abord.
  List<LivePublic> get live =>
      byId.values.where((l) => l.isLive).toList()..sort((a, b) => (b.startedAt ?? DateTime(0)).compareTo(a.startedAt ?? DateTime(0)));

  /// À venir, le plus proche d'abord.
  List<LivePublic> get upcoming =>
      byId.values.where((l) => l.isScheduled).toList()
        ..sort((a, b) => (a.scheduledAt ?? DateTime(9999)).compareTo(b.scheduledAt ?? DateTime(9999)));

  /// Direct en cours d'une église.
  LivePublic? liveOf(String orgId) => live.where((l) => l.org.id == orgId).firstOrNull;
}

/// État global des directs, alimenté par l'API (GET /lives) et le temps réel (live_sync.dart).
class LivesNotifier extends Notifier<LivesState> {
  @override
  LivesState build() => const LivesState();

  /// Ajoute ou met à jour un direct ; un direct terminé est retiré.
  void upsert(LivePublic live) {
    if (live.isEnded) return remove(live.id);
    state = LivesState(byId: {...state.byId, live.id: live}, loaded: state.loaded, ended: state.ended.difference({live.id}));
  }

  /// Retire un direct terminé ou supprimé.
  void remove(String id) {
    state = LivesState(byId: Map.of(state.byId)..remove(id), loaded: state.loaded, ended: {...state.ended, id});
  }

  /// Remplace la liste par celle de l'API (rattrapage : les directs disparus sont terminés).
  void replaceAll(Iterable<LivePublic> lives) {
    final next = {
      for (final l in lives)
        if (!l.isEnded) l.id: l,
    };
    final gone = state.byId.keys.where((id) => !next.containsKey(id));
    state = LivesState(byId: next, loaded: true, ended: {...state.ended.difference(next.keys.toSet()), ...gone});
  }
}

final livesProvider = NotifierProvider<LivesNotifier, LivesState>(LivesNotifier.new);

/// Direct d'une église en cours (temps réel), sinon null.
final orgLiveProvider = Provider.family<LivePublic?, String>((ref, orgId) => ref.watch(livesProvider).liveOf(orgId));

/// Ids des églises actuellement en direct (liste publique des directs, statut LIVE) : suit le
/// temps réel et le rattrapage de [livesProvider], sans appel réseau de plus. Ne notifie que si
/// l'ensemble change.
final liveOrgIdsProvider = Provider<Set<String>>((ref) {
  // Clé de chaînes triées : Riverpod compare par ==, un Set recréé notifierait à chaque événement
  final key = ref.watch(livesProvider.select((s) => (s.live.map((l) => l.org.id).toSet().toList()..sort()).join('\u0000')));
  return key.isEmpty ? const <String>{} : key.split('\u0000').toSet();
});

/// L'église est-elle en direct ? Le temps réel fait foi dès qu'il a répondu ; avant, le
/// `isLive` du catalogue ([catalogFlag]).
bool orgIsLive(WidgetRef ref, String orgId, {bool catalogFlag = false}) {
  if (ref.watch(liveOrgIdsProvider).contains(orgId)) return true;
  return catalogFlag && !ref.watch(livesProvider.select((s) => s.loaded));
}

/// Un direct pour son écran : celui de l'état global s'il est connu (mis à jour en temps réel),
/// sinon chargé depuis l'API.
final liveDetailProvider = FutureProvider.family<LivePublic, String>((ref, id) async {
  final known = ref.read(livesProvider).byId[id];
  if (known != null) return known;
  return ref.read(livesRepositoryProvider).byId(id);
});
