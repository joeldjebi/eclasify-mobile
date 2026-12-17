import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/teaching_actions.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/features/profile/profile_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';

// Écrans de l'étape 2 : réglage « Économie de data » (Profil), bouton « audio seul » du lecteur vidéo
// (avec une vidéo dont l'audio n'existe qu'en HLS), poids affiché avant un téléchargement.
// Captures (polices chargées) : DATA_SHOTS=<dossier> flutter test test/data_saver_ui_test.dart

final _shotsDir = Platform.environment['DATA_SHOTS'];
const _shotKey = ValueKey('data-shot');

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/Applications/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
  for (final family in ['Roboto', 'CupertinoSystemText', 'CupertinoSystemDisplay', '.SF Pro Text', '.SF Pro Display', '.SF UI Text', '.SF UI Display']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'Bold', 'Light', 'Black', 'Italic']) {
      final f = '$dir/Roboto-$w.ttf';
      if (File(f).existsSync()) loader.addFont(read(f));
    }
    await loader.load();
  }
  await (FontLoader('MaterialIcons')..addFont(read('$dir/MaterialIcons-Regular.otf'))).load();
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final pkg = (config['packages'] as List).cast<Map<String, dynamic>>().where((p) => p['name'] == 'cupertino_icons').firstOrNull;
  if (pkg != null) {
    final root = Uri.parse(pkg['rootUri'] as String);
    final base = root.isAbsolute ? root : Directory('.dart_tool').absolute.uri.resolveUri(root);
    final ttf = File('${base.toFilePath().replaceFirst(RegExp(r'/$'), '')}/assets/CupertinoIcons.ttf');
    if (ttf.existsSync()) await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(read(ttf.path))).load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  final dir = _shotsDir;
  if (dir == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

class _FakeVideoPlatform extends VideoPlayerPlatform {
  int created = 0;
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
    scheduleMicrotask(() => events.add(VideoEvent(eventType: VideoEventType.initialized, duration: const Duration(minutes: 68), size: const Size(854, 480))));
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) async => _events.remove(playerId)?.close();
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => const Duration(minutes: 33, seconds: 10);
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Widget buildView(int playerId) => const ColoredBox(color: Color(0xFF1B2A41));
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const ColoredBox(color: Color(0xFF1B2A41));
}

