import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/features/home/verse_of_the_day.dart';
import 'package:eclesify/features/player/player_screen.dart';
import 'package:eclesify/features/profile/profile_screen.dart';
import 'package:eclesify/ui/language_badge.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart' show CupertinoTheme;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';

// App bilingue FR/EN : clés des traductions, langue choisie (téléphone, profil, compte),
// en-tête Accept-Language, badge de langue du contenu, verset en anglais, écrans en anglais.
// Captures en anglais (polices chargées) : I18N_SHOTS=<dossier> flutter test test/i18n_test.dart

final _shotsDir = Platform.environment['I18N_SHOTS'];
const _shotKey = ValueKey('i18n-shot');

// ── API simulée ──

/// Adaptateur HTTP simulé : enregistre les requêtes et répond selon le chemin.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter([this.respond]);
  final Object? Function(RequestOptions o)? respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final body = respond?.call(options) ?? <String, dynamic>{};
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// Session ouverte sans stockage chiffré.
class _FakeTokens extends TokenStore {
  @override
  Future<String?> get access async => 'jeton';
  @override
  Future<String?> get refresh async => 'renouvellement';
  @override
  Future<void> save(String access, String refresh) async {}
  @override
  Future<void> clear() async {}
}

/// Sans session (écoute sans compte).
class _NoTokens extends TokenStore {
  @override
  Future<String?> get access async => null;
  @override
  Future<String?> get refresh async => null;
}

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

// ── Données en anglais (les données de l'API arrivent déjà traduites) ──

final _org = OrgSummary(id: 'org-1', name: 'Grace Life International Church', slug: 'grace', acronym: 'GLIC', followerCount: 12800);
final _preacher = Person(id: 'p-1', firstName: 'Daniel', lastName: 'Mensah', title: 'Senior pastor');
final _series = SeriesSummary(id: 's-1', title: 'Foundations of Faith', type: 'SERIES', language: 'en');

Teaching _t(String id, String title, {String kind = 'AUDIO', String language = 'en', int dur = 2580, int likes = 24}) => Teaching(
      id: id,
      title: title,
      description: 'A sermon on the grace of God that lifts us up and transforms us, from John 3 and Romans 8.',
      bibleReferences: const ['John 3:16', 'Romans 8:28'],
      episodeNumber: 2,
      publishedAt: DateTime.now().subtract(const Duration(days: 3)),
      preacher: _preacher,
      series: _series,
      branchId: 'b-1',
      branchName: 'Accra Central',
      org: _org,
      durationSec: dur,
      mediaKind: kind,
      streamUrl: 'https://example.test/a.mp3',
      likeCount: likes,
      listenCount: 1234,
      language: language,
    );

final _teachings = [
  _t('t-1', 'Grace that transforms: living out your faith every day'),
  _t('t-2', 'When God seems silent', kind: 'VIDEO'),
  _t('t-3', 'La paix qui surpasse toute intelligence', language: 'fr', dur: 420),
  _t('t-4', 'Walking in hope through the storm', kind: 'VIDEO'),
  _t('t-5', 'A family built on the Word'),
  _t('t-6', 'Strength for the weary', kind: 'VIDEO'),
];

const _needs = [
  Need(slug: 'grief', label: 'I’m grieving', shortLabel: 'Grief', icon: 'cloud', themeSlug: 'hope'),
  Need(slug: 'money', label: 'My finances', shortLabel: 'Finances', icon: 'wallet', themeSlug: 'finances'),
  Need(slug: 'anxiety', label: 'I feel anxious', shortLabel: 'Anxiety', icon: 'heart', themeSlug: 'peace'),
];

final _themes = [
  ThemeInfo(slug: 'hope', name: 'Hope'),
  ThemeInfo(slug: 'faith', name: 'Faith'),
  ThemeInfo(slug: 'family', name: 'Family'),
  ThemeInfo(slug: 'healing', name: 'Healing'),
];

final _preachers = [
  Preacher(id: 'p-1', name: 'Daniel Mensah', title: 'Senior pastor', churches: [_org], followerCount: 12800, teachingCount: 146),
  Preacher(id: 'p-2', name: 'Grace Bamba', churches: [_org], followerCount: 950, teachingCount: 12),
];

class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
  @override
  Future<int?> setLiked(String teachingId, bool liked) async => null;
  @override
  Future<void> setFollowOrganization(String orgId, bool follow) async {}
  @override
  Future<void> setFollowPreacher(String preacherId, bool follow) async {}
}

