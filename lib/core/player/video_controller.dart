import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../api/catalog.dart';
import '../api/models.dart';
import '../storage/local_store.dart';
import 'player_controller.dart';

/// Séance vidéo en cours.
class VideoSession {
  const VideoSession({this.teaching, this.controller, this.audioOnly = false, this.autoAudio = false, this.error});
  final Teaching? teaching;
  final VideoPlayerController? controller;

  /// L'utilisateur écoute en « audio seul » (lecteur audio, arrière-plan, écran verrouillé).
  final bool audioOnly;

  /// Passage en audio seul automatique (app quittée, téléphone verrouillé) : la vidéo reprendra au retour.
  final bool autoAudio;
  final String? error;

  bool get active => teaching != null;
  bool get showingVideo => active && !audioOnly && controller != null;
}

/// Lecture vidéo des prédications, avec bascule « audio seul » et passage automatique
/// en audio quand l'app passe en arrière-plan (la vidéo reprend à la même seconde au retour).
class VideoController extends Notifier<VideoSession> with WidgetsBindingObserver {
  @override
  VideoSession build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      state.controller?.dispose();
    });
    return const VideoSession();
  }

  PlayerController get _audio => ref.read(playerProvider.notifier);

  Future<void> open(Teaching teaching) async {
    if (state.teaching?.id == teaching.id && state.controller != null) {
      if (state.audioOnly) await setAudioOnly(false);
      return;
    }
    await close();
    await _audio.stop();
    try {
      final full = teaching.videoUrl != null ? teaching : await ref.read(catalogProvider).teaching(teaching.id);
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(full.videoUrl!),
        videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: false),
      );
      state = VideoSession(teaching: full, controller: controller);
      await controller.initialize();
      final saved = _audio.savedSeconds(full.id);
      if (saved > 0 && saved < controller.value.duration.inSeconds - 5) {
        await controller.seekTo(Duration(seconds: saved));
      }
      await controller.play();
      ref.read(historyProvider.notifier).push(StoredItem(
            id: full.id,
            title: full.title,
            subtitle: full.org.name,
            seed: full.org.id,
            durationSec: full.durationSec,
          ));
      state = VideoSession(teaching: full, controller: controller);
    } catch (_) {
      state = VideoSession(teaching: teaching, error: 'Lecture de la vidéo impossible. Vérifiez votre connexion.');
    }
  }

  Future<void> toggle() async {
    final c = state.controller;
    if (c == null) return;
    c.value.isPlaying ? await c.pause() : await c.play();
  }

  Future<void> seekBy(Duration d) async {
    final c = state.controller;
    if (c == null) return;
    await c.seekTo(c.value.position + d);
  }

  /// Bascule vidéo ↔ audio seul, à la même seconde.
  Future<void> setAudioOnly(bool on, {bool auto = false}) async {
    final t = state.teaching;
    final c = state.controller;
    if (t == null || c == null || on == state.audioOnly) return;
    if (on) {
      if (t.streamUrl == null) return; // vidéo sans son
      final at = c.value.position;
      final wasPlaying = c.value.isPlaying;
      await c.pause();
      state = VideoSession(teaching: t, controller: c, audioOnly: true, autoAudio: auto);
      if (wasPlaying || auto) await _audio.play(t, at: at);
    } else {
      final at = _audio.position;
      final wasPlaying = ref.read(playerProvider).playing;
      await _audio.stop();
      await c.seekTo(at);
      state = VideoSession(teaching: t, controller: c);
      if (wasPlaying) await c.play();
    }
  }

  Future<void> close() async {
    final t = state.teaching;
    final c = state.controller;
    if (t != null && c != null) _audio.rememberPosition(t.id, c.value.position);
    state = const VideoSession();
    await c?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = this.state;
    final c = session.controller;
    if (!session.active || c == null) return;
    if (state == AppLifecycleState.paused && !session.audioOnly && c.value.isPlaying) {
      // Téléphone verrouillé ou app quittée : la prédication continue en audio seul
      setAudioOnly(true, auto: true);
    } else if (state == AppLifecycleState.resumed && session.autoAudio) {
      setAudioOnly(false);
    }
  }
}

final videoProvider = NotifierProvider<VideoController, VideoSession>(VideoController.new);
