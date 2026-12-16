import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../api/catalog.dart';
import '../api/engagement.dart';
import '../auth/auth_controller.dart';
import '../storage/local_store.dart';
import '../api/models.dart';
import 'downloads.dart';
import 'hls_playback.dart';
import 'prefetch.dart';
import 'playback_options.dart';
import 'progress_tracker.dart';
import 'sleep_timer.dart';
import 'video_controller.dart';
import '../api/friendly_errors.dart';

/// Ce que l'interface affiche du lecteur.
class NowPlaying {
  const NowPlaying({
    this.teaching,
    this.playing = false,
    this.loading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.error,
  });

  final Teaching? teaching;
  final bool playing;
  final bool loading;
  final Duration position;
  final Duration duration;
  final double speed;
  final String? error;

  double get progress =>
      duration.inMilliseconds == 0 ? 0 : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1).toDouble();

  NowPlaying copyWith({
    Teaching? teaching,
    bool? playing,
    bool? loading,
    Duration? position,
    Duration? duration,
    double? speed,
    String? error,
    bool clearError = false,
  }) =>
      NowPlaying(
        teaching: teaching ?? this.teaching,
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        speed: speed ?? this.speed,
        error: clearError ? null : (error ?? this.error),
      );
}

/// Lecteur unique de l'app : lecture en arrière-plan et sur l'écran verrouillé
/// (just_audio_background), reprise de l'écoute là où elle s'était arrêtée, statistiques d'écoute.
class PlayerController extends Notifier<NowPlaying> with WidgetsBindingObserver {
  final AudioPlayer _player = AudioPlayer();
  final _subs = <StreamSubscription<dynamic>>[];
  DateTime? _listenStart;
  int _listenedSeconds = 0;

  late final ProgressTracker _progress = ProgressTracker(ref);

  /// Enseignement dont la piste est chargée dans le lecteur (null pendant un changement d'épisode).
  String? _sourceId;

  /// Sources de repli non encore essayées pour la piste chargée (HLS d'abord, fichier ensuite).
  List<PlaybackSource> _fallbacks = [];
  bool _recovering = false;

  /// Épisode dont la fin a déjà été traitée (le flux d'état peut répéter « terminé »).
  String? _endedId;

  /// Numéro de la demande en cours (lancement ou arrêt) : un lancement encore en chargement
  /// quand la lecture est fermée (ou qu'un autre épisode est lancé) s'abandonne au lieu de
  /// relancer le son ou de réafficher le lecteur.
  int _generation = 0;

  /// Délai maximal accordé au lecteur natif pour s'arrêter (séance de l'écran verrouillé) :
  /// au-delà, la fermeture n'attend plus (l'interface, elle, est déjà fermée).
  static const stopTimeout = Duration(seconds: 3);

  PlaybackOptions get _options => ref.read(playbackOptionsProvider);

