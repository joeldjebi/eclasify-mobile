import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/engagement.dart';
import 'package:eclesify/core/api/engagement_state.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/lives/live_models.dart';
import 'package:eclesify/core/lives/lives_state.dart';
import 'package:eclesify/core/player/player_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/home/home_screen.dart';
import 'package:eclesify/features/live/live_embed.dart';
import 'package:eclesify/features/live/live_screen.dart';
import 'package:eclesify/features/live/live_widgets.dart';
import 'package:eclesify/features/org/org_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_lives.dart';
import 'fake_impact.dart';

// Directs à l'écran : rangée « En direct » de l'accueil, badge LIVE (Explorer), écran du direct
// pour chaque plateforme (lecteur intégré simulé), clair et sombre, texte 1× et 1,6×.

final _org = OrgSummary(
  id: 'org-1',
  name: 'Ministère International de la Parole de Vie et de la Restauration',
  slug: 'vie',
  acronym: 'MIPVR',
);
final _preacher = Person(id: 'p-1', name: 'Jean-Baptiste Kouassi-N’Guessan');

Teaching _t(String id) => Teaching(
  id: id,
  title: 'La grâce qui transforme $id',
  bibleReferences: const [],
  publishedAt: DateTime.now().subtract(const Duration(days: 3)),
  preacher: _preacher,
  branchId: 'b-1',
  branchName: 'Cocody',
  org: _org,
  durationSec: 2580,
);

class _OfflineEngagement extends EngagementRepository {
  _OfflineEngagement() : super(ApiClient(TokenStore()), CatalogRepository(ApiClient(TokenStore())));
  @override
  Future<void> setFollowOrganization(String orgId, bool follow) async {}
}

/// Lecteur intégré simulé : montre la plateforme, permet de simuler un échec.
class _FakeEmbeds {
  final built = <String>[];
  final disposed = <String>[];
  VoidCallback? fail;

  Widget call(LivePublic live, VoidCallback onFailed) {
    built.add(live.platform.api);
    fail = onFailed;
    return _FakeEmbed(key: ValueKey('fake-embed-${live.platform.api}'), onDispose: () => disposed.add(live.id));
  }
}

class _FakeEmbed extends StatefulWidget {
  const _FakeEmbed({super.key, required this.onDispose});
  final VoidCallback onDispose;
  @override
  State<_FakeEmbed> createState() => _FakeEmbedState();
}

class _FakeEmbedState extends State<_FakeEmbed> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Color(0xFF000000));
}

