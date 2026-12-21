import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/player_screen.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart' show Cover, DurationBadge;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';

// Disposition des lecteurs audio et vidéo : pages fixes (seule la liste des épisodes défile),
// sans débordement sur petit et grand écran, texte 1× et 1,6×, clair et sombre ;
// fermeture de la lecture (lecteurs et mini-lecteurs), annulation, glisser pour fermer.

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

/// Lecteur audio factice : un état fixe, aucune lecture réelle ; garde la trace des appels.
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  _FakePlayer(this.initial);
  final NowPlaying initial;
  int stops = 0;
  ({Teaching t, Duration? at})? lastPlay;
  @override
  NowPlaying build() => initial;
  @override
  Duration get position => state.position;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}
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

/// Séance vidéo factice.
class _FakeVideo extends Notifier<VideoSession> implements VideoController {
  _FakeVideo(this.initial);
  final VideoSession initial;
  int closes = 0;
  @override
  VideoSession build() => initial;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}
  @override
  Future<void> close() async {
    closes++;
    state = const VideoSession();
  }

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

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget home, {
  required List<Teaching> episodes,
  NowPlaying? now,
  VideoSession? session,
  Size size = const Size(375, 812),
  double scale = AppTextScale.max,
  Brightness brightness = Brightness.dark,
  CommentsRepository? comments,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...impactOverrides(),
    playerProvider.overrideWith(() => _FakePlayer(now ?? const NowPlaying())),
    videoProvider.overrideWith(() => _FakeVideo(session ?? const VideoSession())),
    seriesProvider.overrideWith((ref, id) async => SeriesDetail(series: _series, org: _org, teachings: episodes)),
    commentsRepositoryProvider.overrideWithValue(comments ?? FakeComments(page: sampleComments())),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  await tester.pump();
  await tester.pump();
  return container;
}

/// Démonte l'arbre (arrête les minuteries) après avoir vérifié l'absence de débordement.
Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 6));
}

/// [f] est affiché en entier dans l'écran (sans défiler).
void _onScreen(WidgetTester tester, Finder f, {String? reason}) {
  expect(f, findsWidgets, reason: reason);
  final r = tester.getRect(f.first);
  final screen = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  expect(screen.inflate(0.5).contains(r.topLeft) && screen.inflate(0.5).contains(r.bottomRight), isTrue, reason: '${reason ?? f} hors de l’écran : $r');
}

/// « Faire un don » est visible sans défiler : hors de la rangée de pilules qui défile horizontalement,
/// bleu, avec une zone de touche de 44 pt.
void _semerPinned(WidgetTester tester) {
  final seed = find.byKey(const ValueKey('seed-button'));
  expect(seed, findsOneWidget);
  // Hors de tout défilement horizontal (la zone d'informations peut défiler verticalement)
  final horizontal = find.ancestor(of: seed, matching: find.byType(Scrollable)).evaluate().map((e) => (e.widget as Scrollable).axisDirection);
  expect(horizontal.where((d) => d == AxisDirection.left || d == AxisDirection.right), isEmpty);
  expect(find.descendant(of: seed, matching: find.text('Faire un don')).evaluate().isNotEmpty || tester.getSize(seed).width < 60, isTrue);
  expect(tester.getSize(seed).height, greaterThanOrEqualTo(44));
}

