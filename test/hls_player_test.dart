import 'dart:async';

import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/audio_language.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

// Les vrais contrôleurs (PlayerController, VideoController) contre des plateformes natives factices :
// source HLS ou repli, reprise à la position dès le chargement, bascule vidéo → audio seul qui garde
// la position, démarrage en audio seul sur données mobiles. Le décodage HLS lui-même n'est pas testable ici.

// ── Audio (just_audio) factice ──

class _Load {
  _Load(this.uri, this.initialPosition);
  final String uri;
  final Duration? initialPosition;
}

class _FakeAudioPlatform extends JustAudioPlatform {
  final loads = <_Load>[];
  final players = <_FakeAudioPlayer>[];

  /// Les URL qui se terminent par l'un de ces suffixes refusent de se charger.
  final failing = <String>[];

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final p = _FakeAudioPlayer(request.id, this);
    players.add(p);
    return p;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest request) async => DisposeAllPlayersResponse();
}

class _FakeAudioPlayer extends AudioPlayerPlatform {
  _FakeAudioPlayer(super.id, this.platform);
  final _FakeAudioPlatform platform;
  final _events = StreamController<PlaybackEventMessage>.broadcast(sync: true);
  Duration position = Duration.zero;
  bool playing = false;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  void _emit(ProcessingStateMessage s, {int? errorCode, String? errorMessage}) => _events.add(PlaybackEventMessage(
        errorCode: errorCode,
        errorMessage: errorMessage,
        processingState: s,
        updateTime: DateTime.now(),
        updatePosition: position,
        bufferedPosition: position,
        duration: const Duration(minutes: 68),
        icyMetadata: null,
        currentIndex: 0,
        androidAudioSessionId: null,
      ));

  /// L'écoute avance : événement de position, comme le fait la plateforme.
  void moveTo(Duration d) {
    position = d;
    _emit(ProcessingStateMessage.ready);
  }

  void failNow() => _emit(ProcessingStateMessage.idle, errorCode: 403, errorMessage: 'segment refusé');

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    // just_audio enveloppe la piste dans une liste de lecture : on lit l'URL de la première source
    var msg = request.audioSourceMessage;
    while (msg is ConcatenatingAudioSourceMessage) {
      msg = msg.children.first;
    }
    final uri = (msg as UriAudioSourceMessage).uri;
    platform.loads.add(_Load(uri, request.initialPosition));
    if (platform.failing.any(uri.endsWith)) throw PlatformException(code: 'abort', message: 'Source error');
    position = request.initialPosition ?? Duration.zero;
    _emit(ProcessingStateMessage.ready);
    return LoadResponse(duration: const Duration(minutes: 68));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    playing = true;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    playing = false;
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    position = request.position ?? position;
    return SeekResponse();
  }

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async => SetSpeedResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest request) async => SetShuffleOrderResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(SetAndroidAudioAttributesRequest request) async =>
      SetAndroidAudioAttributesResponse();
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async => DisposeResponse();
}

// ── Vidéo (video_player) factice ──

class _FakeVideoPlatform extends VideoPlayerPlatform {
  final created = <({String uri, VideoFormat? format})>[];
  final positions = <int, Duration>{};
  final playing = <int, bool>{};
  final _events = <int, StreamController<VideoEvent>>{};
  int disposed = 0;

  /// Les URL en `.m3u8` échouent à l'ouverture.
  bool failHls = false;

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async => _create(dataSource);
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => _create(options.dataSource);

  int _create(DataSource ds) {
    created.add((uri: ds.uri!, format: ds.formatHint));
    final id = created.length;
    final events = StreamController<VideoEvent>();
    _events[id] = events;
    positions[id] = Duration.zero;
    scheduleMicrotask(() {
      if (failHls && ds.uri!.endsWith('.m3u8')) {
        events.addError(PlatformException(code: 'VideoError', message: 'Failed to load HLS'));
      } else {
        events.add(VideoEvent(eventType: VideoEventType.initialized, duration: const Duration(minutes: 68), size: const Size(854, 480)));
      }
    });
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) async {
    disposed++;
    await _events.remove(playerId)?.close();
  }

