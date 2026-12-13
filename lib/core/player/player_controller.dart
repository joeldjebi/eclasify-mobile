import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../api/catalog.dart';
import '../api/models.dart';
import '../storage/local_store.dart';
import 'downloads.dart';
import 'playback_options.dart';
import 'sleep_timer.dart';
import 'video_controller.dart';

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
/// (just_audio_background), reprise de l'écoute, statistiques d'écoute.
class PlayerController extends Notifier<NowPlaying> {
  final AudioPlayer _player = AudioPlayer();
  final _subs = <StreamSubscription<dynamic>>[];
  DateTime? _listenStart;
  int _listenedSeconds = 0;

  static const _positionsKey = 'eclesify.positions';

  /// Épisode dont la fin a déjà été traitée (le flux d'état peut répéter « terminé »).
  String? _endedId;

  PlaybackOptions get _options => ref.read(playbackOptionsProvider);

  @override
  NowPlaying build() {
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
        }
        if (s.processingState == ProcessingState.completed) _onEnded();
      }),
      _player.positionStream.listen((p) {
        state = state.copyWith(position: p);
        if (p.inSeconds % 5 == 0) _savePosition(p);
      }),
      _player.durationStream.listen((d) => state = state.copyWith(duration: d ?? Duration.zero)),
    ]);
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      _player.dispose();
    });
    return NowPlaying(speed: _options.speed);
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
    _savePosition(Duration.zero);
    await _reportListen();
    if (ref.read(sleepTimerProvider.notifier).consumeEpisodeEnd()) return;
    if (_options.autoplayNext) await skipToNeighbor(1);
  }

  /// Lance un enseignement : fichier téléchargé s'il existe, sinon le lien d'écoute.
  Future<void> play(Teaching teaching, {Duration? at}) async {
    if (state.teaching?.id == teaching.id) {
      if (at != null) await _player.seek(at);
      if (!state.playing) await _player.play();
      return;
    }
    await _reportListen();
    _endedId = null;
    state = NowPlaying(teaching: teaching, loading: true, speed: _options.speed);
    try {
      final local = ref.read(downloadsProvider)[teaching.id];
      if (local == null && teaching.streamUrl == null && teaching.isVideo && teaching.videoUrl != null) {
        throw StateError('Cette vidéo n’a pas de piste audio.');
      }
      final full = local != null || teaching.streamUrl != null
          ? teaching
          : await ref.read(catalogProvider).teaching(teaching.id);
      final tag = MediaItem(
        id: full.id,
        title: full.title,
        artist: full.preacher.fullName,
        album: full.org.name,
        artUri: full.coverUrl == null ? null : Uri.parse(full.coverUrl!),
      );
      if (local == null && full.streamUrl == null) throw StateError('Pas de piste audio.');
      final source = local != null
          ? AudioSource.file(local.path, tag: tag)
          : AudioSource.uri(Uri.parse(full.streamUrl!), tag: tag);
      state = state.copyWith(teaching: full);
      ref.read(historyProvider.notifier).push(StoredItem(
            id: full.id,
            title: full.title,
            subtitle: full.org.name,
            seed: full.org.id,
            durationSec: full.durationSec,
          ));
      await _player.setAudioSource(source, initialPosition: at ?? _savedPosition(full.id));
      await _player.setSpeed(_options.speed);
      _applyLoopMode();
      unawaited(_player.play());
    } catch (e) {
      state = state.copyWith(loading: false, error: 'Lecture impossible. Vérifiez votre connexion.');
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

  Future<void> seekBy(Duration delta) => _player.seek(skipTarget(state.position, delta, state.duration));

  /// Sauts réglés dans les options (10, 15 ou 30 s).
  Future<void> skipBackward() => seekBy(Duration(seconds: -_options.skipBack));
  Future<void> skipForward() => seekBy(Duration(seconds: _options.skipForward));

  Future<void> seekTo(double fraction) => _player.seek(state.duration * fraction);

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

  Future<void> stop() async {
    await _player.stop();
    await _reportListen();
    state = NowPlaying(speed: _options.speed);
  }

  // ── Reprise de l'écoute ──
  Map<String, int> get _positions {
    final raw = ref.read(prefsProvider).getString(_positionsKey);
    return raw == null ? {} : Map<String, int>.from(jsonDecode(raw) as Map);
  }

  Duration _savedPosition(String id) => Duration(seconds: _positions[id] ?? 0);

  /// Position actuelle (pour reprendre la vidéo au même endroit).
  Duration get position => _player.position;

  /// Mémorise une position (lecture vidéo).
  void rememberPosition(String id, Duration p) =>
      ref.read(prefsProvider).setString(_positionsKey, jsonEncode({..._positions, id: p.inSeconds}));

  /// Position mémorisée (pour l'historique et la barre de progression des listes).
  int savedSeconds(String id) => _positions[id] ?? 0;

  void _savePosition(Duration p) {
    final id = state.teaching?.id;
    if (id == null) return;
    ref.read(prefsProvider).setString(_positionsKey, jsonEncode({..._positions, id: p.inSeconds}));
  }

  // ── Statistiques d'écoute ──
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
    _listenedSeconds = 0;
    if (id == null || seconds < 5) return;
    try {
      await ref.read(catalogProvider).recordListen(id, seconds);
    } catch (_) {
      // Statistique non bloquante : perdue si le réseau manque
    }
  }
}

final playerProvider = NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);
