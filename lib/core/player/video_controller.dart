import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../api/catalog.dart';
import '../api/models.dart';
import 'background_handoff.dart';
import 'hls_playback.dart';
import 'prefetch.dart';
import 'playback_options.dart';
import 'player_controller.dart';
import 'progress_tracker.dart';
import 'sleep_timer.dart';
import '../api/friendly_errors.dart';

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
/// en audio quand l'app passe en arrière-plan ou que le téléphone se verrouille (commandes de
/// l'écran verrouillé) ; la vidéo reprend à la seconde atteinte par l'audio au retour.
/// La position est mémorisée (reprise de lecture, historique « Récents »).
class VideoController extends Notifier<VideoSession> with WidgetsBindingObserver {
  /// Épisode dont la fin a déjà été traitée.
  String? _endedId;

  /// Contrôleur vidéo en cours (copie de state.controller, pour la destruction du fournisseur).
  VideoPlayerController? _controller;

  late final ProgressTracker _progress = ProgressTracker(ref);
  final _handoff = BackgroundHandoff();

  /// La vidéo jouait au dernier signal du contrôleur (pour repérer les pauses).
  bool _wasPlaying = false;

  /// Numéro de l'ouverture en cours : une vidéo encore en chargement quand la lecture est fermée
  /// (ou qu'une autre est ouverte) s'abandonne au lieu de repartir ou d'afficher une erreur.
  int _generation = 0;

  /// Délai maximal accordé au lecteur natif pour se libérer.
  static const disposeTimeout = Duration(seconds: 3);

  PlaybackOptions get _options => ref.read(playbackOptionsProvider);