  @override
  Future<void> play(int playerId) async => playing[playerId] = true;
  @override
  Future<void> pause(int playerId) async => playing[playerId] = false;
  @override
  Future<void> seekTo(int playerId, Duration position) async => positions[playerId] = position;
  @override
  Future<Duration> getPosition(int playerId) async => positions[playerId] ?? Duration.zero;
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

class _Net extends NetworkKindNotifier {
  static NetworkKind kind = NetworkKind.wifi;
  @override
  NetworkKind build() => kind;
  @override
  Future<void> refresh() async {}
}

class _Catalog implements CatalogRepository {
  _Catalog(this.items);
  final Map<String, Teaching> items;
  @override
  Future<Teaching> teaching(String id) async => items[id]!;
  @override
  Future<void> recordListen(String teachingId, int seconds, {int? positionSec, String? deviceId}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Teaching _t({bool video = false, bool hls = true, bool audioHls = true, bool stream = true, String id = 't-1', List<AudioTrack>? tracks}) => Teaching(
      audioTracks: tracks,
      language: 'fr',
      id: id,
      title: 'La croix',
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'Grâce', lastName: 'Bamba'),
      branchId: 'b',
      branchName: 'Cocody',
      org: OrgSummary(id: 'o', name: 'Source de Vie', slug: 'source'),
      durationSec: 4080,
      mediaKind: video ? 'VIDEO' : 'AUDIO',
      streamUrl: stream ? 'https://exemple.test/a.m4a' : null,
      videoUrl: video ? 'https://exemple.test/v.mp4' : null,
      hlsUrl: hls ? 'https://api.exemple.test/api/v1/hls/jeton/${video ? 'video' : 'audio'}/master.m3u8' : null,
      audioHlsUrl: video && audioHls ? 'https://api.exemple.test/api/v1/hls/jeton/audio/master.m3u8' : null,
      hlsQualities: const [
        HlsQuality(id: 'light', type: 'audio', bitrate: 48000, peakBitrate: 52000),
        HlsQuality(id: 'standard', type: 'audio', bitrate: 64000, peakBitrate: 70000),
        HlsQuality(id: '240p', type: 'video', height: 240, bitrate: 200000, peakBitrate: 260000),
        HlsQuality(id: '360p', type: 'video', height: 360, bitrate: 400000, peakBitrate: 520000),
        HlsQuality(id: '480p', type: 'video', height: 480, bitrate: 700000, peakBitrate: 900000),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAudioPlatform audio;
  late _FakeVideoPlatform video;
  late ProviderContainer c;

  Future<void> setup({Map<String, Object> prefs = const {}, Teaching? detail}) async {
    SharedPreferences.setMockInitialValues(prefs);
    // audio_session (focus audio) : réponse factice
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.ryanheise.audio_session'), (call) async => true);
    audio = _FakeAudioPlatform();
    JustAudioPlatform.instance = audio;
    video = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = video;
    _Net.kind = NetworkKind.wifi;
    final sp = await SharedPreferences.getInstance();
    c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(sp),
      networkKindProvider.overrideWith(_Net.new),
      catalogProvider.overrideWithValue(_Catalog({'t-1': detail ?? _t(), 'v-1': _t(video: true, id: 'v-1')})),
    ]);
    addTearDown(c.dispose);
  }

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