class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  ({Teaching t, Duration? at})? lastPlay;
  @override
  NowPlaying build() => const NowPlaying();
  @override
  Duration get position => state.position;
  @override
  Future<void> stop() async => state = const NowPlaying();
  @override
  Future<void> play(Teaching teaching, {Duration? at}) async {
    lastPlay = (t: teaching, at: at);
    state = NowPlaying(teaching: teaching, playing: true, position: at ?? Duration.zero, duration: const Duration(minutes: 68));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Catalog implements CatalogRepository {
  @override
  Future<Teaching> teaching(String id) async => throw StateError('hors ligne');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Net extends NetworkKindNotifier {
  @override
  NetworkKind build() => NetworkKind.wifi;
  @override
  Future<void> refresh() async {}
}

/// Vidéo dont l'audio n'existe qu'en HLS (pas de streamUrl), avec un fichier léger de 18 Mo.
final _video = Teaching(
  id: 'v-1',
  title: 'La croix, puissance de Dieu',
  bibleReferences: const ['1 Corinthiens 1:18'],
  publishedAt: DateTime(2026, 11, 28),
  preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
  durationSec: 4080,
  mediaKind: 'VIDEO',
  videoUrl: 'https://exemple.test/v.mp4',
  hlsUrl: 'https://api.exemple.test/api/v1/hls/jeton/video/master.m3u8',
  audioHlsUrl: 'https://api.exemple.test/api/v1/hls/jeton/audio/master.m3u8',
);

final _audio = Teaching(
  id: 'a-1',
  title: 'Le lavement des pieds',
  bibleReferences: const [],
  publishedAt: DateTime(2026, 11, 21),
  preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
  durationSec: 4080, // estimation à 64 kbit/s : 32 Mo, différente du poids exact ci-dessous
  streamUrl: 'https://exemple.test/a.m4a',
  hlsUrl: 'https://api.exemple.test/api/v1/hls/jeton/audio/master.m3u8',
  downloadUrl: 'https://exemple.test/light.m4a',
  downloadSize: 18874368, // 18 Mo exacts
);

final _me = Me(id: 'u-1', phone: '+2250700000000', firstName: 'Awa', lastName: 'Koné');

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
    if (_shotsDir != null) await _loadFonts();
  });
  tearDown(() => AppLanguage.debugReset());

  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    Widget home, {
    String lang = 'fr',
    Me? me,
    Map<String, Object> prefs = const {},
    List<Override> extra = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    AppLanguage.debugReset(lang);
    SharedPreferences.setMockInitialValues(prefs);
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
      meProvider.overrideWithValue(me),
      networkKindProvider.overrideWith(_Net.new),
      ...extra,
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: _shotKey, child: child!),
        home: home,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  group('Profil : Économie de data', () {
    for (final (lang, title, auto, eco, max, saverFooter, switchTitle) in [
      ('fr', 'Économie de data', 'Auto', 'Économie', 'Max', 'Économie : audio léger et vidéo en 240p', 'Vidéo en audio seul'),
      ('en', 'Data saver', 'Auto', 'Saver', 'Max', 'Saver: light audio and 240p video', 'Video as audio only'),
    ]) {
      testWidgets('textes et réglages ($lang)', (tester) async {
        final container = await pumpApp(tester, const Scaffold(body: ProfileScreen()), lang: lang);
        // Rubrique « Lecture » : titre, trois modes, interrupteur
        final dataMode = find.byKey(const Key('profile.dataMode'));
        await tester.scrollUntilVisible(dataMode, 200, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        // Rubrique « Lecture et données » entière à l'écran (pour les captures)
        await Scrollable.ensureVisible(tester.element(find.text(lang == 'fr' ? 'LECTURE ET DONNÉES' : 'PLAYBACK & DATA').first), alignment: 0.05);
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        for (final label in [auto, eco, max]) {
          expect(find.descendant(of: dataMode, matching: find.text(label)), findsOneWidget);
        }
        expect(find.text(switchTitle), findsOneWidget);
        // Par défaut : Auto, et le texte du mode Auto
        expect(container.read(playbackOptionsProvider).dataMode, DataMode.auto);
        expect(find.textContaining(lang == 'fr' ? 'Auto : la qualité s’adapte' : 'Auto: quality adapts'), findsOneWidget);
        await _shot(tester, 'profil-economie-data-$lang-auto');
        await tester.tap(find.descendant(of: dataMode, matching: find.text(eco)));
        await tester.pumpAndSettle();
        expect(container.read(playbackOptionsProvider).dataMode, DataMode.saver);
        expect(find.textContaining(saverFooter), findsOneWidget);
        await tester.tap(find.byKey(const Key('profile.videoAudioMobile')));
        await tester.pumpAndSettle();
        expect(container.read(playbackOptionsProvider).videoAudioOnMobile, isTrue);
        await _shot(tester, 'profil-economie-data-$lang-economie');
        // Mémorisé sur le téléphone
        expect(jsonDecode(container.read(prefsProvider).getString('eclesify.playback')!), containsPair('dataMode', 'saver'));
        await tester.tap(find.descendant(of: dataMode, matching: find.text(max)));
        await tester.pumpAndSettle();
        expect(container.read(playbackOptionsProvider).dataMode, DataMode.max);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('lecture tolérante : réglages mémorisés rechargés au lancement', (tester) async {
      final container = await pumpApp(tester, const Scaffold(body: ProfileScreen()), prefs: {'eclesify.playback': '{"dataMode":"saver","videoAudioOnMobile":true}'});
      expect(container.read(playbackOptionsProvider).dataMode, DataMode.saver);
      expect(container.read(playbackOptionsProvider).videoAudioOnMobile, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('lecteur vidéo : bouton « audio seul »', () {
    testWidgets('visible, bascule à la même seconde sur audioHlsUrl, puis revient à la vidéo', (tester) async {
      final platform = _FakeVideoPlatform();
      VideoPlayerPlatform.instance = platform;
      final container = await pumpApp(tester, const VideoScreen(), extra: [
        ...impactOverrides(),
        playerProvider.overrideWith(_FakePlayer.new),
        catalogProvider.overrideWithValue(_Catalog()),
        commentsRepositoryProvider.overrideWithValue(FakeComments(page: sampleComments())),
      ]);
      await tester.runAsync(() => container.read(videoProvider.notifier).open(_video));
      await tester.pumpAndSettle();
      final pill = find.byKey(const ValueKey('pill-audio'));
      expect(pill, findsOneWidget);
      expect(find.bySemanticsLabel('Écouter en audio seul'), findsOneWidget);
      await _shot(tester, 'lecteur-video-bouton-audio-seul');
      expect(container.read(videoProvider).showingVideo, isTrue);
      // Le fidèle est à 33 min 10 s dans la vidéo
      await tester.runAsync(() => container.read(videoProvider).controller!.seekTo(const Duration(minutes: 33, seconds: 10)));

      await tester.tap(pill);
      await tester.pumpAndSettle();
      final audio = container.read(playerProvider.notifier) as _FakePlayer;
      expect(container.read(videoProvider).audioOnly, isTrue);
      expect(audio.lastPlay?.t.id, 'v-1');
      expect(audio.lastPlay?.t.audioHlsUrl, isNotNull); // sans streamUrl, l'audio seul reste possible
      // La position de la vidéo est reprise par l'audio, pas un retour à zéro
      expect(audio.lastPlay?.at, const Duration(minutes: 33, seconds: 10));
      await _shot(tester, 'lecteur-video-audio-seul-actif');

      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(container.read(videoProvider).audioOnly, isFalse);
      expect(container.read(videoProvider).showingVideo, isTrue);
      await tester.runAsync(() => container.read(videoProvider.notifier).close());
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('téléchargement : poids avant de télécharger', () {
    /// Réseau simulé pour connectivity_plus (Wi-Fi ou données mobiles).
    void network(List<String> kinds) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity'), (call) async => kinds);
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity'), null));

    Widget button() => Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(child: TextButton(onPressed: () => downloadTeaching(context, ref, _audio), child: const Text('Télécharger'))),
          ),
        );

    for (final (lang, expected) in [('fr', 'Télécharger (18 Mo) ?'), ('en', 'Download (18 MB)?')]) {
      testWidgets('le poids exact (downloadSize) est affiché dans la confirmation ($lang)', (tester) async {
        network(['wifi']);
        await pumpApp(tester, button(), lang: lang, me: _me, extra: [catalogProvider.overrideWithValue(_Catalog())]);
        await tester.tap(find.text('Télécharger'));
        await tester.pumpAndSettle();
        // 18 Mo exacts de l'API, et non l'estimation (32 Mo) ni une requête au serveur
        expect(find.text(expected), findsOneWidget);
        expect(find.textContaining('32'), findsNothing);
        expect(find.textContaining('Le lavement des pieds'), findsWidgets);
        await _shot(tester, 'telechargement-poids-$lang');
        await tester.tap(find.text(lang == 'fr' ? 'Annuler' : 'Cancel'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('« Wi-Fi uniquement » toujours respecté : sur données mobiles, pas de téléchargement proposé', (tester) async {
      network(['mobile']);
      await pumpApp(tester, button(), me: _me, extra: [catalogProvider.overrideWithValue(_Catalog())]);
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Télécharger ('), findsNothing);
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('réglage coupé : sur données mobiles, la confirmation avec le poids s’affiche', (tester) async {
      network(['mobile']);
      await pumpApp(tester, button(), me: _me, prefs: {'eclesify.settings': '{"wifiOnly":false}'}, extra: [catalogProvider.overrideWithValue(_Catalog())]);
      await tester.tap(find.text('Télécharger'));
      await tester.pumpAndSettle();
      expect(find.text('Télécharger (18 Mo) ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
