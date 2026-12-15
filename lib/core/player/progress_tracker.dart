import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../storage/playback_history.dart';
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

  void save(Teaching t, Duration position, Duration duration, {bool force = false, bool? completed}) {
    final now = DateTime.now();
    if (!force && completed == null && _lastSave != null && now.difference(_lastSave!) < interval) return;
    _lastSave = now;
    try {
      ref.read(playbackHistoryProvider.notifier).record(t, position: position, duration: duration, completed: completed);
      ref.read(playbackSyncProvider).progressChanged(t.id, force: force || completed != null);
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
