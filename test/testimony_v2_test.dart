import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/friendly_errors.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/listen_meter.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/playback_sync.dart';
import 'package:eclesify/core/player/progress_tracker.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/core/testimony/main_playback.dart';
import 'package:eclesify/core/testimony/recording.dart';
import 'package:eclesify/core/testimony/testimony_prompt.dart';
import 'package:eclesify/features/impact/impact_widgets.dart';
import 'package:eclesify/features/impact/testify_prompt.dart';
import 'package:eclesify/features/impact/testimony_media_view.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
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

import 'fake_impact.dart';

// Témoignages V2 : écoute réelle (cumul, file hors ligne), relance unique « Ce message vous a parlé ? »,
// verrou « Encore X % », voix et vidéo (consentement, pas d'anonymat, limite de durée, réessai),
// témoignage sur une série, affichage public, textes FR et EN. L'API, le micro et la caméra sont simulés.
// Captures (polices chargées) : TEMO_SHOTS=<dossier> flutter test test/testimony_v2_test.dart

final _shotsDir = Platform.environment['TEMO_SHOTS'];
const _shotKey = ValueKey('temo-shot');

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

// ── Simulations ──

/// API simulée : positions envoyées enregistrées, hors ligne possible, réponse de PUT réglable.
class _Api extends ApiClient {
  _Api() : super(TokenStore());
  final puts = <(String, Map<String, dynamic>)>[];
  bool offline = false;
  Object? putResponse;

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    if (offline) throw ApiException(FriendlyMessages.offline);
    return {'items': <Object>[], 'total': 0} as T;
  }

  @override
  Future<T> put<T>(String path, [Object? body]) async {
    if (offline) throw ApiException(FriendlyMessages.offline);
    puts.add((path, Map<String, dynamic>.from(body as Map)));
    return putResponse as T;
  }

  @override
  Future<T> delete<T>(String path, [Object? body]) async => null as T;
}

/// Plateforme vidéo simulée (relecture d'un enregistrement, lecteur d'une note vocale, plein écran).
class _VideoPlatform extends VideoPlayerPlatform {
  final sources = <String>[];
  final _events = <int, StreamController<VideoEvent>>{};
  var _next = 0;
  Duration duration = const Duration(seconds: 74);
  Size size = const Size(720, 1280);

  void complete(int id) => _events[id]?.add(VideoEvent(eventType: VideoEventType.completed));

  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async => _create(dataSource.uri ?? dataSource.asset ?? '');
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => _create(options.dataSource.uri ?? '');
  int _create(String uri) {
    sources.add(uri);
    final id = ++_next;
    final events = StreamController<VideoEvent>();
    _events[id] = events;
    scheduleMicrotask(() => events.add(VideoEvent(eventType: VideoEventType.initialized, duration: duration, size: size)));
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
  Widget buildView(int playerId) => const ColoredBox(color: Color(0xFF243B55));
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const ColoredBox(color: Color(0xFF243B55));
}

/// Micro simulé : la durée « enregistrée » est réglée par le test.
class _Recordings {
  int voiceStarts = 0;
  int videoStarts = 0;
  int voiceSeconds = 24;
  int videoSeconds = 31;
  bool micAllowed = true;
  bool cameraDenied = false;
  int switches = 0;
  bool frontFirst = true;
  // Créé à la première utilisation, dans la zone du test (les micro-tâches avancent avec pump)
  late final levels = StreamController<double>.broadcast();
  final deleted = <String>[];

  VoiceRecorder voice() => _Voice(this);
  VideoCapture video() => _Capture(this);
}

class _Voice implements VoiceRecorder {
  _Voice(this.r);
  final _Recordings r;
  @override
  Stream<double> get level => r.levels.stream;
  @override
  Future<bool> start() async {
    r.voiceStarts++;
    return r.micAllowed;
  }

  @override
  Future<RecordedMedia?> stop() async =>
      RecordedMedia(format: TestimonyFormat.voice, path: '/tmp/temoignage-voix.m4a', durationSec: r.voiceSeconds, mime: 'audio/mp4', sizeBytes: 190000);
  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async {}
}

class _Capture implements VideoCapture {
  _Capture(this.r);
  final _Recordings r;
  var _front = true;
  @override
  Future<void> open() async {
    if (r.cameraDenied) throw const RecordingDenied();
    _front = r.frontFirst;
  }

  @override
  bool get canSwitch => true;
  @override
  bool get isFront => _front;
  @override
  Widget preview() => const ColoredBox(color: Color(0xFF3A4A5C), child: Center(child: Icon(CupertinoIcons.person_crop_circle, size: 96, color: Color(0xFFCFD4DC))));
  @override
  Future<void> switchCamera() async {
    r.switches++;
    _front = !_front;
  }

  @override
  Future<void> start() async => r.videoStarts++;
  @override
  Future<RecordedMedia?> stop() async =>
      RecordedMedia(format: TestimonyFormat.video, path: '/tmp/temoignage-video.mp4', durationSec: r.videoSeconds, mime: 'video/mp4', sizeBytes: 12 * 1024 * 1024);
  @override
  Future<void> dispose() async {}
}

/// Lecteur audio simulé : enregistre les pauses et reprises en douceur.
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  int gentlePauses = 0;
  int gentleResumes = 0;
  @override
  NowPlaying build() => NowPlaying(teaching: _msg, playing: true, duration: const Duration(minutes: 40), position: const Duration(minutes: 12));
  @override
  Future<bool> pauseGently() async {
    if (!state.playing) return false;
    gentlePauses++;
    state = state.copyWith(playing: false);
    return true;
  }

