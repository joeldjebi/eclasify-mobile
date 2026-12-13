import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_controller.dart';
import 'video_controller.dart';

/// État du minuteur de sommeil : une heure de fin, ou « à la fin de l'épisode ».
class SleepTimerState {
  const SleepTimerState({this.endsAt, this.endOfEpisode = false});
  final DateTime? endsAt;
  final bool endOfEpisode;

  bool get active => endsAt != null || endOfEpisode;
}

/// Temps restant avant l'arrêt : jusqu'à l'heure de fin, ou jusqu'à la fin de l'épisode
/// (temps restant de l'épisode, divisé par la vitesse de lecture). Null si inactif ou inconnu.
Duration? sleepRemaining(
  SleepTimerState s,
  DateTime now, {
  Duration position = Duration.zero,
  Duration duration = Duration.zero,
  double speed = 1.0,
}) {
  if (s.endsAt != null) {
    final left = s.endsAt!.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
  if (s.endOfEpisode) {
    if (duration <= Duration.zero) return null;
    final left = duration - position;
    if (left.isNegative) return Duration.zero;
    return Duration(milliseconds: (left.inMilliseconds / (speed <= 0 ? 1 : speed)).round());
  }
  return null;
}

/// Ce que fait le minuteur quand il se déclenche (remplaçable dans les tests).
final sleepActionProvider = Provider<void Function()>((ref) => () {
      ref.read(playerProvider.notifier).pause();
      ref.read(videoProvider.notifier).pause();
    });

/// Minuteur de sommeil, commun au lecteur audio et au lecteur vidéo.
class SleepTimer extends Notifier<SleepTimerState> {
  Timer? _timer;

  @override
  SleepTimerState build() {
    ref.onDispose(() => _timer?.cancel());
    return const SleepTimerState();
  }

  /// Met la lecture en pause après [d].
  void setDuration(Duration d) {
    _timer?.cancel();
    state = SleepTimerState(endsAt: DateTime.now().add(d));
    _timer = Timer(d, () {
      state = const SleepTimerState();
      ref.read(sleepActionProvider)();
    });
  }

  /// Arrête la lecture à la fin de l'épisode en cours (pas d'enchaînement, pas de répétition).
  void setEndOfEpisode() {
    _timer?.cancel();
    state = const SleepTimerState(endOfEpisode: true);
  }

  void cancel() {
    _timer?.cancel();
    state = const SleepTimerState();
  }

  /// Appelé par les lecteurs quand un épisode se termine. Renvoie true si le minuteur
  /// demandait l'arrêt à cet instant : le lecteur ne doit alors rien enchaîner.
  bool consumeEpisodeEnd() {
    if (!state.endOfEpisode) return false;
    cancel();
    return true;
  }
}

final sleepTimerProvider = NotifierProvider<SleepTimer, SleepTimerState>(SleepTimer.new);
