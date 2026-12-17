import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/library/library_screen.dart';
import 'package:eclesify/features/org/org_screen.dart';
import 'package:eclesify/features/rankings/rankings_screen.dart';
import 'package:eclesify/features/series/series_screen.dart';
import 'package:eclesify/ui/page.dart';
import 'package:eclesify/ui/tab_reselect.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_impact.dart';

// En-têtes fixes : page d'une église, page d'une série / d'un podcast, Tendances, Bibliothèque.
// Le haut de page (jusqu'aux onglets compris) reste en place ; seule la liste défile.
// Captures (polices chargées) : FIXED_SHOTS=<dossier> flutter test test/fixed_headers_test.dart

final _shotsDir = Platform.environment['FIXED_SHOTS'];
const _shotKey = ValueKey('fixed-shot');

const _longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
final _org = OrgSummary(
  id: 'org-1',
  name: 'Ministère International de la Parole de Vie et de la Restauration',
  slug: 'vie',
  acronym: 'MIPVR',
  followerCount: 12800,
);
final _preacher = Person(id: 'p-1', name: 'Jean-Baptiste Kouassi-N’Guessan', title: 'Pasteur principal');
final _series = SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne : marcher avec Dieu chaque jour', type: 'PODCAST');

Teaching _t(int i) => Teaching(
  id: 't-$i',
  title: '$_longTitle $i',
  bibleReferences: const [],
  episodeNumber: i,
  publishedAt: DateTime.now().subtract(Duration(days: i)),
  preacher: _preacher,
  series: _series,
  branchId: 'b-1',
  branchName: 'Cocody',
  org: _org,
  durationSec: 2580,
  mediaKind: i.isEven ? 'VIDEO' : 'AUDIO',
  likeCount: i * 10,
  listenCount: 1234,
  rank: i,
);

final _teachings = [for (var i = 1; i <= 14; i++) _t(i)];

HistoryEntry _h(int i) => HistoryEntry(
  id: 't-$i',
  title: '$_longTitle $i',
  orgId: 'org-1',
  orgName: _org.name,
  durationSec: 4100,
  seriesTitle: _series.title,
  lastPlayedAt: DateTime.now().subtract(Duration(minutes: i)),
  positionSec: i.isEven ? 754 : 0,
);

class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
  @override
  Future<int?> setLiked(String teachingId, bool liked) async => null;
  @override
  Future<void> setFollowOrganization(String orgId, bool follow) async {}
  @override
  Future<void> setFollowPreacher(String preacherId, bool follow) async {}
}

/// Téléphones : iPhone SE (667 pt, sans encoche) et iPhone standard (852 pt, encoche).
const _se = (size: Size(375, 667), top: 20.0, bottom: 0.0);
const _iphone = (size: Size(393, 852), top: 59.0, bottom: 34.0);

var _rankingCalls = 0;
var _orgCalls = 0;

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget home, {
  double scale = 1,
  Brightness brightness = Brightness.light,
  ({Size size, double top, double bottom}) phone = _iphone,
  List<Override> extra = const [],
  bool? pushed,
}) async {
  pushed ??= home is OrgScreen || home is SeriesScreen;
  tester.view.physicalSize = phone.size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = FakeViewPadding(top: phone.top * 3, bottom: phone.bottom * 3);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    PlaybackHistoryNotifier.keyFor(null): jsonEncode([for (var i = 1; i <= 14; i++) _h(i).toJson()]),
  });
  final prefs = await SharedPreferences.getInstance();
  _rankingCalls = 0;
  _orgCalls = 0;
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      ...impactOverrides(
        impact: FakeImpactRepository(needsItems: sampleNeeds),
        churches: [_org],
        recent: _teachings,
      ),
      meProvider.overrideWithValue(null),
      rankingProvider.overrideWith((ref, q) async {
        _rankingCalls++;
        return RankingResult(_teachings);
      }),
      engagementProvider.overrideWith((ref) => _OfflineEngagement()),
      themesProvider.overrideWith((ref) async => defaultThemes),
      orgTeachingsProvider.overrideWith((ref, id) async => _teachings),
      orgMessagesProvider.overrideWith((ref, id) async => _teachings),
      organizationProvider.overrideWith(
        (ref, slug) async {
          _orgCalls++;
          return OrgDetail(
          org: _org,
          branches: [
            BranchSummary(id: 'b-1', name: 'Cocody', city: 'Abidjan'),
            BranchSummary(id: 'b-2', name: 'Yopougon', parentId: 'b-1'),
          ],
          series: [_series],
          preachers: [_preacher],
        );
        },
      ),
      seriesProvider.overrideWith(
        (ref, id) async => SeriesDetail(
          series: _series,
          org: _org,
          description:
              'Un parcours en plusieurs épisodes pour poser les bases de la vie chrétienne : la prière, la Parole, '
              'la communion fraternelle et le service. Chaque épisode se termine par une question à méditer dans la semaine.',
          teachings: _teachings,
        ),
      ),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(brightness),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => RepaintBoundary(
          key: _shotKey,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
        // Pages poussées (église, série) : ouvertes par-dessus une page, avec le chevron retour
        home: pushed ? _Pusher(home) : home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
  if (pushed) await tester.pump(const Duration(milliseconds: 600));
  return container;
}

