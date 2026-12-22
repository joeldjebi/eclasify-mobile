import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/reference.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/player/subtitles.dart';
import 'package:eclesify/core/player/video_controller.dart';
import 'package:eclesify/core/prayer/intercession_models.dart';
import 'package:eclesify/core/prayer/intercession_repository.dart';
import 'package:eclesify/features/prayer/intercessor_screen.dart';
import 'package:eclesify/features/prayer/public_intercessor_screen.dart';
import 'package:eclesify/features/prayer/offering_screens.dart';
import 'package:eclesify/features/prayer/prayer_log_screen.dart';
import 'package:eclesify/core/prayer/offering_models.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';
import 'package:eclesify/core/prayer/prayer_repository.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/auth/login_screen.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/explore/search_screen.dart';
import 'package:eclesify/features/explore/theme_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/features/library/library_screen.dart';
import 'package:eclesify/core/lives/lives_state.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/live/live_widgets.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:eclesify/features/org/org_screen.dart';
import 'package:eclesify/features/player/player_screen.dart';
import 'package:eclesify/features/player/video_screen.dart';
import 'package:eclesify/features/prayer/my_prayers_screen.dart';
import 'package:eclesify/features/prayer/prayer_form_screen.dart';
import 'package:eclesify/features/prayer/prayer_wall_screen.dart';
import 'package:eclesify/features/profile/language_sheet.dart';
import 'package:eclesify/features/profile/my_seeds_screen.dart';
import 'package:eclesify/features/profile/profile_screen.dart';
import 'package:eclesify/features/rankings/rankings_screen.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/features/seed/seed_models.dart';
import 'package:eclesify/features/seed/seed_result_screen.dart';
import 'fake_reference.dart';
import 'fake_payments.dart';
import 'package:eclesify/core/api/pay_channels.dart';
import 'package:eclesify/features/seed/seed_pending_screen.dart';
import 'package:eclesify/features/seed/seed_screen.dart';
import 'fake_shop.dart';
import 'package:eclesify/core/api/shop.dart';
import 'package:eclesify/features/shop/my_orders_screen.dart';
import 'package:eclesify/features/shop/shop_order_screen.dart';
import 'package:eclesify/features/shop/shop_product_screen.dart';
import 'package:eclesify/features/series/series_screen.dart';
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import 'fake_comments.dart';
import 'fake_impact.dart';
import 'fake_lives.dart';
import 'fake_intercession.dart';
import 'fake_prayer.dart';

// Captures d'audit du design (clair et sombre, polices chargées) :
//   AUDIT_SHOTS=<dossier> [AUDIT_SUFFIX=_apres] flutter test test/audit_shots_test.dart
// Sans AUDIT_SHOTS, le test ne fait rien (il ne sert qu'à produire les images).

final _dir = Platform.environment['AUDIT_SHOTS'];
final _suffix = Platform.environment['AUDIT_SUFFIX'] ?? '';
const _key = ValueKey('audit-shot');

const _longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
final _org = OrgSummary(id: 'org-1', name: 'Ministère International de la Parole de Vie et de la Restauration', slug: 'vie', acronym: 'MIPVR', followerCount: 12800);
final _preacher = Person(id: 'p-1', name: 'Jean-Baptiste Kouassi-N’Guessan', title: 'Pasteur principal');
final _series = SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES');

Teaching _t(int i, {String? kind}) => Teaching(
      id: 't-$i',
      title: i == 1 ? _longTitle : 'Message numéro $i : ${i.isEven ? 'la prière' : 'la grâce'}',
      description: 'Une prédication sur la grâce de Dieu qui relève et transforme, à travers Jean 3 et Romains 8.',
      bibleReferences: const ['Jean 3:16', 'Romains 8:28'],
      episodeNumber: i,
      publishedAt: DateTime.now().subtract(Duration(days: i)),
      preacher: _preacher,
      series: _series,
      branchId: 'b-1',
      branchName: 'Cocody',
      org: _org,
      durationSec: 2580,
      mediaKind: kind ?? (i.isEven ? 'VIDEO' : 'AUDIO'),
      streamUrl: 'https://exemple.test/a.mp3',
      videoUrl: i.isEven ? 'https://exemple.test/v.mp4' : null,
      likeCount: i * 10,
      listenCount: 1234,
      rank: i,
    );