  @override
  VideoSession build() {
    ref.read(networkKindProvider); // réseau connu avant la première lecture
    WidgetsBinding.instance.addObserver(this);
    ref.listen(playbackOptionsProvider, (prev, next) {
      final c = state.controller;
      if (c == null) return;
      if (prev?.speed != next.speed) c.setPlaybackSpeed(next.speed);
      _applyLooping();
    });
    ref.listen(sleepTimerProvider, (_, _) => _applyLooping());
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      // L'état n'est plus lisible pendant la destruction : on garde le contrôleur à part
      _controller?.dispose();
    });
    return const VideoSession();
  }

  PlayerController get _audio => ref.read(playerProvider.notifier);

  Future<void> open(Teaching teaching) async {
    if (state.teaching?.id == teaching.id && (state.controller != null || state.audioOnly)) {
      if (state.audioOnly && state.controller != null) await setAudioOnly(false);
      return;
    }
    // Fermeture de la séance précédente, puis séance affichée tout de suite (affiche et
    // chargement) : le lecteur plein écran ne voit jamais une séance vide pendant l'ouverture
    unawaited(ref.read(networkKindProvider.notifier).refresh());
    final closing = close();
    final generation = _generation;
    state = VideoSession(teaching: teaching);
    bool stale() => generation != _generation;
    await closing;
    await _audio.stop();
    if (stale()) return;
    try {
      final full = teaching.hasPlaybackLinks
          ? teaching
          : ref.read(nextEpisodePrefetcherProvider).take(teaching.id) ?? await ref.read(catalogProvider).teaching(teaching.id);
      if (stale()) return;
      final network = ref.read(networkKindProvider);
      if (stale()) return;
      _endedId = null;
      _wasPlaying = false;
      // Réglage « Vidéo en audio seul sur données mobiles » : on ne charge pas l'image du tout
      if (_options.videoAudioOnMobile && network == NetworkKind.mobile && full.hasAudioTrack) {
        state = VideoSession(teaching: full, audioOnly: true);
        await _audio.play(full);
        return;
      }
      await _startVideo(full, generation, network);
    } catch (_) {
      if (stale()) return;
      state = VideoSession(teaching: teaching, error: FriendlyMessages.playback);
    }
  }

  /// Vidéos dont le HLS a échoué en cours de lecture : on les relit en MP4 jusqu'à la fermeture de l'app.
  final _hlsFailed = <String>{};

  /// La source en cours est un HLS (pour le repli sur erreur en cours de lecture).
  bool _activeHls = false;

  /// Délai accordé à l'ouverture d'un HLS avant de se rabattre sur le MP4.
  static const hlsInitTimeout = Duration(seconds: 20);

  /// Charge la vidéo : HLS d'abord (adaptatif ou plafonné selon le mode), repli silencieux sur le MP4.
  /// Reprise à la position enregistrée (ou [at]) dès le chargement, avant le lancement de l'image.
  Future<void> _startVideo(Teaching full, int generation, NetworkKind network, {Duration? at, bool autoplay = true}) async {
    bool stale() => generation != _generation;
    var sources = await resolvePlaybackSources(full, video: true, mode: _options.dataMode, network: network);
    if (_hlsFailed.contains(full.id)) sources = sources.where((s) => !s.hls).toList();
    if (sources.isEmpty) throw StateError('Pas de vidéo.');
    if (stale()) return;
    VideoPlayerController? controller;
    var hls = false;
    await loadWithFallback<void>(
      sources,
      (src) async {
        // Lien vidéo d'origine : la lecture en arrière-plan passe par la piste audio (relais)
        final c = VideoPlayerController.networkUrl(
          src.uri,
          formatHint: src.hls ? VideoFormat.hls : null,
          videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: false),
        );
        _controller = c;
        state = VideoSession(teaching: full, controller: c);
        try {
          await (src.hls ? c.initialize().timeout(hlsInitTimeout) : c.initialize());
        } catch (e) {
          if (_controller == c) _controller = null;
          try {
            await c.dispose().timeout(disposeTimeout);
          } catch (_) {
            // Déjà libéré par close()
          }
          rethrow;
        }
        controller = c;
        hls = src.hls;
      },
      cancelled: stale,
      onFailure: (s, e) => debugPrint('[Vidéo] ${s.label} impossible, repli : $e'),
    );
    final c = controller;
    // Fermée pendant le chargement : le contrôleur a déjà été libéré par close()
    if (c == null || stale()) return;
    _activeHls = hls;
    await c.setPlaybackSpeed(_options.speed);
    c.addListener(() => _onTick(c));
    _applyLooping();
    // Reprise là où la lecture s'était arrêtée (du début si elle était terminée)
    final start = at ?? _progress.startPosition(full);
    if (start > Duration.zero) {
      await c.seekTo(start);
      if (at == null) ref.read(resumeNoticeProvider.notifier).show(start);
    }
    _progress.begin(full, start, c.value.duration);
    if (stale()) return;
    if (autoplay) await c.play();
    if (stale() || state.controller != c) return; // fermée ou autre vidéo ouverte entre-temps
    state = VideoSession(teaching: full, controller: c);
  }

  void _applyLooping() {
    final c = state.controller;
    if (c == null) return;
    c.setLooping(_options.repeatOne && !ref.read(sleepTimerProvider).endOfEpisode);
  }

  /// À chaque signal du contrôleur : fin d'épisode, position toutes les 5 s, pause.
  void _onTick(VideoPlayerController c) {
    _watchEnd(c);
    final t = state.teaching;
    // HLS en erreur en cours de lecture : on relit en MP4, à la même position, sans message
    if (t != null && c.value.hasError && _activeHls && state.controller == c && !state.audioOnly) {
      _activeHls = false;
      _hlsFailed.add(t.id);
      _progress.save(t, c.value.position, c.value.duration, force: true);
      unawaited(_reload());
      return;
    }
    if (t == null || state.controller != c || state.audioOnly || !c.value.isInitialized) return;
    final playing = c.value.isPlaying;
    // Écoute réelle : avancées régulières seulement (pas de saut ni de pause)
    _progress.tick(t, c.value.position, playing: playing, speed: c.value.playbackSpeed, duration: c.value.duration);
    if (playing) {
      _progress.save(t, c.value.position, c.value.duration);
      unawaited(ref.read(nextEpisodePrefetcherProvider).maybe(t, c.value.position, c.value.duration));
    } else if (_wasPlaying && !c.value.isCompleted) {
      _progress.save(t, c.value.position, c.value.duration, force: true);
    }
    _wasPlaying = playing;
  }

  void _watchEnd(VideoPlayerController c) {
    final t = state.teaching;
    if (t == null || state.controller != c || state.audioOnly || !c.value.isCompleted || _endedId == t.id) return;
    _endedId = t.id;
    _onEnded(t);
  }

  /// Fin de la vidéo : minuteur « fin de l'épisode », sinon épisode suivant de la série si activé.
  Future<void> _onEnded(Teaching t) async {
    final d = state.controller?.value.duration ?? Duration(seconds: t.durationSec ?? 0);
    _progress.save(t, d, d, completed: true);
    if (ref.read(sleepTimerProvider.notifier).consumeEpisodeEnd()) return;
    if (_options.autoplayNext) await skipToNeighbor(1);
  }

  /// Lecteur vidéo en erreur (lien de lecture expiré après une longue pause, réseau coupé,
  /// services média réinitialisés au retour d'arrière-plan) : nouveau lien et nouveau contrôleur,
  /// à la position enregistrée, au lieu d'une image figée qu'on ne peut plus relancer.
  Future<void> _reload() async {
    final t = state.teaching;
    if (t == null) return;
    Teaching fresh;
    try {
      fresh = await ref.read(catalogProvider).teaching(t.id);
    } catch (_) {
      fresh = t;
    }
    await close();
    await open(fresh);
  }

  Future<void> toggle() async {
    final c = state.controller;
    if (c == null) return;
    if (c.value.hasError) return _reload();
    if (c.value.isPlaying) return c.pause();
    if (c.value.isCompleted) await c.seekTo(Duration.zero);
    _endedId = null;
    await c.play();
  }

  Future<void> pause() async => state.controller?.pause();

  /// Pause en douceur (une note vocale ou une vidéo de témoignage démarre). Renvoie true si la vidéo jouait.
  Future<bool> pauseGently() async {
    final c = state.controller;
    if (c == null || state.audioOnly || !c.value.isPlaying) return false;
    try {
      for (var i = 3; i >= 0; i--) {
        await c.setVolume(i / 4);
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      await c.pause();
    } finally {
      await c.setVolume(1);
    }
    return true;
  }

  /// Reprise en douceur après un témoignage.
  Future<void> resumeGently() async {
    final c = state.controller;
    if (c == null || state.audioOnly || c.value.isPlaying) return;
    await c.setVolume(0.25);
    unawaited(c.play());
    for (var i = 2; i <= 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await c.setVolume(i / 4);
    }
  }

  Future<void> seekBy(Duration d) async {
    final c = state.controller;
    if (c == null) return;
    await seekTo(skipTarget(c.value.position, d, c.value.duration));
  }

  /// Saut dans la vidéo : la nouvelle position est enregistrée tout de suite.
  Future<void> seekTo(Duration to) async {
    final c = state.controller;
    final t = state.teaching;
    if (c == null || t == null) return;
    _progress.breakListen(); // un saut ne compte pas comme du temps écouté
    await c.seekTo(to);
    if (!state.audioOnly) _progress.save(t, to, c.value.duration, force: true);
  }

  Future<void> skipBackward() => seekBy(Duration(seconds: -_options.skipBack));
  Future<void> skipForward() => seekBy(Duration(seconds: _options.skipForward));

  /// Vitesse de 0,5× à 2×, mémorisée (partagée avec l'audio).
  void setSpeed(double speed) => ref.read(playbackOptionsProvider.notifier).setSpeed(speed);

  /// Épisode voisin dans la série : vidéo dans ce lecteur, audio dans le lecteur audio.
  Future<bool> skipToNeighbor(int offset) async {
    final t = state.teaching;
    final seriesId = t?.series?.id;
    if (t == null || seriesId == null) return false;
    try {
      final series = await ref.read(seriesProvider(seriesId).future);
      final next = neighborInSeries(series.teachings, t.id, offset);
      if (next == null) return false;
      if (next.isVideo) {
        await open(next);
      } else {
        await close();
        await _audio.play(next);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Bascule vidéo ↔ audio seul, à la même seconde.
  Future<void> setAudioOnly(bool on, {bool auto = false, Duration? at}) async {
    final t = state.teaching;
    final c = state.controller;
    if (t == null || on == state.audioOnly) return;
    if (c == null) {
      // Séance démarrée en audio seul (données mobiles) : l'image n'a pas encore été chargée
      if (!on) await _leaveAudioFirst(t);
      return;
    }
    if (on) {
      if (!t.hasAudioTrack) return; // vidéo sans son
      final from = at ?? c.value.position;
      final wasPlaying = c.value.isPlaying;
      // Pause synchrone (avant le relais) : le lecteur vidéo ne relancera pas l'image au retour
      final paused = c.pause();
      _wasPlaying = false;
      _progress.save(t, from, c.value.duration, force: true);
      state = VideoSession(teaching: t, controller: c, audioOnly: true, autoAudio: auto);
      await paused;
      // L'audio part de la même seconde (lecteur audio : arrière-plan, écran verrouillé)
      if (wasPlaying || auto) await _audio.play(t, at: from);
    } else {
      final now = ref.read(playerProvider);
      final audioHasIt = now.teaching?.id == t.id;
      if (c.value.hasError) {
        // Vidéo cassée pendant le relais audio : l'audio enregistre sa position, la vidéo repart de là
        if (audioHasIt) await _audio.stop();
        return _reload();
      }
      final to = at ?? (audioHasIt ? _audio.position : c.value.position);
      final wasPlaying = audioHasIt && now.playing;
      // L'arrêt de l'audio enregistre sa position
      if (audioHasIt) await _audio.stop();
      await c.seekTo(to);
      state = VideoSession(teaching: t, controller: c);
      if (wasPlaying) {
        await c.play();
      } else if (c.value.isPlaying) {
        // Audio en pause (minuteur, commande de l'écran verrouillé) : la vidéo reste en pause
        await c.pause();
      }
      _progress.save(t, to, c.value.duration, force: true);
    }
  }

  /// Retour à la vidéo depuis une séance démarrée en audio seul : l'image se charge à la seconde de l'audio.
  Future<void> _leaveAudioFirst(Teaching t) async {
    final now = ref.read(playerProvider);
    final audioHasIt = now.teaching?.id == t.id;
    final to = audioHasIt ? _audio.position : null;
    final wasPlaying = !audioHasIt || now.playing;
    final generation = _generation;
    state = VideoSession(teaching: t);
    try {
      if (audioHasIt) await _audio.stop();
      if (generation != _generation) return;
      _endedId = null;
      await _startVideo(t, generation, ref.read(networkKindProvider), at: to, autoplay: wasPlaying);
    } catch (_) {
      if (generation != _generation) return;
      state = VideoSession(teaching: t, error: FriendlyMessages.playback);
    }
  }

  Future<void> close() async {
    final t = state.teaching;
    final c = state.controller;
    // En « audio seul », c'est le lecteur audio qui tient la position
    if (t != null && c != null && !state.audioOnly && c.value.isInitialized) {
      if (c.value.isCompleted) {
        _progress.save(t, c.value.duration, c.value.duration, completed: true);
      } else {
        _progress.save(t, c.value.position, c.value.duration, force: true);
      }
    }
    _generation++;
    state = const VideoSession();
    _controller = null;
    if (c == null) return;
    try {
      // Lecteur natif lent à se libérer : la fermeture n'attend pas indéfiniment
      await c.dispose().timeout(disposeTimeout);
    } catch (e) {
      debugPrint('[Vidéo] libération : $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = this.state;
    final c = session.controller;
    if (!session.active || c == null) return;
    final t = session.teaching!;
    // App en arrière-plan : position enregistrée
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.hidden) &&
        !session.audioOnly &&
        c.value.isInitialized) {
      _progress.save(t, c.value.position, c.value.duration, force: true);
    }
    final handoff = _handoff.onLifecycle(
      state,
      videoPlaying: c.value.isPlaying,
      audioOnly: session.audioOnly,
      autoAudio: session.autoAudio,
      hasAudioTrack: t.hasAudioTrack,
      videoPosition: c.value.position,
      audioPosition: ref.read(playerProvider).teaching?.id == t.id ? _audio.position : c.value.position,
    );
    switch (handoff.kind) {
      case HandoffKind.toAudio:
        // Téléphone verrouillé ou app quittée : la prédication continue en audio seul, à la même seconde
        setAudioOnly(true, auto: true, at: handoff.at);
      case HandoffKind.toVideo:
        // Retour dans l'app : la vidéo reprend à la seconde atteinte par l'audio
        setAudioOnly(false, at: handoff.at);
      case HandoffKind.none:
        break;
    }
  }
}

final videoProvider = NotifierProvider<VideoController, VideoSession>(VideoController.new);
