import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';

// Bug signalé : « quand le fidèle réduit la vidéo, elle ne peut plus être visualisée ».
// Cycle de vie du contrôleur vidéo : réduire → le mini-lecteur affiche la vidéo (même contrôleur,
// toujours en lecture) ; rouvrir → même contrôleur, même position, aucun rechargement ;
// navigation entre onglets ; relais audio en arrière-plan et retour ; lecteur ouvert depuis un lien.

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

class _Page extends StatelessWidget {
  const _Page(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Center(child: Text(label));
}

GoRouter _router() => GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final tab in ['home', 'explore', 'trends', 'library'])
              StatefulShellBranch(routes: [GoRoute(path: '/$tab', builder: (_, _) => _Page('page $tab'))]),
          ],
        ),
        GoRoute(path: '/video', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const VideoScreen()),
      ],
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  late _FakeVideoPlatform platform;
  late ProviderContainer container;
  late GoRouter router;

  VideoController video() => container.read(videoProvider.notifier);
  VideoPlayerController controller() => container.read(videoProvider).controller!;
  _FakePlayer audio() => container.read(playerProvider.notifier) as _FakePlayer;

  /// Textures affichées (une par widget VideoPlayer monté) dans [scope].
  Iterable<int> textures(Finder scope) => _currentTester
      .widgetList<Texture>(find.descendant(of: scope, matching: find.byType(Texture)))
      .map((t) => t.textureId);

  Future<void> pumpApp(WidgetTester tester) async {
    _currentTester = tester;
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    platform = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      ...impactOverrides(),
      playerProvider.overrideWith(_FakePlayer.new),
      catalogProvider.overrideWith((ref) => throw StateError('hors ligne')),
      commentsRepositoryProvider.overrideWithValue(FakeComments(page: sampleComments())),
    ]);
    router = _router();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), routerConfig: router),
    ));
    await tester.pump();
  }

  /// Ouvre la vidéo comme depuis une carte : séance lancée puis lecteur plein écran.
  Future<void> openVideo(WidgetTester tester) async {
    await tester.runAsync(() => video().open(_video));
    router.push('/video');
    await tester.pumpAndSettle();
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.runAsync(() => video().close());
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.pump(const Duration(seconds: 6));
  }

  /// Page affichée (dernière de la pile, lecteur poussé compris).
  String location() => router.routerDelegate.currentConfiguration.last.matchedLocation;

  testWidgets('réduire en lecture : le mini-lecteur affiche la vidéo et continue la lecture', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    expect(c.value.isInitialized, isTrue);
    expect(c.value.isPlaying, isTrue);
    expect(textures(find.byType(VideoScreen)), [c.playerId]);

    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    expect(location(), '/home');
    expect(find.byType(VideoScreen), findsNothing);
    // La vignette du mini-lecteur montre l'image de la vidéo (même lecteur natif), pas une affiche
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);
    final frame = tester.getSize(find.descendant(of: find.byType(MiniVideoPlayer), matching: find.byType(Texture)));
    expect(frame.width, greaterThan(0));
    expect(frame.height, greaterThan(0));
    expect(controller(), same(c));
    expect(c.value.isPlaying, isTrue);
    expect(platform.created, 1);
    expect(platform.disposed, 0);
    // Toucher le mini-lecteur rouvre le lecteur plein écran
    await tester.tap(find.byType(MiniVideoPlayer));
    await tester.pumpAndSettle();
    expect(location(), '/video');
    expect(textures(find.byType(VideoScreen)), [c.playerId]);
    await tearDownApp(tester);
  });

  testWidgets('rouvrir : même contrôleur, même position, aucun rechargement', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    // La lecture avance pendant la navigation
    await tester.runAsync(() => c.seekTo(const Duration(minutes: 7, seconds: 30)));
    // Changement d'onglet : le mini-lecteur garde la vidéo
    await tester.tap(find.bySemanticsLabel('Explorer'));
    await tester.pumpAndSettle();
    expect(location(), '/explore');
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);

    await tester.tap(find.descendant(of: find.byType(MiniVideoPlayer), matching: find.text('La croix')));
    await tester.pumpAndSettle();
    expect(location(), '/video');
    expect(controller(), same(c));
    expect(c.value.position, const Duration(minutes: 7, seconds: 30));
    expect(textures(find.byType(VideoScreen)), [c.playerId]);
    expect(platform.created, 1);
    expect(platform.disposed, 0);
    await tearDownApp(tester);
  });

  testWidgets('réduire en pause : la vidéo reste visible, en pause, et repart du même endroit', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => video().toggle());
    expect(c.value.isPlaying, isFalse);
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);
    expect(find.bySemanticsLabel('Lecture'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Lecture'));
    await tester.pump();
    expect(c.value.isPlaying, isTrue);
    expect(controller(), same(c));
    await tearDownApp(tester);
  });

  testWidgets('lecteur ouvert depuis un lien (seul dans la pile) : « Réduire » mène au mini-lecteur', (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() => video().open(_video));
    // eclesify://app/t/ID remplace la page du lien par le lecteur : rien en dessous
    router.go('/video');
    await tester.pumpAndSettle();
    expect(router.canPop(), isFalse);
    final c = controller();
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    expect(location(), '/home');
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);
    expect(c.value.isPlaying, isTrue);
    await tearDownApp(tester);
  });

  testWidgets('arrière-plan puis retour (réduit) : relais audio, puis la vidéo reprend dans le mini-lecteur', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => c.seekTo(const Duration(minutes: 3)));

    // Téléphone verrouillé / app quittée : la prédication continue en audio, à la même seconde
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    expect(container.read(videoProvider).audioOnly, isTrue);
    expect(container.read(videoProvider).autoAudio, isTrue);
    expect(audio().lastPlay?.at, const Duration(minutes: 3));
    expect(c.value.isPlaying, isFalse);
    // Le contrôleur vidéo n'est pas libéré pendant le relais
    expect(platform.disposed, 0);

    // Retour dans l'app (déverrouillage) : vidéo relancée, même contrôleur, affichée dans le mini-lecteur
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
    final s = container.read(videoProvider);
    expect(s.audioOnly, isFalse);
    expect(s.showingVideo, isTrue);
    expect(s.controller, same(c));
    expect(c.value.isPlaying, isTrue);
    expect(audio().stops, greaterThan(0));
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);
    expect(platform.created, 1);
    await tearDownApp(tester);
  });

  testWidgets('« Audio seul » puis retour à la vidéo, réduit : la vidéo réapparaît dans le mini-lecteur', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => video().setAudioOnly(true));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    expect(find.byType(MiniVideoPlayer), findsNothing); // mini-lecteur audio pendant « audio seul »
    await tester.runAsync(() => video().setAudioOnly(false));
    await tester.pumpAndSettle();
    expect(textures(find.byType(MiniVideoPlayer)), [c.playerId]);
    expect(c.value.isPlaying, isTrue);
    await tearDownApp(tester);
  });

  testWidgets('vidéo en erreur (lien expiré…) : « Lecture » recharge un nouveau lecteur à la même position', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    final c = controller();
    await tester.runAsync(() => c.seekTo(const Duration(minutes: 5)));
    await tester.runAsync(() => c.pause());
    c.value = c.value.copyWith(errorDescription: 'Lien expiré');
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    // Affiche à la place d'une image figée
    expect(textures(find.byType(MiniVideoPlayer)), isEmpty);
    await tester.runAsync(() => video().toggle());
    await tester.pumpAndSettle();
    final fresh = controller();
    expect(fresh, isNot(same(c)));
    expect(platform.created, 2);
    expect(fresh.value.position, const Duration(minutes: 5));
    expect(textures(find.byType(MiniVideoPlayer)), [fresh.playerId]);
    await tearDownApp(tester);
  });

  testWidgets('taille de vidéo inconnue (0 × 0) : la vignette reste visible', (tester) async {
    await pumpApp(tester);
    platform.size = Size.zero;
    await openVideo(tester);
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    final frame = tester.getSize(find.descendant(of: find.byType(MiniVideoPlayer), matching: find.byType(Texture)));
    expect(frame.width, greaterThan(0));
    expect(frame.height, greaterThan(0));
    await tearDownApp(tester);
  });
}

late WidgetTester _currentTester;