final _teachings = [for (var i = 1; i <= 14; i++) _t(i)];
final _preachers = [
  Preacher(id: 'p-1', name: _preacher.fullName, title: 'Pasteur principal', churches: [_org], followerCount: 12800, teachingCount: 146),
  Preacher(id: 'p-2', name: 'Grâce Bamba', churches: [_org], followerCount: 950, teachingCount: 12),
];

const _sampleVtt = '''WEBVTT

00:11:58.000 --> 00:12:03.000
La grâce de Dieu ne dépend pas de nos efforts,

00:12:03.500 --> 00:12:09.000
elle nous est offerte gratuitement en Jésus-Christ.

00:12:09.500 --> 00:12:14.000
C'est pourquoi nous pouvons nous approcher avec confiance.

00:12:14.500 --> 00:12:19.000
Lisons ensemble Romains 8, verset 28.
''';

Teaching _withSubs(Teaching t) => Teaching(
      id: t.id,
      title: t.title,
      description: t.description,
      bibleReferences: t.bibleReferences,
      episodeNumber: t.episodeNumber,
      publishedAt: t.publishedAt,
      preacher: t.preacher,
      series: t.series,
      branchId: t.branchId,
      branchName: t.branchName,
      org: t.org,
      durationSec: t.durationSec,
      mediaKind: t.mediaKind,
      streamUrl: t.streamUrl,
      videoUrl: t.videoUrl,
      language: 'en',
      subtitles: const [
        SubtitleTrack(language: 'fr', label: 'Français', translated: true, url: '/api/v1/teachings/t-2/subtitles/fr.vtt'),
        SubtitleTrack(language: 'en', label: 'English', url: '/api/v1/teachings/t-2/subtitles/en.vtt'),
      ],
    );

/// Message en français avec une version doublée en anglais (doublage humain).
Teaching _withDub(Teaching t) => Teaching(
      id: t.id,
      title: t.title,
      description: t.description,
      bibleReferences: t.bibleReferences,
      episodeNumber: t.episodeNumber,
      publishedAt: t.publishedAt,
      preacher: t.preacher,
      series: t.series,
      branchId: t.branchId,
      branchName: t.branchName,
      org: t.org,
      durationSec: t.durationSec,
      mediaKind: t.mediaKind,
      streamUrl: t.streamUrl,
      videoUrl: t.videoUrl,
      language: 'fr',
      hlsUrl: 'https://api.exemple.test/hls/jeton/video/master.m3u8',
      subtitles: const [SubtitleTrack(language: 'en', label: 'English', translated: true, url: '/api/v1/teachings/t-2/subtitles/en.vtt')],
      audioTracks: const [
        AudioTrack(language: 'fr', hlsUrl: 'https://api.exemple.test/hls/jeton/video/master.m3u8'),
        AudioTrack(language: 'en', original: false, dubbed: true, hlsUrl: 'https://api.exemple.test/hls/jeton/en/video/master.m3u8'),
      ],
    );

class _Offline extends EngagementRepository {
  _Offline() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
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
  Future<void> pause() async {}
  @override
  Future<void> skipBackward() async {}
  @override
  Future<void> skipForward() async {}
  @override
  Future<void> stop() async => state = const NowPlaying();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
  Future<void> close() async => state = const VideoSession();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

const _churches = [PrayerChurch(id: 'org-1', name: 'Église Source de Vie', slug: 'esv')];
const _needs = [PrayerNeed(slug: 'sante', label: 'Santé'), PrayerNeed(slug: 'famille', label: 'Famille')];
final _awa = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');
PrayerRequest _req(String id, PrayerStatus s) => PrayerRequest(
      id: id,
      church: _churches.first,
      need: _needs.first,
      text: 'Je confie la guérison de ma mère, hospitalisée depuis une semaine. Que la paix de Dieu nous garde.',
      status: s,
      prayedCount: s == PrayerStatus.received ? 0 : 3,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    );
WallPost _post(String id) => WallPost(
      id: id,
      text: 'Priez pour ma famille, nous traversons une période difficile. Que le Seigneur nous soutienne.',
      displayName: 'Marie',
      church: _churches.first,
      prayCount: 3,
      prayedByMe: false,
      mine: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    );

class _Cfg {
  const _Cfg({
    this.now,
    this.session,
    this.me,
    this.empty = false,
    this.fail = false,
    this.prayer,
    this.inter,
    this.history = true,
    this.psp = false,
  });
  final NowPlaying? now;
  final VideoSession? session;
  final Me? me;
  final bool empty;
  final bool fail;
  final FakePrayerRepository? prayer;
  final FakeIntercessionRepository? inter;
  final bool history;