class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  _FakePlayer(this.initial);
  final NowPlaying initial;
  @override
  NowPlaying build() => initial;
  @override
  Duration get position => state.position;
  @override
  Future<void> toggle() async {}
  @override
  Future<void> stop() async => state = const NowPlaying();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVideo extends Notifier<VideoSession> implements VideoController {
  @override
  VideoSession build() => const VideoSession();
  @override
  Future<void> close() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// App localisée comme dans main.dart : la langue suit [appLanguageProvider].
class _App extends ConsumerWidget {
  const _App(this.home);
  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        locale: Locale(ref.watch(appLanguageProvider)),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(key: _shotKey, child: _shotsDir == null ? child : _withNavFont(context, child!)),
        home: home,
      );
}

/// Captures : les titres de barre de navigation (styles sans héritage ni famille) prennent
/// aussi Roboto, la police chargée (sur téléphone : la police système).
Widget _withNavFont(BuildContext context, Widget child) {
  final theme = CupertinoTheme.of(context);
  final text = theme.textTheme;
  return CupertinoTheme(
    data: theme.copyWith(
      textTheme: text.copyWith(
        navLargeTitleTextStyle: text.navLargeTitleTextStyle.copyWith(fontFamily: 'Roboto'),
        navTitleTextStyle: text.navTitleTextStyle.copyWith(fontFamily: 'Roboto'),
      ),
    ),
    child: child,
  );
}

Future<ProviderContainer> _pump(WidgetTester tester, Widget home, {String? language, List<Override> extra = const []}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final prefs = await _prefs({LanguagePrefNotifier.key: ?language});
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...impactOverrides(impact: FakeImpactRepository(needsItems: _needs), churches: [_org], recent: _teachings),
    meProvider.overrideWithValue(null),
    homePoolProvider.overrideWith((ref) async => _teachings),
    featuredTeachingsProvider.overrideWith((ref) async => [_teachings[1]]),
    rankingProvider.overrideWith((ref, q) async => RankingResult(_teachings)),
    preachersProvider.overrideWith((ref) async => _preachers),
    engagementProvider.overrideWith((ref) => _OfflineEngagement()),
    themesProvider.overrideWith((ref) async => _themes),
    themeTeachingsProvider.overrideWith((ref, slug) async => _teachings),
    organizationsProvider.overrideWith((ref, q) async => Paginated(items: [_org], total: 1)),
    orgTeachingsProvider.overrideWith((ref, id) async => _teachings),
    seriesProvider.overrideWith((ref, id) async => SeriesDetail(series: _series, org: _org, teachings: _teachings.take(3).toList())),
    commentsRepositoryProvider.overrideWithValue(FakeComments(page: sampleComments())),
    ...extra,
  ]);
  addTearDown(container.dispose);
  addTearDown(AppLanguage.debugReset);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: _App(home)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

/// Démonte l'écran et laisse les minuteries se terminer.
Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 6));
}