  group('lecteur audio', () {
    test('HLS d’abord, repris à la position demandée dès le chargement', () async {
      await setup();
      await c.read(playerProvider.notifier).play(_t(), at: const Duration(minutes: 12, seconds: 5));
      // Audio : droit à la variante (pas de master à lire d'abord)
      expect(audio.loads.map((l) => l.uri), ['https://api.exemple.test/api/v1/hls/jeton/audio/standard.m3u8']);
      expect(audio.loads.single.initialPosition, const Duration(minutes: 12, seconds: 5));
      expect(c.read(playerProvider).error, isNull);
    });

    test('hlsUrl absent : le m4a actuel, comme avant', () async {
      await setup();
      await c.read(playerProvider.notifier).play(_t(hls: false));
      expect(audio.loads.map((l) => l.uri), ['https://exemple.test/a.m4a']);
    });

    test('le HLS refuse de démarrer : repli sur le m4a, à la même position, sans message d’erreur', () async {
      await setup();
      audio.failing.add('.m3u8');
      await c.read(playerProvider.notifier).play(_t(), at: const Duration(minutes: 3));
      expect(audio.loads.map((l) => l.uri), ['https://api.exemple.test/api/v1/hls/jeton/audio/standard.m3u8', 'https://exemple.test/a.m4a']);
      expect(audio.loads.map((l) => l.initialPosition), [const Duration(minutes: 3), const Duration(minutes: 3)]);
      final now = c.read(playerProvider);
      expect(now.error, isNull);
      expect(now.teaching?.id, 't-1');
      await settle();
      expect(audio.players.last.playing, isTrue); // la lecture est lancée
    });

    test('HLS et m4a échouent : seul cas où un message d’erreur apparaît', () async {
      await setup();
      audio.failing.addAll(['.m3u8', '.m4a']);
      await c.read(playerProvider.notifier).play(_t());
      expect(c.read(playerProvider).error, isNotNull);
    });

    test('mode Économie : variante `light` ; Qualité max : `standard`', () async {
      await setup(prefs: {'eclesify.playback': '{"dataMode":"saver"}'});
      await c.read(playerProvider.notifier).play(_t());
      expect(audio.loads.first.uri, endsWith('/audio/light.m3u8'));
      c.dispose();
      await setup(prefs: {'eclesify.playback': '{"dataMode":"max"}'});
      await c.read(playerProvider.notifier).play(_t());
      expect(audio.loads.first.uri, endsWith('/audio/standard.m3u8'));
    });

    test('Auto : `standard` en Wi-Fi, `light` sur données mobiles', () async {
      await setup();
      await c.read(playerProvider.notifier).play(_t());
      expect(audio.loads.first.uri, endsWith('/audio/standard.m3u8'));
      c.dispose();
      await setup();
      _Net.kind = NetworkKind.mobile;
      c.dispose();
      c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        networkKindProvider.overrideWith(_Net.new),
        catalogProvider.overrideWithValue(_Catalog({})),
      ]);
      await c.read(playerProvider.notifier).play(_t());
      expect(audio.loads.last.uri, endsWith('/audio/light.m3u8'));
    });

    test('un épisode lancé depuis une liste (sans liens) : le détail est chargé, puis lu en HLS', () async {
      await setup();
      final bare = Teaching(
        id: 't-1',
        title: 'La croix',
        bibleReferences: const [],
        preacher: Person(id: 'p', firstName: 'A', lastName: 'B'),
        branchId: 'b',
        branchName: 'B',
        org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
      );
      await c.read(playerProvider.notifier).play(bare);
      expect(audio.loads.single.uri, endsWith('/audio/standard.m3u8'));
      expect(c.read(playerProvider).teaching?.hlsUrl, isNotNull);
    });

