import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../storage/playback_history.dart';
import '../testimony/testimony_prompt.dart';
import 'listen_meter.dart';
import 'playback_sync.dart';
import '../i18n/i18n.dart';

/// Enregistre la position d'écoute d'un lecteur (audio ou vidéo) dans l'historique du téléphone,
/// au plus toutes les 5 s pendant la lecture, et tout de suite sur pause, saut, arrêt, changement
/// d'épisode ou passage en arrière-plan ([force]). Les fidèles connectés sont synchronisés.
class ProgressTracker {
  ProgressTracker(this.ref);
  final Ref ref;

  static const interval = Duration(seconds: 5);

  DateTime? _lastSave;

  /// Écoute réellement cumulée du message en cours (témoignages : 80 % d'écoute réelle).
  final meter = ListenMeter();

  /// Signal de position du lecteur : cumule les avancées régulières (jamais un saut ni une pause).
  void tick(Teaching t, Duration position, {required bool playing, required double speed, Duration? duration}) {
    if (meter.id != t.id) meter.start(t.id, base: ref.read(playbackHistoryProvider.notifier).entry(t.id)?.listenedSec ?? 0);
    meter.tick(position, playing: playing, speed: speed, duration: duration ?? (t.durationSec == null ? null : Duration(seconds: t.durationSec!)));
  }

  /// Saut ou changement de source : la position précédente est oubliée.
  void breakListen() => meter.breakAt();

  void save(Teaching t, Duration position, Duration duration, {bool force = false, bool? completed}) {
    final now = DateTime.now();
    if (!force && completed == null && _lastSave != null && now.difference(_lastSave!) < interval) return;
    _lastSave = now;
    try {
      final history = ref.read(playbackHistoryProvider.notifier);
      // Cumul connu ailleurs (réponse du serveur, autre lecteur) : le nôtre s'y aligne avant d'avancer
      final known = history.entry(t.id)?.listenedSec ?? 0;
      if (meter.id != t.id) meter.start(t.id, base: known);
      meter.raiseTo(t.id, known);
      final listened = meter.seconds;
      history.record(t, position: position, duration: duration, completed: completed, listenedSec: listened);
      ref.read(playbackSyncProvider).progressChanged(t.id, force: force || completed != null);
      // 80 % réellement écoutés : on vérifie le droit de témoigner (relance unique)
      final total = duration.inSeconds > 0 ? duration.inSeconds : t.durationSec;
      if (reachedTestimonyThreshold(listened, total)) {
        ref.read(testimonyPromptProvider.notifier).reached(t);
      }
    } catch (e) {
      // Stockage indisponible : la reprise est perdue pour cette fois, la lecture continue
      debugPrint('Position non enregistrée : $e');
    }
  }

  /// Début de lecture à [start] : l'enseignement remonte en tête de l'historique.
  /// Un enseignement terminé relancé du début reste « terminé » tant que l'écoute n'a pas avancé.
  void begin(Teaching t, Duration start, Duration duration) {
    final prev = ref.read(playbackHistoryProvider.notifier).entry(t.id);
    final keepDone = start == Duration.zero && (prev?.completed ?? false);
    meter.start(t.id, base: prev?.listenedSec ?? 0);
    save(t, start, duration, force: true, completed: keepDone ? true : null);
  }

  /// Début de lecture : position où reprendre (zéro si jamais écouté ou terminé).
  /// Un enseignement terminé (95 % / moins de 5 s restantes) est marqué comme tel et repart du début.
  Duration startPosition(Teaching t) {
    final history = ref.read(playbackHistoryProvider.notifier);
    final entry = history.entry(t.id);
    final from = resumePosition(entry, durationSec: t.durationSec);
    if (entry != null && from == Duration.zero && !entry.completed && isFinished(entry.positionSec, t.durationSec ?? entry.durationSec)) {
      history.record(t, position: Duration.zero, completed: true);
    }
    return from;
  }
}

/// Message « Reprise à 12:34 » affiché brièvement quand une lecture reprend où elle s'était arrêtée.
class ResumeNoticeNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void show(Duration at) => state = AppLanguage.l10n.playbackResumedAt(_clock(at));
  void clear() => state = null;
}

String _clock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

final resumeNoticeProvider = NotifierProvider<ResumeNoticeNotifier, String?>(ResumeNoticeNotifier.new);