/// Ouvre [child] par-dessus une page vide (comme depuis un onglet).
class _Pusher extends StatefulWidget {
  const _Pusher(this.child);
  final Widget child;
  @override
  State<_Pusher> createState() => _PusherState();
}

class _PusherState extends State<_Pusher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => widget.child)));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Finder get _bodyScrollable => find.descendant(of: find.byKey(FixedHeaderPage.bodyKey), matching: find.byType(Scrollable)).first;

double _offset(WidgetTester tester) => tester.state<ScrollableState>(_bodyScrollable).position.pixels;

/// Haut fixe : de l'en-tête (s'il y en a un) jusqu'au bas des onglets.
Rect _fixedRect(WidgetTester tester) {
  final tabs = tester.getRect(find.byKey(FixedHeaderPage.tabsKey));
  final header = find.byKey(FixedHeaderPage.headerKey);
  return header.evaluate().isEmpty ? tabs : tester.getRect(header).expandToInclude(tabs);
}

/// Fait défiler la liste ; vérifie que le haut fixe n'a pas bougé et que [item] est bien monté.
Future<void> _scrollAndCheck(WidgetTester tester, Finder item, {String? shotBefore, String? shotAfter}) async {
  final fixed = _fixedRect(tester);
  final tabsBefore = tester.getRect(find.byKey(FixedHeaderPage.tabsKey));
  final itemTop = tester.getRect(item).top;
  // La liste commence sous les onglets
  expect(itemTop, greaterThanOrEqualTo(tabsBefore.bottom - 0.5));
  if (shotBefore != null) await _shot(tester, shotBefore);

  await _slowDrag(tester, -260);
  if (shotAfter != null) await _shot(tester, shotAfter);

  expect(_offset(tester), greaterThan(150), reason: 'la liste a défilé');
  expect(_fixedRect(tester), fixed, reason: 'l’en-tête et les onglets restent en place');
  expect(tester.getRect(find.byKey(FixedHeaderPage.tabsKey)), tabsBefore);
  expect(tester.getRect(item).top, lessThan(itemTop - 150), reason: 'le contenu a défilé');
  expect(tester.takeException(), isNull);
}

/// Glissé du doigt sans élan (le doigt s'arrête avant d'être levé) : la liste défile de [dy].
Future<void> _slowDrag(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(tester.getCenter(_bodyScrollable));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(0, dy / 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 300));
}

