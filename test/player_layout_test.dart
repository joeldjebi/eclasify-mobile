import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/player_screen.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

// Disposition des lecteurs audio et vidéo (options posées sur le lecteur, comme YouTube),
// vérifiée au plus grand texte permis par l'app (1,6×), en portrait et en paysage.

const _longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
final _org = OrgSummary(id: 'org-1', name: 'Ministère International de la Parole de Vie et de la Restauration', slug: 'vie');
final _series = SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES');

Teaching _teaching(String id, {String kind = 'AUDIO', int? n, bool series = true}) => Teaching(
      id: id,
      title: _longTitle,
      description: 'Une prédication sur la grâce de Dieu qui relève et transforme, à travers Jean 3 et Romains 8. ' * 4,
      bibleReferences: const ['Jean 3:16', 'Romains 8:28'],
      episodeNumber: n,
      publishedAt: DateTime(2026, 11, 28),
      preacher: Person(id: 'p-1', firstName: 'Jean-Baptiste', lastName: 'Kouassi-N’Guessan'),
      series: series ? _series : null,
      branchId: 'b-1',
      branchName: 'Église de Cocody-Angré',
      org: _org,
      durationSec: 4100,
      mediaKind: kind,
      streamUrl: 'https://exemple.test/a.mp3',
      videoUrl: kind == 'VIDEO' ? 'https://exemple.test/v.mp4' : null,
    );

/// Lecteur audio factice : un état fixe, aucune lecture réelle.
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  _FakePlayer(this.initial);
  final NowPlaying initial;
  @override
  NowPlaying build() => initial;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}
  @override
  Future<void> play(Teaching teaching, {Duration? at}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Séance vidéo factice.
class _FakeVideo extends Notifier<VideoSession> implements VideoController {
  _FakeVideo(this.initial);
  final VideoSession initial;
  @override
  VideoSession build() => initial;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}
  @override
  Future<void> close() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Contrôleur vidéo « prêt » sans lecteur natif : l'image reste vide, les commandes sont réelles.
VideoPlayerController _readyController() {
  final c = VideoPlayerController.networkUrl(Uri.parse('https://exemple.test/v.mp4'));
  c.value = c.value.copyWith(
    isInitialized: true,
    duration: const Duration(minutes: 68, seconds: 20),
    position: const Duration(minutes: 12, seconds: 5),
    size: const Size(854, 480),
  );
  return c;
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required List<Teaching> episodes,
  NowPlaying? now,
  VideoSession? session,
  Size size = const Size(375, 812),
  double scale = AppTextScale.max,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      playerProvider.overrideWith(() => _FakePlayer(now ?? const NowPlaying())),
      videoProvider.overrideWith(() => _FakeVideo(session ?? const VideoSession())),
      seriesProvider.overrideWith((ref, id) async => SeriesDetail(series: _series, org: _org, teachings: episodes)),
    ],
    child: MaterialApp(
      theme: ThemeData.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  await tester.pump();
  await tester.pump();
}

/// Démonte l'arbre (arrête les minuteries) après avoir vérifié l'absence de débordement.
Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 4));
}

