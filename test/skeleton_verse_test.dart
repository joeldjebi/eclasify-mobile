import 'dart:async';
import 'dart:io';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/page_skeletons.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/features/home/verse_of_the_day.dart';
import 'package:eclesify/features/preacher/preacher_screen.dart';
import 'package:eclesify/features/series/series_screen.dart';
import 'package:eclesify/ui/skeleton.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fake_impact.dart';

// Squelettes de chargement (shimmer) et verset du jour (feuille plein écran, Partager, Copier).

/// Engagement sans réseau.
class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
  @override
  Future<int?> setLiked(String teachingId, bool liked) async => null;
  @override
  Future<void> setFollowOrganization(String orgId, bool follow) async {}
  @override
  Future<void> setFollowPreacher(String preacherId, bool follow) async {}
}

final _org = OrgSummary(id: 'org-1', name: 'Ministère de la Vie', slug: 'vie', acronym: 'MV');
final _teaching = Teaching(
  id: 't-1',
  title: 'La grâce qui transforme',
  bibleReferences: const [],
  preacher: Person(id: 'p-1', firstName: 'Jean', lastName: 'Kouassi'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: _org,
  durationSec: 1800,
);

Future<ProviderContainer> _pump(WidgetTester tester, Widget home,
    {Brightness brightness = Brightness.light, bool reduceMotion = false, List<Override> overrides = const []}) async {
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    ...impactOverrides(),
    meProvider.overrideWithValue(null),
    engagementProvider.overrideWith((ref) => _OfflineEngagement()),
    themesProvider.overrideWith((ref) async => defaultThemes),
    ...overrides,
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: home,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

/// Requêtes qui ne répondent jamais : la page reste en chargement.
Future<T> _never<T>() => Completer<T>().future;

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('squelettes de chargement', () {
    final loadingHome = <Override>[
      homePoolProvider.overrideWith((ref) => _never()),
      rankingProvider.overrideWith((ref, q) => _never()),
      preachersProvider.overrideWith((ref) => _never()),
    ];

    testWidgets('Accueil : squelette du fil au lieu d’une roue, un seul libellé « Chargement »', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const HomeScreen(), overrides: loadingHome);
      expect(find.byType(HomeFeedSkeleton), findsOneWidget);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // En-tête réel (salutation, verset) au-dessus du squelette
      expect(find.byKey(const ValueKey('home-greeting')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-verse')), findsOneWidget);
      // Mêmes tailles que les vraies cartes : 140 px carrées, cercles de 72 px
      final boxes = tester.widgetList<SkeletonBox>(find.byType(SkeletonBox));
      expect(boxes.any((b) => b.width == 140 && b.height == 140), isTrue);
      expect(boxes.any((b) => b.width == 72 && b.height == 72), isTrue);
      // Lecteurs d'écran : une seule annonce
      expect(find.bySemanticsLabel('Chargement'), findsOneWidget);
      // Le reflet est animé (masque de dégradé)
      expect(find.descendant(of: find.byType(Skeleton), matching: find.byType(ShaderMask)), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('« Réduire les animations » : squelette immobile, sans reflet', (tester) async {
      await _pump(tester, const HomeScreen(), overrides: loadingHome, reduceMotion: true, brightness: Brightness.dark);
      expect(find.byType(HomeFeedSkeleton), findsOneWidget);
      expect(find.descendant(of: find.byType(Skeleton), matching: find.byType(ShaderMask)), findsNothing);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Accueil : le contenu remplace le squelette à l’arrivée des données', (tester) async {
      final pool = Completer<List<Teaching>>();
      await _pump(tester, const HomeScreen(), overrides: [
        homePoolProvider.overrideWith((ref) => pool.future),
        rankingProvider.overrideWith((ref, q) async => RankingResult(const [])),
        preachersProvider.overrideWith((ref) async => const <Preacher>[]),
      ]);
      // Un des deux appels (classements) a répondu : plus de squelette plein fil
      expect(find.byType(HomeFeedSkeleton), findsNothing);
      pool.complete([_teaching]);
      await tester.pump();
      expect(find.byType(Skeleton), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Explorer, Pasteur, Série : squelettes de leur mise en page', (tester) async {
      await _pump(tester, const ExploreScreen(), overrides: [
        organizationsProvider.overrideWith((ref, q) => _never()),
        preachersProvider.overrideWith((ref) => _never()),
      ]);
      final handle = tester.ensureSemantics();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -450));
      await tester.pump();
      expect(find.byType(PreacherShelfSkeleton, skipOffstage: false), findsOneWidget);
      expect(find.byType(OrgListSkeleton, skipOffstage: false), findsOneWidget);
      // Deux zones en chargement, une seule annonce
      expect(find.bySemanticsLabel('Chargement'), findsOneWidget);
      handle.dispose();
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await _pump(tester, const PreacherScreen(id: 'p-1'), overrides: [preacherProvider.overrideWith((ref, id) => _never())]);
      expect(find.byWidgetPredicate((w) => w is ChannelSkeleton && w.kind == ChannelKind.preacher), findsOneWidget);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      // Retour possible pendant le chargement
      expect(find.byType(Skeleton), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await _pump(tester, const SeriesScreen(id: 's-1'), overrides: [seriesProvider.overrideWith((ref, id) => _never())]);
      expect(find.byWidgetPredicate((w) => w is ChannelSkeleton && w.kind == ChannelKind.series), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('couleurs dérivées de la palette, en clair et en sombre', (tester) async {
      late SkeletonColors light;
      late SkeletonColors dark;
      await _pump(tester, Builder(builder: (context) {
        light = SkeletonColors.of(context);
        return const SizedBox();
      }));
      await _pump(tester, Builder(builder: (context) {
        dark = SkeletonColors.of(context);
        return const SizedBox();
      }), brightness: Brightness.dark);
      await tester.pumpAndSettle();
      expect(light.base, const Color(0xFFF2F4F7));
      expect(light.highlight.computeLuminance(), greaterThan(light.base.computeLuminance()));
      expect(dark.base, const Color(0xFF1B1F26));
      expect(dark.highlight.computeLuminance(), greaterThan(dark.base.computeLuminance()));
    });
  });

  group('verset du jour', () {
    test('textes complets (Louis Segond 1910), jamais abrégés', () {
      expect(verses, hasLength(14));
      for (final v in verses) {
        expect(v.text, isNot(contains('…')), reason: v.reference);
        expect(v.text.trim(), matches(RegExp(r'[.!?]$')), reason: '${v.reference} se termine par une ponctuation finale');
        expect(v.reference, isNotEmpty);
      }
      final jn = verses.firstWhere((v) => v.shortRef == 'Jn 14.27');
      expect(jn.text, endsWith('Que votre cœur ne se trouble point, et ne s’alarme point.'));
      final mt = verses.firstWhere((v) => v.shortRef == 'Mt 11.28');
      expect(mt.text, endsWith('et je vous donnerai du repos.'));
      // Un verset par jour, dans l'ordre
      expect(verseOfTheDay(DateTime(2026, 1, 1)), verses.first);
      expect(verseOfTheDay(DateTime(2026, 1, 15)), verses.first);
    });

    test('texte partagé : « texte » — Référence (LSG), puis l’appel à télécharger l’app', () {
      final v = verses.firstWhere((v) => v.shortRef == 'Ph 4.13');
      expect(verseShareText(v),
          '«\u00A0Je puis tout par celui qui me fortifie.\u00A0» — Philippiens 4.13 (LSG)\n'
          'Écoutez les prédications de vos églises sur Eclesify — bientôt sur l’App Store et Google Play. '
          'En attendant : https://front.3virgules.online');
    });

    testWidgets('toucher la carte ouvre la feuille : texte complet, Partager, Copier', (tester) async {
      final shared = <Map<Object?, Object?>>[];
      const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(shareChannel, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return 'dev.fluttercommunity.plus/share/success';
      });
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      // Image de partage écrite dans le dossier temporaire
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      final temp = Directory.systemTemp.createTempSync('verse_sheet_test');
      messenger.setMockMethodCallHandler(pathChannel, (call) async => temp.path);
      addTearDown(() {
        messenger.setMockMethodCallHandler(shareChannel, null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        messenger.setMockMethodCallHandler(pathChannel, null);
        temp.deleteSync(recursive: true);
      });

      await _pump(tester, const HomeScreen(), overrides: [
        homePoolProvider.overrideWith((ref) async => [_teaching]),
        rankingProvider.overrideWith((ref, q) async => RankingResult(const [])),
        preachersProvider.overrideWith((ref) async => const <Preacher>[]),
      ]);
      final verse = verseOfTheDay();
      // Carte tronquée, avec un chevron
      expect(find.descendant(of: find.byKey(const ValueKey('home-verse')), matching: find.byIcon(CupertinoIcons.chevron_forward)),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('home-verse')));
      // Pas de pumpAndSettle : l'indicateur de l'aperçu tourne tant que l'image se compose
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Verset du jour'), findsOneWidget);
      final text = tester.widget<Text>(find.byKey(const ValueKey('verse-text')));
      expect(text.data, '« ${verse.text} »');
      expect(text.maxLines, isNull, reason: 'jamais tronqué');
      expect(find.text(verse.reference), findsOneWidget);
      expect(find.text('${verse.reference} · Louis Segond 1910'), findsOneWidget);

      // Partager : l'image du verset (PNG) et le texte
      await tester.tap(find.byKey(const ValueKey('verse-share')));
      for (var i = 0; i < 150 && shared.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(shared, hasLength(1));
      expect(shared.single['text'], verseShareText(verse));
      expect(shared.single['mimeTypes'], ['image/png']);
      expect((shared.single['paths']! as List).single as String, endsWith('-discussion.png'));

      await tester.tap(find.byKey(const ValueKey('verse-copy')));
      await tester.pump();
      expect(copied, verseShareText(verse));
      expect(find.text('Verset copié.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      await tester.tap(find.byKey(const ValueKey('verse-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('verse-text')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('feuille du verset au texte le plus grand : sans débordement', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final longest = verses.reduce((a, b) => a.text.length >= b.text.length ? a : b);
      await tester.pumpWidget(MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: buildTheme(Brightness.dark),
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)), child: child!),
        home: VerseSheet(verse: longest),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Partager'), findsOneWidget);
      expect(find.text('Copier'), findsOneWidget);
    });
  });
}
