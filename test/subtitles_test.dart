import 'dart:io';

import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/core/player/subtitles.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/subtitles_ui.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Sous-titres automatiques : parseur VTT, langue par défaut, menu, transcription, hors ligne.

const _vtt = '''WEBVTT

NOTE un commentaire

1
00:00:01.000 --> 00:00:03.500 align:start position:0%
<c.yellow>Bonjour</c> à tous &amp; bienvenue

00:00:04,000 --> 00:00:06,000
Deuxième ligne
sur deux lignes

00:01:00.000 --> 00:01:02.000
Après une minute

00:00:09.000 --> 00:00:08.000
À l'envers : ignorée

00:01:10.000 --> 00:01:12.000
<b></b>
''';

final _org = OrgSummary(id: 'o', name: 'Église', slug: 'e', acronym: 'E', followerCount: 1);
final _preacher = Person(id: 'p', name: 'Jean');

Teaching _teaching({String? language, List<SubtitleTrack> subtitles = const []}) => Teaching(
      id: 't-1',
      title: 'Message',
      bibleReferences: const [],
      preacher: _preacher,
      branchId: 'b',
      branchName: 'B',
      org: _org,
      language: language,
      subtitles: subtitles,
    );

const _fr = SubtitleTrack(language: 'fr', label: 'Français', translated: true, url: '/api/v1/teachings/t-1/subtitles/fr.vtt');
const _en = SubtitleTrack(language: 'en', label: 'English', url: '/api/v1/teachings/t-1/subtitles/en.vtt');

Future<ProviderContainer> _container({Map<String, Object> prefs = const {}, List<Override> overrides = const []}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(await SharedPreferences.getInstance()), ...overrides]);
  addTearDown(c.dispose);
  return c;
}

Widget _app(ProviderContainer c, Widget child) => UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark),
        home: Scaffold(body: child),
      ),
    );