  /// FineoPay PSP : moyens de paiement dans le devis (le dernier utilisé, MTN, est présélectionné)
  final bool psp;
}

Future<ProviderContainer> _pump(WidgetTester tester, Widget Function() home, Brightness brightness, _Cfg cfg, {bool shell = false}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    if (cfg.psp) 'pay.last_channel': 'mtn_ci',
    if (cfg.history)
      PlaybackHistoryNotifier.keyFor(null): jsonEncode([
        for (var i = 1; i <= 8; i++)
          HistoryEntry(
            id: 't-$i',
            title: 'Message numéro $i',
            orgId: 'org-1',
            orgName: _org.name,
            durationSec: 4100,
            seriesTitle: _series.title,
            lastPlayedAt: DateTime.now().subtract(Duration(minutes: i)),
            positionSec: i.isEven ? 754 : 0,
          ).toJson(),
      ]),
  });
  final prefs = await SharedPreferences.getInstance();
  final list = cfg.empty ? <Teaching>[] : _teachings;
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    referenceRepositoryProvider.overrideWithValue(FakeReferenceRepository()),
    paymentGatewayProvider.overrideWithValue(FakePaymentGateway(psp: cfg.psp, pspNoUrl: cfg.psp)),
    countriesProvider.overrideWith((ref) async => [
      Country(iso2: 'CI', name: 'Côte d’Ivoire', phoneCode: '+225', phoneLength: 10, currencySymbol: 'FCFA', suggestedAmounts: const [1000, 2000, 10000, 20000], minAmount: 100, maxAmount: 1000000, paymentMethods: const []),
    ]),
    shopGatewayProvider.overrideWithValue(FakeShopGateway(psp: cfg.psp, statuses: const ['PAID'], mineOrders: [
      FakeShopGateway.sampleOrder('PAID'),
      FakeShopGateway.sampleOrder('PENDING_PAYMENT', id: 'o2', number: 'CMD-0043', at: DateTime(2026, 12, 20)),
      FakeShopGateway.sampleOrder('PICKED_UP', id: 'o3', number: 'CMD-0039', at: DateTime(2026, 12, 10)),
    ])),
    ...impactOverrides(
      impact: FakeImpactRepository(needsItems: sampleNeeds, featuredItems: [for (final t in list.take(3)) sampleTestimony('tm-${t.id}', teaching: t)]),
      churches: cfg.empty ? [] : [_org],
      recent: list,
    ),
    meProvider.overrideWithValue(cfg.me),
    homePoolProvider.overrideWith((ref) async {
      if (cfg.fail) throw ApiException('Réseau indisponible', 0);
      return list;
    }),
    rankingProvider.overrideWith((ref, q) async => RankingResult(list)),
    preachersProvider.overrideWith((ref) async => _preachers),
    engagementProvider.overrideWith((ref) => _Offline()),
    themesProvider.overrideWith((ref) async => defaultThemes),
    organizationsProvider.overrideWith((ref, q) async => Paginated(items: [_org], total: 1)),
    orgTeachingsProvider.overrideWith((ref, id) async => list),
    orgMessagesProvider.overrideWith((ref, id) async => list),
    searchTeachingsProvider.overrideWith((ref, q) async => list),
    searchPreachersProvider.overrideWith((ref, q) async => _preachers),
    themeTeachingsProvider.overrideWith((ref, slug) async {
      if (cfg.fail) throw ApiException('Réseau indisponible', 0);
      return list;
    }),
    organizationProvider.overrideWith((ref, slug) async => OrgDetail(
          org: _org,
          branches: [BranchSummary(id: 'b-1', name: 'Cocody', city: 'Abidjan')],
          series: [_series],
          preachers: [_preacher],
        )),
    seriesProvider.overrideWith((ref, id) async => SeriesDetail(
          series: _series,
          org: _org,
          description: 'Un parcours en plusieurs épisodes pour poser les bases de la vie chrétienne : la prière, la Parole et le service.',
          teachings: list,
        )),
    commentsRepositoryProvider.overrideWithValue(FakeComments(page: sampleComments())),
    subtitleFetcherProvider.overrideWithValue((_) async => _sampleVtt),
    playerProvider.overrideWith(() => _FakePlayer(cfg.now ?? const NowPlaying())),
    videoProvider.overrideWith(() => _FakeVideo(cfg.session ?? const VideoSession())),
    if (cfg.prayer != null) prayerRepositoryProvider.overrideWithValue(cfg.prayer!),
    if (cfg.inter != null) intercessionRepositoryProvider.overrideWithValue(cfg.inter!),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    routes: [
      if (shell)
        StatefulShellRoute.indexedStack(
          builder: (_, _, s) => AppShell(shell: s),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => home())]),
            for (final tab in ['explore', 'trends', 'library']) StatefulShellBranch(routes: [GoRoute(path: '/$tab', builder: (_, _) => const SizedBox())]),
          ],
        )
      else
        GoRoute(path: '/', builder: (_, _) => home()),
      GoRoute(path: '/t/:id', builder: (_, _) => const SizedBox()),
    ],
  );
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(brightness),
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      builder: (context, child) => RepaintBoundary(key: _key, child: child!),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 600));
  return container;
}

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

