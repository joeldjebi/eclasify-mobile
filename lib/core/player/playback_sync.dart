import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';
import '../storage/playback_history.dart';

/// Envois en attente vers le serveur (gardés sur le téléphone : réessayés au prochain envoi).
class PendingSync {
  const PendingSync({this.dirty = const {}, this.deleted = const {}, this.clearAll = false});

  /// Enseignements dont la position n'a pas encore été envoyée.
  final Set<String> dirty;

  /// Enseignements retirés de l'historique, à retirer aussi côté serveur.
  final Set<String> deleted;

  /// « Effacer l'historique » à répercuter côté serveur.
  final bool clearAll;

  bool get isEmpty => dirty.isEmpty && deleted.isEmpty && !clearAll;

  Map<String, dynamic> toJson() => {'dirty': dirty.toList(), 'deleted': deleted.toList(), 'clearAll': clearAll};

  factory PendingSync.fromJson(Map<String, dynamic> j) => PendingSync(
        dirty: ((j['dirty'] as List?) ?? const []).cast<String>().toSet(),
        deleted: ((j['deleted'] as List?) ?? const []).cast<String>().toSet(),
        clearAll: (j['clearAll'] as bool?) ?? false,
      );
}

/// Synchronisation de l'historique et des positions pour un fidèle connecté :
/// à la connexion, fusion téléphone ↔ serveur (la dernière écoute l'emporte), puis envois
/// au fil de l'écoute (au plus toutes les 15 s, et à chaque pause ou arrêt).
/// Sans réseau, les échecs sont ignorés et réessayés au prochain envoi.
class PlaybackSync {
  PlaybackSync(this.ref) {
    ref.listen<Me?>(meProvider, (prev, next) {
      if (next != null && prev?.id != next.id) unawaited(syncNow());
    }, fireImmediately: true);
  }

  final Ref ref;

  /// Envois en attente, rangés par compte (voir account_scope.dart).
  static String pendingKeyFor(String? userId) => AccountData.key(AccountData.playbackSync, userId);

  String? get _userId => ref.read(accountScopeProvider);

  /// Intervalle minimal entre deux envois pendant l'écoute.
  static const throttle = Duration(seconds: 15);

  DateTime? _lastFlush;
  Future<void>? _flushing;

  ApiClient get _api => ref.read(apiProvider);
  bool get _loggedIn => ref.read(meProvider) != null;

  PendingSync get pending => _pendingOf(_userId);

  PendingSync _pendingOf(String? userId) {
    if (userId == null) return const PendingSync();
    final raw = ref.read(prefsProvider).getString(pendingKeyFor(userId));
    if (raw == null) return const PendingSync();
    try {
      return PendingSync.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const PendingSync();
    }
  }

  set pending(PendingSync p) => _setPending(_userId, p);

  /// Sans compte, rien n'est envoyé : rien n'est mis en attente.
  void _setPending(String? userId, PendingSync p) {
    if (userId == null) return;
    ref.read(prefsProvider).setString(pendingKeyFor(userId), jsonEncode(p.toJson()));
  }

  /// Position enregistrée sur le téléphone : à envoyer (tout de suite si [force], sinon au plus toutes les 15 s).
  void progressChanged(String teachingId, {bool force = false}) {
    final p = pending;
    pending = PendingSync(dirty: {...p.dirty, teachingId}, deleted: _without(p.deleted, teachingId), clearAll: p.clearAll);
    if (!_loggedIn) return;
    final last = _lastFlush;
    if (force || last == null || DateTime.now().difference(last) >= throttle) unawaited(flush());
  }

  void removed(String teachingId) {
    final p = pending;
    pending = PendingSync(dirty: _without(p.dirty, teachingId), deleted: {...p.deleted, teachingId}, clearAll: p.clearAll);
    if (_loggedIn) unawaited(flush());
  }

  void cleared() {
    pending = const PendingSync(clearAll: true);
    if (_loggedIn) unawaited(flush());
  }

  /// Une demande d'envoi est arrivée pendant un envoi : il sera refait juste après.
  bool _again = false;

  /// Envoie ce qui est en attente (un envoi à la fois ; une demande pendant un envoi le relance ensuite).
  Future<void> flush() {
    final running = _flushing;
    if (running != null) {
      _again = true;
      return running;
    }
    return _flushing = () async {
      do {
        _again = false;
        await _flush();
      } while (_again);
    }()
        .whenComplete(() => _flushing = null);
  }