  @override
  Future<void> resumeGently() async {
    gentleResumes++;
    state = state.copyWith(playing: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Net extends NetworkKindNotifier {
  @override
  NetworkKind build() => NetworkKind.wifi;
  @override
  Future<void> refresh() async {}
}

// ── Données ──

final _me = Me(id: 'u-1', phone: '+2250700000000', firstName: 'Awa', lastName: 'Koné');

Teaching _teaching(String id, {String title = 'Tenir bon dans l’épreuve', int duration = 1000, SeriesSummary? series}) => Teaching(
      id: id,
      title: title,
      bibleReferences: const [],
      preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
      durationSec: duration,
      series: series,
      streamUrl: 'https://exemple.test/a.m4a',
    );

final _msg = _teaching('m-1');

const _ok = TestimonyEligibility(eligible: true, listenedPercent: 92);
const _half = TestimonyEligibility(eligible: false, listenedPercent: 50, reason: 'NOT_ENOUGH_LISTENED', canClaimAttendance: true);

TestimonyPublic _voiceTestimony({String? caption}) => TestimonyPublic(
      id: 'tv-1',
      text: caption ?? '',
      reasons: const [ImpactReason.consoled],
      authorName: 'Awa',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      teaching: _msg,
      format: TestimonyFormat.voice,
      media: const TestimonyMedia(id: 'media-voix-1', format: TestimonyFormat.voice, durationSec: 74, url: 'https://exemple.test/signed/voix.m4a'),
    );

TestimonyPublic _videoTestimony() => TestimonyPublic(
      id: 'tv-2',
      text: 'Dieu a changé ma semaine.',
      reasons: const [ImpactReason.strengthened],
      authorName: 'Yao',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      teaching: _msg,
      format: TestimonyFormat.video,
      media: const TestimonyMedia(id: 'media-video-1', format: TestimonyFormat.video, durationSec: 54, url: 'https://exemple.test/signed/video.mp4'),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
    if (_shotsDir != null) await _loadFonts();
  });
  tearDown(() => AppLanguage.debugReset());

  late _VideoPlatform platform;
  late _Recordings rec;
  late _Api api;

  setUp(() {
    platform = _VideoPlatform();
    VideoPlayerPlatform.instance = platform;
    rec = _Recordings();
    api = _Api();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    Widget home, {
    String lang = 'fr',
    Me? me,
    FakeImpactRepository? impact,
    Map<String, Object> prefs = const {},
    List<Override> extra = const [],
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    AppLanguage.debugReset(lang);
    SharedPreferences.setMockInitialValues(prefs);
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
      meProvider.overrideWithValue(me),
      apiProvider.overrideWithValue(api),
      networkKindProvider.overrideWith(_Net.new),
      impactRepositoryProvider.overrideWithValue(impact ?? FakeImpactRepository()),
      voiceRecorderFactoryProvider.overrideWithValue(rec.voice),
      videoCaptureFactoryProvider.overrideWithValue(rec.video),
      ...extra,
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(brightness),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: _shotKey, child: child!),
        home: home,
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  /// La feuille comme une page : fond de la feuille, collée en bas.
  Widget sheetPage(Widget sheet) => Builder(
        builder: (context) => ColoredBox(
          color: const Color(0x99000000),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              // Comme la feuille de l'app : un Material (police et styles de texte du thème)
              child: Material(color: context.colors.secondaryBackground, child: sheet),
            ),
          ),
        ),
      );

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 60));
  }

  Future<void> pickReason(WidgetTester tester) => tapKey(tester, 'reason-CONSOLED');

  // ───────────────────────── Mesure de l'écoute ─────────────────────────

  group('mesure de l’écoute réelle (listenedSec)', () {
    test('compte les avancées régulières, pas un saut', () {
      final m = ListenMeter()..start('a');
      var pos = Duration.zero;
      m.tick(pos, playing: true, speed: 1); // premier signal : départ
      for (var i = 0; i < 40; i++) {
        pos += const Duration(milliseconds: 250);
        m.tick(pos, playing: true, speed: 1);
      }
      expect(m.totalSec, closeTo(10, 0.001));
      // Saut en avant de 10 min (curseur) : rien n'est compté
      pos += const Duration(minutes: 10);
      expect(m.tick(pos, playing: true, speed: 1), 0);
      expect(m.totalSec, closeTo(10, 0.001));
      // … et l'écoute régulière reprend à partir de la nouvelle position
      pos += const Duration(milliseconds: 250);
      m.tick(pos, playing: true, speed: 1);
      expect(m.totalSec, closeTo(10.25, 0.001));
    });

    test('une pause ne compte pas et oublie la position précédente', () {
      final m = ListenMeter()..start('a');
      m.tick(const Duration(seconds: 10), playing: true, speed: 1);
      m.tick(const Duration(seconds: 11), playing: true, speed: 1);
      expect(m.seconds, 1);
      m.tick(const Duration(seconds: 11), playing: false, speed: 1); // pause
      // Reprise ailleurs (ou au même endroit) : le premier signal n'est qu'un départ
      m.tick(const Duration(seconds: 11, milliseconds: 500), playing: true, speed: 1);
      expect(m.totalSec, closeTo(1, 0.001));
      m.tick(const Duration(seconds: 12), playing: true, speed: 1);
      expect(m.totalSec, closeTo(1.5, 0.001));
    });

    test('un retour en arrière ne compte pas', () {
      final m = ListenMeter()..start('a');
      m.tick(const Duration(seconds: 60), playing: true, speed: 1);
      m.tick(const Duration(seconds: 61), playing: true, speed: 1);
      m.tick(const Duration(seconds: 30), playing: true, speed: 1); // retour de 30 s
      expect(m.totalSec, closeTo(1, 0.001));
      m.tick(const Duration(seconds: 31), playing: true, speed: 1);
      expect(m.totalSec, closeTo(2, 0.001));
    });

    test('vitesse ×2 : une seconde réelle compte pour 2 s de média', () {
      final m = ListenMeter()..start('a');
      var pos = Duration.zero;
      m.tick(pos, playing: true, speed: 2);
      // 10 s réelles = 40 signaux de 250 ms ; la position avance de 500 ms à chaque signal
      for (var i = 0; i < 40; i++) {
        pos += const Duration(milliseconds: 500);
        m.tick(pos, playing: true, speed: 2);
      }
      expect(m.totalSec, closeTo(20, 0.001));
      // Un intervalle de 3 s à ×2 est encore « régulier » (≤ 1,5 + 2), pas à ×1
      pos += const Duration(seconds: 3);
      expect(m.tick(pos, playing: true, speed: 2), closeTo(3, 0.001));
      pos += const Duration(seconds: 3);
      expect(m.tick(pos, playing: true, speed: 1), 0);
    });

    test('jamais plus que la durée, et le cumul connu ailleurs s’y ajoute', () {
      final m = ListenMeter()..start('a', base: 95);
      var pos = Duration.zero;
      m.tick(pos, playing: true, speed: 1, duration: const Duration(seconds: 100));
      for (var i = 0; i < 40; i++) {
        pos += const Duration(milliseconds: 250);
        m.tick(pos, playing: true, speed: 1, duration: const Duration(seconds: 100));
      }
      expect(m.seconds, 100);
      expect(reachedTestimonyThreshold(80, 100), isTrue);
      expect(reachedTestimonyThreshold(79, 100), isFalse);
      expect(reachedTestimonyThreshold(10, null), isFalse);
    });

    test('le suivi enregistre listenedSec dans l’historique et l’envoie avec la progression', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        meProvider.overrideWithValue(_me),
        apiProvider.overrideWithValue(api),
        impactRepositoryProvider.overrideWithValue(FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: false))),
      ]);
      addTearDown(c.dispose);
      final tracker = c.read(Provider((ref) => ProgressTracker(ref)));
      final t = _teaching('m-9', duration: 600);
      tracker.begin(t, Duration.zero, const Duration(seconds: 600));
      var pos = Duration.zero;
      tracker.tick(t, pos, playing: true, speed: 1); // départ
      for (var i = 0; i < 120; i++) {
        pos += const Duration(milliseconds: 250);
        tracker.tick(t, pos, playing: true, speed: 1);
      }
      // Saut de 5 min : ne compte pas
      pos += const Duration(minutes: 5);
      tracker.tick(t, pos, playing: true, speed: 1);
      tracker.save(t, pos, const Duration(seconds: 600), force: true);
      await Future<void>.delayed(Duration.zero);
      final entry = c.read(playbackHistoryProvider.notifier).entry('m-9')!;
      expect(entry.listenedSec, 30);
      expect(entry.positionSec, 330);
      await c.read(playbackSyncProvider).flush();
      final put = api.puts.last;
      expect(put.$1, '/me/progress/m-9');
      expect(put.$2['listenedSec'], 30);
      expect(put.$2['positionSec'], 330);
      expect(put.$2['updatedAt'], isA<String>());
      // Survit à un redémarrage (JSON)
      expect(HistoryEntry.fromJson(entry.toJson()).listenedSec, 30);
    });

    test('hors ligne : la progression est mise en file avec son updatedAt, puis envoyée à la reconnexion', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        meProvider.overrideWithValue(_me),
        apiProvider.overrideWithValue(api),
        impactRepositoryProvider.overrideWithValue(FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: false))),
      ]);
      addTearDown(c.dispose);
      api.offline = true;
      final history = c.read(playbackHistoryProvider.notifier);
      final t = _teaching('m-off', duration: 600);
      final listenedAt = DateTime.now().subtract(const Duration(hours: 3));
      history.record(t, position: const Duration(seconds: 200), duration: const Duration(seconds: 600), at: listenedAt, listenedSec: 190);
      c.read(playbackSyncProvider).progressChanged('m-off', force: true);
      await c.read(playbackSyncProvider).flush();
      // Rien n'est parti, tout est gardé en file
      expect(api.puts, isEmpty);
      expect(c.read(playbackSyncProvider).pending.dirty, {'m-off'});
      // Reconnexion : le serveur répond avec un cumul plus grand (autre appareil)
      api
        ..offline = false
        ..putResponse = {'listenedSec': 250};
      await c.read(playbackSyncProvider).flush();
      final put = api.puts.single.$2;
      expect(put['listenedSec'], 190);
      // La date d'origine de l'écoute (pas celle de la synchronisation)
      expect(DateTime.parse(put['updatedAt'] as String).toLocal().difference(listenedAt).inSeconds.abs(), lessThan(2));
      expect(c.read(playbackSyncProvider).pending.isEmpty, isTrue);
      // L'écart (250 − 190) est ajouté à la base locale
      expect(history.entry('m-off')!.listenedSec, 250);
    });

    test('la fusion garde le plus grand cumul (nouvel appareil, visite précédente)', () {
      final local = HistoryEntry(id: 'a', title: 'A', orgId: 'o', orgName: 'O', lastPlayedAt: DateTime(2026, 12, 2), listenedSec: 40);
      final remote = HistoryEntry(id: 'a', title: 'A', orgId: 'o', orgName: 'O', lastPlayedAt: DateTime(2026, 12, 3), listenedSec: 300);
      expect(mergeHistories([local], [remote]).single.listenedSec, 300);
      expect(mergeHistories([remote], [local]).single.listenedSec, 300);
    });
  });

  // ───────────────────────── Relance unique ─────────────────────────

  group('relance « Ce message vous a parlé ? »', () {
    Future<ProviderContainer> prompt({FakeImpactRepository? impact, Me? me, Map<String, Object> prefs = const {}}) async {
      SharedPreferences.setMockInitialValues(prefs);
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        meProvider.overrideWithValue(me),
        apiProvider.overrideWithValue(api),
        impactRepositoryProvider.overrideWithValue(impact ?? FakeImpactRepository(eligibilityValue: _ok)),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('éligible : la progression part d’abord, la carte s’affiche une seule fois (même après rechargement)', () async {
      final impact = FakeImpactRepository(eligibilityValue: _ok);
      final prefs = <String, Object>{};
      final c = await prompt(impact: impact, me: _me, prefs: prefs);
      final notifier = c.read(testimonyPromptProvider.notifier);
      c.read(playbackHistoryProvider.notifier).record(_msg, position: const Duration(seconds: 900), duration: const Duration(seconds: 1000), listenedSec: 850);
      c.read(playbackSyncProvider).progressChanged(_msg.id);
      await notifier.reached(_msg);
      expect(c.read(testimonyPromptProvider)?.id, 'm-1');
      expect(impact.eligibilityCalls, ['m-1']);
      expect(api.puts.map((p) => p.$2['listenedSec']), contains(850)); // envoyé avant la vérification
      // Fermée : elle ne revient pas, même si le seuil est « atteint » à nouveau
      notifier.dismiss();
      await notifier.reached(_msg);
      expect(c.read(testimonyPromptProvider), isNull);
      expect(impact.eligibilityCalls, hasLength(1));
      // Rechargement de l'app (mêmes préférences, nouveau conteneur) : toujours une seule relance
      final saved = c.read(prefsProvider).getKeys();
      expect(saved.any((k) => k.startsWith('eclesify.testimonyPrompted')), isTrue);
      final c2 = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(c.read(prefsProvider)),
        meProvider.overrideWithValue(_me),
        apiProvider.overrideWithValue(api),
        impactRepositoryProvider.overrideWithValue(impact),
      ]);
      addTearDown(c2.dispose);
      await c2.read(testimonyPromptProvider.notifier).reached(_msg);
      expect(c2.read(testimonyPromptProvider), isNull);
      expect(impact.eligibilityCalls, hasLength(1));
      // Un autre message, lui, sera relancé
      await c2.read(testimonyPromptProvider.notifier).reached(_teaching('m-2'));
      expect(c2.read(testimonyPromptProvider)?.id, 'm-2');
    });

    test('rien pour un invité, ni si un témoignage existe déjà, ni pour l’équipe de l’église', () async {
      final guestImpact = FakeImpactRepository(eligibilityValue: _ok);
      final guest = await prompt(impact: guestImpact);
      await guest.read(testimonyPromptProvider.notifier).reached(_msg);
      expect(guest.read(testimonyPromptProvider), isNull);
      expect(guestImpact.eligibilityCalls, isEmpty);

      final has = await prompt(impact: FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: true, hasTestimony: true)), me: _me);
      await has.read(testimonyPromptProvider.notifier).reached(_msg);
      expect(has.read(testimonyPromptProvider), isNull);

      final staff = await prompt(impact: FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: false, reason: 'STAFF')), me: _me);
      await staff.read(testimonyPromptProvider.notifier).reached(_msg);
      expect(staff.read(testimonyPromptProvider), isNull);
    });

    test('le serveur n’est pas encore à 80 % : nouvel essai plus tard, trois au plus', () async {
      final impact = FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: false, listenedPercent: 70));
      final c = await prompt(impact: impact, me: _me);
      final n = c.read(testimonyPromptProvider.notifier);
      await n.reached(_msg);
      await n.reached(_msg); // trop tôt : le délai de 20 s n'est pas écoulé
      expect(impact.eligibilityCalls, hasLength(1));
      expect(c.read(testimonyPromptProvider), isNull);
      expect(n.wasPrompted('m-1'), isFalse); // pas encore « vu » : une relance reste possible
    });

    testWidgets('la carte : titre du message et trois choix ; « Plus tard » la ferme pour de bon', (tester) async {
      for (final lang in ['fr', 'en']) {
        final impact = FakeImpactRepository(eligibilityValue: _ok);
        final c = await pumpApp(tester, Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: Center(child: TestimonyPromptCard(teaching: _msg)))), lang: lang, me: _me, impact: impact);
        expect(find.byKey(const ValueKey('testimony-prompt')), findsNothing);
        await tester.runAsync(() => c.read(testimonyPromptProvider.notifier).reached(_msg));
        await tester.pump();
        expect(find.byKey(const ValueKey('testimony-prompt')), findsOneWidget);
        expect(find.text(lang == 'fr' ? 'Ce message vous a parlé ? 🙏' : 'Did this message speak to you? 🙏'), findsOneWidget);
        expect(find.text('« ${_msg.title} »'), findsOneWidget);
        for (final f in [lang == 'fr' ? 'Écrire' : 'Write', lang == 'fr' ? 'Note vocale' : 'Voice note', lang == 'fr' ? 'Vidéo' : 'Video']) {
          expect(find.text(f), findsOneWidget);
        }
        await _shot(tester, 'carte-fin-ecoute-$lang');
        await tester.tap(find.byKey(const ValueKey('prompt-later')));
        await tester.pump();
        expect(find.byKey(const ValueKey('testimony-prompt')), findsNothing);
        await tester.runAsync(() => c.read(testimonyPromptProvider.notifier).reached(_msg));
        await tester.pump();
        expect(find.byKey(const ValueKey('testimony-prompt')), findsNothing); // une seule fois
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('bannière au-dessus du mini-lecteur : même carte, pour le message en lecture seulement', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _ok);
      final c = await pumpApp(
        tester,
        const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: Padding(padding: EdgeInsets.all(8), child: TestimonyPromptBanner()))),
        me: _me,
        impact: impact,
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      await tester.runAsync(() => c.read(testimonyPromptProvider.notifier).reached(_teaching('m-autre')));
      await tester.pump();
      expect(find.byKey(const ValueKey('testimony-prompt')), findsNothing); // ce n'est pas le message en lecture
      await tester.runAsync(() => c.read(testimonyPromptProvider.notifier).reached(_msg));
      await tester.pump();
      expect(find.byKey(const ValueKey('testimony-prompt')), findsOneWidget);
      expect(find.byKey(const ValueKey('prompt-title')), findsOneWidget);
      await _shot(tester, 'banniere-mini-lecteur');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Verrou ─────────────────────────

  group('verrou « Encore X % à écouter »', () {
    testWidgets('50 % écoutés : Encore 30 %, « présent au culte » débloque et part avec attendedService', (tester) async {
      for (final lang in ['fr', 'en']) {
        final impact = FakeImpactRepository(eligibilityValue: _half);
        await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg)), lang: lang, me: _me, impact: impact);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const ValueKey('testimony-locked')), findsOneWidget);
        expect(find.text(lang == 'fr' ? 'Encore 30 % à écouter pour témoigner' : '30% left to listen to before you can share'), findsOneWidget);
        expect(find.textContaining(lang == 'fr' ? 'Vous en avez écouté 50 %' : 'You have listened to 50%'), findsOneWidget);
        expect(find.byKey(const ValueKey('format-tabs')), findsNothing); // formulaire verrouillé
        await _shot(tester, 'verrou-30-pourcent-$lang');
        // Option discrète
        expect(find.text(lang == 'fr' ? 'J’étais présent(e) au culte' : 'I was at the service'), findsOneWidget);
        await tapKey(tester, 'attended-link');
        expect(find.byKey(const ValueKey('attended-note')), findsOneWidget);
        expect(find.byKey(const ValueKey('format-tabs')), findsOneWidget);
        await pickReason(tester);
        await tester.enterText(find.byKey(const ValueKey('testimony-field')), 'J’étais au culte et ce message m’a profondément touché.');
        await tester.pump();
        await tapKey(tester, 'helped-send');
        await tester.pump(const Duration(milliseconds: 100));
        final body = impact.submitted.single.$2;
        expect(body['attendedService'], isTrue);
        expect(body['reasons'], ['CONSOLED']);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('verrouillé sans « présent » : seule la réaction « m’a aidé » part, sans témoignage', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _half);
      await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg)), me: _me, impact: impact);
      await tester.pump(const Duration(milliseconds: 100));
      await pickReason(tester);
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 100));
      final body = impact.submitted.single.$2;
      expect(body['testimony'], isNull);
      expect(body.containsKey('attendedService'), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('équipe de l’église : message dédié, pas d’option « présent »', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: const TestimonyEligibility(eligible: false, reason: 'STAFF'));
      await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg)), me: _me, impact: impact);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('vous faites partie de l’équipe'.replaceFirst('v', 'V')), findsNothing);
      expect(find.textContaining('Comme vous faites partie de l’équipe de cette église'), findsOneWidget);
      expect(find.byKey(const ValueKey('attended-link')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Voix ─────────────────────────

  group('note vocale', () {
    Future<ProviderContainer> openVoice(WidgetTester tester, {FakeImpactRepository? impact, String lang = 'fr'}) async {
      final c = await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg, initialFormat: TestimonyFormat.voice)), lang: lang, me: _me, impact: impact ?? FakeImpactRepository(eligibilityValue: _ok));
      await tester.pump(const Duration(milliseconds: 100));
      return c;
    }

    testWidgets('pas d’anonymat (expliqué), enregistrement avec compteur et niveau, réécoute, recommencer', (tester) async {
      for (final lang in ['fr', 'en']) {
        await openVoice(tester, lang: lang);
        // Pas d'interrupteur d'anonymat, la raison est dite
        expect(find.byKey(const ValueKey('anonymous-switch')), findsNothing);
        expect(find.byKey(const ValueKey('no-anonymous')), findsOneWidget);
        expect(find.textContaining(lang == 'fr' ? 'Pas d’anonymat pour la note vocale' : 'No anonymity for voice notes'), findsOneWidget);
        expect(find.text(lang == 'fr' ? 'Note vocale de 2 minutes au maximum.' : 'Voice note of 2 minutes at most.'), findsOneWidget);
        await tapKey(tester, 'record-start');
        await tester.pump(const Duration(seconds: 1));
        expect(rec.voiceStarts, 1);
        rec.levels.add(0.2);
        rec.levels.add(0.7);
        rec.levels.add(0.45);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('0:03 / 2:00'), findsOneWidget); // compteur
        expect(find.byKey(const ValueKey('record-level')), findsOneWidget); // forme d'onde / niveau
        await _shot(tester, 'note-vocale-enregistrement-$lang');
        await tapKey(tester, 'record-stop');
        await tester.pump(const Duration(milliseconds: 200));
        // Réécoute : lecteur + durée, et « Recommencer »
        expect(find.byKey(const ValueKey('review-voice')), findsOneWidget);
        expect(find.text('0:00 ${lang == 'fr' ? 'sur' : 'of'} 0:24'), findsOneWidget);
        expect(platform.sources.last, contains('temoignage-voix.m4a'));
        await _shot(tester, 'note-vocale-reecoute-$lang');
        await tapKey(tester, 'record-retake');
        expect(find.byKey(const ValueKey('record-start')), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        rec = _Recordings();
      }
    });

    testWidgets('consentement obligatoire : sans la case, rien n’est envoyé ; avec, envoi sans anonymat', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _ok);
      await openVoice(tester, impact: impact);
      await pickReason(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 4));
      await tapKey(tester, 'record-stop');
      await tester.pump(const Duration(milliseconds: 200));
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Cochez la case pour accepter que votre voix ou votre visage soit montré.'), findsOneWidget);
      expect(impact.uploads, isEmpty);
      expect(impact.submitted, isEmpty);
      await _shot(tester, 'note-vocale-consentement-requis');
      // Texte du consentement (voix)
      expect(find.text('Ma voix pourra être entendue par les fidèles si l’église publie mon témoignage.'), findsOneWidget);
      await tapKey(tester, 'consent-row');
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(impact.uploads.single.format, TestimonyFormat.voice);
      expect(impact.uploads.single.contentType, 'audio/mp4');
      final body = impact.submitted.single.$2;
      expect(body['format'], 'VOICE');
      expect(body['mediaId'], 'media-1');
      expect(body['consentMedia'], isTrue);
      expect(body.containsKey('anonymous'), isFalse); // jamais d'anonymat
      expect(find.text('Merci ! Votre enregistrement sera relu par l’église avant d’être publié.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('limite de 2 minutes : l’enregistrement s’arrête seul', (tester) async {
      rec.voiceSeconds = 125; // le micro a un peu débordé : la durée reste bornée à 2 min
      await openVoice(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 119));
      expect(find.byKey(const ValueKey('record-stop')), findsOneWidget); // encore en cours
      expect(find.text('1:59 / 2:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('record-stop')), findsNothing);
      expect(find.byKey(const ValueKey('review-voice')), findsOneWidget);
      expect(find.text('0:00 sur 2:00'), findsOneWidget);
      expect(find.text('Durée maximale atteinte : l’enregistrement s’est arrêté.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('trop court : message doux, on peut recommencer', (tester) async {
      rec.voiceSeconds = 1;
      await openVoice(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 1));
      await tapKey(tester, 'record-stop');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('C’est un peu court'), findsOneWidget);
      expect(find.byKey(const ValueKey('record-start')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('micro refusé : explication douce, formulaire intact', (tester) async {
      rec.micAllowed = false;
      await openVoice(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Nous n’avons pas accès au micro ou à la caméra'), findsOneWidget);
      expect(find.byKey(const ValueKey('record-start')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('réseau faible : le fichier est gardé, « Réessayer l’envoi » sans réenregistrer (barre de progression)', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _ok, uploadFailures: 1);
      await openVoice(tester, impact: impact);
      await pickReason(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 4));
      await tapKey(tester, 'record-stop');
      await tester.pump(const Duration(milliseconds: 200));
      await tapKey(tester, 'consent-row');
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 5));
      // Barre de progression pendant l'envoi
      expect(find.byKey(const ValueKey('upload-progress')), findsOneWidget);
      expect(find.text('Envoi de votre enregistrement… 40 %'), findsWidgets);
      await _shot(tester, 'note-vocale-envoi-progression');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      // Échec : message doux, enregistrement toujours là, bouton « Réessayer l’envoi »
      expect(find.textContaining('Votre enregistrement est gardé'), findsOneWidget);
      expect(find.text('Réessayer l’envoi'), findsOneWidget);
      expect(find.byKey(const ValueKey('review-voice')), findsOneWidget);
      expect(impact.submitted, isEmpty);
      await _shot(tester, 'note-vocale-echec-reessayer');
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 200));
      expect(impact.uploadAttempts, 2);
      expect(rec.voiceStarts, 1); // pas réenregistré
      expect(impact.submitted.single.$2['mediaId'], 'media-1');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('fichier reçu mais témoignage refusé (réseau) : le réessai n’envoie pas le fichier une 2e fois', (tester) async {
      final impact = _FlakySubmit(eligibilityValue: _ok);
      await openVoice(tester, impact: impact);
      await pickReason(tester);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 4));
      await tapKey(tester, 'record-stop');
      await tester.pump(const Duration(milliseconds: 200));
      await tapKey(tester, 'consent-row');
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(impact.uploadAttempts, 1);
      expect(find.text('Réessayer l’envoi'), findsOneWidget);
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(impact.uploadAttempts, 1); // le fichier n'est pas renvoyé
      expect(impact.submitted.single.$2['mediaId'], 'media-1');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Vidéo ─────────────────────────

  group('vidéo verticale', () {
    Future<void> openVideo(WidgetTester tester, {FakeImpactRepository? impact, String lang = 'fr'}) async {
      await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg, initialFormat: TestimonyFormat.video)), lang: lang, me: _me, impact: impact ?? FakeImpactRepository(eligibilityValue: _ok));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('caméra frontale par défaut avec bascule, compteur, revisionnage, consentement du visage, pas d’anonymat', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _ok);
      await openVideo(tester, impact: impact);
      expect(find.text('Vidéo verticale de 90 secondes au maximum : tenez votre téléphone debout.'), findsOneWidget);
      expect(find.byKey(const ValueKey('anonymous-switch')), findsNothing);
      expect(find.textContaining('Pas d’anonymat pour la note vocale ni la vidéo'), findsOneWidget);
      await tapKey(tester, 'camera-open');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('camera-switch')), findsOneWidget);
      await tapKey(tester, 'camera-switch');
      expect(rec.switches, 1);
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 12));
      expect(rec.videoStarts, 1);
      expect(find.text('0:12 / 1:30'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('record-counter')));
      await tester.pump();
      await _shot(tester, 'video-enregistrement');
      await tapKey(tester, 'record-stop');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('review-video')), findsOneWidget);
      expect(find.text('Mon visage pourra être vu par les fidèles si l’église publie mon témoignage.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('review-video')));
      await tester.pump();
      await _shot(tester, 'video-revisionnage');
      // Consentement obligatoire
      await pickReason(tester);
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 100));
      expect(impact.uploads, isEmpty);
      expect(find.byKey(const ValueKey('testify-problem')), findsOneWidget);
      await tapKey(tester, 'consent-row');
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(impact.uploads.single.format, TestimonyFormat.video);
      expect(impact.uploads.single.contentType, 'video/mp4');
      final body = impact.submitted.single.$2;
      expect(body['format'], 'VIDEO');
      expect(body['consentMedia'], isTrue);
      expect(body.containsKey('anonymous'), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('limite de 90 s : arrêt automatique ; caméra refusée : message doux', (tester) async {
      rec.videoSeconds = 95;
      await openVideo(tester);
      await tapKey(tester, 'camera-open');
      await tester.pump(const Duration(milliseconds: 100));
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 89));
      expect(find.byKey(const ValueKey('record-stop')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('review-video')), findsOneWidget);
      expect(find.text('0:00 sur 1:30'), findsOneWidget); // bornée à 90 s
      await tester.pumpWidget(const SizedBox.shrink());

      rec = _Recordings()..cameraDenied = true;
      await openVideo(tester);
      await tapKey(tester, 'camera-open');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Nous n’avons pas accès au micro ou à la caméra'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('échec d’envoi (réseau) : réessai sans refilmer', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _ok, uploadFailures: 2);
      await openVideo(tester, impact: impact);
      await pickReason(tester);
      await tapKey(tester, 'camera-open');
      await tester.pump(const Duration(milliseconds: 100));
      await tapKey(tester, 'record-start');
      await tester.pump(const Duration(seconds: 6));
      await tapKey(tester, 'record-stop');
      await tester.pump(const Duration(milliseconds: 200));
      await tapKey(tester, 'consent-row');
      for (var i = 0; i < 2; i++) {
        await tapKey(tester, 'helped-send');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Réessayer l’envoi'), findsOneWidget);
      }
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(impact.uploadAttempts, 3);
      expect(rec.videoStarts, 1);
      expect(impact.submitted.single.$2['format'], 'VIDEO');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Séries ─────────────────────────

  group('série : témoigner avec l’épisode', () {
    testWidgets('éligibilité de la série, épisode mentionné, envoi par /series/:id/testimonies', (tester) async {
      final impact = FakeImpactRepository(
        seriesEligibilityValue: const TestimonyEligibility(
          eligible: true,
          listenedPercent: 83,
          episode: (id: 'ep-2', title: 'Épisode 2 : la confiance', episodeNumber: 2, listenedPercent: 83),
        ),
      );
      await pumpApp(tester, sheetPage(const HelpedSheet(seriesId: 's-1', seriesTitle: 'Tenir bon')), me: _me, impact: impact);
      await tester.pump(const Duration(milliseconds: 100));
      expect(impact.eligibilityCalls, ['series:s-1']);
      expect(find.text('Votre témoignage sera rattaché à la série, avec l’épisode « Épisode 2 : la confiance ».'), findsOneWidget);
      await _shot(tester, 'serie-temoigner-episode');
      await pickReason(tester);
      await tester.enterText(find.byKey(const ValueKey('testimony-field')), 'Cette série m’a aidé à tenir bon chaque jour.');
      await tester.pump();
      await tapKey(tester, 'helped-send');
      await tester.pump(const Duration(milliseconds: 100));
      final sent = impact.seriesSubmitted.single;
      expect(sent.$1, 's-1');
      expect(sent.$2['episodeId'], 'ep-2');
      expect(impact.submitted, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('série pas assez écoutée : verrou, et rien à envoyer', (tester) async {
      final impact = FakeImpactRepository(seriesEligibilityValue: const TestimonyEligibility(eligible: false, listenedPercent: 20, canClaimAttendance: true));
      await pumpApp(tester, sheetPage(const HelpedSheet(seriesId: 's-1')), me: _me, impact: impact);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Encore 60 % à écouter pour témoigner'), findsOneWidget);
      expect(find.textContaining('Écoutez un épisode de la série jusqu’à 80 %'), findsOneWidget);
      await pickReason(tester);
      final send = tester.widget<CupertinoButton>(find.descendant(of: find.byKey(const ValueKey('helped-send')), matching: find.byType(CupertinoButton)));
      expect(send.onPressed, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Affichage public ─────────────────────────

  group('affichage public', () {
    testWidgets('liste : écrit, note vocale (petit lecteur, durée), vidéo (carte verticale)', (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [
            TestimonyQuoteCard(testimony: sampleTestimony('t-1', name: 'Aya')),
            const SizedBox(height: 10),
            TestimonyQuoteCard(testimony: _voiceTestimony(caption: 'Une parole qui a calmé mon cœur.')),
            const SizedBox(height: 10),
            TestimonyQuoteCard(testimony: _videoTestimony()),
          ]),
        ),
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      expect(find.byKey(const ValueKey('voice-note-tv-1')), findsOneWidget);
      expect(find.text('1:14'), findsOneWidget); // durée de la note vocale
      expect(find.byKey(const ValueKey('video-card-tv-2')), findsOneWidget);
      expect(find.text('0:54'), findsOneWidget);
      // La carte vidéo est verticale (9:16)
      final card = tester.getSize(find.byKey(const ValueKey('video-card-tv-2')));
      expect(card.height / card.width, closeTo(16 / 9, 0.01));
      await _shot(tester, 'affichage-public-liste');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('l’API ne montre pas un fichier sans lien : la page ignore ces témoignages', (tester) async {
      final page = TestimonyPage.fromJson({
        'items': [
          {'id': 'a', 'text': '', 'reasons': ['FREED'], 'format': 'VOICE', 'media': {'id': 'm', 'format': 'VOICE', 'status': 'READY', 'durationSec': 10, 'url': null}},
          {
            'id': 'b',
            'text': '',
            'reasons': ['FREED'],
            'format': 'VOICE',
            'media': {'id': 'm2', 'format': 'VOICE', 'status': 'READY', 'durationSec': 74, 'url': 'https://x/y.m4a'},
            'series': {'id': 's', 'title': 'Tenir bon'},
          },
          {'id': 'c', 'text': '', 'reasons': ['FREED']}, // écrit vide : ignoré
        ],
      });
      expect(page.items.map((e) => e.id), ['b']);
      expect(page.items.single.series?.title, 'Tenir bon');
      expect(page.items.single.format, TestimonyFormat.voice);
    });

    testWidgets('note vocale : pause en douceur du lecteur principal, reprise à la fin de la note', (tester) async {
      final c = await pumpApp(
        tester,
        Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: VoiceNotePlayer(testimony: _voiceTestimony()))),
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      final player = c.read(playerProvider.notifier) as _FakePlayer;
      expect(c.read(playerProvider).playing, isTrue);
      await tester.tap(find.byKey(const ValueKey('voice-toggle')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(platform.sources.last, 'https://exemple.test/signed/voix.m4a');
      expect(player.gentlePauses, 1); // pause douce du message principal
      expect(c.read(playerProvider).playing, isFalse);
      expect(player.gentleResumes, 0);
      await _shot(tester, 'note-vocale-publique-lecture');
      // Fin de la note : le message reprend
      platform.complete(1);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(player.gentleResumes, 1);
      expect(c.read(playerProvider).playing, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('note vocale en pause par le fidèle : le message principal reprend aussi', (tester) async {
      final c = await pumpApp(
        tester,
        Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: VoiceNotePlayer(testimony: _voiceTestimony()))),
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      final player = c.read(playerProvider.notifier) as _FakePlayer;
      await tester.tap(find.byKey(const ValueKey('voice-toggle')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(player.gentlePauses, 1);
      await tester.tap(find.byKey(const ValueKey('voice-toggle'))); // pause de la note
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(player.gentleResumes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(c.read(mainPlaybackGuardProvider), isNotNull);
    });

    testWidgets('vidéo : la carte s’ouvre en plein écran, pause douce du principal, reprise à la fermeture', (tester) async {
      final c = await pumpApp(
        tester,
        Scaffold(body: Center(child: VideoTestimonyCard(testimony: _videoTestimony()))),
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      final player = c.read(playerProvider.notifier) as _FakePlayer;
      await tester.tap(find.byKey(const ValueKey('video-card-tv-2')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('video-viewer')), findsOneWidget);
      expect(platform.sources.last, 'https://exemple.test/signed/video.mp4');
      expect(player.gentlePauses, 1);
      await _shot(tester, 'video-publique-plein-ecran');
      await tester.tap(find.byKey(const ValueKey('video-close')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('video-viewer')), findsNothing);
      expect(player.gentleResumes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('« Ce message a touché des vies » : carte vocale et carte vidéo', (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(16),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FeaturedTestimonyCard(testimony: sampleTestimony('t-1', teaching: _msg), width: 290),
                const SizedBox(width: 12),
                FeaturedTestimonyCard(testimony: _voiceTestimony(caption: 'Une parole qui a calmé mon cœur.').copyOnTeaching(_msg), width: 290),
                const SizedBox(width: 12),
                FeaturedTestimonyCard(testimony: _videoTestimony()),
              ]),
            ),
          ),
        ),
        extra: [playerProvider.overrideWith(_FakePlayer.new)],
      );
      expect(find.byKey(const ValueKey('voice-note-tv-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('video-card-tv-2')), findsOneWidget);
      await _shot(tester, 'ce-message-a-touche-des-vies-1');
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-560, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, 'ce-message-a-touche-des-vies-2');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // ───────────────────────── Textes ─────────────────────────

  group('textes FR et EN', () {
    test('mêmes clés, mêmes mots que le site', () {
      final fr = lookupAppLocalizations(const Locale('fr'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(fr.testifyPromptTitle, 'Ce message vous a parlé ? 🙏');
      expect(en.testifyPromptTitle, 'Did this message speak to you? 🙏');
      expect((fr.testifyFormatText, fr.testifyFormatVoice, fr.testifyFormatVideo), ('Écrire', 'Note vocale', 'Vidéo'));
      expect((en.testifyFormatText, en.testifyFormatVoice, en.testifyFormatVideo), ('Write', 'Voice note', 'Video'));
      expect(fr.testifyLockedTitle(30), 'Encore 30 % à écouter pour témoigner');
      expect(en.testifyLockedTitle(30), '30% left to listen to before you can share');
      expect(fr.testifyAttendedLink, 'J’étais présent(e) au culte');
      expect(en.testifyAttendedLink, 'I was at the service');
      expect(fr.testifyAction, 'Témoigner');
      expect(en.testifyAction, 'Share a testimony');
      expect(fr.testifyConsentVoice, contains('Ma voix'));
      expect(en.testifyConsentVideo, contains('My face'));
      expect(fr.testifyNoAnonymous, contains('Pas d’anonymat'));
      expect(en.testifyNoAnonymous, contains('No anonymity'));
      for (final l in [fr, en]) {
        expect(l.testifyUploadFailed, isNotEmpty);
        expect(l.testifyRetry, isNotEmpty);
        expect(l.testifyRecTooShort(3), contains('3'));
        expect(l.testifySeriesMention('Épisode 2'), contains('Épisode 2'));
        expect(l.testifyUploading(40), contains('40'));
      }
    });

    testWidgets('page de l’app en anglais : carte, verrou et voix', (tester) async {
      final impact = FakeImpactRepository(eligibilityValue: _half);
      await pumpApp(tester, sheetPage(HelpedSheet(teaching: _msg, initialFormat: TestimonyFormat.voice)), lang: 'en', me: _me, impact: impact);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('30% left to listen to before you can share'), findsOneWidget);
      await tapKey(tester, 'attended-link');
      expect(find.text('Voice note'), findsWidgets);
      expect(find.text('Voice note of 2 minutes at most.'), findsOneWidget);
      expect(find.text('My voice may be heard by believers if the church publishes my testimony.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('contrat de l’API', () {
    test('corps des requêtes : écrit inchangé, voix / vidéo sans anonymat avec consentement', () {
      expect(const ImpactDraft(reasons: [ImpactReason.freed], testimony: 'Ceci est un récit assez long.', anonymous: true).toJson(), {
        'reasons': ['FREED'],
        'testimony': 'Ceci est un récit assez long.',
        'anonymous': true,
      });
      const voice = ImpactDraft(reasons: [ImpactReason.freed], format: TestimonyFormat.voice, mediaId: 'm1', consentMedia: true, anonymous: true, attendedService: true);
      expect(voice.toJson(), {'reasons': ['FREED'], 'format': 'VOICE', 'mediaId': 'm1', 'consentMedia': true, 'attendedService': true});
      const keep = ImpactDraft(reasons: [ImpactReason.freed], format: TestimonyFormat.video, keepMedia: true);
      expect(keep.toJson(), {'reasons': ['FREED'], 'format': 'VIDEO'});
      const back = ImpactDraft(reasons: [ImpactReason.freed], testimony: 'Je repasse à un témoignage écrit.', format: TestimonyFormat.text);
      expect(back.toJson()['format'], 'TEXT');
      expect(TestimonyFormat.voice.maxSeconds, 120);
      expect(TestimonyFormat.video.maxSeconds, 90);
    });

    test('éligibilité : « Encore X % » et épisode de la série', () {
      final e = TestimonyEligibility.fromJson({
        'eligible': false,
        'listenedPercent': 50,
        'requiredPercent': 80,
        'reason': 'NOT_ENOUGH_LISTENED',
        'hasTestimony': false,
        'canClaimAttendance': true,
        'episode': {'id': 'ep', 'title': 'Épisode 2', 'episodeNumber': 2, 'listenedPercent': 50},
      });
      expect(e.remainingPercent, 30);
      expect(e.canClaimAttendance, isTrue);
      expect(e.episode?.title, 'Épisode 2');
      expect(e.isStaff, isFalse);
    });
  });
}

extension on TestimonyPublic {
  TestimonyPublic copyOnTeaching(Teaching t) => TestimonyPublic(
        id: id,
        text: text,
        reasons: reasons,
        authorName: authorName,
        createdAt: createdAt,
        teaching: t,
        format: format,
        media: media,
        series: series,
      );
}

/// Dépôt dont le premier envoi du témoignage échoue (réseau) après la réception du fichier.
class _FlakySubmit extends FakeImpactRepository {
  _FlakySubmit({super.eligibilityValue});
  var _failed = false;
  @override
  Future<ImpactResult> submit(String teachingId, ImpactDraft draft) async {
    if (!_failed) {
      _failed = true;
      throw ApiException('Connexion perdue', 0);
    }
    return super.submit(teachingId, draft);
  }
}
