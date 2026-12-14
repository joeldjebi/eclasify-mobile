import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import 'player_controller.dart';
import 'video_controller.dart';

/// Lecture arrêtée, de quoi la rétablir (« Annuler ») : même enseignement, même position.
class ClosedPlayback {
  const ClosedPlayback({
    required this.teaching,
    required this.position,
    required this.wasVideo,
    required this.wasPlaying,
    this.settled,
  });
  final Teaching teaching;
  final Duration position;
  final bool wasVideo;
  final bool wasPlaying;

  /// Fin de l'arrêt des lecteurs natifs (bornée dans le temps) : « Annuler » l'attend avant de relancer.
  final Future<void>? settled;
}

/// Délai au-delà duquel « Annuler » n'attend plus l'arrêt des lecteurs natifs.
const _settleTimeout = Duration(seconds: 4);

/// Ferme toute lecture en cours (audio, vidéo et relais audio d'une vidéo) : la position est
/// enregistrée dans l'historique (reprise), la séance de l'écran verrouillé est libérée.
///
/// Synchrone pour l'interface : à son retour, plus aucune séance n'est affichée (mini-lecteurs
/// masqués, lecteurs vidés). L'arrêt des lecteurs natifs se poursuit en arrière-plan, borné dans
/// le temps, sans jamais bloquer la navigation. Renvoie de quoi annuler, ou null si rien ne jouait.
ClosedPlayback? closePlayback(ProviderContainer ref) {
  final video = ref.read(videoProvider);
  final audio = ref.read(playerProvider);
  final audioNotifier = ref.read(playerProvider.notifier);
  Teaching? teaching;
  var position = Duration.zero;
  var wasVideo = false;
  var wasPlaying = false;
  if (video.showingVideo && video.teaching != null) {
    final c = video.controller!;
    teaching = video.teaching!;
    position = c.value.isInitialized ? c.value.position : Duration.zero;
    wasVideo = true;
    wasPlaying = c.value.isPlaying;
  } else if (audio.teaching != null) {
    teaching = video.teaching ?? audio.teaching!;
    position = audioNotifier.position;
    wasVideo = video.active;
    wasPlaying = audio.playing;
  } else if (video.teaching != null) {
    // Vidéo encore en chargement (ou en erreur) : rien ne jouait, mais la séance est fermée
    teaching = video.teaching!;
    wasVideo = true;
  }
  // La vidéo enregistre sa position puis libère son contrôleur ; l'audio (y compris le relais
  // d'une vidéo en arrière-plan) enregistre la sienne et s'arrête (fin de la séance média).
  // Les deux vident leur état avant leur premier « await » : l'interface est déjà fermée ici.
  final settled = Future.wait([
    _settle(ref.read(videoProvider.notifier).close()),
    _settle(audioNotifier.stop()),
  ]).then((_) {});
  if (teaching == null) return null;
  return ClosedPlayback(teaching: teaching, position: position, wasVideo: wasVideo, wasPlaying: wasPlaying, settled: settled);
}

/// Attente bornée et sans erreur d'un arrêt de lecteur.
Future<void> _settle(Future<void> f) => f.timeout(_settleTimeout).catchError((Object e) {
      debugPrint('[Lecture] fermeture : $e');
    });

/// Rétablit une lecture fermée, au même endroit (le conteneur survit aux widgets démontés).
Future<void> restorePlayback(ProviderContainer ref, ClosedPlayback p) async {
  // Arrêt précédent terminé d'abord (borné) : le lecteur natif ne reçoit pas « arrêt » et
  // « lecture » en même temps
  await p.settled;
  if (p.wasVideo && p.teaching.videoUrl != null) {
    await ref.read(videoProvider.notifier).open(p.teaching);
  } else {
    await ref.read(playerProvider.notifier).play(p.teaching, at: p.position);
    if (!p.wasPlaying) await ref.read(playerProvider.notifier).pause();
  }
}