    test('erreur HLS en cours de lecture : bascule silencieuse sur le m4a, à la position atteinte', () async {
      await setup();
      final p = c.read(playerProvider.notifier);
      await p.play(_t(), at: const Duration(minutes: 20));
      await settle();
      audio.players.last.moveTo(const Duration(minutes: 21));
      audio.players.last.failNow(); // segment refusé (jeton expiré) pendant l'écoute
      await settle();
      expect(audio.loads.map((l) => l.uri).last, 'https://exemple.test/a.m4a');
      expect(audio.loads.last.initialPosition!.inMinutes, 21); // reprise à la position atteinte
      expect(c.read(playerProvider).error, isNull);
    });
  });

  group('lecteur vidéo', () {
    test('HLS (formatHint hls) d’abord ; la reprise se fait avant le lancement de l’image', () async {
      await setup();
      await c.read(videoProvider.notifier).open(_t(video: true));
      expect(video.created.single.uri, endsWith('/video/master.m3u8'));
      expect(video.created.single.format, VideoFormat.hls);
      expect(c.read(videoProvider).showingVideo, isTrue);
    });

    test('le HLS échoue à l’ouverture : MP4 en repli, sans erreur affichée', () async {
      await setup();
      video.failHls = true;
      await c.read(videoProvider.notifier).open(_t(video: true));
      expect(video.created.map((e) => e.uri), ['https://api.exemple.test/api/v1/hls/jeton/video/master.m3u8', 'https://exemple.test/v.mp4']);
      expect(video.created.last.format, isNull);
      final s = c.read(videoProvider);
      expect(s.error, isNull);
      expect(s.showingVideo, isTrue);
      expect(video.disposed, 1); // le contrôleur du HLS raté est libéré
    });

    test('mode Économie : vidéo 240p ; Auto sur données mobiles : 360p', () async {
      await setup(prefs: {'eclesify.playback': '{"dataMode":"saver"}'});
      await c.read(videoProvider.notifier).open(_t(video: true));
      expect(video.created.single.uri, endsWith('/video/240p.m3u8'));
      c.dispose();
      await setup();
      _Net.kind = NetworkKind.mobile;
      c.dispose();
      c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        networkKindProvider.overrideWith(_Net.new),
        catalogProvider.overrideWithValue(_Catalog({})),
      ]);
      await c.read(videoProvider.notifier).open(_t(video: true));
      expect(video.created.last.uri, endsWith('/video/360p.m3u8'));
    });

    test('« Audio seul » : la même seconde dans le lecteur audio (audioHlsUrl), et retour à la vidéo à la seconde atteinte', () async {
      await setup();
      final v = c.read(videoProvider.notifier);
      await v.open(_t(video: true, id: 'v-1'));
      final controller = c.read(videoProvider).controller!;
      await controller.seekTo(const Duration(minutes: 33, seconds: 10));
      await v.setAudioOnly(true);
      expect(c.read(videoProvider).audioOnly, isTrue);
      expect(audio.loads.single.uri, 'https://api.exemple.test/api/v1/hls/jeton/audio/standard.m3u8'); // jamais le HLS vidéo
      expect(audio.loads.single.initialPosition, const Duration(minutes: 33, seconds: 10));
      expect(c.read(playerProvider).teaching?.id, 'v-1');
      // L'audio avance, puis retour à la vidéo : la vidéo reprend là où l'audio est arrivé
      await settle();
      audio.players.last.moveTo(const Duration(minutes: 35));
      await v.setAudioOnly(false, at: const Duration(minutes: 35));
      expect(video.positions[1], const Duration(minutes: 35));
      expect(c.read(videoProvider).audioOnly, isFalse);
    });

    test('« Audio seul » sans audioHlsUrl : repli sur streamUrl ; vidéo sans piste audio : rien ne bascule', () async {
      await setup();
      final v = c.read(videoProvider.notifier);
      await v.open(_t(video: true, audioHls: false));
      await v.setAudioOnly(true);
      expect(audio.loads.single.uri, 'https://exemple.test/a.m4a');
      c.dispose();
      await setup();
      final v2 = c.read(videoProvider.notifier);
      await v2.open(_t(video: true, audioHls: false, stream: false));
      await v2.setAudioOnly(true);
      expect(c.read(videoProvider).audioOnly, isFalse);
      expect(audio.loads, isEmpty);
    });

    test('réglage « Vidéo en audio seul » sur données mobiles : démarre sans charger l’image, puis la vidéo se charge à la demande', () async {
      await setup(prefs: {'eclesify.playback': '{"videoAudioOnMobile":true}'});
      _Net.kind = NetworkKind.mobile;
      c.dispose();
      c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        networkKindProvider.overrideWith(_Net.new),
        catalogProvider.overrideWithValue(_Catalog({'v-1': _t(video: true, id: 'v-1')})),
      ]);
      final v = c.read(videoProvider.notifier);
      await v.open(_t(video: true, id: 'v-1'));
      expect(video.created, isEmpty); // aucune donnée vidéo
      expect(c.read(videoProvider).audioOnly, isTrue);
      expect(audio.loads.single.uri, endsWith('/audio/light.m3u8'));
      // Le fidèle veut l'image : elle se charge à la position de l'audio, qui s'arrête
      await settle();
      audio.players.last.moveTo(const Duration(minutes: 4));
      await v.setAudioOnly(false);
      expect(video.created.length, 1);
      expect(video.positions[1]!.inSeconds, 240);
      expect(c.read(videoProvider).showingVideo, isTrue);
    });

    test('le même réglage en Wi-Fi : la vidéo démarre normalement', () async {
      await setup(prefs: {'eclesify.playback': '{"videoAudioOnMobile":true}'});
      await c.read(videoProvider.notifier).open(_t(video: true));
      expect(video.created.length, 1);
      expect(c.read(videoProvider).audioOnly, isFalse);
    });
  });

  group('langue audio (doublage)', () {
    const base = 'https://api.exemple.test/api/v1/hls/jeton';
    List<AudioTrack> tracks({bool video = false}) => [
          AudioTrack(language: 'fr', hlsUrl: '$base/${video ? 'video' : 'audio'}/master.m3u8', audioHlsUrl: video ? '$base/audio/master.m3u8' : null),
          AudioTrack(
              language: 'en',
              original: false,
              dubbed: true,
              hlsUrl: '$base/en/${video ? 'video' : 'audio'}/master.m3u8',
              audioHlsUrl: video ? '$base/en/audio/master.m3u8' : null),
        ];

    test('audio : la langue préférée a une version doublée, elle est lue (sans repli sur le fichier d’origine)', () async {
      await setup(prefs: {'audio.language': 'en'});
      await c.read(playerProvider.notifier).play(_t(tracks: tracks()));
      expect(audio.loads.map((l) => l.uri), ['$base/en/audio/standard.m3u8']);
      expect(c.read(playerProvider).audioLanguage, 'en');
      c.dispose();
      audio.failing.add('.m3u8');
      await setup(prefs: {'audio.language': 'en'});
      audio.failing.add('.m3u8');
      await c.read(playerProvider.notifier).play(_t(tracks: tracks()));
      // Variante, puis master en secours (un doublage n'a pas de m4a) ; jamais le m4a de l'original
      expect(audio.loads.map((l) => l.uri), ['$base/en/audio/standard.m3u8', '$base/en/audio/master.m3u8']);
      expect(c.read(playerProvider).error, isNotNull);
    });

    test('audio : langue de l’app = langue de l’original, ou pas de doublage dans la langue : l’original', () async {
      await setup();
      await c.read(playerProvider.notifier).play(_t(tracks: tracks()));
      expect(audio.loads.single.uri, '$base/audio/standard.m3u8');
      c.dispose();
      await setup(prefs: {'audio.language': 'de'});
      await c.read(playerProvider.notifier).play(_t(tracks: tracks()));
      expect(audio.loads.single.uri, '$base/audio/standard.m3u8');
    });

    test('audio : changer de langue en lecture recharge la source à la même position, la lecture continue', () async {
      await setup();
      final p = c.read(playerProvider.notifier);
      await p.play(_t(tracks: tracks()));
      await settle();
      audio.players.last.moveTo(const Duration(minutes: 20, seconds: 7));
      await settle();
      expect(audio.players.last.playing, isTrue);
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(audio.loads.map((l) => l.uri), ['$base/audio/standard.m3u8', '$base/en/audio/standard.m3u8']);
      expect(audio.loads.last.initialPosition!.inSeconds, inInclusiveRange(1207, 1209));
      final now = c.read(playerProvider);
      expect(now.teaching?.id, 't-1'); // même message : file « à suivre » et fiche intactes
      expect(now.audioLanguage, 'en');
      expect(now.error, isNull);
      expect(audio.players.last.playing, isTrue);
      // Retour à l'original
      c.read(audioLanguageChoiceProvider.notifier).set('fr');
      await settle();
      expect(audio.loads.last.uri, '$base/audio/standard.m3u8');
      // Un autre réglage sans effet (même version) ne recharge rien
      final n = audio.loads.length;
      c.read(audioLanguageChoiceProvider.notifier).set('fr');
      await settle();
      expect(audio.loads.length, n);
    });

    test('audio : en pause, le changement de langue reste en pause', () async {
      await setup();
      final p = c.read(playerProvider.notifier);
      await p.play(_t(tracks: tracks()), at: const Duration(minutes: 5));
      await settle();
      await p.pause();
      await settle();
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(audio.loads.length, 2);
      expect(audio.loads.last.initialPosition!.inSeconds, inInclusiveRange(300, 301));
      expect(audio.players.last.playing, isFalse);
    });

    test('vidéo : la vidéo doublée se charge à la même position, même état lecture, même vitesse', () async {
      await setup();
      final v = c.read(videoProvider.notifier);
      await v.open(_t(video: true, id: 'v-1', tracks: tracks(video: true)));
      expect(video.created.single.uri, '$base/video/master.m3u8');
      final first = c.read(videoProvider).controller!;
      await first.seekTo(const Duration(minutes: 33, seconds: 10));
      c.read(playbackOptionsProvider.notifier).setSpeed(1.5);
      await settle();
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(video.created.map((e) => e.uri), ['$base/video/master.m3u8', '$base/en/video/master.m3u8']);
      expect(video.positions[2], const Duration(minutes: 33, seconds: 10));
      expect(video.playing[2], isTrue);
      final s = c.read(videoProvider);
      expect(s.showingVideo, isTrue);
      expect(s.teaching?.id, 'v-1');
      expect(s.controller!.value.playbackSpeed, 1.5);
      expect(video.disposed, 1);
      // En pause : le changement ne relance pas la lecture
      await v.pause();
      c.read(audioLanguageChoiceProvider.notifier).set('fr');
      await settle();
      expect(video.created.length, 3);
      expect(video.playing[3], isNot(true));
      expect(video.positions[3]!.inSeconds, greaterThan(1900));
    });

    test('vidéo en « audio seul » : l’audio recharge la bonne langue, l’image est rechargée à la demande dans cette langue', () async {
      await setup();
      final v = c.read(videoProvider.notifier);
      await v.open(_t(video: true, id: 'v-1', tracks: tracks(video: true)));
      await v.setAudioOnly(true);
      expect(audio.loads.single.uri, '$base/audio/standard.m3u8');
      await settle();
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(audio.loads.last.uri, '$base/en/audio/standard.m3u8');
      expect(c.read(videoProvider).audioOnly, isTrue);
      await v.setAudioOnly(false);
      expect(video.created.last.uri, '$base/en/video/master.m3u8');
      expect(c.read(videoProvider).showingVideo, isTrue);
    });

    test('hors ligne : message téléchargé en français, réseau coupé : on reste sur le fichier ; avec réseau : la version choisie en flux', () async {
      final local = Download(
          id: 't-1',
          path: '/tmp/t-1.m4a',
          title: 'La croix',
          orgName: 'O',
          preacher: 'P',
          sizeBytes: 1,
          language: 'fr',
          audioTracks: const [AudioTrack(language: 'fr'), AudioTrack(language: 'en', original: false, dubbed: true)]);
      Future<void> setupLocal() async {
        await setup(detail: _t(tracks: tracks()));
        c.dispose();
        c = ProviderContainer(overrides: [
          prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
          networkKindProvider.overrideWith(_Net.new),
          catalogProvider.overrideWithValue(_Catalog({'t-1': _t(tracks: tracks())})),
          downloadsProvider.overrideWith(() => _FakeDownloads({'t-1': local})),
        ]);
        addTearDown(c.dispose);
      }

      await setupLocal();
      // Liste : fiche sans versions ; le fichier est lu
      final bare = _t(hls: false, stream: false);
      await c.read(playerProvider.notifier).play(bare);
      expect(audio.loads.single.uri, startsWith('file:'));
      expect(c.read(playerProvider).audioLanguage, 'fr');
      await settle();
      _Net.kind = NetworkKind.offline;
      c.invalidate(networkKindProvider);
      c.read(networkKindProvider);
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(audio.loads.length, 1); // rien n'est rechargé sans réseau
      expect(c.read(playerProvider).error, isNull);
      _Net.kind = NetworkKind.wifi;
      c.invalidate(networkKindProvider);
      c.read(networkKindProvider);
      c.read(audioLanguageChoiceProvider.notifier).set('fr'); // revient au français : fichier déjà chargé, rien à faire
      await settle();
      expect(audio.loads.length, 1);
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      await settle();
      expect(audio.loads.last.uri, '$base/en/audio/standard.m3u8');
    });
  });
}

class _FakeDownloads extends DownloadsNotifier {
  _FakeDownloads(this.initial);
  final Map<String, Download> initial;
  @override
  Map<String, Download> build() => initial;
}