// ── Captures avec de vraies polices ──

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/Applications/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
  // Police du texte (Roboto, comme sur Android), aussi pour les familles système de Cupertino
  for (final family in ['Roboto', 'CupertinoSystemText', 'CupertinoSystemDisplay', '.SF Pro Text', '.SF Pro Display', '.SF UI Text', '.SF UI Display']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'Bold', 'Light', 'Black', 'Italic']) {
      final f = '$dir/Roboto-$w.ttf';
      if (File(f).existsSync()) loader.addFont(read(f));
    }
    await loader.load();
  }
  await (FontLoader('MaterialIcons')..addFont(read('$dir/MaterialIcons-Regular.otf'))).load();
  // Icônes Cupertino : fichier du paquet, trouvé dans la configuration des paquets
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final pkg = (config['packages'] as List).cast<Map<String, dynamic>>().where((p) => p['name'] == 'cupertino_icons').firstOrNull;
  if (pkg != null) {
    final root = Uri.parse(pkg['rootUri'] as String);
    final base = root.isAbsolute ? root : Directory('.dart_tool').absolute.uri.resolveUri(root);
    final ttf = File('${base.toFilePath().replaceFirst(RegExp(r'/$'), '')}/assets/CupertinoIcons.ttf');
    if (ttf.existsSync()) {
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(read(ttf.path))).load();
    }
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

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fr = lookupAppLocalizations(const Locale('fr'));

  setUpAll(() async {
    if (_shotsDir != null) await _loadFonts();
  });

  group('traductions', () {
    Map<String, dynamic> arb(String lang) => jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

    test('app_en.arb contient toutes les clés de app_fr.arb (et rien de plus)', () {
      final frKeys = arb('fr').keys.where((k) => !k.startsWith('@')).toSet();
      final enKeys = arb('en').keys.where((k) => !k.startsWith('@')).toSet();
      expect(frKeys.difference(enKeys), isEmpty, reason: 'clés sans traduction anglaise');
      expect(enKeys.difference(frKeys), isEmpty, reason: 'clés anglaises sans modèle français');
      expect(frKeys.length, greaterThan(500));
    });

    test('mêmes paramètres ICU en français et en anglais', () {
      final f = arb('fr'), e = arb('en');
      final param = RegExp(r'\{(\w+)(?:,|\})');
      for (final key in f.keys.where((k) => k.startsWith('@') && !k.startsWith('@@'))) {
        final placeholders = ((f[key] as Map)['placeholders'] as Map?)?.keys.toSet() ?? {};
        final name = key.substring(1);
        // Paramètres cités en anglais (« {count, plural, … » ou « {name} » déclaré ; « {Church} » est
        // le texte d'une branche de pluriel, pas un paramètre)
        final used = param
            .allMatches(e[name] as String)
            .where((m) => placeholders.contains(m.group(1)) || m.group(0)!.endsWith(','))
            .map((m) => m.group(1))
            .toSet();
        expect(placeholders.containsAll(used), isTrue, reason: '$name : paramètre inconnu en anglais');
        // Un paramètre peut manquer en anglais seulement s'il ne sert qu'à choisir le pluriel français
        for (final missing in placeholders.difference(used)) {
          expect(f[name] as String, contains('{$missing, plural,'), reason: '$name : {$missing} absent en anglais');
        }
      }
    });

    test('pluriels et formats suivent la langue', () {
      expect(en.seriesEpisodeCount(1), contains('1 episode'));
      expect(en.seriesEpisodeCount(5), contains('5 episodes'));
      expect(fr.seriesEpisodeCount(5), contains('5 épisodes'));
      AppLanguage.debugReset('en');
      addTearDown(AppLanguage.debugReset);
      expect(AppLanguage.intlLocale, 'en_US');
    });
  });

  group('choix de la langue', () {
    tearDown(() {
      AppLanguage.debugDeviceLanguage = 'fr';
      AppLanguage.debugReset();
    });

    test('premier lancement : la langue du téléphone (anglais si le téléphone est en anglais, sinon français)', () async {
      final prefs = await _prefs();
      for (final (device, expected) in [('en', 'en'), ('fr', 'fr')]) {
        AppLanguage.debugDeviceLanguage = device;
        final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
        expect(c.read(languagePrefProvider), LanguagePref.system);
        expect(c.read(appLanguageProvider), expected);
        c.dispose();
      }
      expect(languageFor(const Locale('es')), 'fr');
      expect(languageFor(const Locale('en', 'GB')), 'en');
    });

    test('en-tête Accept-Language sur chaque requête, selon la langue choisie', () async {
      final prefs = await _prefs();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        meProvider.overrideWithValue(null),
        tokenStoreProvider.overrideWithValue(_NoTokens()),
      ]);
      addTearDown(c.dispose);
      final adapter = _FakeAdapter();
      final api = c.read(apiProvider)..dio.httpClientAdapter = adapter;
      c.read(appLanguageProvider);
      await api.get<dynamic>('/catalog/themes');
      expect(adapter.requests.last.headers['Accept-Language'], 'fr');

      await c.read(languagePrefProvider.notifier).choose(LanguagePref.en);
      expect(c.read(appLanguageProvider), 'en');
      await api.get<dynamic>('/catalog/needs');
      await api.post<dynamic>('/impact');
      expect(adapter.requests.skip(1).map((r) => r.headers['Accept-Language']), ['en', 'en']);
      expect(prefs.getString(LanguagePrefNotifier.key), 'en');
    });

    test('compte : la langue du compte est reprise à la connexion, le choix est envoyé par PATCH /auth/me', () async {
      final prefs = await _prefs();
      var accountLocale = 'en';
      final adapter = _FakeAdapter((o) {
        if (o.path == '/auth/me' && o.method == 'PATCH') accountLocale = (o.data as Map)['locale'] as String? ?? 'null';
        return {'id': 'u-1', 'firstName': 'Awa', 'locale': accountLocale == 'null' ? null : accountLocale};
      });
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(_FakeTokens()),
      ]);
      addTearDown(c.dispose);
      c.read(apiProvider).dio.httpClientAdapter = adapter;
      final sub = c.listen(appLanguageProvider, (_, _) {});
      addTearDown(sub.close);
      final me = await c.read(authProvider.future);
      expect(me?.locale, 'en');
      expect(c.read(languagePrefProvider), LanguagePref.en, reason: 'langue du compte reprise');
      expect(c.read(appLanguageProvider), 'en');

      expect(await c.read(languagePrefProvider.notifier).choose(LanguagePref.fr), isTrue);
      final patch = adapter.requests.lastWhere((r) => r.method == 'PATCH');
      expect(patch.path, '/auth/me');
      expect(patch.data, {'locale': 'fr'});
      expect(patch.headers['Accept-Language'], 'fr');
      expect(c.read(meProvider)?.locale, 'fr');

      await c.read(languagePrefProvider.notifier).choose(LanguagePref.system);
      expect((adapter.requests.lastWhere((r) => r.method == 'PATCH').data as Map)['locale'], isNull);
    });

    test('changer de langue recharge les données traduites (thèmes, besoins, catalogue)', () async {
      final prefs = await _prefs();
      final calls = <String>[];
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        meProvider.overrideWithValue(null),
        tokenStoreProvider.overrideWithValue(_NoTokens()),
      ]);
      addTearDown(c.dispose);
      c.read(apiProvider).dio.httpClientAdapter = _FakeAdapter((o) {
        calls.add('${o.path} ${o.headers['Accept-Language']}');
        return o.path == '/countries' ? <Object>[] : {'items': <Object>[], 'total': 0};
      });
      final sub = c.listen(countriesProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(countriesProvider.future);
      await c.read(languagePrefProvider.notifier).choose(LanguagePref.en);
      await c.read(countriesProvider.future);
      expect(calls, ['/countries fr', '/countries en']);
    });
  });

  group('écrans', () {
    testWidgets('Profil → Langue : la feuille bascule l’app en anglais, sans redémarrage', (tester) async {
      final c = await _pump(tester, const ProfileScreen());
      expect(find.text(fr.profileTitle), findsWidgets);
      final row = find.byKey(const Key('profile.language'));
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.descendant(of: row, matching: find.text('Automatique')), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Automatique (langue du téléphone)'), findsOneWidget);
      expect(find.byKey(const Key('language.fr')), findsOneWidget);

      await tester.tap(find.byKey(const Key('language.en')));
      await tester.pumpAndSettle();
      expect(c.read(appLanguageProvider), 'en');
      expect(c.read(prefsProvider).getString(LanguagePrefNotifier.key), 'en');
      // La feuille et l'écran sont déjà en anglais
      expect(find.text('Automatic (phone language)'), findsOneWidget);
      expect(find.text('Language'), findsWidgets);
      expect(find.text(en.profileTitle), findsWidgets);
      expect(find.text(fr.languageSheetHint), findsNothing);
      await _done(tester);
    });

    testWidgets('accueil en anglais (capture)', (tester) async {
      await _pump(tester, const HomeScreen(), language: 'en');
      await tester.pump(const Duration(milliseconds: 300));
      // Bloc « Prière » sous « Reprendre l’écoute », puis « Pour ce que vous vivez » (sous l’écran)
      expect(find.text('You are not alone.'), findsOneWidget);
      expect(find.text('Request prayer'), findsOneWidget);
      expect(find.text('For what you’re going through', skipOffstage: false), findsOneWidget);
      expect(find.text(fr.needsTitle), findsNothing);
      final verse = verseOfTheDay().inLanguage('en');
      expect(find.textContaining(verse.shortRef, findRichText: true), findsOneWidget, reason: 'verset du jour en anglais');
      await _shot(tester, 'home_en');
      // Le verset en entier : texte WEB et source « World English Bible » à la place de « Louis Segond 1910 »
      await tester.tap(find.byKey(const ValueKey('home-verse')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.textContaining(verse.text.substring(0, 20), findRichText: true), findsWidgets);
      expect(find.textContaining('World English Bible', findRichText: true), findsWidgets, reason: 'source du verset en anglais');
      expect(find.textContaining('Louis Segond', findRichText: true), findsNothing);
      await _shot(tester, 'verse_en');
      await _done(tester);
    });

    testWidgets('Explorer en anglais (capture)', (tester) async {
      await _pump(tester, const ExploreScreen(), language: 'en');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(en.exploreTitle), findsWidgets);
      await _shot(tester, 'explore_en');
      await _done(tester);
    });

    testWidgets('Profil en anglais (capture)', (tester) async {
      await _pump(tester, const ProfileScreen(), language: 'en');
      expect(find.text(en.profileTitle), findsWidgets);
      final row = find.byKey(const Key('profile.language'));
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: row, matching: find.text('English')), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await _shot(tester, 'profile_en');
      // Ligne « Language » et feuille de choix
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await _shot(tester, 'profile_language_row_en');
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Automatic (phone language)'), findsOneWidget);
      await _shot(tester, 'language_sheet_en');
      await _done(tester);
    });

    testWidgets('lecteur en anglais (capture) : badge FR sur un message en français', (tester) async {
      final t = _teachings[2];
      await _pump(tester, const PlayerScreen(), language: 'en', extra: [
        playerProvider.overrideWith(() => _FakePlayer(NowPlaying(
            teaching: t, playing: true, position: const Duration(minutes: 2), duration: Duration(seconds: t.durationSec!)))),
        videoProvider.overrideWith(_FakeVideo.new),
      ]);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('content-language-badge')), findsWidgets);
      expect(find.text('FR'), findsWidgets);
      await _shot(tester, 'player_en');
      await _done(tester);
    });
  });

  group('langue du contenu', () {
    testWidgets('badge seulement quand la langue du message diffère de l’interface', (tester) async {
      Future<void> pumpRow(String ui, String? content) async {
        await _pump(tester, Scaffold(body: TeachingRow(teaching: _t('x', 'Title', language: content ?? 'fr'))), language: ui);
      }

      await pumpRow('fr', 'en');
      expect(find.text('EN'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Message en anglais')), findsOneWidget);
      await pumpRow('fr', 'fr');
      expect(find.byKey(const ValueKey('content-language-badge')), findsNothing);
      await pumpRow('en', 'fr');
      expect(find.text('FR'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Message in French')), findsOneWidget);
      await pumpRow('en', 'en');
      expect(find.byKey(const ValueKey('content-language-badge')), findsNothing);
      await _done(tester);

      expect(ContentLanguageBadge.shows(null, 'fr'), isFalse);
      expect(Teaching.fromJson({
        'id': 't',
        'title': 'T',
        'language': 'en',
        'preacher': {'id': 'p', 'name': 'P'},
        'branch': {'id': 'b', 'name': 'B', 'organization': {'id': 'o', 'name': 'O', 'slug': 'o'}},
      }).language, 'en');
    });

    test('filtre de langue : « ?language=en » sur la liste des messages', () async {
      final prefs = await _prefs();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        meProvider.overrideWithValue(null),
        tokenStoreProvider.overrideWithValue(_NoTokens()),
      ]);
      addTearDown(c.dispose);
      final adapter = _FakeAdapter((o) => {'items': <Object>[], 'total': 0});
      c.read(apiProvider).dio.httpClientAdapter = adapter;
      final sub = c.listen(searchTeachingsProvider('grâce'), (_, _) {});
      addTearDown(sub.close);
      await c.read(searchTeachingsProvider('grâce').future);
      expect(adapter.requests.last.queryParameters.containsKey('language'), isFalse);
      c.read(contentLanguageFilterProvider.notifier).set('en');
      await c.read(searchTeachingsProvider('grâce').future);
      expect(adapter.requests.last.queryParameters['language'], 'en');
      expect(prefs.getString('eclesify.contentLanguage'), 'en');
    });
  });

  group('verset du jour', () {
    test('même passage en anglais, World English Bible (WEB)', () {
      final v = verseOfTheDay(DateTime(2026, 1, 1));
      expect(v.reference, 'Psaume 23.1');
      expect(v.versionAbbr, 'LSG');
      final e = v.inLanguage('en');
      expect(e.reference, 'Psalm 23:1');
      expect(e.text, 'Yahweh is my shepherd; I shall lack nothing.');
      expect(e.versionAbbr, 'WEB');
      expect(e.versionName, 'World English Bible');
      // Numérotation des Psaumes : Ps 46.2 (LSG) = Psalm 46:1
      expect(verses.firstWhere((x) => x.shortRef == 'Ps 46.2').inLanguage('en').reference, 'Psalm 46:1');
      for (final x in verses) {
        expect(x.en, isNotNull, reason: '${x.reference} sans version anglaise');
      }
    });

    test('texte partagé en anglais : verset WEB et appel en anglais', () {
      final text = verseShareText(verses.first, language: 'en');
      expect(text, startsWith('“Yahweh is my shepherd; I shall lack nothing.” — Psalm 23:1 (WEB)'));
      expect(text, isNot(contains('Éternel')));
      expect(text, contains('App Store'));
      final fr = verseShareText(verses.first, language: 'fr');
      expect(fr, contains('(LSG)'));
    });
  });
}
