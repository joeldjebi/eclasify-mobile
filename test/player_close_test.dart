import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/open_teaching_screen.dart';
import 'package:eclesify/features/player/player_screen.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';

// Bug signalé sur iPhone : « lors de la lecture d'un audio ou d'une vidéo, quand je clique sur la
// croix (X) pour fermer, l'app mouline infiniment ». La croix vidait la séance sans quitter le
// lecteur plein écran, qui affichait alors un chargement sans fin ; l'arrêt attendait aussi le
// lecteur natif et le réseau. Chaque chemin de fermeture doit : quitter le lecteur tout de suite,
// ne laisser aucun indicateur de chargement, vider la lecture, même si le lecteur natif ne répond pas.

/// Lecteur vidéo natif factice ; [hangInit] : la vidéo ne finit jamais de charger ;
/// [hangDispose] : la libération ne se termine jamais.
class _FakeVideoPlatform extends VideoPlayerPlatform {
  bool hangInit = false;
  bool hangDispose = false;
  int created = 0;
  int disposed = 0;
  final playing = <int, bool>{};
  final _events = <int, StreamController<VideoEvent>>{};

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
    if (!hangInit) {
      scheduleMicrotask(() => events.add(VideoEvent(
            eventType: VideoEventType.initialized,
            duration: const Duration(minutes: 68),
            size: const Size(854, 480),
          )));
    }
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) {
    disposed++;
    if (hangDispose) return Completer<void>().future;
    return _events.remove(playerId)?.close() ?? Future.value();
  }

  @override
  Future<void> play(int playerId) async => playing[playerId] = true;
  @override
  Future<void> pause(int playerId) async => playing[playerId] = false;
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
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

/// Lecteur audio factice. Comme le vrai, il vide son état avant son premier « await ».
/// [hangStop] : l'arrêt natif (séance de l'écran verrouillé) ne se termine jamais ;
/// [hangLoad] : le chargement de la piste ne se termine jamais.
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  bool hangStop = false;
  bool hangLoad = false;
  int stops = 0;
  ({Teaching t, Duration? at})? lastPlay;
  @override
  NowPlaying build() => const NowPlaying();
  @override
  Duration get position => state.position;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> pause() async => state = state.copyWith(playing: false);
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}

  @override
  Future<void> stop() {
    stops++;
    state = const NowPlaying();
    return hangStop ? Completer<void>().future : Future.value();
  }

  @override
  Future<void> play(Teaching teaching, {Duration? at}) {
    lastPlay = (t: teaching, at: at);
    if (hangLoad) {
      state = NowPlaying(teaching: teaching, loading: true);
      return Completer<void>().future;
    }
    state = NowPlaying(
      teaching: teaching,
      playing: true,
      position: at ?? const Duration(minutes: 7),
      duration: const Duration(minutes: 68),
    );
    return Future.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Catalogue factice : sert l'enseignement d'un lien partagé.
class _FakeCatalog implements CatalogRepository {
  _FakeCatalog(this.items);
  final Map<String, Teaching> items;
  @override
  Future<Teaching> teaching(String id) async => items[id] ?? (throw StateError('introuvable'));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Teaching _teaching(String id, {required bool video}) => Teaching(
      id: id,
      title: video ? 'La croix' : 'Le lavement des pieds',
      bibleReferences: const [],
      publishedAt: DateTime(2026, 11, 28),
      preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
      durationSec: 4080,
      mediaKind: video ? 'VIDEO' : 'AUDIO',
      streamUrl: 'https://exemple.test/a.m4a',
      videoUrl: video ? 'https://exemple.test/v.mp4' : null,
    );

final _audioT = _teaching('a-1', video: false);
final _videoT = _teaching('v-1', video: true);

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
        GoRoute(path: '/t/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => OpenTeachingScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/video', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const VideoScreen()),
        GoRoute(path: '/player', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const PlayerScreen()),
      ],
    );