// ── Captures avec de vraies polices ──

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
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    if (_shotsDir != null) await _loadFonts();
  });

  final screens = <String, (Widget, Finder Function())>{
    'serie': (const SeriesScreen(id: 's-1'), () => find.text('$_longTitle 1', skipOffstage: false)),
    'tendances': (const RankingsScreen(), () => find.text('$_longTitle 1', skipOffstage: false)),
    'bibliotheque': (const LibraryScreen(), () => find.text('$_longTitle 1', skipOffstage: false)),
  };

  for (final MapEntry(key: name, value: (screen, item)) in screens.entries) {
    group(name, () {
      for (final phone in [_se, _iphone]) {
        for (final scale in [1.0, AppTextScale.max]) {
          for (final brightness in Brightness.values) {
            final label = '${phone.size.height.toInt()} pt, $scale×, ${brightness.name}';
            testWidgets('en-tête et onglets fixes, la liste défile ($label)', (tester) async {
              await _pump(tester, screen, scale: scale, brightness: brightness, phone: phone);
              await _scrollAndCheck(tester, item());
              await _done(tester);
            });
          }
        }
      }

      testWidgets('iPhone SE, 1× : la liste garde au moins la moitié de l’écran', (tester) async {
        await _pump(tester, screen, phone: _se);
        final body = tester.getRect(find.byKey(FixedHeaderPage.bodyKey));
        expect(body.height, greaterThanOrEqualTo(_se.size.height / 2), reason: 'zone qui défile : ${body.height} pt');
        await _done(tester);
      });

      testWidgets('captures avant / après défilement (clair)', (tester) async {
        await _pump(tester, screen);
        await _scrollAndCheck(tester, item(), shotBefore: '${name}_avant', shotAfter: '${name}_apres');
        await _done(tester);
      });
    });
  }

  testWidgets('captures en sombre (série) et sur iPhone SE', (tester) async {
    await _pump(tester, const SeriesScreen(id: 's-1'), brightness: Brightness.dark);
    await _scrollAndCheck(tester, find.text('$_longTitle 1', skipOffstage: false), shotBefore: 'serie_sombre_avant');
    await _done(tester);
    await _pump(
      tester,
      const SeriesScreen(id: 's-1'),
      phone: _se,
      scale: AppTextScale.max,
    );
    await _shot(tester, 'serie_se_1.6x');
    await _done(tester);
  });

  testWidgets('série : en-tête compact (pochette à gauche) sous 35 % de l’écran ; « Plus » ouvre la description', (tester) async {
    await _pump(tester, const SeriesScreen(id: 's-1'));
    final header = tester.getRect(find.byKey(FixedHeaderPage.headerKey));
    final tabs = tester.getRect(find.byKey(FixedHeaderPage.tabsKey));
    // En-tête et titre « Épisodes » (sous la barre du haut)
    expect(tabs.bottom - header.top, lessThan(_iphone.size.height * 0.35));
    expect(find.text('PODCAST'), findsOneWidget);
    expect(find.text('Épisodes'), findsOneWidget);
    // Un épisode est commencé (historique) : « Reprendre » ; sinon « Lire depuis le début »
    expect(find.text('Reprendre'), findsOneWidget);
    // Bouton Partager dans la ligne d'actions, à côté de Suivre et Tout télécharger
    expect(find.byKey(const ValueKey('series-share')), findsOneWidget);
    expect(find.bySemanticsLabel('Partager'), findsWidgets);
    expect(find.bySemanticsLabel('Tout télécharger'), findsWidgets);
    await _shot(tester, 'serie_partager');
    // Pochette à gauche du titre
    final title = tester.getRect(find.byKey(const ValueKey('series-title')));
    expect(title.left, greaterThan(100));
    // Description : 2 lignes, « Plus » ouvre le texte complet
    await tester.tap(find.byKey(const ValueKey('series-description-more')));
    await tester.pumpAndSettle();
    expect(find.text('À propos'), findsOneWidget);
    expect(find.textContaining('question à méditer'), findsNWidgets(2));
    await _done(tester);
  });

  group('église : en-tête repliable, onglets collés, seule la liste défile', () {
    Finder orgScrollable() => find.descendant(of: find.byKey(CollapsingHeaderPage.bodyKey), matching: find.byType(Scrollable)).first;
    double innerOffset(WidgetTester t) => t.state<ScrollableState>(orgScrollable()).position.pixels;

    Future<void> drag(WidgetTester t, double dy) async {
      final gesture = await t.startGesture(t.getCenter(orgScrollable()));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(0, dy / 10));
        await t.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 600));
    }

    for (final phone in [_se, _iphone]) {
      for (final scale in [1.0, AppTextScale.max]) {
        for (final brightness in Brightness.values) {
          testWidgets('onglets toujours visibles après un long défilement (${phone.size.height.toInt()} pt, $scale×, ${brightness.name})', (tester) async {
            await _pump(tester, const OrgScreen(slug: 'vie'), scale: scale, brightness: brightness, phone: phone);
            final tabs = find.byKey(CollapsingHeaderPage.tabsKey);
            final before = tester.getRect(tabs);
            final item = find.text('$_longTitle 1', skipOffstage: false);
            final itemTop = tester.getRect(item).top;
            expect(itemTop, greaterThanOrEqualTo(before.bottom - 0.5), reason: 'la liste commence sous les onglets');
            if (_shotsDir != null) await _shot(tester, 'eglise_avant_${phone.size.height.toInt()}_${scale}_${brightness.name}');
            for (var i = 0; i < 6; i++) {
              await drag(tester, -300);
            }
            if (_shotsDir != null) await _shot(tester, 'eglise_apres_${phone.size.height.toInt()}_${scale}_${brightness.name}');
            final after = tester.getRect(tabs);
            // Collés sous la barre du haut (chevron), entièrement à l'écran, et la liste a bien défilé dessous
            expect(after.top, lessThanOrEqualTo(phone.top + 44 + 0.5));
            expect(after.top, greaterThanOrEqualTo(phone.top));
            expect(after.height, before.height);
            expect(find.text('Messages'), findsOneWidget);
            expect(tester.getRect(find.text('Messages')).top, greaterThanOrEqualTo(phone.top + 44 - 0.5));
            expect(innerOffset(tester), greaterThan(300), reason: 'la liste de l’onglet a défilé');
            // L'en-tête (nom de l'église) est replié hors de l'écran
            final h = find.byKey(CollapsingHeaderPage.headerKey);
            expect(h.evaluate().isEmpty || tester.getRect(h).bottom <= after.top + 0.5, isTrue);
            await _done(tester);
          });
        }
      }
    }

    testWidgets('l’en-tête se replie d’abord, puis la liste défile sous les onglets', (tester) async {
      await _pump(tester, const OrgScreen(slug: 'vie'));
      final header = find.byKey(CollapsingHeaderPage.headerKey);
      final top0 = tester.getRect(header).top;
      await drag(tester, -120);
      expect(tester.getRect(header).top, lessThan(top0 - 50), reason: 'l’en-tête se replie');
      await _done(tester);
    });

    testWidgets('chaque onglet garde sa position de défilement', (tester) async {
      await _pump(tester, const OrgScreen(slug: 'vie'));
      for (var i = 0; i < 3; i++) {
        await drag(tester, -300);
      }
      final messages = innerOffset(tester);
      expect(messages, greaterThan(300));
      await tester.tap(find.text('À propos'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(innerOffset(tester), 0);
      await tester.tap(find.text('Messages'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(innerOffset(tester), closeTo(messages, 1));
      await _done(tester);
    });

    testWidgets('tirer vers le bas en haut de page actualise (logo)', (tester) async {
      await _pump(tester, const OrgScreen(slug: 'vie'));
      final before = _orgCalls;
      final gesture = await tester.startGesture(tester.getCenter(orgScrollable()));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 14));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(_orgCalls, greaterThan(before));
      await tester.pumpAndSettle();
      await _done(tester);
    });
  });

  testWidgets('Bibliothèque : retoucher l’onglet du bas remonte la liste active', (tester) async {
    final c = await _pump(tester, const LibraryScreen());
    await _slowDrag(tester, -400);
    expect(_offset(tester), greaterThan(300));
    c.read(tabReselectProvider.notifier).reselect(3);
    await tester.pumpAndSettle();
    expect(_offset(tester), 0);
    await _done(tester);
  });

  testWidgets('Tendances : tirer la liste pour actualiser', (tester) async {
    await _pump(tester, const RankingsScreen());
    final before = _rankingCalls;
    await tester.fling(_bodyScrollable, const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    expect(_rankingCalls, greaterThan(before));
    await tester.pumpAndSettle();
    await _done(tester);
  });
}
