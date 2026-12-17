import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/lives/live_models.dart';
import 'package:eclesify/core/lives/live_sync.dart';
import 'package:eclesify/core/lives/lives_state.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/live/live_embed.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_lives.dart';

// Directs : contrat de l'API, notifications locales (églises suivies, pas de doublon, rappels),
// temps réel avec un faux socket (rattrapage au retour au premier plan).

final _followed = OrgSummary(id: 'org-1', name: 'Ministère International de la Parole de Vie', slug: 'vie', acronym: 'MIPVR');

Me _me(String id) => Me(id: id, phone: '+2250700000000', firstName: 'Awa', lastName: 'Koné');

Future<({ProviderContainer container, FakeNotifications notifications, List<LivePublic> inApp})> _setup({
  bool foreground = false,
  List<OrgSummary> follows = const [],
  Map<String, Object> prefs = const {},
  Me? me,
  List<Override> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final notifications = FakeNotifications();
  final inApp = <LivePublic>[];
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(p),
      meProvider.overrideWithValue(me),
      liveNotificationsBackendProvider.overrideWithValue(notifications),
      appInForegroundProvider.overrideWithValue(() => foreground),
      liveInAppNoticeProvider.overrideWithValue(inApp.add),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  if (follows.isNotEmpty) container.read(followsProvider.notifier).setAll(follows);
  return (container: container, notifications: notifications, inApp: inApp);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('contrat LivePublic', () {
    test('YouTube, Facebook, TikTok', () {
      final yt = LivePublic.fromJson(liveJson('l1', branch: {'id': 'b-1', 'name': 'Cocody'}));
      expect(yt.platform, LivePlatform.youtube);
      expect(yt.status, LiveStatus.live);
      expect(yt.embeddable, isTrue);
      expect(yt.org.acronym, 'MIPVR');
      expect(yt.org.shortName, 'MIPVR');
      expect(yt.branch?.name, 'Cocody');
      expect(yt.startedAt, isNotNull);
      expect(youtubeVideoId(yt.embedUrl!), 'abcdefghijk');

      final fb = LivePublic.fromJson(
        liveJson('l2', platform: 'FACEBOOK', status: 'SCHEDULED', scheduledAt: DateTime.utc(2026, 12, 20, 18)),
      );
      expect(fb.platform, LivePlatform.facebook);
      expect(fb.isScheduled, isTrue);
      expect(fb.scheduledAt, DateTime.utc(2026, 12, 20, 18));
      expect(fb.branch, isNull);
      expect(fb.embedUrl, startsWith('https://www.facebook.com/plugins/video.php?href='));

      final tt = LivePublic.fromJson(liveJson('l3', platform: 'TIKTOK'));
      expect(tt.embedUrl, isNull);
      expect(tt.embeddable, isFalse);
    });

    test('liste { items } : un direct illisible est ignoré, pas toute la liste', () {
      final list = LivePublic.listFrom({
        'items': [
          liveJson('a'),
          {...liveJson('b'), 'platform': 'TWITCH'},
          {'id': 'c'},
          liveJson('d', platform: 'TIKTOK', status: 'ENDED'),
        ],
      });
      expect(list.map((l) => l.id), ['a', 'd']);
      expect(LivePublic.listFrom(null), isEmpty);
      expect(LiveEnded.tryParse({'id': 'a', 'organizationId': 'org-1'})?.organizationId, 'org-1');
      expect(LiveEnded.tryParse({'nope': 1}), isNull);
    });

    test('catalogue : isLive des organisations', () {
      expect(OrgSummary.fromJson({'id': 'o', 'name': 'X', 'isLive': true}).isLive, isTrue);
      expect(OrgSummary.fromJson({'id': 'o', 'name': 'X'}).isLive, isFalse);
    });

    test('adresse du temps réel : même hôte, sans /api/v1, espace /realtime', () {
      expect(realtimeUrl('https://api.eclesify.com/api/v1'), 'https://api.eclesify.com/realtime');
      expect(realtimeUrl('http://localhost:3000/api/v1/'), 'http://localhost:3000/realtime');
    });

    test('page du lecteur : YouTube avec l’API IFrame, Facebook en cadre', () {
      final yt = liveEmbedHtml(live('l1'));
      expect(yt, contains('iframe_api'));
      expect(yt, contains('"abcdefghijk"'));
      expect(yt, contains('playsinline:1'));
      final fb = liveEmbedHtml(live('l2', platform: 'FACEBOOK'));
      expect(fb, contains('<iframe src="https://www.facebook.com/plugins/video.php?'));
      expect(fb, contains('autoplay=true'));
      expect(fb, contains('allowfullscreen'));
    });

    test('Facebook chargé en page principale : adresse du lecteur et pages autorisées', () {
      final uri = facebookPlayerUri(live('l2', platform: 'FACEBOOK'));
      expect(uri.toString(), startsWith('https://www.facebook.com/plugins/video.php?'));
      expect(uri.queryParameters['href'], 'https://www.facebook.com/mipvr/videos/123456');
      expect(uri.queryParameters['autoplay'], 'true');
      expect(uri.queryParameters['allowfullscreen'], 'true');
      // Redirection vers le lecteur mobile : reste dans l'app
      expect(isFacebookPlayerUrl('https://m.facebook.com/plugins/video.php?href=x'), isTrue);
      expect(isFacebookPlayerUrl(uri.toString()), isTrue);
      // Le reste de Facebook (ou un faux domaine) s'ouvre hors de l'app
      expect(isFacebookPlayerUrl('https://www.facebook.com/mipvr/videos/123456'), isFalse);
      expect(isFacebookPlayerUrl('https://evilfacebook.com/plugins/video.php'), isFalse);
      expect(isFacebookPlayerUrl('http://www.facebook.com/plugins/video.php'), isFalse);
    });
  });

  group('état des directs', () {
    test('en cours / à venir, fin, rattrapage', () async {
      final s = await _setup();
      final lives = s.container.read(livesProvider.notifier);
      lives.replaceAll([
        live('a'),
        live('b', status: 'SCHEDULED', scheduledAt: DateTime.now().add(const Duration(hours: 3))),
        live('c', status: 'SCHEDULED', scheduledAt: DateTime.now().add(const Duration(hours: 1))),
      ]);
      var state = s.container.read(livesProvider);
      expect(state.live.map((l) => l.id), ['a']);
      expect(state.upcoming.map((l) => l.id), ['c', 'b']);
      expect(state.liveOf('org-1')?.id, 'a');

      lives.remove('a');
      state = s.container.read(livesProvider);
      expect(state.live, isEmpty);
      expect(state.ended, contains('a'));

      // Rattrapage : « b » a disparu de l'API, il est considéré terminé
      lives.replaceAll([live('c', status: 'LIVE')]);
      state = s.container.read(livesProvider);
      expect(state.live.map((l) => l.id), ['c']);
      expect(state.ended, containsAll(['a', 'b']));
    });
  });

  group('notifications', () {
    test('« est en direct » seulement pour une église suivie, une seule fois', () async {
      final s = await _setup(follows: [_followed]);
      final alerts = s.container.read(liveAlertsProvider);

      await alerts.onStarted(live('other', orgId: 'org-2'));
      expect(s.notifications.shown, isEmpty);

      await alerts.onStarted(live('l1'));
      await alerts.onStarted(live('l1'));
      expect(s.notifications.shown, hasLength(1));
      final n = s.notifications.shown.single;
      expect(n.title, 'Ministère International de la Parole de Vie et de la Restauration est en direct');
      expect(n.body, startsWith('Culte d’adoration'));
      expect(n.payload, '/live/l1');
      expect(n.id, startedNotificationId('l1'));
    });

    test('branche choisie comme « Mon église » : notifiée même sans suivre l’église', () async {
      final s = await _setup();
      s.container.read(localChurchProvider.notifier).set('org-2', 'b-9');
      await s.container.read(liveAlertsProvider).onStarted(live('l1', orgId: 'org-2', branch: {'id': 'b-9', 'name': 'Yopougon'}));
      expect(s.notifications.shown, hasLength(1));
    });

    test('réglage désactivé : rien', () async {
      final s = await _setup(follows: [_followed]);
      s.container.read(settingsProvider.notifier).toggle('notifications');
      await s.container.read(liveAlertsProvider).onStarted(live('l1'));
      expect(s.notifications.shown, isEmpty);
    });

    test('app au premier plan : bannière dans l’app, pas de notification système ; écran du direct ouvert : rien', () async {
      final s = await _setup(follows: [_followed], foreground: true);
      await s.container.read(liveAlertsProvider).onStarted(live('l1'));
      expect(s.inApp.map((l) => l.id), ['l1']);
      expect(s.notifications.shown, isEmpty);

      s.container.read(watchingLiveProvider.notifier).set('l2');
      await s.container.read(liveAlertsProvider).onStarted(live('l2'));
      expect(s.inApp.map((l) => l.id), ['l1']);
    });

    test('pas de doublon d’un lancement à l’autre, mémoire par compte', () async {
      final first = await _setup(follows: [_followed], me: _me('u-1'));
      await first.container.read(liveAlertsProvider).onStarted(live('l1'));
      expect(first.notifications.shown, hasLength(1));
      final saved = (await SharedPreferences.getInstance()).getString('${LiveAlerts.notifiedBase}.u-1');
      expect(saved, contains('l1'));

      // Relance de l'app (mêmes préférences) : déjà annoncé
      final again = await _setup(
        follows: [_followed],
        me: _me('u-1'),
        prefs: {'${LiveAlerts.notifiedBase}.u-1': saved!, 'eclesify.session.owner': 'u-1'},
      );
      await again.container.read(liveAlertsProvider).onStarted(live('l1'));
      expect(again.notifications.shown, isEmpty);

      // Un autre compte sur le même téléphone a sa propre mémoire
      final other = await _setup(follows: [_followed], me: _me('u-2'), prefs: {'${LiveAlerts.notifiedBase}.u-1': saved});
      await other.container.read(liveAlertsProvider).onStarted(live('l1'));
      expect(other.notifications.shown, hasLength(1));
    });

    test('rappel 10 min avant un direct programmé d’une église suivie ; déplacé, puis annulé à la fin', () async {
      final s = await _setup(follows: [_followed]);
      final at = DateTime.now().add(const Duration(hours: 2));
      final lives = s.container.read(livesProvider.notifier);
      final alerts = s.container.read(liveAlertsProvider);
      final id = reminderNotificationId('l1');

      lives.replaceAll([
        live('l1', status: 'SCHEDULED', scheduledAt: at),
        live('l2', status: 'SCHEDULED', scheduledAt: at, orgId: 'org-2'), // église non suivie
        live('l3', status: 'SCHEDULED', scheduledAt: DateTime.now().add(const Duration(minutes: 5))), // trop proche
      ]);
      await alerts.syncReminders();
      expect(s.notifications.scheduled.keys, [id]);
      expect(s.notifications.scheduled[id]!.toUtc(), at.subtract(liveReminderLead).toUtc());

      // Rien de nouveau : pas de seconde programmation
      await alerts.syncReminders();
      expect(s.notifications.scheduleCalls, [id]);

      // Heure changée : le rappel est déplacé
      final later = at.add(const Duration(hours: 1));
      lives.upsert(live('l1', status: 'SCHEDULED', scheduledAt: later));
      await alerts.syncReminders();
      expect(s.notifications.scheduled[id]!.toUtc(), later.subtract(liveReminderLead).toUtc());

      // Direct terminé (ou supprimé) : rappel annulé
      lives.remove('l1');
      await alerts.syncReminders();
      expect(s.notifications.scheduled, isEmpty);
      expect(s.notifications.cancelled, contains(id));
    });

    test('ne plus suivre l’église annule le rappel ; « Me prévenir » le programme sans la suivre', () async {
      final s = await _setup(follows: [_followed]);
      final at = DateTime.now().add(const Duration(hours: 2));
      s.container.read(livesProvider.notifier).replaceAll([live('l1', status: 'SCHEDULED', scheduledAt: at)]);
      final alerts = s.container.read(liveAlertsProvider);
      await alerts.syncReminders();
      expect(s.notifications.scheduled, hasLength(1));

      s.container.read(followsProvider.notifier).setAll([]);
      await alerts.syncReminders();
      expect(s.notifications.scheduled, isEmpty);

      final granted = await alerts.toggleReminder(live('l1', status: 'SCHEDULED', scheduledAt: at));
      expect(granted, isTrue);
      expect(s.notifications.permissionRequests, 1);
      expect(s.notifications.scheduled, hasLength(1));
      expect(s.container.read(liveRemindersProvider), {'l1'});
    });

    test('autorisation : demandée une seule fois automatiquement, à chaque « Me prévenir »', () async {
      final s = await _setup();
      final alerts = s.container.read(liveAlertsProvider);
      await alerts.requestPermission();
      await alerts.requestPermission();
      expect(s.notifications.permissionRequests, 1);
      await alerts.requestPermission(explicit: true);
      expect(s.notifications.permissionRequests, 2);
    });
  });

  group('temps réel', () {
    testWidgets('événements, déconnexion en arrière-plan prolongé, rattrapage au retour', (tester) async {
      final sockets = FakeSockets();
      final repo = FakeLivesRepository([live('l1', orgId: 'org-2')]);
      final s = await _setup(
        follows: [_followed],
        extra: [
          realtimeConnectorProvider.overrideWithValue(sockets.call),
          realtimeTokenProvider.overrideWithValue(() async => 'jeton'),
          livesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      final sync = s.container.read(liveSyncProvider);
      await tester.pump();
      await tester.pump();

      // Connexion au lancement (premier plan) avec le jeton, liste chargée
      expect(sockets.all, hasLength(1));
      expect(sockets.last.token, 'jeton');
      expect(sockets.last.connected, isTrue);
      expect(s.container.read(livesProvider).live.map((l) => l.id), ['l1']);

      // live.started d'une église suivie : état + notification
      sockets.last.emit('live.started', liveJson('l2'));
      await tester.pump();
      expect(s.container.read(livesProvider).live.map((l) => l.id).toSet(), {'l1', 'l2'});
      expect(s.notifications.shown.map((n) => n.payload), ['/live/l2']);
      // Même direct re-signalé (live.updated) : pas de doublon
      sockets.last.emit('live.updated', liveJson('l2', title: 'Nouveau titre'));
      await tester.pump();
      expect(s.notifications.shown, hasLength(1));
      expect(s.container.read(livesProvider).byId['l2']!.title, 'Nouveau titre');

      // live.ended
      sockets.last.emit('live.ended', {'id': 'l2', 'organizationId': 'org-1'});
      await tester.pump();
      expect(s.container.read(livesProvider).byId.containsKey('l2'), isFalse);

      // Arrière-plan : la connexion reste un moment, puis est coupée
      sync.onLifecycle(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 30));
      expect(sockets.last.connected, isTrue);
      await tester.pump(const Duration(minutes: 3));
      expect(sockets.last.connected, isFalse);
      expect(sockets.last.disposed, isTrue);
      expect(sync.active, isFalse);

      // Pendant ce temps : l1 terminé, l3 (église suivie) a commencé, l4 programmé
      final at = DateTime.now().add(const Duration(hours: 4));
      repo.lives = [live('l3'), live('l4', status: 'SCHEDULED', scheduledAt: at)];
      final callsBefore = repo.calls;

      // Retour au premier plan : nouvelle connexion + rattrapage (GET /lives)
      sync.onLifecycle(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(sockets.all, hasLength(2));
      expect(sockets.last.connected, isTrue);
      expect(repo.calls, greaterThan(callsBefore));
      final state = s.container.read(livesProvider);
      expect(state.live.map((l) => l.id), ['l3']);
      expect(state.upcoming.map((l) => l.id), ['l4']);
      expect(state.ended, contains('l1'));
      // Le rattrapage n'annonce pas après coup (la rangée « En direct » le montre) ; le rappel est programmé
      expect(s.notifications.shown, hasLength(1));
      expect(s.notifications.scheduled.keys, [reminderNotificationId('l4')]);
    });

    testWidgets('hors connexion : la liste et les rappels sont gardés', (tester) async {
      final sockets = FakeSockets();
      final repo = FakeLivesRepository()..offline = true;
      final s = await _setup(
        extra: [
          realtimeConnectorProvider.overrideWithValue(sockets.call),
          realtimeTokenProvider.overrideWithValue(() async => null),
          livesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      s.container.read(liveSyncProvider);
      await tester.pump();
      await tester.pump();
      expect(sockets.last.token, isNull);
      expect(s.container.read(livesProvider).loaded, isFalse);
      expect(s.notifications.cancelled, isEmpty);
    });
  });
}