void main() {
  group('parseur WebVTT', () {
    final cues = parseWebVtt(_vtt);

    test('ignore en-tête, notes, identifiants, réglages, balises et lignes invalides', () {
      expect(cues.map((c) => c.text), ['Bonjour à tous & bienvenue', 'Deuxième ligne\nsur deux lignes', 'Après une minute']);
      expect(cues[0].start, const Duration(seconds: 1));
      expect(cues[0].end, const Duration(seconds: 3, milliseconds: 500));
      expect(cues[1].start, const Duration(seconds: 4)); // virgule décimale tolérée
      expect(cues[2].start, const Duration(minutes: 1));
    });

    test('heures, CRLF et BOM', () {
      final c = parseWebVtt('\uFEFFWEBVTT\r\n\r\n01:02:03.004 --> 01:02:04.000\r\nOk\r\n');
      expect(c.single.start, const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 4));
      expect(c.single.text, 'Ok');
    });

    test('fichier vide ou sans ligne : liste vide', () {
      expect(parseWebVtt(''), isEmpty);
      expect(parseWebVtt('WEBVTT\n'), isEmpty);
    });

    test('ligne active (fin exclue) et ligne courante pendant les silences', () {
      expect(activeCueIndex(cues, Duration.zero), -1);
      expect(activeCueIndex(cues, const Duration(seconds: 1)), 0);
      expect(activeCueIndex(cues, const Duration(seconds: 3, milliseconds: 500)), -1);
      expect(activeCueIndex(cues, const Duration(seconds: 5)), 1);
      expect(currentCueIndex(cues, const Duration(seconds: 3, milliseconds: 700)), 0);
      expect(currentCueIndex(cues, Duration.zero), -1);
    });
  });

  group('langue par défaut', () {
    String? resolve({String? choice, String? lang, String app = 'fr', List<SubtitleTrack> tracks = const [_fr, _en]}) =>
        resolveSubtitleLanguage(choice: choice, teachingLanguage: lang, appLanguage: app, tracks: tracks);

    test('message dans une autre langue que l\'app, piste existante : activés dans la langue de l\'app', () {
      expect(resolve(lang: 'en'), 'fr');
      expect(resolve(lang: 'fr', app: 'en'), 'en');
    });
    test('même langue, langue inconnue ou piste absente : désactivés', () {
      expect(resolve(lang: 'fr'), isNull);
      expect(resolve(lang: null), isNull);
      expect(resolve(lang: 'en', tracks: const [_en]), isNull);
      expect(resolve(lang: 'en', tracks: const []), isNull);
    });
    test('le choix mémorisé l\'emporte', () {
      expect(resolve(choice: 'off', lang: 'en'), isNull);
      expect(resolve(choice: 'en', lang: 'fr'), 'en');
      expect(resolve(choice: 'de', lang: 'en'), 'fr'); // piste disparue : retour au défaut
    });
    test('transcription : sous-titres, sinon langue de l\'app, sinon première piste', () {
      expect(transcriptLanguage(resolved: 'en', appLanguage: 'fr', tracks: const [_fr, _en]), 'en');
      expect(transcriptLanguage(resolved: null, appLanguage: 'fr', tracks: const [_en, _fr]), 'fr');
      expect(transcriptLanguage(resolved: null, appLanguage: 'fr', tracks: const [_en]), 'en');
      expect(transcriptLanguage(resolved: null, appLanguage: 'fr', tracks: const []), isNull);
    });
  });

  test('contrat de l\'API : subtitles lus, absents = liste vide, URL relative à l\'hôte', () {
    final json = {
      'id': 't-1',
      'title': 'M',
      'subtitles': [
        {'language': 'FR', 'label': 'Français', 'auto': true, 'translated': true, 'url': '/api/v1/teachings/t-1/subtitles/fr.vtt'},
        {'language': 'en', 'url': ''},
      ],
    };
    final tracks = [for (final s in json['subtitles'] as List) SubtitleTrack.fromJson(Map<String, dynamic>.from(s as Map))];
    expect(tracks.first.language, 'fr');
    expect(tracks.first.translated, isTrue);
    expect(subtitleUrl(tracks.first.url), endsWith('/api/v1/teachings/t-1/subtitles/fr.vtt'));
    expect(subtitleUrl(tracks.first.url), startsWith('http'));
    expect(_teaching().subtitles, isEmpty);
    expect(_teaching(subtitles: const [_fr]).subtitleIn('fr'), _fr);
    expect(_teaching(subtitles: const [_fr]).subtitleIn('en'), isNull);
  });

  group('hors ligne', () {
    test('piste de la langue de l\'app téléchargée à côté du fichier, puis lue sans réseau', () async {
      final dir = await Directory.systemTemp.createTemp('subs');
      addTearDown(() => dir.delete(recursive: true));
      final media = '${dir.path}/t-1.m4a';
      await File(media).writeAsString('x');
      final fetched = <String>[];
      await downloadSubtitlesFor(_teaching(subtitles: const [_fr, _en]), media, 'fr', fetch: (url, path) async {
        fetched.add(url);
        await File(path).writeAsString(_vtt);
      });
      expect(fetched.length, 1);
      expect(fetched.single, endsWith('/subtitles/fr.vtt'));
      expect(File('${dir.path}/t-1.fr.vtt').existsSync(), isTrue);

      final c = await _container(overrides: [
        // Aucun réseau : le chargeur échouerait
        subtitleFetcherProvider.overrideWithValue((_) async => throw const SocketException('hors ligne')),
        downloadsProvider.overrideWith(() => _FakeDownloads({'t-1': Download(id: 't-1', path: media, title: 'M', orgName: 'E', preacher: 'J', sizeBytes: 1)})),
      ]);
      final cues = await c.read(subtitleCuesProvider(SubtitleRequest('t-1', 'fr', _fr.url)).future);
      expect(cues.length, 3);

      await deleteSubtitleFiles(media);
      expect(File('${dir.path}/t-1.fr.vtt').existsSync(), isFalse);
    });

    test('pas de piste dans la langue de l\'app, ou échec : rien de téléchargé, pas d\'erreur', () async {
      var calls = 0;
      await downloadSubtitlesFor(_teaching(subtitles: const [_en]), '/x/t-1.m4a', 'fr', fetch: (_, _) async => calls++);
      expect(calls, 0);
      await downloadSubtitlesFor(_teaching(subtitles: const [_fr]), '/x/t-1.m4a', 'fr', fetch: (_, _) async => throw Exception('réseau'));
    });

    test('sans téléchargement : le VTT n\'est chargé que quand on le demande', () async {
      var loads = 0;
      final c = await _container(overrides: [
        subtitleFetcherProvider.overrideWithValue((_) async {
          loads++;
          return _vtt;
        }),
      ]);
      expect(loads, 0);
      final cues = await c.read(subtitleCuesProvider(SubtitleRequest('t-1', 'fr', _fr.url)).future);
      expect(loads, 1);
      expect(cues, isNotEmpty);
    });
  });

  group('interface', () {
    testWidgets('menu : Désactivés / Français (traduction automatique) / English, choix mémorisé', (tester) async {
      final t = _teaching(language: 'en', subtitles: const [_fr, _en]);
      final c = await _container();
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) {
        return CupertinoButton(onPressed: () => showSubtitlesSheet(context, ref, t), child: const Text('menu'));
      })));
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(find.text('Sous-titres'), findsOneWidget);
      expect(find.text('Désactivés'), findsOneWidget);
      expect(find.textContaining('traduction automatique'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      // Par défaut : langue de l'app (français) cochée
      expect(find.textContaining('✓ Français'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('subtitles-option-off')));
      await tester.pumpAndSettle();
      expect(c.read(subtitleChoiceProvider), 'off');
      expect(c.read(prefsProvider).getString('subtitles.choice'), 'off');
    });

    testWidgets('badge « Sous-titres FR · EN » ; rien sans piste', (tester) async {
      final c = await _container();
      await tester.pumpWidget(_app(c, Column(children: [
        SubtitlesBadge(teaching: _teaching(subtitles: const [_fr, _en])),
      ])));
      expect(find.text('Sous-titres FR · EN'), findsOneWidget);
      await tester.pumpWidget(_app(c, SubtitlesBadge(teaching: _teaching())));
      expect(find.byKey(const ValueKey('subtitles-badge')), findsNothing);
    });

    testWidgets('ligne de sous-titre sur l\'image : affichée à la bonne position, rien si désactivés', (tester) async {
      final c = await _container(overrides: [subtitleFetcherProvider.overrideWithValue((_) async => _vtt)]);
      final t = _teaching(language: 'en', subtitles: const [_fr, _en]);
      await tester.pumpWidget(_app(c, SubtitleOverlay(teaching: t, position: const Duration(seconds: 2))));
      await tester.pumpAndSettle();
      expect(find.text('Bonjour à tous & bienvenue'), findsOneWidget);
      await tester.pumpWidget(_app(c, SubtitleOverlay(teaching: t, position: const Duration(seconds: 3, milliseconds: 800))));
      await tester.pump();
      expect(find.byKey(const ValueKey('subtitle-line')), findsNothing);

      // Message dans la langue de l'app : désactivés par défaut, et aucun chargement
      var loads = 0;
      final c2 = await _container(overrides: [
        subtitleFetcherProvider.overrideWithValue((_) async {
          loads++;
          return _vtt;
        }),
      ]);
      await tester.pumpWidget(_app(c2, SubtitleOverlay(teaching: _teaching(language: 'fr', subtitles: const [_fr, _en]), position: const Duration(seconds: 2))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subtitle-line')), findsNothing);
      expect(loads, 0);
    });

    testWidgets('transcription : ligne en cours + 2 suivantes atténuées, suit la position', (tester) async {
      final c = await _container(overrides: [subtitleFetcherProvider.overrideWithValue((_) async => _vtt)]);
      final t = _teaching(language: 'en', subtitles: const [_fr, _en]);
      Widget panel(Duration p) => _app(c, TranscriptPanel(teaching: t, position: p, height: 300));
      await tester.pumpWidget(panel(const Duration(seconds: 1)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('transcript-current')), findsOneWidget);
      expect(find.text('Bonjour à tous & bienvenue'), findsOneWidget);
      expect(find.text('Après une minute'), findsOneWidget);
      await tester.pumpWidget(panel(const Duration(minutes: 1, seconds: 1)));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('transcript-current'))).data, 'Après une minute');
    });

    testWidgets('transcription indisponible : message doux', (tester) async {
      final c = await _container(overrides: [subtitleFetcherProvider.overrideWithValue((_) async => throw Exception('503'))]);
      final t = _teaching(language: 'en', subtitles: const [_fr]);
      await tester.pumpWidget(_app(c, TranscriptPanel(teaching: t, position: Duration.zero, height: 200)));
      await tester.pumpAndSettle();
      expect(find.textContaining('pas disponible'), findsOneWidget);
      // Riverpod retente en arrière-plan : on libère la piste avant la fin du test
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });
}

class _FakeDownloads extends DownloadsNotifier {
  _FakeDownloads(this.initial);
  final Map<String, Download> initial;
  @override
  Map<String, Download> build() => initial;
}
