import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/audio_language.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/subtitles.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/audio_language_ui.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Doublage humain : modèle, résolution de la version, sources HLS, menu « Langue audio », badge,
// sous-titres par défaut (comparés à la langue du son joué), hors ligne.

const _base = 'https://api.exemple.test/api/v1/hls/jeton';

Map<String, dynamic> _json(Map<String, dynamic> extra) => {
      'id': 't-1',
      'title': 'M',
      'preacher': {'id': 'p', 'name': 'Jean'},
      'branch': {'id': 'b', 'name': 'B', 'organization': {'id': 'o', 'name': 'Église'}},
      ...extra,
    };

final _org = OrgSummary(id: 'o', name: 'Église', slug: 'e', acronym: 'E', followerCount: 1);
final _preacher = Person(id: 'p', name: 'Jean');

const _fr = AudioTrack(language: 'fr', hlsUrl: '$_base/video/master.m3u8', audioHlsUrl: '$_base/audio/master.m3u8');
const _enDub = AudioTrack(language: 'en', original: false, dubbed: true, hlsUrl: '$_base/en/video/master.m3u8', audioHlsUrl: '$_base/en/audio/master.m3u8');

Teaching _teaching({String? language = 'fr', List<AudioTrack>? tracks, List<SubtitleTrack> subtitles = const [], bool withLinks = true}) => Teaching(
      id: 't-1',
      title: 'Message',
      bibleReferences: const [],
      preacher: _preacher,
      branchId: 'b',
      branchName: 'B',
      org: _org,
      language: language,
      mediaKind: 'VIDEO',
      hlsUrl: withLinks ? '$_base/video/master.m3u8' : null,
      audioHlsUrl: withLinks ? '$_base/audio/master.m3u8' : null,
      streamUrl: withLinks ? 'https://exemple.test/a.m4a' : null,
      videoUrl: withLinks ? 'https://exemple.test/v.mp4' : null,
      subtitles: subtitles,
      audioTracks: tracks,
    );

Future<ProviderContainer> _container({Map<String, Object> prefs = const {}, List<Override> overrides = const []}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(await SharedPreferences.getInstance()), ...overrides]);
  addTearDown(c.dispose);
  return c;
}

Widget _app(ProviderContainer c, Widget child, {Locale locale = const Locale('fr')}) => UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark),
        home: Scaffold(body: child),
      ),
    );