Future<void> _shot(WidgetTester tester, String name, Brightness b) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_dir/${name}_${b == Brightness.dark ? 'sombre' : 'clair'}$_suffix.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _drag(WidgetTester tester, double dy) async {
  final g = await tester.startGesture(const Offset(200, 500));
  for (var i = 0; i < 10; i++) {
    await g.moveBy(Offset(0, dy / 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await g.up();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    if (_dir != null) await _loadFonts();
  });

  void shoot(
    String name,
    Widget Function() home, {
    _Cfg cfg = const _Cfg(),
    bool shell = false,
    Future<void> Function(WidgetTester, ProviderContainer)? after,
    String? second,
  }) {
    if (_dir == null) return;
    for (final b in Brightness.values) {
      testWidgets('$name ${b.name}', (tester) async {
        final c = await _pump(tester, home, b, cfg, shell: shell);
        if (after != null) await after(tester, c);
        await _shot(tester, name, b);
        if (second != null) {
          await _drag(tester, -700);
          await _shot(tester, second, b);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  }

  final playing = NowPlaying(teaching: _teachings.first, playing: true, position: const Duration(minutes: 12), duration: const Duration(minutes: 68));

  shoot('accueil_haut', () => const HomeScreen(), second: 'accueil_defile');
  shoot('explorer', () => const ExploreScreen());
  shoot('theme', () => const ThemeScreen(slug: 'sante'));
  shoot('recherche', () => const SearchScreen(), after: (t, c) async {
    await t.enterText(find.byType(EditableText).first, 'grâce');
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  });
  shoot('tendances', () => const RankingsScreen());
  for (final tab in ['recent', 'favorites', 'downloads', 'subscriptions']) {
    shoot('bibliotheque_$tab', () => const LibraryScreen(), after: (t, c) async {
      c.read(libraryTabProvider.notifier).set(tab);
      await t.pump(const Duration(milliseconds: 400));
    });
  }
  shoot('eglise', () => const OrgScreen(slug: 'vie'), second: 'eglise_defile');
  // Boutique : onglet de l'église, fiche produit, commande payée (code et QR), « Mes achats »
  shoot('boutique_eglise', () => const OrgScreen(slug: 'vie', initialTab: 'shop'));
  shoot('boutique_produit', () => const ShopProductScreen(id: 'p1'), cfg: _Cfg(me: _awa));
  shoot('boutique_resultat', () => ShopOrderScreen(orderId: 'o1', order: FakeShopGateway.sampleOrder('PAID')), cfg: _Cfg(me: _awa));
  shoot('boutique_mes_achats', () => const MyOrdersScreen(), cfg: _Cfg(me: _awa));
  // Église en direct : anneau + pastille sur l'accueil, l'exploration, bandeau sur la page de l'église
  Future<void> goLive(WidgetTester t, ProviderContainer c) async {
    c.read(livesProvider.notifier).replaceAll([live('l1')]);
    await t.pump(const Duration(milliseconds: 400));
  }

  shoot(
    'avatars_direct',
    () => Scaffold(
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            OrgCircle(org: _org),
            OrgCircle(org: OrgSummary(id: 'org-2', name: 'Église Source de Vie', slug: 'esv', acronym: 'ESV')),
          ]),
          const SizedBox(height: 24),
          OrgListTile(org: _org),
          OrgListTile(org: OrgSummary(id: 'org-2', name: 'Église Source de Vie', slug: 'esv', acronym: 'ESV')),
          InsetGroup(children: [
            InsetRow(leading: LiveOrgAvatar(orgId: 'org-1', name: _org.name, acronym: 'MIPVR', size: 40), title: _org.name, subtitle: 'Ministère vérifié'),
          ]),
        ]),
      ),
    ),
    after: goLive,
  );
  shoot('accueil_direct', () => const HomeScreen(), after: goLive, second: 'accueil_direct_defile');
  shoot('explorer_direct', () => const ExploreScreen(), after: goLive);
  shoot('eglise_direct', () => const OrgScreen(slug: 'vie'), after: goLive, second: 'eglise_direct_defile');
  shoot('serie', () => const SeriesScreen(id: 's-1'));
  shoot('lecteur_audio', () => const PlayerScreen(), cfg: _Cfg(now: playing));
  shoot('lecteur_video', () => const VideoScreen(), cfg: _Cfg(session: VideoSession(teaching: _teachings[1], controller: _readyController())));
  // Sous-titres automatiques : vidéo (langue du message : anglais, app en français : activés par défaut), audio avec transcription, menu
  shoot('sous_titres_video', () => const VideoScreen(), cfg: _Cfg(session: VideoSession(teaching: _withSubs(_teachings[1]), controller: _readyController())), after: (t, c) async {
    // Commandes masquées (touche sur l'image) : la ligne de sous-titre est bien visible
    await t.tapAt(const Offset(100, 200));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  });
  shoot('sous_titres_menu', () => const VideoScreen(), cfg: _Cfg(session: VideoSession(teaching: _withSubs(_teachings[1]), controller: _readyController())), after: (t, c) async {
    await t.tap(find.byKey(const ValueKey('subtitles-button')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  shoot('sous_titres_audio_transcription', () => const PlayerScreen(), cfg: _Cfg(now: NowPlaying(teaching: _withSubs(_teachings[1]), playing: true, position: const Duration(minutes: 12, seconds: 5), duration: const Duration(minutes: 68))), after: (t, c) async {
    await t.tap(find.byKey(const ValueKey('transcript-button')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  // Doublage humain : menu « Langue audio » (vidéo et audio) et badge « Doublé EN » sur la fiche
  shoot('doublage_menu_video', () => const VideoScreen(), cfg: _Cfg(session: VideoSession(teaching: _withDub(_teachings[1]), controller: _readyController())), after: (t, c) async {
    await t.tap(find.byKey(const ValueKey('audio-language-button')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  shoot('doublage_menu_audio', () => const PlayerScreen(),
      cfg: _Cfg(now: NowPlaying(teaching: _withDub(_teachings[1]), playing: true, position: const Duration(minutes: 12, seconds: 5), duration: const Duration(minutes: 68), audioLanguage: 'fr')),
      after: (t, c) async {
    await t.tap(find.byIcon(CupertinoIcons.ellipsis));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const ValueKey('audio-language-option')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  shoot('doublage_badge', () => const VideoScreen(), cfg: _Cfg(session: VideoSession(teaching: _withDub(_teachings[1]), controller: _readyController())));
  shoot('mini_lecteur', () => const HomeScreen(), shell: true, cfg: _Cfg(now: playing));
  shoot('profil', () => const ProfileScreen(), cfg: _Cfg(me: _awa));
  shoot('langue', () => const ProfileScreen(), cfg: _Cfg(me: _awa), after: (t, c) async {
    unawaited(showLanguageSheet(t.element(find.byType(ProfileScreen))));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  shoot('connexion', () => const LoginScreen());
  final prayer = FakePrayerRepository(
    churchList: _churches,
    needList: _needs,
    mine: [_req('r1', PrayerStatus.prayed), _req('r2', PrayerStatus.received)],
    wallPages: [
      [_post('p1'), _post('p2'), _post('p3')],
    ],
  );
  shoot('priere_formulaire', () => const PrayerFormScreen(), cfg: _Cfg(me: _awa, prayer: prayer));
  shoot('priere_mes_demandes', () => const MyPrayersScreen(), cfg: _Cfg(me: _awa, prayer: prayer));
  // Intercesseurs : formulaire (consentement), mes demandes avec « Ils prient pour vous », espace intercesseur
  final withInter = PrayerRequest(
    id: 'ri',
    church: const PrayerChurch(id: '', name: ''),
    text: 'Je confie la guérison de ma mère, hospitalisée depuis une semaine. Que la paix de Dieu nous garde.',
    toIntercessors: true,
    committedCount: 2,
    maxIntercessors: 3,
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    intercessors: const [
      PrayerIntercessor(
          id: 'i1', displayName: 'Paul Kouassi', churchName: 'Église Source de Vie', mode: CommitMode.daily, days: 7, times: ['05:00', '21:00'], note: 'Je prie avec foi pour votre maman.', checkIns: 3,
          attendance: Attendance(planned: 12, due: 12, prayed: 9, missed: 3, rate: 75)),
      PrayerIntercessor(id: 'i2', displayName: 'Ruth Amani', mode: CommitMode.once, times: ['20:00'], inactive: true, status: CommitStatus.completed, endReason: 'ANSWERED', checkIns: 1),
    ],
  );
  final interPrayer = FakePrayerRepository(churchList: _churches, needList: _needs, mine: [withInter]);
  const subject = IntercessionSubject(
    id: 's1',
    text: 'Je confie la guérison de ma mère, hospitalisée depuis une semaine. Que la paix de Dieu nous garde.',
    need: PrayerNeed(slug: 'sante', label: 'Santé'),
    displayName: 'Marie',
    committedCount: 1,
    maxIntercessors: 3,
  );
  const fullSubject = IntercessionSubject(id: 's2', text: 'Un emploi pour mon frère.', displayName: 'Un fidèle', committedCount: 3, maxIntercessors: 3, full: true);
  final inter = FakeIntercessionRepository(
    me: const Intercessor(id: 'ic', displayName: 'Sœur Marie', status: IntercessorStatus.verified, stats: IntercessorStats(activeCommitments: 1, checkIns: 4, attendanceRate: 75)),
    subjectPages: [
      [subject, fullSubject],
    ],
    commitments: [
      IntercessionCommitment(id: 'c1', subject: subject, mode: CommitMode.daily, days: 7, times: const ['05:00', '12:00', '21:00'], checkInsCount: 2,
          attendance: const Attendance(planned: 21, due: 4, prayed: 3, missed: 1, rate: 75),
          todaySlots: const [PrayerSlot(time: '05:00', state: SlotState.prayed), PrayerSlot(time: '12:00', state: SlotState.missed), PrayerSlot(time: '18:00', open: true), PrayerSlot(time: '21:00')]),
    ],
  );
  shoot('priere_formulaire_intercesseurs', () => const PrayerFormScreen(), cfg: _Cfg(me: _awa, prayer: interPrayer), after: (t, c) async {
    await t.tap(find.text('Les deux'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('consent-intercessors')));
    await t.pump(const Duration(milliseconds: 400));
  });
  final tmr = DateTime.now().add(const Duration(days: 1));
  final scheduled = PrayerRequest(
    id: 'rs',
    church: const PrayerChurch(id: '', name: ''),
    text: 'Je confie la guérison de ma mère, hospitalisée depuis une semaine.',
    toIntercessors: true,
    committedCount: 2,
    maxIntercessors: 3,
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
    intercessors: [
      PrayerIntercessor(id: 'i1', displayName: 'Dje-Bi Koné', churchName: 'Église Source de Vie', mode: CommitMode.daily, days: 7, times: const ['06:00', '21:00'], timezone: 'Pacific/Auckland', checkIns: 4,
          attendance: const Attendance(planned: 14, due: 5, prayed: 4, missed: 1, rate: 80), nextSlotAt: DateTime(tmr.year, tmr.month, tmr.day, 6).toUtc()),
      PrayerIntercessor(id: 'i2', displayName: 'Ruth Amani', mode: CommitMode.once, times: const ['20:00'], nextSlotAt: DateTime.now().add(const Duration(minutes: 30)).toUtc()),
    ],
  );
  PrayerLogEntry logE(String id, PrayerLogType t, int h, {String? slot, String? reason, String who = 'Dje-Bi Koné'}) => PrayerLogEntry(
      id: id, type: t, at: DateTime(2026, 12, 18, 21, 4).subtract(Duration(hours: h)), intercessor: OfferingLogWho(id: 'i1', displayName: who), slotTime: slot, endReason: reason);
  final logPrayer = FakePrayerRepository(churchList: _churches, mine: [scheduled])
    ..logPages = [
      [
        logE('a', PrayerLogType.prayed, 0, slot: '21:00'),
        logE('b', PrayerLogType.prayed, 15, slot: '06:00'),
        logE('c', PrayerLogType.committed, 40, who: 'Ruth Amani'),
        logE('d', PrayerLogType.ended, 70, reason: 'WITHDRAWN', who: 'Marc Yao'),
      ],
    ];
  shoot('priere_programme', () => const PrayerDetailScreen(id: 'rs'), cfg: _Cfg(me: _awa, prayer: logPrayer, inter: inter), after: (t, c) async {
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -380));
    await t.pump(const Duration(milliseconds: 400));
  });
  shoot('priere_historique', () => const PrayerLogScreen(id: 'rs'), cfg: _Cfg(me: _awa, prayer: logPrayer, inter: inter));
  shoot('priere_detail_intercesseurs', () => const PrayerDetailScreen(id: 'ri'), cfg: _Cfg(me: _awa, prayer: interPrayer, inter: inter));
  final openReq = PrayerRequest(id: 'ro', church: _churches.first, text: 'Un emploi pour mon frère, sans travail depuis un an.', createdAt: DateTime.now().subtract(const Duration(days: 4)));
  final answeredReq = PrayerRequest(
    id: 'ra',
    church: _churches.first,
    text: 'Un emploi pour mon frère, sans travail depuis un an.',
    status: PrayerStatus.answered,
    createdAt: DateTime.now().subtract(const Duration(days: 4)),
    testimony: const PrayerTestimony(id: 't', text: 'Mon frère a trouvé un emploi stable. Gloire à Dieu !', thanksNote: 'Merci à tous ceux qui ont prié.', publicConsent: true, status: TestimonyStatus.pending),
  );
  shoot('priere_exaucement', () => const PrayerDetailScreen(id: 'ro'), cfg: _Cfg(me: _awa, prayer: FakePrayerRepository(churchList: _churches, mine: [openReq])), after: (t, c) async {
    await t.tap(find.byKey(const ValueKey('mark-answered')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  });
  shoot('priere_temoignage', () => const PrayerDetailScreen(id: 'ra'), cfg: _Cfg(me: _awa, prayer: FakePrayerRepository(churchList: _churches, mine: [answeredReq])));
  final publicInter = FakeIntercessionRepository(
    publicDetail: PublicIntercessorDetail(
      profile: PublicIntercessor(
        id: 'i1',
        displayName: 'Paul Kouassi',
        bio: 'Intercesseur depuis vingt ans, je prie chaque matin pour les familles et les malades.',
        church: const PrayerChurch(id: 'o', name: 'Église Source de Vie', slug: 'esv'),
        countryName: 'Côte d’Ivoire',
        since: DateTime(2026, 3, 5),
        stats: const PublicStats(requestsCarried: 12, answered: 5, attendanceRate: 88),
      ),
      testimonies: [
        PublicTestimony(id: 't1', text: 'Dieu a guéri ma mère après trois semaines de prière. Merci Paul !', displayName: 'Marie', createdAt: DateTime.now().subtract(const Duration(days: 9))),
        PublicTestimony(id: 't2', text: 'Mon frère a trouvé un emploi.', displayName: 'Anonyme', createdAt: DateTime.now().subtract(const Duration(days: 20))),
      ],
    ),
  );
  shoot('intercesseur_page_publique', () => const PublicIntercessorScreen(id: 'i1'), cfg: _Cfg(me: _awa, inter: publicInter));
  final offerReq = PrayerRequest(
    id: 'rf',
    church: _churches.first,
    text: 'Un emploi pour mon frère.',
    status: PrayerStatus.answered,
    toIntercessors: true,
    testimony: const PrayerTestimony(id: 't', text: 'Mon frère a trouvé un emploi.'),
    intercessors: const [PrayerIntercessor(id: 'i1', displayName: 'Paul Kouassi', times: ['05:00'], canOffer: true, offeredTotal: 1000)],
  );
  final offerInter = FakeIntercessionRepository(
    walletData: const IntercessorWallet(
      balance: 15000,
      available: 10000,
      pending: 5000,
      totalReceived: 32000,
      kycStatus: 'VERIFIED',
      canWithdraw: true,
      minWithdrawal: 1000,
      offerings: [WalletOffering(id: 'w1', amount: 5000, from: 'Marie', message: 'Merci pour vos prières !'), WalletOffering(id: 'w2', amount: 2000, from: 'Un fidèle')],
      withdrawals: [WalletWithdrawal(id: 'x1', status: 'REQUESTED', amount: 5000, operator: 'MTN MoMo', destination: '+225 ** ** 11 22')],
    ),
  );
  shoot('offrande_formulaire', () => const OfferingScreen(requestId: 'rf', intercessorId: 'i1'), cfg: _Cfg(me: _awa, prayer: FakePrayerRepository(churchList: _churches, mine: [offerReq]), inter: offerInter), after: (t, c) async {
    await t.tap(find.byKey(const ValueKey('offer-amount-2000')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
  });
  shoot('portefeuille', () => const IntercessorWalletScreen(), cfg: _Cfg(me: _awa, inter: offerInter));
  shoot('identite_kyc', () => const KycScreen(), cfg: _Cfg(me: _awa, inter: offerInter));
  shoot('intercesseur_sujets', () => const IntercessorScreen(), cfg: _Cfg(me: _awa, prayer: interPrayer, inter: inter));
  shoot('intercesseur_engagements', () => const IntercessorScreen(initialTab: IntercessorTab.commitments), cfg: _Cfg(me: _awa, prayer: interPrayer, inter: inter));
  WallPost wp(String id, String who, {bool church = false, int? count, int pray = 4}) => WallPost(
      id: id,
      text: 'Priez pour ma famille, nous traversons une période difficile. Que le Seigneur nous soutienne.',
      displayName: who,
      church: church ? _churches.first : const PrayerChurch(id: '', name: ''),
      toIntercessors: true,
      intercessorsCount: count,
      prayCount: pray,
      createdAt: DateTime.now().subtract(const Duration(hours: 5)));
  final wallInter = FakePrayerRepository(churchList: _churches, needList: _needs, wallPages: [
    [wp('w1', 'Marie', count: 3), wp('w2', 'Anonyme', church: true, count: 1), wp('w3', 'Jean', count: 0, pray: 9)],
  ]);
  shoot('mur_intercesseurs', () => const PrayerWallScreen(), cfg: _Cfg(me: _awa, prayer: wallInter));
  shoot('priere_formulaire_mur_intercesseurs', () => const PrayerFormScreen(), cfg: _Cfg(me: _awa, prayer: wallInter), after: (t, c) async {
    await t.tap(find.text('Les intercesseurs'));
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.byKey(const ValueKey('switch-wall')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('switch-wall')));
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.byKey(const ValueKey('prayer-wall-text')));
    await t.pump(const Duration(milliseconds: 600));
  });
  shoot('priere_mur', () => const PrayerWallScreen(), cfg: _Cfg(me: _awa, prayer: prayer));
  // FineoPay PSP : choix du moyen de paiement (semence, produit) et instructions sans page de paiement
  Future<void> quotes(WidgetTester t, ProviderContainer c) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
  }

  shoot('semence', () => SeedScreen(teachingId: 't-1', target: _teachings.first), cfg: _Cfg(me: _awa), after: quotes, second: 'semence_bas');
  shoot('psp_semence', () => SeedScreen(teachingId: 't-1', target: _teachings.first), cfg: _Cfg(me: _awa, psp: true), after: quotes, second: 'psp_semence_bas');
  shoot('psp_produit', () => const ShopProductScreen(id: 'p1'), cfg: _Cfg(me: _awa, psp: true), after: quotes, second: 'psp_produit_bas');
  shoot(
    'psp_instructions',
    () => SeedPendingScreen(
      seedId: 's1',
      seed: FakePaymentGateway.seed('PENDING', noUrl: true, provider: 'FINEOPAY_PSP', validationData: const [ValidationItem(method: 'ussd', data: '*144*4*1#')]),
    ),
    cfg: _Cfg(me: _awa, psp: true),
  );
  shoot('semence_resultat', () => SeedResultScreen(seed: FakePaymentGateway.seed('SUCCEEDED', amount: 2000)), cfg: _Cfg(me: _awa));
  shoot('semences', () => const Scaffold(body: MySeedsScreen()), cfg: _Cfg(me: _awa), after: (t, c) async {
    c.read(seedsProvider.notifier).add(SeedRecord(
        reference: 'r1', title: 'La croix', orgName: 'Église Source de Vie · Cocody', seed: 'Dîme', amount: 5000, symbol: 'F', method: 'ORANGE_MONEY', at: DateTime.now(), success: true));
    await t.pump(const Duration(milliseconds: 400));
  });
  shoot('etat_vide_accueil', () => const HomeScreen(), cfg: const _Cfg(empty: true, history: false));
  shoot('etat_erreur_accueil', () => const HomeScreen(), cfg: const _Cfg(fail: true, history: false));
  shoot('etat_erreur_theme', () => const ThemeScreen(slug: 'sante'), cfg: const _Cfg(fail: true));

  test('captures', () {}, skip: _dir == null ? 'AUDIT_SHOTS non défini' : false);
}