/// Lecture Eclesify en cours (pour vérifier la pause quand un direct démarre à l'écran).
class _FakePlayer extends Notifier<NowPlaying> implements PlayerController {
  int pauses = 0;
  @override
  NowPlaying build() => const NowPlaying(playing: true);
  @override
  Future<void> pause() async => pauses++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget home, {
  double scale = 1,
  Brightness brightness = Brightness.light,
  List<LivePublic> lives = const [],
  List<Override> extra = const [],
  bool router = false,
}) async {
  tester.view.physicalSize = const Size(375, 812) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      ...impactOverrides(),
      meProvider.overrideWithValue(null),
      homePoolProvider.overrideWith((ref) async => [_t('t-1'), _t('t-2')]),
      rankingProvider.overrideWith((ref, q) async => RankingResult([_t('t-1'), _t('t-2')])),
      preachersProvider.overrideWith((ref) async => const []),
      engagementProvider.overrideWith((ref) => _OfflineEngagement()),
      themesProvider.overrideWith((ref) async => defaultThemes),
      organizationsProvider.overrideWith((ref, q) async => Paginated(items: [_org], total: 1)),
      orgTeachingsProvider.overrideWith((ref, id) async => [_t('t-1')]),
      liveNotificationsBackendProvider.overrideWithValue(FakeNotifications()),
      appInForegroundProvider.overrideWithValue(() => true),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  if (lives.isNotEmpty) container.read(livesProvider.notifier).replaceAll(lives);
  final theme = buildTheme(brightness);
  Widget scaled(BuildContext context, Widget? child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: router
          ? MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
              theme: theme,
              builder: scaled,
              routerConfig: GoRouter(
                initialLocation: '/',
                routes: [
                  GoRoute(path: '/', builder: (_, _) => home),
                  GoRoute(
                    path: '/live/:id',
                    builder: (_, s) => LiveScreen(id: s.pathParameters['id']!),
                  ),
                ],
              ),
            )
          : MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: theme, builder: scaled, home: home),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final upcomingAt = DateTime.now().add(const Duration(hours: 5));

  group('accueil', () {
    testWidgets('sans direct : ni « En direct » ni « À venir »', (tester) async {
      await _pump(tester, const HomeScreen());
      expect(find.text('En direct'), findsNothing);
      expect(find.text('À venir'), findsNothing);
      expect(find.byKey(const ValueKey('live-badge')), findsNothing);
      await _done(tester);
    });

    for (final brightness in Brightness.values) {
      for (final scale in [1.0, AppTextScale.max]) {
        testWidgets('rangée « En direct » tout en haut du fil, puis « À venir » (${brightness.name}, $scale×)', (tester) async {
          await _pump(
            tester,
            const HomeScreen(),
            scale: scale,
            brightness: brightness,
            lives: [
              live('l1'),
              live('l2', platform: 'FACEBOOK', orgId: 'org-2'),
              live('l3', status: 'SCHEDULED', scheduledAt: upcomingAt),
            ],
          );
          expect(find.text('En direct'), findsOneWidget);
          expect(find.byType(LiveCard), findsNWidgets(2));
          expect(find.byKey(const ValueKey('live-badge')), findsWidgets);
          expect(find.text('À venir'), findsOneWidget);
          expect(find.byType(UpcomingLiveRow), findsOneWidget);
          // Au-dessus des puces de filtre et du fil
          final row = tester.getRect(find.byKey(const ValueKey('home-live-row')));
          final verse = tester.getRect(find.byKey(const ValueKey('home-verse')));
          expect(row.top, greaterThan(verse.bottom));
          final chips = tester.getRect(find.text('Tout'));
          expect(chips.top, greaterThan(row.bottom));
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -600), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 100));
          await _done(tester);
        });
      }
    }

    testWidgets('un direct qui commence apparaît en temps réel', (tester) async {
      final container = await _pump(tester, const HomeScreen());
      expect(find.byType(LiveCard), findsNothing);
      container.read(livesProvider.notifier).upsert(live('l1'));
      await tester.pump();
      expect(find.byType(LiveCard), findsOneWidget);
      container.read(livesProvider.notifier).remove('l1');
      await tester.pump();
      expect(find.byType(LiveCard), findsNothing);
      await _done(tester);
    });
  });

  testWidgets('Explorer : badge LIVE sur l’église en direct', (tester) async {
    await _pump(tester, const ExploreScreen(), lives: [live('l1')]);
    final tile = find.byType(OrgListTile);
    for (var i = 0; i < 8 && tile.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tile, findsWidgets);
    expect(find.descendant(of: tile.first, matching: find.byType(LiveBadge)), findsOneWidget);
    await _done(tester);
  });

  for (final brightness in Brightness.values) {
    testWidgets('page d’église : anneau LIVE, bandeau « En direct maintenant », directs à venir (${brightness.name}, 1,6×)', (
      tester,
    ) async {
      await _pump(
        tester,
        const OrgScreen(slug: 'vie'),
        scale: AppTextScale.max,
        brightness: brightness,
        lives: [
          live('l1'),
          live('l2', status: 'SCHEDULED', scheduledAt: upcomingAt),
        ],
        extra: [
          organizationProvider.overrideWith(
            (ref, slug) async => OrgDetail(org: _org, branches: const [], series: const [], preachers: const []),
          ),
        ],
      );
      expect(find.byType(LiveAvatarRing), findsOneWidget);
      expect(find.byKey(const ValueKey('org-live-banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('remind-l2')), findsOneWidget);
      await _done(tester);
    });
  }

  group('église en direct : avatars et page détail', () {
    var embeds = _FakeEmbeds();
    setUp(() => embeds = _FakeEmbeds());
    final liveName = '${_org.name}, en direct';

    testWidgets('liveOrgIdsProvider : suit les directs en cours (pas les à venir ni les terminés)', (tester) async {
      final c = await _pump(tester, const SizedBox());
      expect(c.read(liveOrgIdsProvider), isEmpty);
      c.read(livesProvider.notifier).upsert(live('l1'));
      c.read(livesProvider.notifier).upsert(live('l2', orgId: 'org-2', status: 'SCHEDULED', scheduledAt: upcomingAt));
      expect(c.read(liveOrgIdsProvider), {'org-1'});
      c.read(livesProvider.notifier).remove('l1');
      expect(c.read(liveOrgIdsProvider), isEmpty);
      await _done(tester);
    });

    for (final brightness in Brightness.values) {
      testWidgets('OrgCircle en direct : anneau, pastille « EN DIRECT », libellé, toucher ouvre le live (${brightness.name})', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          Scaffold(body: Center(child: OrgCircle(org: _org))),
          router: true,
          brightness: brightness,
          lives: [live('l1')],
          extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
        );
        expect(find.byType(LiveAvatarRing), findsOneWidget);
        expect(find.byKey(const ValueKey('live-badge')), findsOneWidget);
        expect(find.text('EN DIRECT'), findsOneWidget);
        expect(find.bySemanticsLabel(liveName), findsOneWidget);
        await tester.tap(find.byType(LiveAvatarRing));
        await tester.pump(const Duration(milliseconds: 600));
        expect(embeds.built, ['YOUTUBE'], reason: 'l’écran du direct s’est ouvert');
        handle.dispose();
        await _done(tester);
      });
    }

    testWidgets('OrgCircle sans direct : ni anneau ni pastille, libellé simple ; il apparaît en temps réel', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await _pump(tester, Scaffold(body: Center(child: OrgCircle(org: _org))));
      expect(find.byType(LiveAvatarRing), findsNothing);
      expect(find.byKey(const ValueKey('live-badge')), findsNothing);
      expect(find.bySemanticsLabel(_org.name), findsOneWidget);
      c.read(livesProvider.notifier).upsert(live('l1'));
      await tester.pump();
      expect(find.byKey(const ValueKey('live-badge')), findsOneWidget);
      expect(find.bySemanticsLabel(liveName), findsOneWidget);
      handle.dispose();
      await _done(tester);
    });

    testWidgets('page d’église : bandeau « En direct » sous l’en-tête, sur tous les onglets ; Regarder ouvre le plus récent', (tester) async {
      final older = LivePublic.fromJson({...liveJson('l-old', title: 'Ancien direct'), 'startedAt': DateTime.now().toUtc().subtract(const Duration(hours: 3)).toIso8601String()});
      await _pump(
        tester,
        const OrgScreen(slug: 'vie'),
        router: true,
        lives: [older, live('l-new')],
        extra: [
          liveEmbedBuilderProvider.overrideWithValue(embeds.call),
          organizationProvider.overrideWith((ref, slug) async => OrgDetail(org: _org, branches: const [], series: const [], preachers: const [])),
        ],
      );
      expect(find.byKey(const ValueKey('org-live-banner')), findsOneWidget);
      expect(find.text('Regarder'), findsOneWidget);
      expect(find.textContaining('Culte d’adoration'), findsOneWidget);
      expect(find.text('Ancien direct'), findsNothing);
      // Visible aussi sur l'onglet « À propos »
      await tester.tap(find.text('À propos'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('org-live-banner')), findsOneWidget);
      await tester.tap(find.text('Regarder'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(embeds.built, ['YOUTUBE'], reason: 'l’écran du direct s’est ouvert');
      await _done(tester);
    });

    testWidgets('page d’église sans direct : pas de bandeau', (tester) async {
      await _pump(tester, const OrgScreen(slug: 'vie'), extra: [
        organizationProvider.overrideWith((ref, slug) async => OrgDetail(org: _org, branches: const [], series: const [], preachers: const [])),
      ]);
      expect(find.byKey(const ValueKey('org-live-banner')), findsNothing);
      await _done(tester);
    });
  });

  group('écran du direct', () {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, AppTextScale.max]) {
        testWidgets('YouTube : lecteur intégré 16:9, église, Faire un don et Partager (${brightness.name}, $scale×)', (tester) async {
          final embeds = _FakeEmbeds();
          await _pump(
            tester,
            const LiveScreen(id: 'l1'),
            scale: scale,
            brightness: brightness,
            lives: [live('l1')],
            extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
          );
          expect(embeds.built, ['YOUTUBE']);
          final player = tester.getRect(find.byKey(const ValueKey('fake-embed-YOUTUBE')));
          expect(player.width / player.height, closeTo(16 / 9, 0.01));
          expect(find.byKey(const ValueKey('live-title')), findsOneWidget);
          expect(find.byKey(const ValueKey('seed-button')), findsOneWidget);
          expect(find.text('Partager'), findsOneWidget);
          // Semer visible sans faire défiler, sous le lecteur
          final seed = tester.getRect(find.byKey(const ValueKey('seed-button')));
          expect(seed.top, greaterThanOrEqualTo(player.bottom));
          expect(seed.bottom, lessThan(812));
          await _done(tester);
        });
      }
    }

    testWidgets('Facebook : lecteur intégré ; échec → « Regarder sur Facebook »', (tester) async {
      final embeds = _FakeEmbeds();
      await _pump(
        tester,
        const LiveScreen(id: 'l2'),
        lives: [live('l2', platform: 'FACEBOOK')],
        extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
      );
      expect(find.byKey(const ValueKey('fake-embed-FACEBOOK')), findsOneWidget);
      embeds.fail!();
      await tester.pump();
      expect(find.byKey(const ValueKey('fake-embed-FACEBOOK')), findsNothing);
      expect(find.text('Regarder sur Facebook'), findsOneWidget);
      expect(find.text('Le lecteur ne s’est pas lancé ici'), findsOneWidget);
      await _done(tester);
    });

    for (final brightness in Brightness.values) {
      testWidgets('TikTok : carte « Rejoindre le live sur TikTok », pas de lecteur (${brightness.name}, 1,6×)', (tester) async {
        final embeds = _FakeEmbeds();
        await _pump(
          tester,
          const LiveScreen(id: 'l3'),
          scale: AppTextScale.max,
          brightness: brightness,
          lives: [live('l3', platform: 'TIKTOK')],
          extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
        );
        expect(embeds.built, isEmpty);
        expect(find.text('Rejoindre le live sur TikTok'), findsOneWidget);
        expect(find.byKey(const ValueKey('seed-button')), findsOneWidget);
        await _done(tester);
      });
    }

    testWidgets('à venir : compte à rebours et « Me prévenir », puis le direct commence à l’écran', (tester) async {
      final embeds = _FakeEmbeds();
      final container = await _pump(
        tester,
        const LiveScreen(id: 'l4'),
        scale: AppTextScale.max,
        lives: [live('l4', status: 'SCHEDULED', scheduledAt: upcomingAt)],
        extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
      );
      expect(find.text('Le direct commence bientôt'), findsOneWidget);
      expect(find.text('Me prévenir'), findsOneWidget);
      expect(embeds.built, isEmpty);
      await tester.ensureVisible(find.text('Me prévenir'));
      await tester.pump();
      await tester.tap(find.text('Me prévenir'));
      await tester.pump();
      await tester.pump();
      expect(container.read(liveRemindersProvider), {'l4'});
      expect(find.text('Rappel prévu'), findsOneWidget);

      container.read(livesProvider.notifier).upsert(live('l4'));
      await tester.pump();
      expect(embeds.built, ['YOUTUBE']);
      expect(find.text('Me prévenir'), findsNothing);
      await _done(tester);
    });

    testWidgets('direct terminé pendant qu’on le regarde : le lecteur s’arrête', (tester) async {
      final embeds = _FakeEmbeds();
      final container = await _pump(
        tester,
        const LiveScreen(id: 'l1'),
        lives: [live('l1')],
        extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call)],
      );
      container.read(livesProvider.notifier).remove('l1');
      await tester.pump();
      expect(embeds.disposed, ['l1']);
      expect(find.text('Ce direct est terminé'), findsOneWidget);
      expect(find.text('Revoir sur YouTube'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('quitter l’écran arrête le direct ; la lecture Eclesify est mise en pause à l’ouverture', (tester) async {
      final embeds = _FakeEmbeds();
      final player = _FakePlayer();
      final container = await _pump(
        tester,
        Builder(
          builder: (context) => CupertinoButton(onPressed: () => context.push('/live/l1'), child: const Text('Ouvrir')),
        ),
        router: true,
        lives: [live('l1')],
        extra: [liveEmbedBuilderProvider.overrideWithValue(embeds.call), playerProvider.overrideWith(() => player)],
      );
      container.read(playerProvider); // une lecture est en cours
      await tester.tap(find.text('Ouvrir'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(embeds.built, ['YOUTUBE']);
      expect(player.pauses, 1);
      expect(container.read(watchingLiveProvider), 'l1');

      await tester.tap(find.bySemanticsLabel('Fermer'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(embeds.disposed, ['l1']);
      expect(container.read(watchingLiveProvider), isNull);
      await _done(tester);
    });

    testWidgets('chargement : squelette', (tester) async {
      final never = Completer<LivePublic>();
      await _pump(tester, const LiveScreen(id: 'l9'), extra: [liveDetailProvider.overrideWith((ref, id) => never.future)]);
      expect(find.byKey(const ValueKey('skeleton')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('direct chargé depuis l’API, puis direct introuvable hors connexion : message bienveillant', (tester) async {
      final repo = FakeLivesRepository([live('l9')]);
      await _pump(
        tester,
        const LiveScreen(id: 'l9'),
        extra: [livesRepositoryProvider.overrideWithValue(repo), liveEmbedBuilderProvider.overrideWithValue(_FakeEmbeds().call)],
      );
      expect(find.byKey(const ValueKey('live-title')), findsOneWidget);
      await _done(tester);

      repo.offline = true;
      await _pump(tester, const LiveScreen(id: 'absent'), extra: [livesRepositoryProvider.overrideWithValue(repo)]);
      expect(find.text('Réessayer'), findsOneWidget);
      await _done(tester);
    });
  });
}