  Future<void> _flush() async {
    if (!_loggedIn) return;
    _lastFlush = DateTime.now();
    // Compte de départ : si le compte change pendant l'envoi, on s'arrête (rien n'est mélangé)
    final userId = _userId;
    PendingSync pending() => _pendingOf(userId);
    void setPending(PendingSync p) => _setPending(userId, p);
    var p = pending();
    if (p.isEmpty) return;
    final history = ref.read(playbackHistoryProvider.notifier);
    try {
      if (p.clearAll) {
        await _api.delete<dynamic>('/me/history');
        p = pending();
        setPending(p = PendingSync(dirty: p.dirty, deleted: p.deleted));
      }
      for (final id in p.deleted.toList()) {
        await _api.delete<dynamic>('/me/history/$id');
        if (_userId != userId) return;
        final now = pending();
        setPending(PendingSync(dirty: now.dirty, deleted: _without(now.deleted, id), clearAll: now.clearAll));
      }
      for (final id in p.dirty.toList()) {
        if (_userId != userId) return;
        final e = history.entry(id);
        if (e != null) {
          try {
            // `listenedSec` : écoute réelle cumulée ; `updatedAt` : date de l'écoute sur l'appareil
            // (une écoute hors ligne, mise en file, est ainsi créditée à la synchronisation)
            final res = await _api.put<dynamic>('/me/progress/$id', {
              'positionSec': e.positionSec,
              'durationSec': ?e.durationSec,
              'completed': e.completed,
              'listenedSec': e.listenedSec,
              'updatedAt': e.lastPlayedAt.toUtc().toIso8601String(),
            });
            // Cumul connu du serveur plus grand (autre appareil) : on l'ajoute à la base locale
            final known = res is Map ? (res['listenedSec'] as num?)?.toInt() : null;
            if (known != null && known > e.listenedSec) history.addListened(id, known - e.listenedSec);
          } on ApiException catch (err) {
            // Enseignement retiré du catalogue : inutile de réessayer
            if (err.status != 404) rethrow;
          }
        }
        final now = pending();
        setPending(PendingSync(dirty: _without(now.dirty, id), deleted: now.deleted, clearAll: now.clearAll));
      }
    } catch (_) {
      // Hors ligne ou serveur indisponible : réessayé au prochain envoi
    }
  }

  /// À la connexion : envoie ce qui attend, récupère l'historique du serveur et fusionne.
  /// Les écoutes du téléphone plus récentes que celles du serveur lui sont ensuite envoyées.
  Future<void> syncNow() async {
    if (!_loggedIn) return;
    final history = ref.read(playbackHistoryProvider.notifier);
    try {
      await flush();
      final remote = <HistoryEntry>[];
      for (var page = 1; page <= 2; page++) {
        final data = await _api.get<Map<String, dynamic>>('/me/history', query: {'page': page, 'limit': 100});
        final items = (data['items'] as List).cast<Map<String, dynamic>>();
        for (final j in items) {
          try {
            remote.add(HistoryEntry.fromServer(j));
          } catch (_) {
            // Élément illisible : ignoré
          }
        }
        if (page * 100 >= (data['total'] as int? ?? 0)) break;
      }
      final deleted = pending.deleted;
      final byId = {for (final r in remote) r.id: r};
      history.merge(remote.where((r) => !deleted.contains(r.id)).toList());
      // Écoutes du téléphone absentes du serveur ou plus récentes : à envoyer
      final toSend = ref
          .read(playbackHistoryProvider)
          .where((l) => byId[l.id] == null || l.lastPlayedAt.isAfter(byId[l.id]!.lastPlayedAt))
          .map((l) => l.id)
          .toSet();
      if (toSend.isNotEmpty) {
        final p = pending;
        pending = PendingSync(dirty: {...p.dirty, ...toSend}, deleted: p.deleted, clearAll: p.clearAll);
        await flush();
      }
    } catch (_) {
      // Hors ligne : nouvelle tentative à la prochaine connexion ou au prochain envoi
    }
  }
}

Set<String> _without(Set<String> s, String id) => {...s}..remove(id);

final playbackSyncProvider = Provider<PlaybackSync>((ref) => PlaybackSync(ref));