void main() {
  group('modèle', () {
    test('audioTracks absent du JSON : seulement l’original, construit à partir des liens existants', () {
      final t = Teaching.fromJson(_json({
        'language': 'fr',
        'hlsUrl': '$_base/video/master.m3u8',
        'audioHlsUrl': '$_base/audio/master.m3u8',
      }));
      expect(t.audioTracks.length, 1);
      expect(t.audioTracks.single.original, isTrue);
      expect(t.audioTracks.single.language, 'fr');
      expect(t.audioTracks.single.hlsUrl, t.hlsUrl);
      expect(t.dubbedTracks, isEmpty);
      // Message sans média lisible : aucune version
      expect(Teaching.fromJson(_json({})).audioTracks, isEmpty);
    });

    test('contrat de l’API : original puis version doublée', () {
      final t = Teaching.fromJson(_json({
        'language': 'fr',
        'hlsUrl': '$_base/video/master.m3u8',
        'audioTracks': [
          {'language': 'fr', 'label': 'Français', 'original': true, 'dubbed': false, 'hlsUrl': '$_base/video/master.m3u8', 'audioHlsUrl': '$_base/audio/master.m3u8'},
          {'language': 'en', 'label': 'English', 'original': false, 'dubbed': true, 'hlsUrl': '$_base/en/video/master.m3u8', 'audioHlsUrl': '$_base/en/audio/master.m3u8'},
        ],
      }));
      expect(t.audioTracks.map((a) => (a.language, a.dubbed)), [('fr', false), ('en', true)]);
      expect(t.dubbedTracks.single.language, 'en');
      expect(t.ranked(3).audioTracks.length, 2); // les classements gardent les versions
    });

    test('doublage automatique : « automatic » lu, gardé avec un téléchargement', () {
      final t = Teaching.fromJson(_json({
        'language': 'fr',
        'hlsUrl': '$_base/video/master.m3u8',
        'audioTracks': [
          {'language': 'fr', 'original': true, 'dubbed': false, 'automatic': false, 'hlsUrl': '$_base/video/master.m3u8'},
          {'language': 'en', 'original': false, 'dubbed': true, 'automatic': true, 'hlsUrl': '$_base/en/video/master.m3u8'},
        ],
      }));
      expect(t.audioTracks.map((a) => a.automatic), [false, true]);
      final kept = AudioTrack.fromJson(t.audioTracks[1].toJson());
      expect(kept.automatic, isTrue);
      // Une API plus ancienne n'envoie pas le champ : voix enregistrée
      expect(AudioTrack.fromJson(const {'language': 'en', 'dubbed': true}).automatic, isFalse);
    });
  });

  group('résolution', () {
    final t = _teaching(tracks: const [_fr, _enDub]);
    test('doublée dans la langue préférée si elle existe, sinon l’original', () {
      expect(resolveAudioTrack(t, 'en')?.dubbed, isTrue);
      expect(resolveAudioTrack(t, 'fr')?.original, isTrue);
      expect(resolveAudioTrack(t, 'de')?.original, isTrue);
      expect(resolveAudioTrack(t, null)?.original, isTrue);
      expect(resolveAudioTrack(_teaching(tracks: const []), 'en'), isNull);
      // Version doublée sans lien : ignorée
      expect(resolveAudioTrack(_teaching(tracks: const [_fr, AudioTrack(language: 'en', original: false, dubbed: true)]), 'en')?.original, isTrue);
    });

    test('langue du son joué', () {
      expect(playedAudioLanguage(t, 'en'), 'en');
      expect(playedAudioLanguage(t, 'fr'), 'fr');
      expect(playedAudioLanguage(_teaching(language: 'en'), 'fr'), 'en'); // un seul son : celui du message
    });

    test('préférence : par défaut la langue de l’app, choix mémorisé ensuite', () async {
      final c = await _container();
      expect(c.read(audioLanguageProvider), 'fr');
      c.read(audioLanguageChoiceProvider.notifier).set('en');
      expect(c.read(audioLanguageProvider), 'en');
      expect(c.read(prefsProvider).getString('audio.language'), 'en');
      final c2 = await _container(prefs: {'audio.language': 'en'});
      expect(c2.read(audioLanguageProvider), 'en');
    });

    test('sources : la version doublée a son master (vidéo, audio seul), sans repli sur les fichiers d’origine', () async {
      final video = await resolvePlaybackSources(t, video: true, mode: DataMode.auto, network: NetworkKind.wifi, audioLanguage: 'en');
      expect(video.map((s) => s.uri.toString()), ['$_base/en/video/master.m3u8']);
      final audio = await resolvePlaybackSources(t, video: false, mode: DataMode.auto, network: NetworkKind.wifi, audioLanguage: 'en');
      expect(audio.map((s) => s.uri.toString()), ['$_base/en/audio/master.m3u8']);
      // Original : liens et fichiers d'avant
      final orig = await resolvePlaybackSources(t, video: true, mode: DataMode.auto, network: NetworkKind.wifi, audioLanguage: 'fr');
      expect(orig.map((s) => s.label), ['hls-master', 'file']);
      expect(orig.first.uri.toString(), '$_base/video/master.m3u8');
      final none = await resolvePlaybackSources(t, video: true, mode: DataMode.auto, network: NetworkKind.wifi);
      expect(none.first.uri.toString(), '$_base/video/master.m3u8');
    });

    test('mode Économie : la variante de la version doublée (même forme de master)', () async {
      final t2 = _teaching(tracks: const [_fr, _enDub]).ranked(1);
      final s = await resolvePlaybackSources(t2, video: false, mode: DataMode.saver, network: NetworkKind.wifi, audioLanguage: 'en', fetchMaster: (m) async {
        expect(m.toString(), '$_base/en/audio/master.m3u8');
        return '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=52000\nlight.m3u8\n#EXT-X-STREAM-INF:BANDWIDTH=70000\nstandard.m3u8\n';
      });
      expect(s.single.uri.toString(), '$_base/en/audio/light.m3u8');
    });
  });

  group('téléchargement', () {
    test('la version téléchargée note sa langue et les versions du message', () {
      final d = Download(id: 't-1', path: '/x/t-1.m4a', title: 'M', orgName: 'E', preacher: 'J', sizeBytes: 1, language: 'en', audioTracks: const [_fr, _enDub]);
      final back = Download.fromJson(d.toJson());
      expect(back.language, 'en');
      expect(back.audioTracks.map((a) => a.language), ['fr', 'en']);
      expect(back.audioTracks.last.dubbed, isTrue);
      // Ancien téléchargement : sans langue
      final old = Download.fromJson({'id': 't', 'path': '/x', 'title': 'M', 'orgName': 'E', 'preacher': 'J', 'sizeBytes': 1});
      expect(old.language, isNull);
      expect(old.audioTracks, isEmpty);
    });
  });

  group('interface', () {
    testWidgets('menu « Langue audio » : « Français (original) » / « English (doublé) », choix mémorisé', (tester) async {
      final t = _teaching(tracks: const [_fr, _enDub]);
      final c = await _container();
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) {
        expect(hasAudioChoice(ref, t), isTrue);
        return CupertinoButton(onPressed: () => showAudioLanguageSheet(context, ref, t), child: const Text('menu'));
      })));
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(find.text('Langue audio'), findsOneWidget);
      expect(find.text('✓ Français (original)'), findsOneWidget); // langue de l'app
      expect(find.text('English (doublé)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('audio-language-option-en')));
      await tester.pumpAndSettle();
      expect(c.read(audioLanguageChoiceProvider), 'en');
      expect(c.read(prefsProvider).getString('audio.language'), 'en');
    });

    testWidgets('menu en anglais : libellés traduits', (tester) async {
      AppLanguage.debugReset('en');
      addTearDown(AppLanguage.debugReset);
      final t = _teaching(language: 'en', tracks: const [
        AudioTrack(language: 'en', hlsUrl: 'x'),
        AudioTrack(language: 'fr', original: false, dubbed: true, hlsUrl: 'y'),
      ]);
      final c = await _container(prefs: {'audio.language': 'fr'});
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) => CupertinoButton(onPressed: () => showAudioLanguageSheet(context, ref, t), child: const Text('menu'))),
          locale: const Locale('en')));
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(find.text('Audio language'), findsOneWidget);
      expect(find.text('English (original)'), findsOneWidget);
      expect(find.text('✓ Français (dubbed)'), findsOneWidget);
    });

    testWidgets('doublage automatique : mention dans le menu et sur le badge', (tester) async {
      const enAuto = AudioTrack(language: 'en', original: false, dubbed: true, automatic: true, hlsUrl: 'x');
      final t = _teaching(tracks: const [_fr, enAuto]);
      final c = await _container();
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) {
        return CupertinoButton(onPressed: () => showAudioLanguageSheet(context, ref, t), child: const Text('menu'));
      })));
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
      expect(find.text('English (doublage automatique)'), findsOneWidget);
      expect(find.textContaining('voix de synthèse'), findsOneWidget);
      await tester.pumpWidget(_app(c, DubbedBadge(teaching: t)));
      expect(find.text('Doublage automatique EN'), findsOneWidget);
    });

    testWidgets('moins de deux versions : pas de menu', (tester) async {
      final c = await _container();
      late bool one, none, legacy;
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) {
        one = hasAudioChoice(ref, _teaching(tracks: const [_fr]));
        none = hasAudioChoice(ref, _teaching(tracks: const []));
        legacy = hasAudioChoice(ref, _teaching()); // API sans audioTracks
        return const SizedBox();
      })));
      expect([one, none, legacy], [false, false, false]);
    });

    testWidgets('badge « Doublé EN » ; rien sans doublage', (tester) async {
      final c = await _container();
      await tester.pumpWidget(_app(c, DubbedBadge(teaching: _teaching(tracks: const [_fr, _enDub]))));
      expect(find.text('Doublé EN'), findsOneWidget);
      await tester.pumpWidget(_app(c, DubbedBadge(teaching: _teaching(language: 'en', tracks: const [
        AudioTrack(language: 'en'),
        AudioTrack(language: 'fr', original: false, dubbed: true, hlsUrl: 'y'),
      ]))));
      expect(find.text('Doublé FR'), findsOneWidget);
      await tester.pumpWidget(_app(c, DubbedBadge(teaching: _teaching())));
      expect(find.byKey(const ValueKey('dubbed-badge')), findsNothing);
    });

    testWidgets('hors ligne, message téléchargé en français : changer de langue sans réseau explique pourquoi, rien ne change', (tester) async {
      final t = _teaching(tracks: const [_fr, _enDub]);
      final local = Download(id: 't-1', path: '/x/t-1.m4a', title: 'M', orgName: 'E', preacher: 'J', sizeBytes: 1, language: 'fr', audioTracks: const [_fr, _enDub]);
      final c = await _container(overrides: [
        downloadsProvider.overrideWith(() => _FakeDownloads({'t-1': local})),
        networkKindProvider.overrideWith(_Offline.new),
      ]);
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) => CupertinoButton(onPressed: () => chooseAudioLanguage(context, ref, t, 'en'), child: const Text('go')))));
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('téléchargé en Français'), findsOneWidget);
      expect(c.read(audioLanguageChoiceProvider), isNull);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('avec réseau : le choix est pris en compte', (tester) async {
      final t = _teaching(tracks: const [_fr, _enDub]);
      final local = Download(id: 't-1', path: '/x/t-1.m4a', title: 'M', orgName: 'E', preacher: 'J', sizeBytes: 1, language: 'fr');
      final c = await _container(overrides: [
        downloadsProvider.overrideWith(() => _FakeDownloads({'t-1': local})),
        networkKindProvider.overrideWith(_Wifi.new),
      ]);
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) => CupertinoButton(onPressed: () => chooseAudioLanguage(context, ref, t, 'en'), child: const Text('go')))));
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(c.read(audioLanguageChoiceProvider), 'en');
    });
  });

  group('sous-titres par défaut : comparés à la langue du son joué', () {
    const frSub = SubtitleTrack(language: 'fr', label: 'Français', translated: true, url: '/s/fr.vtt');
    const enSub = SubtitleTrack(language: 'en', label: 'English', url: '/s/en.vtt');
    // Message original anglais, doublé en français
    final t = _teaching(language: 'en', subtitles: const [frSub, enSub], tracks: const [
      AudioTrack(language: 'en', hlsUrl: 'x'),
      AudioTrack(language: 'fr', original: false, dubbed: true, hlsUrl: 'y'),
    ]);

    Future<String?> resolved(WidgetTester tester, ProviderContainer c, Teaching t, {bool offlineFile = false}) async {
      String? out;
      await tester.pumpWidget(_app(c, Consumer(builder: (context, ref, _) {
        out = subtitleLanguageFor(ref, t, offlineFile: offlineFile);
        return const SizedBox();
      })));
      return out;
    }

    testWidgets('app en français, doublage français joué : désactivés (le son est dans la langue du fidèle)', (tester) async {
      final c = await _container(); // langue audio = langue de l'app = fr → version doublée
      expect(await resolved(tester, c, t), isNull);
    });

    testWidgets('app en français, original anglais joué (choix anglais) : activés en français', (tester) async {
      final c = await _container(prefs: {'audio.language': 'en'});
      expect(await resolved(tester, c, t), 'fr');
    });

    testWidgets('sans doublage : comme avant (message anglais : activés ; français : désactivés)', (tester) async {
      final c = await _container();
      expect(await resolved(tester, c, _teaching(language: 'en', subtitles: const [frSub, enSub])), 'fr');
      expect(await resolved(tester, c, _teaching(language: 'fr', subtitles: const [frSub, enSub])), isNull);
    });

    testWidgets('lecteur audio sur un fichier téléchargé en anglais : activés en français', (tester) async {
      final local = Download(id: 't-1', path: '/x/t-1.m4a', title: 'M', orgName: 'E', preacher: 'J', sizeBytes: 1, language: 'en');
      final c = await _container(overrides: [downloadsProvider.overrideWith(() => _FakeDownloads({'t-1': local}))]);
      expect(await resolved(tester, c, t, offlineFile: true), 'fr');
    });

    testWidgets('le choix mémorisé de sous-titres l’emporte toujours', (tester) async {
      final c = await _container(prefs: {'subtitles.choice': 'off', 'audio.language': 'en'});
      expect(await resolved(tester, c, t), isNull);
    });
  });
}

class _FakeDownloads extends DownloadsNotifier {
  _FakeDownloads(this.initial);
  final Map<String, Download> initial;
  @override
  Map<String, Download> build() => initial;
}

class _Offline extends NetworkKindNotifier {
  @override
  NetworkKind build() => NetworkKind.offline;
  @override
  Future<void> refresh() async {}
}

class _Wifi extends NetworkKindNotifier {
  @override
  NetworkKind build() => NetworkKind.wifi;
  @override
  Future<void> refresh() async {}
}