/// Fait défiler l'écran (utile en paysage) jusqu'à ce que [f] soit visible, puis vérifie qu'il est unique.
Future<void> _see(WidgetTester tester, Finder f, {String? reason}) async {
  await tester.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await tester.pump();
  expect(f, findsOneWidget, reason: reason);
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final episodes = [
    _teaching('t-1', n: 1),
    _teaching('t-2', n: 2),
    _teaching('t-3', kind: 'VIDEO', n: 3),
  ];

  group('lecteur audio', () {
    NowPlaying playing(Teaching t) => NowPlaying(
          teaching: t,
          playing: true,
          position: const Duration(minutes: 12),
          duration: const Duration(minutes: 68),
        );

    for (final size in const [Size(375, 812), Size(393, 852), Size(852, 393)]) {
      testWidgets('options sur le lecteur, sans débordement à 1,6× (${size.width.toInt()}×${size.height.toInt()})', (tester) async {
        await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), size: size);
        // Rangée secondaire : vitesse (valeur), minuteur, boucle, file d'attente, « … »
        // Commandes principales : précédent et suivant pour une série
        await _see(tester, find.byIcon(CupertinoIcons.backward_end_fill));
        await _see(tester, find.byIcon(CupertinoIcons.forward_end_fill));
        await _see(tester, find.text('1×'));
        for (final label in ['Vitesse', 'Minuteur', 'Boucle', 'À suivre', 'Plus']) {
          await _see(tester, find.text(label), reason: label);
        }
        // Pas de doublon : ni « … » en haut, ni bouton de téléchargement à côté du titre
        expect(find.bySemanticsLabel('Télécharger'), findsNothing);
        expect(find.text(_org.name, skipOffstage: false), findsOneWidget);
        await _done(tester);
      });
    }

    testWidgets('boucle et vitesse actives : état doré sur le lecteur', (tester) async {
      await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(_teaching('solo', series: false)));
      // Message hors série : pas de précédent / suivant
      expect(find.byIcon(CupertinoIcons.backward_end_fill, skipOffstage: false), findsNothing);
      final container = ProviderScope.containerOf(tester.element(find.byType(PlayerScreen)));
      await tester.tap(find.text('Boucle'));
      await tester.pump();
      expect(container.read(playbackOptionsProvider).repeatOne, isTrue);
      container.read(playbackOptionsProvider.notifier).setSpeed(1.25);
      await tester.pump();
      expect(find.text('1,25×'), findsOneWidget);
      await _done(tester);
    });
  });

  group('lecteur vidéo', () {
    final video = _teaching('t-3', kind: 'VIDEO', n: 3);

    for (final size in const [Size(375, 812), Size(393, 852), Size(852, 393)]) {
      testWidgets('commandes sur l’image et actions sous la vidéo à 1,6× (${size.width.toInt()}×${size.height.toInt()})', (tester) async {
        final c = _readyController();
        await _pump(tester, const VideoScreen(),
            episodes: episodes, session: VideoSession(teaching: video, controller: c), size: size);
        // Barre du haut, centre et bas de l'image
        for (final label in ['Réduire le lecteur', 'Réglages', 'Reculer de 15 secondes', 'Avancer de 15 secondes', 'Plein écran', 'Épisode précédent']) {
          expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
        }
        expect(find.bySemanticsLabel('Lecture'), findsOneWidget);
        expect(find.textContaining('12:05 / 1:08:20', findRichText: true), findsOneWidget);
        // Sous la vidéo : ministère, pilules d'actions, épisodes de la série
        await _see(tester, find.text('Voir le ministère'));
        for (final label in ['Semer', 'Partager', 'Audio seul', 'File d’attente', 'Minuteur']) {
          await _see(tester, find.text(label), reason: label);
        }
        await _see(tester, find.text('Épisodes de la série'));
        await _see(tester, find.text('Lecture auto'));
        await _see(tester, find.text('Voir la série'));
        await _done(tester);
      });
    }

    testWidgets('commandes masquées après 3 s de lecture, réaffichées d’une touche', (tester) async {
      final c = _readyController();
      c.value = c.value.copyWith(isPlaying: true);
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c));
      Finder overlayOpacity() => find.ancestor(of: find.bySemanticsLabel('Réglages'), matching: find.byType(AnimatedOpacity));
      expect(tester.widget<AnimatedOpacity>(overlayOpacity().first).opacity, 1);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<AnimatedOpacity>(overlayOpacity().first).opacity, 0);
      // Une touche sur l'image (après le délai de la double-touche) les réaffiche
      await tester.tapAt(tester.getCenter(find.byType(VideoControls)) + const Offset(-100, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<AnimatedOpacity>(overlayOpacity().first).opacity, 1);
      await _done(tester);
    });

    testWidgets('vitesse ≠ 1× : pastille sur l’image', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = _readyController();
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c));
      final container = ProviderScope.containerOf(tester.element(find.byType(VideoScreen)));
      container.read(playbackOptionsProvider.notifier).setSpeed(1.5);
      await tester.pump();
      expect(find.bySemanticsLabel('Vitesse de lecture : 1,5×'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('plein écran en paysage : mêmes commandes, titre, sans débordement à 1,6×', (tester) async {
      final c = _readyController();
      await _pump(
        tester,
        Scaffold(backgroundColor: Colors.black, body: VideoControls(controller: c, fullscreen: true)),
        episodes: episodes,
        session: VideoSession(teaching: video, controller: c),
        size: const Size(852, 393),
      );
      expect(find.bySemanticsLabel('Quitter le plein écran'), findsNWidgets(2));
      expect(find.bySemanticsLabel('Réglages'), findsOneWidget);
      expect(find.text(_longTitle), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.fullscreen_exit), findsOneWidget);
      await _done(tester);
    });

    testWidgets('double-touche à gauche : vague « −15 s »', (tester) async {
      final c = _readyController();
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c));
      final at = tester.getTopLeft(find.byType(VideoControls)) + const Offset(30, 60);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('−15 s'), findsOneWidget);
      await _done(tester);
    });
  });
}
