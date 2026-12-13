import 'package:flutter/widgets.dart';

/// Passage de relais vidéo ↔ audio quand l'app passe en arrière-plan.
enum HandoffKind { none, toAudio, toVideo }

class Handoff {
  const Handoff(this.kind, [this.at = Duration.zero]);
  const Handoff.none() : this(HandoffKind.none);
  final HandoffKind kind;

  /// Position à laquelle reprendre dans l'autre lecteur.
  final Duration at;

  @override
  String toString() => 'Handoff($kind, $at)';
}

/// Décide du relais à chaque changement d'état de l'app.
///
/// iOS et Android peuvent suspendre la vidéo dès l'état « inactive » ou « hidden » (avant « paused ») :
/// on retient donc si la vidéo jouait au moment où l'app commence à partir, puis on passe en audio
/// (même seconde) dès « hidden » ou « paused ». Au retour (« resumed »), si le relais était automatique,
/// la vidéo reprend à la position atteinte par l'audio.
class BackgroundHandoff {
  bool _wasPlaying = false;

  Handoff onLifecycle(
    AppLifecycleState state, {
    required bool videoPlaying,
    required bool audioOnly,
    required bool autoAudio,
    required bool hasAudioTrack,
    required Duration videoPosition,
    required Duration audioPosition,
  }) {
    switch (state) {
      case AppLifecycleState.inactive:
        if (!audioOnly) _wasPlaying = videoPlaying || _wasPlaying;
        return const Handoff.none();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        final playing = videoPlaying || _wasPlaying;
        _wasPlaying = false;
        // Vidéo sans piste audio : elle reste en pause (comportement par défaut)
        if (audioOnly || !playing || !hasAudioTrack) return const Handoff.none();
        return Handoff(HandoffKind.toAudio, videoPosition);
      case AppLifecycleState.resumed:
        _wasPlaying = false;
        return autoAudio ? Handoff(HandoffKind.toVideo, audioPosition) : const Handoff.none();
      case AppLifecycleState.detached:
        _wasPlaying = false;
        return const Handoff.none();
    }
  }
}