final _spinners = find.byWidgetPredicate((w) => w is CircularProgressIndicator || w is CupertinoActivityIndicator);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  late _FakeVideoPlatform platform;
  late ProviderContainer container;
  late GoRouter router;

  _FakePlayer audio() => container.read(playerProvider.notifier) as _FakePlayer;
  VideoController video() => container.read(videoProvider.notifier);
  String location() => router.routerDelegate.currentConfiguration.last.matchedLocation;
  List<String> stack() => router.routerDelegate.currentConfiguration.matches.map((m) => m.matchedLocation).toList();

  Future<void> pumpApp(WidgetTester tester) async {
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
      catalogProvider.overrideWithValue(_FakeCatalog({_audioT.id: _audioT, _videoT.id: _videoT})),
      commentsRepositoryProvider.overrideWithValue(FakeComments(page: sampleComments())),
    ]);
    router = _router();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), routerConfig: router),
    ));
    await tester.pump();
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    platform.hangDispose = false;
    await tester.runAsync(() => video().close());
    // Bannière « Lecture arrêtée » (4 s) et délais bornés de l'arrêt
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.pump(const Duration(seconds: 6));
  }

  /// Laisse finir les transitions (indicateur de chargement animé : pas de pumpAndSettle).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Laisse le lecteur natif factice répondre (libération, chargement).
  Future<void> native(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }

  /// Lecteur audio ouvert depuis une carte de l'accueil.
  Future<void> openAudio(WidgetTester tester) async {
    audio().play(_audioT);
    router.push('/player');
    await settle(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
  }

  /// Lecteur vidéo ouvert depuis une carte de l'accueil.
  Future<void> openVideo(WidgetTester tester) async {
    await tester.runAsync(() => video().open(_videoT));
    router.push('/video');
    await tester.pumpAndSettle();
    expect(find.byType(VideoScreen), findsOneWidget);
  }

  /// La croix du lecteur plein écran (le mini-lecteur, sous le lecteur, est hors écran).
  Future<void> tapFullscreenClose(WidgetTester tester) =>
      tester.tap(find.descendant(of: find.byWidgetPredicate((w) => w is PlayerScreen || w is VideoScreen), matching: find.bySemanticsLabel('Fermer la lecture')).first);

  /// Après la fermeture : plus de lecteur plein écran, aucun chargement, lecture vidée.
  void expectClosed({String at = '/home'}) {
    expect(location(), at);
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.byType(VideoScreen), findsNothing);
    expect(find.byType(OpenTeachingScreen), findsNothing);
    expect(_spinners, findsNothing);
    expect(find.byType(MiniPlayer), findsNothing);
    expect(find.byType(MiniVideoPlayer), findsNothing);
    expect(container.read(playerProvider).teaching, isNull);
    expect(container.read(videoProvider).active, isFalse);
  }

  testWidgets('audio ouvert depuis l’accueil : la croix ramène à l’accueil, sans chargement', (tester) async {
    await pumpApp(tester);
    await openAudio(tester);
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    expect(audio().stops, 1);
    expect(find.text('Lecture arrêtée'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('audio : l’arrêt natif ne répond jamais → l’écran se ferme quand même', (tester) async {
    await pumpApp(tester);
    await openAudio(tester);
    audio().hangStop = true;
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    expect(find.text('Lecture arrêtée'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('audio ouvert depuis un lien (seul dans la pile) : la croix mène à l’accueil', (tester) async {
    await pumpApp(tester);
    router.go('/t/${_audioT.id}');
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(router.canPop(), isFalse);
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    expect(stack(), ['/home']);
    await tearDownApp(tester);
  });

  testWidgets('audio fermé pendant le chargement : retour immédiat, pas de chargement sans fin', (tester) async {
    await pumpApp(tester);
    audio().hangLoad = true;
    await openAudio(tester);
    expect(_spinners, findsWidgets); // bouton lecture en chargement
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    await tearDownApp(tester);
  });

  testWidgets('« Arrêter la lecture » dans le menu « Plus » du lecteur audio : même fermeture', (tester) async {
    await pumpApp(tester);
    await openAudio(tester);
    await tester.tap(find.bySemanticsLabel('Plus d’options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arrêter la lecture'));
    await tester.pumpAndSettle();
    expectClosed();
    await tearDownApp(tester);
  });

  testWidgets('vidéo ouverte depuis l’accueil : la croix ramène à l’accueil et libère la vidéo', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    await native(tester);
    expect(platform.disposed, 1);
    expect(find.text('Lecture arrêtée'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('vidéo : la libération du lecteur natif ne répond jamais → l’écran se ferme quand même', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    platform.hangDispose = true;
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    await tearDownApp(tester);
  });

  testWidgets('vidéo ouverte par un lien de partage (/t/ID) : la croix mène à l’accueil, sans boucle', (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() async {
      router.go('/t/${_videoT.id}');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(VideoScreen), findsOneWidget);
    expect(router.canPop(), isFalse);
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    expect(stack(), ['/home']);
    await tearDownApp(tester);
  });

  testWidgets('vidéo fermée pendant son chargement : retour immédiat, et elle ne repart pas ensuite', (tester) async {
    await pumpApp(tester);
    platform.hangInit = true;
    unawaited(video().open(_videoT));
    router.push('/video');
    await settle(tester);
    await native(tester);
    await settle(tester);
    expect(find.byType(VideoScreen), findsOneWidget);
    expect(_spinners, findsWidgets); // affiche et chargement
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    // Le chargement abandonné ne rouvre pas la séance (ni erreur, ni lecture)
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expectClosed();
    expect(platform.playing.values.where((p) => p), isEmpty);
    await tearDownApp(tester);
  });

  testWidgets('mini-lecteur audio ✕ : mini-lecteur masqué, aucun chargement', (tester) async {
    await pumpApp(tester);
    await openAudio(tester);
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur'));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(MiniPlayer), matching: find.bySemanticsLabel('Fermer la lecture')));
    await tester.pumpAndSettle();
    expectClosed();
    expect(find.text('Lecture arrêtée'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('mini-lecteur vidéo ✕ : vidéo libérée, mini-lecteur masqué, aucun chargement', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur').first);
    await tester.pumpAndSettle();
    expect(find.byType(MiniVideoPlayer), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(MiniVideoPlayer), matching: find.bySemanticsLabel('Fermer la lecture')));
    await tester.pumpAndSettle();
    expectClosed();
    await native(tester);
    expect(platform.disposed, 1);
    await tearDownApp(tester);
  });

  testWidgets('fermer juste après avoir réduit (animation en cours) : rien ne reste bloqué', (tester) async {
    await pumpApp(tester);
    await openVideo(tester);
    await tester.tap(find.bySemanticsLabel('Réduire le lecteur').first);
    // Lecteur plein écran encore en train de descendre : le mini-lecteur est déjà là
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // (l'arbre d'accessibilité de la page du dessous peut encore être masqué : on vise l'icône)
    await tester.tap(find.descendant(of: find.byType(MiniVideoPlayer), matching: find.byIcon(CupertinoIcons.xmark)));
    await tester.pumpAndSettle();
    expectClosed();
    await tearDownApp(tester);
  });

  testWidgets('fermer puis « Annuler » : la lecture reprend au même endroit, depuis l’accueil', (tester) async {
    await pumpApp(tester);
    await openAudio(tester);
    await tapFullscreenClose(tester);
    await tester.pumpAndSettle();
    expectClosed();
    await tester.runAsync(() async {
      await tester.tap(find.text('Annuler'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();
    expect(audio().lastPlay?.at, const Duration(minutes: 7));
    expect(container.read(playerProvider).teaching?.id, _audioT.id);
    expect(location(), '/home');
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(_spinners, findsNothing);
    await tearDownApp(tester);
  });

  testWidgets('/player ou /video sans rien à lire (lien direct, séance fermée) : retour à l’accueil', (tester) async {
    await pumpApp(tester);
    router.push('/video');
    await tester.pumpAndSettle();
    expectClosed();
    router.go('/player');
    await tester.pumpAndSettle();
    // Seul dans la pile : l'accueil remplacé finit sa sortie avant d'être rouvert
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expectClosed();
    expect(stack(), ['/home']);
    await tearDownApp(tester);
  });
}