  @override
  NowPlaying build() {
    ref.read(networkKindProvider); // réseau connu avant la première lecture
    WidgetsBinding.instance.addObserver(this);
    // Répéter l'épisode, sauf si le minuteur doit l'arrêter à sa fin
    ref.listen(playbackOptionsProvider, (prev, next) {
      if (prev?.speed != next.speed) {
        _player.setSpeed(next.speed);
        state = state.copyWith(speed: next.speed);
      }
      _applyLoopMode();
    });
    ref.listen(sleepTimerProvider, (_, _) => _applyLoopMode());
    _subs.addAll([
      _player.playerStateStream.listen((s) {
        final loading = s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering;
        state = state.copyWith(playing: s.playing, loading: loading);
        if (s.playing) {
          _listenStart ??= DateTime.now();
        } else {
          _accumulate();
          _progress.breakListen();
          // Pause : position enregistrée tout de suite
          if (s.processingState == ProcessingState.ready) _saveProgress(force: true);
        }
        if (s.processingState == ProcessingState.completed) _onEnded();
      }),
      _player.positionStream.listen((p) {
        state = state.copyWith(position: p);
        _tickListen(p);
        _maybeQualify(p);
        _maybePrefetch(p);
        if (_player.playing && p > Duration.zero) _saveProgress();
      }),
      // Erreur HLS en cours de lecture (jeton de segment expiré, réseau instable) : repli silencieux
      _player.errorStream.listen(_recover),
      _player.durationStream.listen((d) => state = state.copyWith(duration: d ?? Duration.zero)),
    ]);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      for (final s in _subs) {
        s.cancel();
      }
      _player.dispose();
    });
    return NowPlaying(speed: _options.speed);
  }

  /// Erreur de lecture : si un fichier de repli existe, il reprend à la position atteinte, sans message.
  Future<void> _recover(Object error) async {
    final t = state.teaching;
    if (t == null || _sourceId != t.id || _fallbacks.isEmpty || _recovering) return;
    _recovering = true;
    final generation = _generation;
    final at = _player.position;
    final wasPlaying = _player.playing;
    _progress.breakListen();
    final remaining = _fallbacks;
    debugPrint('[Lecture] erreur en cours de lecture, repli : $error');
    final tag = _player.sequenceState.currentSource?.tag;
    try {
      await loadWithFallback<Duration?>(
        remaining,
        (src) {
          _fallbacks = remaining.skip(remaining.indexOf(src) + 1).toList();
          return _player.setAudioSource(AudioSource.uri(src.uri, tag: tag), initialPosition: at);
        },
        cancelled: () => generation != _generation,
      );
      if (generation != _generation) return;
      if (wasPlaying) unawaited(_player.play());
    } catch (e) {
      if (generation != _generation) return;
      state = state.copyWith(loading: false, error: FriendlyMessages.playback);
    } finally {
      _recovering = false;
    }
  }

  /// Écoute réelle : cumule les avancées régulières de la position (jamais un saut ni une pause).
  void _tickListen(Duration p) {
    final t = state.teaching;
    if (t == null || _sourceId != t.id) return;
    _progress.tick(t, p, playing: _player.playing, speed: _player.speed, duration: _player.duration ?? state.duration);
  }

  void _maybePrefetch(Duration p) {
    final t = state.teaching;
    if (t == null || !_player.playing || _sourceId != t.id) return;
    final d = _player.duration ?? state.duration;
    unawaited(ref.read(nextEpisodePrefetcherProvider).maybe(t, p, d));
  }

  void _applyLoopMode() {
    final loop = _options.repeatOne && !ref.read(sleepTimerProvider).endOfEpisode;
    _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
  }

  /// Fin d'un épisode : minuteur « fin de l'épisode », sinon épisode suivant de la série si activé.
  Future<void> _onEnded() async {
    final t = state.teaching;
    if (t == null || _endedId == t.id) return;
    _endedId = t.id;
    final video = ref.read(videoProvider.notifier);
    // Audio seul d'une vidéo : la séance vidéo se termine avec l'épisode
    if (ref.read(videoProvider).teaching?.id == t.id) await video.close();
    _progress.save(t, state.duration, state.duration, completed: true);
    await _reportListen();
    if (ref.read(sleepTimerProvider.notifier).consumeEpisodeEnd()) return;
    if (_options.autoplayNext) await skipToNeighbor(1);
  }

  /// Lance un enseignement : fichier téléchargé s'il existe, sinon le lien d'écoute.
  /// Sans [at], la lecture reprend là où elle s'était arrêtée (du début si l'enseignement était terminé).
  Future<void> play(Teaching teaching, {Duration? at}) async {
    if (state.teaching?.id == teaching.id) {
      if (at != null) await _player.seek(at);
      if (!state.playing) await _player.play();
      return;
    }
    // Changement d'épisode : la position du précédent est enregistrée
    unawaited(ref.read(networkKindProvider.notifier).refresh());
    _saveProgress(force: true);
    _sourceId = null;
    // Statistique d'écoute du précédent envoyée en arrière-plan : le lecteur affiche tout de suite
    // le nouvel épisode (jamais d'écran vide en attendant le réseau)
    unawaited(_reportListen());
    _endedId = null;
    final generation = ++_generation;
    state = NowPlaying(teaching: teaching, loading: true, speed: _options.speed);
    bool stale() => generation != _generation;
    try {
      final local = ref.read(downloadsProvider)[teaching.id];
      if (local == null && !teaching.hasAudioTrack && teaching.isVideo && teaching.videoUrl != null) {
        throw StateError('Cette vidéo n’a pas de piste audio.');
      }
      // Détail préchargé (épisode suivant), sinon celui qu'on a, sinon l'API
      final full = local != null || teaching.hasPlaybackLinks
          ? teaching
          : ref.read(nextEpisodePrefetcherProvider).take(teaching.id) ?? await ref.read(catalogProvider).teaching(teaching.id);
      if (stale()) return;
      final tag = MediaItem(
        id: full.id,
        title: full.title,
        artist: full.preacher.fullName,
        album: full.org.name,
        artUri: full.coverUrl == null ? null : Uri.parse(full.coverUrl!),
      );
      final sources = local != null
          ? [PlaybackSource(Uri.file(local.path), hls: false, label: 'local')]
          : await resolvePlaybackSources(full, video: false, mode: _options.dataMode, network: ref.read(networkKindProvider));
      if (sources.isEmpty) throw StateError('Pas de piste audio.');
      if (stale()) return;
      state = state.copyWith(teaching: full);
      final start = at ?? _progress.startPosition(full);
      _progress.begin(full, start, Duration(seconds: full.durationSec ?? 0));
      if (at == null && start > Duration.zero) ref.read(resumeNoticeProvider.notifier).show(start);
      // HLS d'abord, puis repli silencieux sur le m4a ; la reprise à la position enregistrée se fait au chargement
      _fallbacks = [];
      await loadWithFallback<Duration?>(
        sources,
        (src) {
          _fallbacks = sources.skip(sources.indexOf(src) + 1).toList();
          return _player.setAudioSource(local != null ? AudioSource.file(local.path, tag: tag) : AudioSource.uri(src.uri, tag: tag),
              initialPosition: start);
        },
        cancelled: stale,
        onFailure: (s, e) => debugPrint('[Lecture] ${s.label} impossible, repli : $e'),
      );
      // Lecture fermée (ou autre épisode lancé) pendant le chargement : on ne relance rien
      if (stale()) return;
      _sourceId = full.id;
      await _player.setSpeed(_options.speed);
      if (stale()) return;
      _applyLoopMode();
      unawaited(_player.play());
    } catch (e) {
      if (stale()) return;
      debugPrint('[Lecture] $e');
      state = state.copyWith(loading: false, error: troubleKind(e) == TroubleKind.offline ? FriendlyMessages.offline : FriendlyMessages.playback);
    }
  }

  Future<void> toggle() async {
    if (state.playing) return _player.pause();
    // Épisode terminé : « Lecture » le reprend au début
    if (_player.processingState == ProcessingState.completed) await _player.seek(Duration.zero);
    _endedId = null;
    await _player.play();
  }

  Future<void> pause() => _player.pause();

  /// Pause en douceur (une note vocale ou une vidéo de témoignage démarre) : le volume descend,
  /// puis la lecture s'arrête et le volume est remis. Renvoie true si le message jouait.
  Future<bool> pauseGently() async {
    if (!state.playing) return false;
    try {
      for (var i = 3; i >= 0; i--) {
        await _player.setVolume(i / 4);
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      await _player.pause();
    } finally {
      await _player.setVolume(1);
    }
    return true;
  }

  /// Reprise en douceur après un témoignage : le volume remonte.
  Future<void> resumeGently() async {
    if (state.teaching == null || state.playing) return;
    await _player.setVolume(0.25);
    unawaited(_player.play());
    for (var i = 2; i <= 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await _player.setVolume(i / 4);
    }
  }

  Future<void> seekBy(Duration delta) => _seek(skipTarget(state.position, delta, state.duration));

  /// Saut dans l'épisode : la nouvelle position est enregistrée tout de suite.
  Future<void> _seek(Duration to) async {
    _progress.breakListen(); // un saut ne compte pas comme du temps écouté
    await _player.seek(to);
    state = state.copyWith(position: to);
    _saveProgress(force: true);
  }

  /// Sauts réglés dans les options (10, 15 ou 30 s).
  Future<void> skipBackward() => seekBy(Duration(seconds: -_options.skipBack));
  Future<void> skipForward() => seekBy(Duration(seconds: _options.skipForward));

  Future<void> seekTo(double fraction) => _seek(state.duration * fraction);

  /// Vitesse de 0,5× à 2×, mémorisée (partagée avec la vidéo).
  void setSpeed(double speed) => ref.read(playbackOptionsProvider.notifier).setSpeed(speed);

  /// Épisode voisin dans la série (+1 suivant, −1 précédent) ; renvoie false s'il n'y en a pas.
  Future<bool> skipToNeighbor(int offset) async {
    final t = state.teaching;
    final seriesId = t?.series?.id;
    if (t == null || seriesId == null) return false;
    try {
      final series = await ref.read(seriesProvider(seriesId).future);
      final next = neighborInSeries(series.teachings, t.id, offset);
      if (next == null) return false;
      await play(next);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Arrête la lecture : position enregistrée (reprise), lecteur vidé tout de suite (mini-lecteur
  /// et lecteur plein écran disparaissent sans attendre), puis arrêt du lecteur natif et fin de la
  /// séance de l'écran verrouillé, bornés dans le temps ; la statistique d'écoute part en arrière-plan.
  Future<void> stop() async {
    _saveProgress(force: true);
    _sourceId = null;
    _endedId = null;
    _generation++;
    final report = _reportListen();
    state = NowPlaying(speed: _options.speed);
    unawaited(report);
    try {
      await _player.stop().timeout(stopTimeout);
    } catch (e) {
      // Lecteur natif lent ou déjà libéré : l'interface est déjà fermée, rien à attendre
      debugPrint('[Lecture] arrêt : $e');
    }
  }

  // ── Reprise de l'écoute ──

  /// Position actuelle (pour reprendre la vidéo au même endroit).
  Duration get position => _player.position;

  /// Enregistre la position de l'épisode en cours (au plus toutes les 5 s, sauf si [force]).
  void _saveProgress({bool force = false}) {
    final t = state.teaching;
    if (t == null || _sourceId != t.id) return;
    final p = _player.position;
    final d = _player.duration ?? state.duration;
    // Fin d'épisode déjà traitée : ne pas écraser « terminé » par la position zéro
    if (_endedId == t.id && p == Duration.zero) return;
    _progress.save(t, p, d, force: force);
  }

  /// App en arrière-plan ou fermée : la position est enregistrée (l'audio, lui, continue).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(ref.read(networkKindProvider.notifier).refresh());
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) _saveProgress(force: true);
  }

  // ── Statistiques d'écoute ──

  /// Enseignement déjà signalé comme écoute qualifiée pendant cette lecture.
  String? _qualifiedId;

  /// Fidèle sans compte : l'écoute qualifiée est signalée dès le seuil franchi (25 % / 10 min).
  /// Les fidèles connectés sont comptés par le serveur via la synchronisation de la position.
  void _maybeQualify(Duration p) {
    final t = state.teaching;
    if (t == null || _qualifiedId == t.id || !_player.playing) return;
    final duration = (_player.duration ?? state.duration).inSeconds;
    if (p.inSeconds < qualifyingThresholdSec(duration > 0 ? duration : t.durationSec)) return;
    _qualifiedId = t.id;
    if (ref.read(meProvider) != null) return;
    ref.read(engagementProvider).qualifyListen(t.id, p.inSeconds, ref.read(deviceIdProvider));
  }
  void _accumulate() {
    if (_listenStart != null) {
      _listenedSeconds += DateTime.now().difference(_listenStart!).inSeconds;
      _listenStart = null;
    }
  }

  Future<void> _reportListen() async {
    _accumulate();
    final id = state.teaching?.id;
    final seconds = _listenedSeconds;
    final position = state.position.inSeconds;
    _listenedSeconds = 0;
    if (id == null || seconds < 5) return;
    try {
      // Position atteinte + identifiant anonyme de l'appareil : écoute qualifiée (classements)
      await ref.read(catalogProvider).recordListen(id, seconds, positionSec: position, deviceId: ref.read(deviceIdProvider));
    } catch (_) {
      // Statistique non bloquante : perdue si le réseau manque
    }
  }
}

final playerProvider = NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);
