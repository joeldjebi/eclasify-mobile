import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import 'player_controller.dart';
import 'video_controller.dart';

/// Lecture arrêtée, de quoi la rétablir (« Annuler ») : même enseignement, même position.
class ClosedPlayback {
  const ClosedPlayback({required this.teaching, required this.position, required this.wasVideo, required this.wasPlaying});
  final Teaching teaching;
  final Duration position;
  final bool wasVideo;
  final bool wasPlaying;
}

/// Ferme toute lecture en cours (audio, vidéo et relais audio d'une vidéo) : la position est
/// enregistrée dans l'historique (reprise), la séance de l'écran verrouillé est libérée.
/// Renvoie de quoi annuler, ou null si rien ne jouait.
Future<ClosedPlayback?> closePlayback(ProviderContainer ref) async {
  final video = ref.read(videoProvider);
  final audio = ref.read(playerProvider);
  final audioNotifier = ref.read(playerProvider.notifier);
  ClosedPlayback? undo;
  if (video.showingVideo && video.teaching != null) {
    final c = video.controller!;
    undo = ClosedPlayback(
      teaching: video.teaching!,
      position: c.value.isInitialized ? c.value.position : Duration.zero,
      wasVideo: true,
      wasPlaying: c.value.isPlaying,
    );
  } else if (audio.teaching != null) {
    undo = ClosedPlayback(
      teaching: video.teaching ?? audio.teaching!,
      position: audioNotifier.position,
      wasVideo: video.active,
      wasPlaying: audio.playing,
    );
  }
  // La vidéo enregistre sa position puis libère son contrôleur ; l'audio (y compris le relais
  // d'une vidéo en arrière-plan) enregistre la sienne et s'arrête (fin de la séance média).
  await ref.read(videoProvider.notifier).close();
  await audioNotifier.stop();
  return undo;
}

/// Rétablit une lecture fermée, au même endroit (le conteneur survit aux widgets démontés).
Future<void> restorePlayback(ProviderContainer ref, ClosedPlayback p) async {
  if (p.wasVideo && p.teaching.videoUrl != null) {
    await ref.read(videoProvider.notifier).open(p.teaching);
  } else {
    await ref.read(playerProvider.notifier).play(p.teaching, at: p.position);
    if (!p.wasPlaying) await ref.read(playerProvider.notifier).pause();
  }
}
