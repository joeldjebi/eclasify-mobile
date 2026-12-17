import 'dart:async';

import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/pip.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/pip_overlay.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_impact.dart';

// Image dans l'image (PiP) système : logique côté Flutter, avec un faux canal « eclesify/pip »
// (aucun module natif réel).

/// Lecteur natif factice : une « texture » par lecteur, position pilotée par le test.
class _FakeVideoPlatform extends VideoPlayerPlatform {
  int created = 0;
  int disposed = 0;
  final playing = <int, bool>{};
  final positions = <int, Duration>{};
  final _events = <int, StreamController<VideoEvent>>{};
  Size size = const Size(854, 480);

  @override
  Future<void> init() async {}

  @override
  Future<int?> create(DataSource dataSource) async => _create();

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => _create();

  int _create() {
    final id = ++created;
    final events = StreamController<VideoEvent>();
    _events[id] = events;
    positions[id] = Duration.zero;
    scheduleMicrotask(() => events.add(VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 68),
          size: size,
        )));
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

  @override
  Widget buildView(int playerId) => Texture(textureId: playerId);
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => Texture(textureId: options.playerId);
}

/// Lecteur audio factice (relais « audio seul ») : garde la trace des appels.
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  ({Teaching t, Duration? at})? lastPlay;
  int stops = 0;
  @override
  NowPlaying build() => const NowPlaying();
  @override
  Duration get position => state.position;
  @override
  Future<void> stop() async {
    stops++;
    state = const NowPlaying();
  }

  @override
  Future<void> play(Teaching teaching, {Duration? at}) async {
    lastPlay = (t: teaching, at: at);
    state = NowPlaying(teaching: teaching, playing: true, position: at ?? Duration.zero, duration: const Duration(minutes: 68));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _video = Teaching(
  id: 'v-1',
  title: 'La croix',
  bibleReferences: const [],
  publishedAt: DateTime(2026, 11, 28),
  preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
  durationSec: 4080,
  mediaKind: 'VIDEO',
  streamUrl: 'https://exemple.test/a.m4a',
  videoUrl: 'https://exemple.test/v.mp4',
);


const _channel = MethodChannel('eclesify/pip');

/// Faux module natif : garde la trace des appels et répond selon la configuration.
class _FakeNative {
  bool supported = true;
  bool startOk = true;
  final calls = <MethodCall>[];

  Future<Object?> handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'isSupported':
        return supported;
      case 'start':
        return startOk;
    }
    return null;
  }

  Iterable<MethodCall> named(String n) => calls.where((c) => c.method == n);

  /// Événement du natif vers Flutter.
  Future<void> emit(String method, [Map<String, Object?>? args]) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  late _FakeVideoPlatform platform;
  late _FakeNative native;
  late ProviderContainer container;
  var opened = 0;

  VideoController video() => container.read(videoProvider.notifier);
  VideoPlayerController controller() => container.read(videoProvider).controller!;
  _FakePlayer audio() => container.read(playerProvider.notifier) as _FakePlayer;
  PipMode mode() => container.read(pipModeProvider);

  Future<void> setUp(WidgetTester tester, {bool supported = true, TargetPlatform os = TargetPlatform.iOS}) async {
    debugDefaultTargetPlatformOverride = os;
    platform = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    native = _FakeNative()..supported = supported;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, native.handle);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    opened = 0;
    container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      ...impactOverrides(),
      playerProvider.overrideWith(_FakePlayer.new),
      catalogProvider.overrideWith((ref) => throw StateError('hors ligne')),
      pipRestoreOpenerProvider.overrideWithValue(() => opened++),
    ]);
    addTearDown(container.dispose);
  }

  /// Ouvre la vidéo (lecture en cours) et laisse le module natif répondre à « isSupported ».
  Future<void> openVideo(WidgetTester tester) async {
    await tester.runAsync(() async {
      container.read(videoProvider); // enregistre le contrôleur (et sa question « isSupported »)
      await video().open(_video);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
  }

  Future<void> settle(WidgetTester tester) => tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));

  Future<void> close(WidgetTester tester) async {
    await tester.runAsync(() => video().close());
    await tester.pump(const Duration(seconds: 6));
    debugDefaultTargetPlatformOverride = null; // à remettre avant la fin du test
  }

  testWidgets('iOS : le PiP envoie le lien et la position au natif, et le lecteur Flutter se met en pause', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => c.seekTo(const Duration(minutes: 5)));
    expect(video().canPip, isTrue);
    final ok = await tester.runAsync(() => video().startPip());
    expect(ok, isTrue);
    final args = native.named('start').single.arguments as Map;
    expect(args['url'], isNotEmpty);
    expect(args['positionMs'], 5 * 60 * 1000);
    expect(args['playing'], isTrue);
    expect(c.value.isPlaying, isFalse);
    expect(mode(), PipMode.floating);
    // Pas deux PiP à la fois
    expect(video().canPip, isFalse);
    await close(tester);
  });

  testWidgets('iOS : retour depuis le PiP, reprise à la position renvoyée et écran vidéo rouvert', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => video().startPip());
    await tester.runAsync(() => native.emit('pipStopped', {'positionMs': 600000, 'playing': true, 'restore': true, 'openScreen': true}));
    await settle(tester);
    expect(mode(), PipMode.off);
    expect(container.read(videoProvider).controller, same(c));
    expect(platform.positions[c.playerId], const Duration(minutes: 10));
    expect(c.value.isPlaying, isTrue);
    expect(opened, 1);
    await close(tester);
  });

  testWidgets('iOS : retour en pause : la vidéo reste en pause à la bonne seconde', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => video().startPip());
    await tester.runAsync(() => native.emit('pipStopped', {'positionMs': 90000, 'playing': false, 'restore': true, 'openScreen': false}));
    await settle(tester);
    expect(platform.positions[c.playerId], const Duration(seconds: 90));
    expect(c.value.isPlaying, isFalse);
    expect(opened, 0);
    await close(tester);
  });

  testWidgets('iOS : fenêtre fermée avec la croix : la lecture s\'arrête', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    await tester.runAsync(() => video().startPip());
    await tester.runAsync(() => native.emit('pipStopped', {'positionMs': 120000, 'playing': false, 'restore': false}));
    await settle(tester);
    expect(mode(), PipMode.off);
    expect(container.read(videoProvider).active, isFalse);
    expect(platform.disposed, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iOS : fermer la lecture pendant le PiP ferme la fenêtre flottante', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    await tester.runAsync(() => video().startPip());
    await close(tester);
    expect(native.named('stop'), hasLength(1));
    expect(mode(), PipMode.off);
  });

  testWidgets('iOS : app en arrière-plan pendant la lecture : PiP automatique, pas de relais audio', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => c.seekTo(const Duration(minutes: 3)));
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await settle(tester);
    expect(native.named('start'), hasLength(1));
    expect((native.named('start').single.arguments as Map)['positionMs'], 3 * 60 * 1000);
    expect(mode(), PipMode.floating);
    expect(container.read(videoProvider).audioOnly, isFalse);
    expect(audio().lastPlay, isNull);
    await close(tester);
  });

  testWidgets('iOS : PiP refusé par le système : repli sur le relais audio', (tester) async {
    await setUp(tester);
    native.startOk = false;
    await openVideo(tester);
    await tester.runAsync(() => controller().seekTo(const Duration(minutes: 3)));
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await settle(tester);
    expect(mode(), PipMode.off);
    expect(container.read(videoProvider).audioOnly, isTrue);
    expect(audio().lastPlay?.at, const Duration(minutes: 3));
    await close(tester);
  });

  testWidgets('appareil sans PiP : pas de PiP, le relais audio reste en place', (tester) async {
    await setUp(tester, supported: false);
    await openVideo(tester);
    expect(video().canPip, isFalse);
    expect(await tester.runAsync(() => video().startPip()), isFalse);
    expect(native.named('start'), isEmpty);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await settle(tester);
    expect(container.read(videoProvider).audioOnly, isTrue);
    expect(native.named('start'), isEmpty);
    await close(tester);
  });

  testWidgets('vidéo en « audio seul » : pas de PiP', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    await tester.runAsync(() => video().setAudioOnly(true));
    expect(video().canPip, isFalse);
    expect(await tester.runAsync(() => video().startPip()), isFalse);
    expect(native.named('start'), isEmpty);
    await close(tester);
  });

  testWidgets('aucune vidéo (lecture audio) : pas de PiP', (tester) async {
    await setUp(tester);
    await tester.runAsync(() async {
      container.read(videoProvider);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    expect(video().canPip, isFalse);
    expect(await tester.runAsync(() => video().startPip()), isFalse);
    expect(native.named('start'), isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android : armé quand la vidéo joue, désarmé en pause, en audio seul et à la fermeture', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    Map last() => native.named('setArmed').last.arguments as Map;
    expect(last()['armed'], isTrue);
    await tester.runAsync(() => video().toggle());
    await settle(tester);
    expect(last()['armed'], isFalse);
    await tester.runAsync(() => video().toggle());
    await settle(tester);
    expect(last()['armed'], isTrue);
    await tester.runAsync(() => video().setAudioOnly(true));
    expect(last()['armed'], isFalse);
    await close(tester);
  });

  testWidgets('Android : entrée en PiP (bouton) : le mode « activité » est signalé par le natif', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    final c = controller();
    expect(await tester.runAsync(() => video().startPip()), isTrue);
    expect(mode(), PipMode.activity);
    expect(c.value.isPlaying, isTrue); // le lecteur Flutter continue
    await tester.runAsync(() => native.emit('pipMode', {'active': false}));
    await settle(tester);
    expect(mode(), PipMode.off);
    await close(tester);
  });

  testWidgets('Android : PiP automatique à la sortie de l\'app : pas de relais audio', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    await tester.runAsync(() => native.emit('pipMode', {'active': true}));
    await settle(tester);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await settle(tester);
    expect(container.read(videoProvider).audioOnly, isFalse);
    expect(audio().lastPlay, isNull);
    await close(tester);
  });

  testWidgets('Android : fenêtre PiP fermée : lecture en pause, pas de relais audio', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => native.emit('pipMode', {'active': true}));
    await tester.runAsync(() => native.emit('pipClosed'));
    await settle(tester);
    expect(mode(), PipMode.off);
    expect(c.value.isPlaying, isFalse);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await settle(tester);
    expect(container.read(videoProvider).audioOnly, isFalse);
    expect(audio().lastPlay, isNull);
    await close(tester);
  });

  testWidgets('Android : bouton lecture / pause de la fenêtre PiP', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => native.emit('pipToggle'));
    await settle(tester);
    expect(c.value.isPlaying, isFalse);
    await close(tester);
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        builder: (context, child) => PipOverlay(child: child!),
        home: const VideoScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('le bouton PiP est visible quand l\'appareil le gère', (tester) async {
    await setUp(tester);
    await openVideo(tester);
    await pumpScreen(tester);
    await settle(tester);
    await tester.pump();
    expect(find.byKey(const ValueKey('pip-button')), findsOneWidget);
    expect(find.bySemanticsLabel("Image dans l'image"), findsOneWidget);
    // Toucher le bouton lance le PiP avec la position courante
    await tester.tap(find.byKey(const ValueKey('pip-button')));
    await tester.pump();
    await settle(tester);
    await tester.pump();
    expect(native.named('start'), hasLength(1));
    // En PiP, le bouton disparaît et l'espace vidéo l'indique
    expect(find.byKey(const ValueKey('pip-button')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await close(tester);
  });

  testWidgets('le bouton PiP est masqué quand l\'appareil ne le gère pas', (tester) async {
    await setUp(tester, supported: false);
    await openVideo(tester);
    await pumpScreen(tester);
    await settle(tester);
    await tester.pump();
    expect(find.byKey(const ValueKey('pip-button')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await close(tester);
  });

  testWidgets('Android en PiP : seule la vidéo est affichée, puis l\'interface revient', (tester) async {
    await setUp(tester, os: TargetPlatform.android);
    await openVideo(tester);
    await pumpScreen(tester);
    expect(find.byType(VideoScreen), findsOneWidget);
    expect(find.text('La croix'), findsWidgets);
    final c = controller();

    await tester.runAsync(() => native.emit('pipMode', {'active': true}));
    await tester.pump();
    // Un seul élément visible : la vidéo, sur fond noir, par-dessus l'interface
    final overlay = find.descendant(of: find.byType(PipOverlay), matching: find.byType(VideoPlayer));
    expect(overlay, findsWidgets);
    final shown = tester.widgetList<Texture>(find.byType(Texture)).map((t) => t.textureId);
    expect(shown, contains(c.playerId));
    final cover = tester.getSize(find.descendant(of: find.byType(PipOverlay), matching: find.byType(ColoredBox)).last);
    expect(cover, const Size(390, 844));

    await tester.runAsync(() => native.emit('pipMode', {'active': false}));
    await tester.pump();
    expect(mode(), PipMode.off);
    expect(find.text('La croix'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await close(tester);
  });
}