/// Défilements verticaux de la page qui ont effectivement de quoi défiler (la zone d'informations
/// du lecteur vidéo ne défile que si elle dépasse sa place).
Iterable<ScrollableState> _verticalScrollables(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .where((s) => s.widget.axisDirection == AxisDirection.down || s.widget.axisDirection == AxisDirection.up)
    .where((s) => s.position.maxScrollExtent > 0 || find.ancestor(of: find.byWidget(s.widget), matching: find.byKey(const PageStorageKey('video-info'))).evaluate().isEmpty);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final episodes = [
    _teaching('t-1', n: 1),
    _teaching('t-2', n: 2),
    _teaching('t-3', kind: 'VIDEO', n: 3),
  ];
  final manyEpisodes = [for (var i = 1; i <= 24; i++) _teaching('e-$i', kind: 'VIDEO', n: i)];

  const sizes = [Size(375, 667), Size(393, 852)];
  const scales = [1.0, AppTextScale.max];

  group('lecteur audio', () {
    NowPlaying playing(Teaching t) => NowPlaying(
          teaching: t,
          playing: true,
          position: const Duration(minutes: 12),
          duration: const Duration(minutes: 68),
        );

    for (final brightness in Brightness.values) {
      for (final size in sizes) {
        for (final scale in scales) {
          testWidgets('page fixe, tout visible (${size.width.toInt()}×${size.height.toInt()}, $scale×, ${brightness.name})', (tester) async {
            await _pump(tester, const PlayerScreen(),
                episodes: episodes, now: playing(episodes[1]), size: size, scale: scale, brightness: brightness);
            // Aucune zone de défilement : la page tient à l'écran
            expect(find.byType(Scrollable), findsNothing);
            for (final f in [
              find.byIcon(CupertinoIcons.backward_end_fill),
              find.byIcon(CupertinoIcons.forward_end_fill),
              find.text('1×'),
              find.text('Vitesse'),
              find.text('Minuteur'),
              find.text('Boucle'),
              find.text('À suivre'),
              find.text('Plus'),
              find.text('Faire un don'),
              find.byKey(const ValueKey('comments-button')),
              find.bySemanticsLabel('Fermer la lecture'),
              find.bySemanticsLabel('Réduire le lecteur'),
              find.bySemanticsLabel('J’aime'),
            ]) {
              _onScreen(tester, f, reason: '$f');
            }
            await _done(tester);
          });
        }
      }
    }

    testWidgets('commandes aux proportions d’Apple Podcasts : lecture 64 pt, sauts 30 pt, épisodes 24 pt, cibles ≥ 44 pt', (tester) async {
      await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), size: const Size(393, 852), scale: 1);
      final play = find.ancestor(of: find.byIcon(CupertinoIcons.pause_fill), matching: find.byType(Container)).first;
      expect(tester.getSize(play), const Size(64, 64));
      expect(tester.widget<Icon>(find.byIcon(CupertinoIcons.pause_fill)).size, 28);
      expect(tester.widget<Icon>(find.byIcon(CupertinoIcons.backward_end_fill)).size, 24);
      expect(tester.widget<Icon>(find.byIcon(CupertinoIcons.forward_end_fill)).size, 24);
      for (final label in ['Reculer de 15 secondes', 'Avancer de 15 secondes']) {
        final icon = find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == label);
        expect(tester.widget<Icon>(icon).size, 30, reason: label);
        final target = tester.getSize(find.ancestor(of: icon, matching: find.byType(CupertinoButton)).first);
        expect(target.width >= 44 && target.height >= 44, isTrue, reason: '$label : $target');
      }
      for (final icon in [CupertinoIcons.backward_end_fill, CupertinoIcons.forward_end_fill]) {
        final target = tester.getSize(find.ancestor(of: find.byIcon(icon), matching: find.byType(CupertinoButton)).first);
        expect(target.width >= 44 && target.height >= 44, isTrue);
      }
      await _done(tester);
    });

    for (final brightness in Brightness.values) {
      testWidgets('ombre de la pochette : ${brightness == Brightness.dark ? 'aucune en sombre' : 'légère en clair'}', (tester) async {
        await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), size: const Size(393, 852), scale: 1, brightness: brightness);
        final frame = find.ancestor(of: find.byType(Cover), matching: find.byType(DecoratedBox)).first;
        final shadows = ((tester.widget<DecoratedBox>(frame).decoration) as ShapeDecoration).shadows ?? const <BoxShadow>[];
        if (brightness == Brightness.dark) {
          expect(shadows, isEmpty);
        } else {
          expect(shadows, isNotEmpty);
          expect(shadows.every((s) => s.blurRadius <= 16), isTrue);
        }
        await _done(tester);
      });
    }

    testWidgets('commentaires absents du serveur : bouton masqué, « Faire un don » toujours visible', (tester) async {
      await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), comments: FakeComments(), size: const Size(375, 667));
      expect(find.byKey(const ValueKey('comments-button')), findsNothing);
      _onScreen(tester, find.text('Faire un don'));
      await _done(tester);
    });

    testWidgets('bouton « Commentaires » : nombre affiché, ouvre la feuille', (tester) async {
      await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), scale: 1);
      expect(find.descendant(of: find.byKey(const ValueKey('comments-button')), matching: find.text('12')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comments-button')));
      await tester.pumpAndSettle();
      expect(find.text('Koffi A.'), findsOneWidget);
      expect(find.text('Pasteur'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('boucle et vitesse actives : état bleu sur le lecteur', (tester) async {
      final container = await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(_teaching('solo', series: false)));
      // Message hors série : pas de précédent / suivant
      expect(find.byIcon(CupertinoIcons.backward_end_fill, skipOffstage: false), findsNothing);
      await tester.tap(find.text('Boucle'));
      await tester.pump();
      expect(container.read(playbackOptionsProvider).repeatOne, isTrue);
      container.read(playbackOptionsProvider.notifier).setSpeed(1.25);
      await tester.pump();
      expect(find.text('1,25×'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('« Fermer » arrête la lecture ; « Annuler » la reprend au même endroit', (tester) async {
      final container = await _pump(tester, const PlayerScreen(), episodes: episodes, now: playing(episodes[1]), scale: 1);
      final player = container.read(playerProvider.notifier) as _FakePlayer;
      await tester.tap(find.bySemanticsLabel('Fermer la lecture'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(player.stops, 1);
      expect(container.read(playerProvider).teaching, isNull);
      // Bannière en haut : « Lecture arrêtée · Annuler »
      expect(find.text('Lecture arrêtée'), findsOneWidget);
      expect(tester.getRect(find.text('Lecture arrêtée')).top, lessThan(200));
      await tester.tap(find.text('Annuler'));
      await tester.pump();
      expect(player.lastPlay?.t.id, episodes[1].id);
      expect(player.lastPlay?.at, const Duration(minutes: 12));
      await tester.pump(const Duration(seconds: 1));
      await _done(tester);
    });
  });

  group('lecteur vidéo', () {
    final video = _teaching('t-3', kind: 'VIDEO', n: 3);

    for (final brightness in Brightness.values) {
      for (final size in sizes) {
        for (final scale in scales) {
          testWidgets('page fixe, seule la liste des épisodes défile (${size.width.toInt()}×${size.height.toInt()}, $scale×, ${brightness.name})',
              (tester) async {
            final c = _readyController();
            await _pump(tester, const VideoScreen(),
                episodes: episodes, session: VideoSession(teaching: video, controller: c), size: size, scale: scale, brightness: brightness);
            // Barre du haut, centre et bas de l'image
            for (final label in ['Réduire le lecteur', 'Réglages', 'Fermer la lecture', 'Reculer de 15 secondes', 'Avancer de 15 secondes', 'Plein écran', 'Épisode précédent']) {
              expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
            }
            expect(find.bySemanticsLabel('Lecture'), findsOneWidget);
            expect(find.textContaining('12:05 / 1:08:20', findRichText: true), findsOneWidget);
            // Le seul défilement vertical est la liste des épisodes ; les informations défilent dans
            // leur zone seulement quand elles ne tiennent pas (petit écran et très grand texte),
            // sans jamais être réduites
            final info = find.byKey(const PageStorageKey('video-info'));
            bool inInfo(ScrollableState s) => find.ancestor(of: find.byWidget(s.widget), matching: info).evaluate().isNotEmpty;
            final vertical = _verticalScrollables(tester).toList();
            expect(vertical.where((s) => !inInfo(s)), hasLength(1));
            if (vertical.any(inInfo)) expect(size.height < 700 && scale > 1, isTrue, reason: 'les informations débordent');
            final title = tester.renderObject(find.descendant(of: info, matching: find.text(video.title)));
            final upNext = tester.renderObject(find.text('À suivre'));
            expect(title.getTransformTo(null).getMaxScaleOnAxis(), closeTo(upNext.getTransformTo(null).getMaxScaleOnAxis(), 0.001));
            if (vertical.any(inInfo)) {
              await tester.scrollUntilVisible(find.byKey(const ValueKey('comments-preview')), 60, scrollable: find.descendant(of: info, matching: find.byType(Scrollable)).first);
              await tester.pumpAndSettle();
            }
            for (final f in [
              find.text('À suivre'),
              find.text('Lecture auto'),
              find.byKey(const ValueKey('pill-like')),
              find.text('Jean-Baptiste Kouassi-N’Guessan'),
              find.byKey(const ValueKey('seed-button')),
              find.byKey(const ValueKey('comments-preview')),
            ]) {
              _onScreen(tester, f, reason: '$f');
            }
            _semerPinned(tester);
            // Durées des vignettes « À suivre » : blanches sur fond sombre, en clair comme en sombre
            final badges = find.descendant(of: find.byType(DurationBadge), matching: find.byType(RichText));
            expect(badges, findsWidgets);
            for (final e in badges.evaluate()) {
              expect((e.renderObject! as RenderParagraph).text.style?.color, AppColors.onMedia);
            }
            await _done(tester);
          });
        }
      }
    }

    testWidgets('sans série : rien ne défile verticalement, description dans une feuille', (tester) async {
      final solo = _teaching('solo', kind: 'VIDEO', series: false);
      final c = _readyController();
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: solo, controller: c), size: const Size(375, 667));
      expect(_verticalScrollables(tester), isEmpty);
      // La rangée de pilules défile horizontalement jusqu'à « Description »
      await tester.scrollUntilVisible(find.byKey(const ValueKey('pill-description')), 80, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('pill-description')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Une prédication sur la grâce'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('la liste des épisodes défile quand la série est longue', (tester) async {
      final current = manyEpisodes.first;
      final c = _readyController();
      await _pump(tester, const VideoScreen(),
          episodes: manyEpisodes, session: VideoSession(teaching: current, controller: c), size: const Size(375, 667), scale: 1);
      final list = find.byKey(const PageStorageKey('video-episodes'));
      expect(list, findsOneWidget);
      final titleTop = tester.getRect(find.text('Lecture auto')).top;
      final scrollable = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first);
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));
      // L'en-tête de la liste ne bouge pas
      expect(tester.getRect(find.text('Lecture auto')).top, titleTop);
      await _done(tester);
    });

    testWidgets('« Faire un don » épinglé : visible sans défiler la rangée de pilules (paysage compris)', (tester) async {
      for (final size in [const Size(375, 667), const Size(852, 393)]) {
        final c = _readyController();
        await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c), size: size);
        _onScreen(tester, find.byKey(const ValueKey('seed-button')), reason: 'Semer $size');
        _semerPinned(tester);
        // Plus de pilule « Semer » dans la rangée qui défile
        final pills = find.byType(SingleChildScrollView);
        expect(find.descendant(of: pills, matching: find.text('Faire un don')), findsNothing);
        await _done(tester);
      }
    });

    testWidgets('commentaires absents du serveur (404) : ligne masquée, page inchangée', (tester) async {
      final c = _readyController();
      await _pump(tester, const VideoScreen(),
          episodes: episodes, session: VideoSession(teaching: video, controller: c), comments: FakeComments(), size: const Size(375, 667));
      expect(find.byKey(const ValueKey('comments-preview')), findsNothing);
      _onScreen(tester, find.byKey(const ValueKey('seed-button')));
      await _done(tester);
    });

    testWidgets('ligne « Commentaires · 12 » : aperçu du premier commentaire, ouvre la feuille', (tester) async {
      final c = _readyController();
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c), scale: 1);
      expect(find.text('Merci à tous pour vos messages. Rendez-vous dimanche pour la suite de la série !'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('comments-preview')));
      await tester.pumpAndSettle();
      expect(find.text('Top'), findsOneWidget);
      expect(find.text('Récents'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('« Fermer » sur l’image arrête la vidéo', (tester) async {
      final c = _readyController();
      final container = await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c), scale: 1);
      final fake = container.read(videoProvider.notifier) as _FakeVideo;
      await tester.tap(find.bySemanticsLabel('Fermer la lecture'));
      await tester.pump();
      expect(fake.closes, 1);
      expect(container.read(videoProvider).active, isFalse);
      await tester.pump(const Duration(seconds: 6));
      await _done(tester);
    });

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
      final c = _readyController();
      final container = await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c));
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

    testWidgets('paysage (hors plein écran) : sans débordement à 1,6×', (tester) async {
      final c = _readyController();
      await _pump(tester, const VideoScreen(), episodes: episodes, session: VideoSession(teaching: video, controller: c), size: const Size(852, 393));
      expect(find.bySemanticsLabel('Plein écran'), findsOneWidget);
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

  group('mini-lecteur', () {
    final t = _teaching('m-1', series: false);
    NowPlaying playing() => NowPlaying(teaching: t, playing: true, position: const Duration(minutes: 7), duration: const Duration(minutes: 68));

    Widget host() => Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(padding: const EdgeInsets.all(8), child: Consumer(builder: (_, ref, _) => const MiniPlayer())),
          ),
        );

    testWidgets('la croix arrête la lecture et masque le mini-lecteur ; « Annuler » la rétablit', (tester) async {
      final container = await _pump(tester, host(), episodes: episodes, now: playing(), scale: 1);
      final player = container.read(playerProvider.notifier) as _FakePlayer;
      expect(find.text(_longTitle), findsOneWidget);
      // Cible de 44 pt au moins
      final close = find.bySemanticsLabel('Fermer la lecture');
      expect(tester.getSize(find.ancestor(of: close, matching: find.byType(CupertinoButton)).first).height, greaterThanOrEqualTo(44));
      await tester.tap(close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(player.stops, 1);
      expect(find.text(_longTitle), findsNothing);
      await tester.tap(find.text('Annuler'));
      await tester.pump();
      expect(player.lastPlay?.at, const Duration(minutes: 7));
      expect(find.text(_longTitle), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await _done(tester);
    });

    testWidgets('glisser sur le côté ferme la lecture', (tester) async {
      final container = await _pump(tester, host(), episodes: episodes, now: playing(), scale: 1);
      final player = container.read(playerProvider.notifier) as _FakePlayer;
      await tester.drag(find.text(_longTitle), const Offset(-400, 0));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(player.stops, 1);
      await tester.pump(const Duration(seconds: 6));
      await _done(tester);
    });

    testWidgets('glisser vers le bas ferme la lecture', (tester) async {
      final container = await _pump(tester, host(), episodes: episodes, now: playing(), scale: 1);
      final player = container.read(playerProvider.notifier) as _FakePlayer;
      await tester.fling(find.text(_longTitle), const Offset(0, 120), 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(player.stops, 1);
      await tester.pump(const Duration(seconds: 6));
      await _done(tester);
    });
  });
}
