import 'dart:convert';

import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/push/companion_notifications.dart';
import 'package:eclesify/core/push/companion_rules.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/my_needs.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/home/needs_section.dart' show needTeachingsProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_lives.dart';

/// Lundi 21 décembre 2026, 6 h : jour de l'app (21/12 et 25/12 dans les 8 jours qui viennent).
final _monday = DateTime(2026, 12, 21, 6);

Map<String, dynamic> _entry(String id, DateTime at, {int position = 600, int duration = 1800}) => {
  'id': id,
  'title': 'Message $id',
  'orgId': 'org-1',
  'orgName': 'Église',
  'lastPlayedAt': at.toIso8601String(),
  'positionSec': position,
  'durationSec': duration,
  'completed': false,
};

Future<({ProviderContainer container, FakeNotifications notifications, DateTime Function() clock, void Function(DateTime) setNow})> _setup({
  List<Map<String, dynamic>> history = const [],
  List<String> needs = const [],
  Map<String, Object> prefs = const {},
  bool? granted = true,
  List<Teaching>? themeTeachings,
  DateTime? serverLastPublication,
  bool uploadOk = true,
}) async {
  SharedPreferences.setMockInitialValues({
    PlaybackHistoryNotifier.keyFor(null): jsonEncode(history),
    if (needs.isNotEmpty) 'eclesify.myNeeds': jsonEncode({'slugs': needs, 'chosenAt': _monday.toIso8601String()}),
    ...prefs,
  });
  final p = await SharedPreferences.getInstance();
  final notifications = FakeNotifications();
  themeRequests.clear();
  uploads.clear();
  var now = _monday;
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(p),
      meProvider.overrideWithValue(null),
      liveNotificationsBackendProvider.overrideWithValue(notifications),
      needsProvider.overrideWith((_) async => const [Need(slug: 'deuil', label: 'Je traverse un deuil', themeSlug: 'consolation')]),
      companionSchedulerProvider.overrideWith((ref) => CompanionScheduler(ref, now: () => now)),
      companionPermissionProvider.overrideWithValue(() async => granted),
      companionLastPublicationProvider.overrideWithValue(() async => serverLastPublication),
      companionStatsUploadProvider.overrideWithValue((body) async {
        uploads.add(body);
        return uploadOk;
      }),
      needTeachingsProvider.overrideWith((ref, slug) async {
        themeRequests.add(slug);
        return Paginated(items: themeTeachings ?? const [], total: themeTeachings?.length ?? 0);
      }),
    ],
  );
  addTearDown(container.dispose);
  await container.read(needsProvider.future);
  return (container: container, notifications: notifications, clock: () => now, setNow: (DateTime d) => now = d);
}

/// Thèmes dont les messages ont été demandés (le moteur ne doit jamais en demander lui-même).
final themeRequests = <String>[];

/// Compteurs envoyés à l'API.
final uploads = <Map<String, dynamic>>[];

Teaching _msg(String id) => Teaching(
  id: id,
  title: 'Message $id',
  bibleReferences: const [],
  preacher: Person(id: 'p-1', firstName: 'Grâce'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: OrgSummary(id: 'org-1', name: 'Église de la Paix', slug: 'paix'),
  durationSec: 1800,
  mediaKind: 'AUDIO',
);

Map<String, dynamic> _scheduledState(ProviderContainer c) =>
    Map<String, dynamic>.from(jsonDecode(c.read(prefsProvider).getString(CompanionKeys.scheduled) ?? '{}') as Map);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('règles', () {
    test("les jours de l'app ne tombent jamais un jour du serveur (impair)", () {
      for (var d = 0; d < 60; d++) {
        final day = DateTime(2026, 12, 1 + d);
        if (isAppDay(day)) expect(dayNumber(day).isEven, isTrue);
      }
      expect(isAppDay(DateTime(2026, 12, 21)), isTrue);
      expect(isAppDay(DateTime(2026, 12, 23)), isFalse); // pair, mais un sur deux seulement
    });

    test('heure tirée dans une plage de jour, stable pour un même téléphone et un même jour', () {
      for (var i = 0; i < 200; i++) {
        final m = plannedMinute('seed-$i', '2026-12-21');
        expect(companionSlots.any((s) => m >= s.$1 && m < s.$2), isTrue, reason: '$m');
      }
      expect(plannedMinute('a', '2026-12-21'), plannedMinute('a', '2026-12-21'));
    });

    test("un type jamais ouvert devient rare, sans disparaître", () {
      const types = [CompanionLocalType.resume, CompanionLocalType.needs];
      final stats = {
        CompanionLocalType.resume: const TypeStats(sent: 20, opened: 0),
        CompanionLocalType.needs: const TypeStats(sent: 20, opened: 15),
      };
      var resume = 0;
      for (var i = 0; i < 1000; i++) {
        if (pickType(types, stats, i / 1000) == CompanionLocalType.resume) resume++;
      }
      expect(resume, inInclusiveRange(1, 100));
      expect(pickType(const [], stats, 0.5), isNull);
    });

    test('Reprendre : écouté il y a 1 à 7 jours, jamais deux fois', () {
      final fire = DateTime(2026, 12, 21, 12);
      final entries = [
        ('recent', fire.subtract(const Duration(hours: 3))),
        ('ok', fire.subtract(const Duration(days: 2))),
        ('old', fire.subtract(const Duration(days: 9))),
      ];
      expect(resumeCandidate(entries, fire, {}), 'ok');
      expect(resumeCandidate(entries, fire, {'ok'}), isNull);
    });

    test("le contenu d'une notification n'ouvre qu'un chemin de l'app", () {
      final p = parseCompanionPayload(companionPayload(CompanionLocalType.resume, '/t/abc'));
      expect(p.type, CompanionLocalType.resume);
      expect(p.location, '/t/abc');
      expect(parseCompanionPayload('companion:{"t":"needs","r":"https://exemple.com"}').location, isNull);
      expect(parseCompanionPayload('companion:{"t":"needs","r":"//exemple.com"}').location, isNull);
      expect(parseCompanionPayload('companion:pas du json').type, isNull);
      expect(isAppLocation(companionPayload(CompanionLocalType.needs, '/home')), isTrue);
    });
  });

  group('programmation', () {
    test('Reprendre puis Pour ce que vous vivez, un jour de l’app sur deux, entre 7 h et 20 h', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))], needs: ['deuil']);
      await s.container.read(companionSchedulerProvider).sync();

      final state = _scheduledState(s.container);
      expect(state.keys.toList()..sort(), ['2026-12-21', '2026-12-25']);
      expect(s.notifications.scheduled.length, 2);
      for (final at in s.notifications.scheduled.values) {
        expect(isAppDay(at), isTrue);
        expect(at.hour, inInclusiveRange(7, 19));
      }
      // Tirage au sort entre les deux types, mais le même message n'est proposé qu'une fois
      final contents = [for (final e in state.values) (e as Map)['content']];
      expect(contents.where((c) => c == 'm1').length, lessThanOrEqualTo(1));
      expect(contents.every((c) => c == 'm1' || c == 'need:deuil'), isTrue);
    });

    test('le texte de « Pour ce que vous vivez » ne nomme pas le besoin', () async {
      final s = await _setup(needs: ['deuil']);
      await s.container.read(companionSchedulerProvider).sync();
      expect({for (final e in _scheduledState(s.container).values) (e as Map)['content']}, {'need:deuil'});
      expect(s.notifications.scheduled.length, 2);
      final l10n = AppLanguage.l10n;
      for (final text in [l10n.companionNeedsTitle, l10n.companionNeedsBody]) {
        expect(text.toLowerCase(), isNot(contains('deuil')));
      }
    });

    test('rien sans contenu, ni avec le réglage « Notifications Eclesify » coupé', () async {
      final empty = await _setup();
      await empty.container.read(companionSchedulerProvider).sync();
      expect(empty.notifications.scheduled, isEmpty);

      final s = await _setup(needs: ['deuil']);
      final scheduler = s.container.read(companionSchedulerProvider);
      await scheduler.sync();
      expect(s.notifications.scheduled, isNotEmpty);
      s.container.read(settingsProvider.notifier).toggle('notifications');
      await scheduler.sync();
      expect(s.notifications.scheduled, isEmpty);
      expect(_scheduledState(s.container), isEmpty);
    });

    test('un type coupé dans les Suggestions n’est plus programmé', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))], needs: ['deuil']);
      s.container.read(companionMutedProvider.notifier).set(CompanionLocalType.needs, false);
      await s.container.read(companionSchedulerProvider).sync();
      expect({for (final e in _scheduledState(s.container).values) (e as Map)['type']}, {'resume'});
    });

    test('une notification partie est comptée et son message n’est plus reproposé', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))]);
      final scheduler = s.container.read(companionSchedulerProvider);
      await scheduler.sync();
      expect(_scheduledState(s.container).keys, ['2026-12-21']);

      // Le soir même : partie, comptée, rien d'autre à reprendre
      s.setNow(DateTime(2026, 12, 21, 21));
      await scheduler.sync();
      expect(scheduler.readStats()[CompanionLocalType.resume]?.sent, 1);
      expect(s.container.read(prefsProvider).getStringList(CompanionKeys.sent), ['m1']);
      expect(_scheduledState(s.container), isEmpty);
    });

    test('ouverture comptée : le type devient plus fréquent', () async {
      final s = await _setup();
      final scheduler = s.container.read(companionSchedulerProvider);
      // Sans routeur monté : seule l'ouverture est comptée (pas de chemin à ouvrir)
      scheduler.open('companion:{"t":"resume","r":null}');
      expect(scheduler.readStats()[CompanionLocalType.resume]?.opened, 1);
    });

    test('les besoins restent sur le téléphone : ils ne sont pas dans les réglages envoyés', () async {
      final s = await _setup(needs: ['deuil']);
      expect(s.container.read(myNeedsProvider).slugs, ['deuil']);
      await s.container.read(companionSchedulerProvider).sync();
      expect(s.notifications.shown, isEmpty);
    });

    test('rien n’est programmé si le téléphone refuse les notifications', () async {
      final s = await _setup(needs: ['deuil'], granted: false);
      await s.container.read(companionSchedulerProvider).sync();
      expect(s.notifications.scheduled, isEmpty);
      // Autorisation inconnue (le téléphone ne répond pas) : programmé quand même
      final unknown = await _setup(needs: ['deuil'], granted: null);
      await unknown.container.read(companionSchedulerProvider).sync();
      expect(unknown.notifications.scheduled, isNotEmpty);
    });

    test('app ouverte : les suggestions à venir sont retirées, celles parties restent comptées', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))], needs: ['deuil']);
      final scheduler = s.container.read(companionSchedulerProvider);
      await scheduler.sync();
      expect(s.notifications.scheduled.length, 2);

      // Le 22 au matin : celle du 21 est partie, celle du 25 est retirée
      s.setNow(DateTime(2026, 12, 22, 8));
      await scheduler.suspend();
      expect(s.notifications.cancelled, contains(companionNotificationId('2026-12-25')));
      expect(s.notifications.scheduled.containsKey(companionNotificationId('2026-12-25')), isFalse);
      expect(_scheduledState(s.container).keys, ['2026-12-21']);

      // Retour en arrière-plan : celle du 21 est comptée, le 25 et le 29 sont programmés
      await scheduler.sync();
      final sent = [for (final t in CompanionLocalType.values) scheduler.readStats()[t]?.sent ?? 0];
      expect(sent.fold<int>(0, (a, b) => a + b), 1);
      expect(_scheduledState(s.container).keys, ['2026-12-25', '2026-12-29']);
    });

    test('Pour ce que vous vivez : un vrai message déjà chargé par l’accueil, sans requête de plus', () async {
      final s = await _setup(needs: ['deuil'], themeTeachings: [_msg('a'), _msg('b'), _msg('c')]);
      // Sans les messages chargés par l'accueil : texte général, aucune requête lancée par le moteur
      await s.container.read(companionSchedulerProvider).sync();
      expect(themeRequests, isEmpty);
      expect({for (final e in _scheduledState(s.container).values) (e as Map)['content']}, {'need:deuil'});

      // L'accueil a chargé le thème du besoin : un message différent chaque jour
      await s.container.read(needTeachingsProvider('consolation').future);
      await s.container.read(companionSchedulerProvider).sync();
      final contents = [for (final e in _scheduledState(s.container).values) (e as Map)['content'] as String];
      expect(contents.length, 2);
      expect(contents.toSet().length, 2);
      expect(contents.every(['a', 'b', 'c'].contains), isTrue);
      expect(themeRequests, ['consolation']);
    });

    test('le texte d’un message de besoin donne son titre et son église, jamais le besoin', () {
      final body = AppLanguage.l10n.companionNeedsTeachingBody('La paix au milieu de l’épreuve', 'Église de la Paix');
      expect(body, '« La paix au milieu de l’épreuve » · Église de la Paix');
      expect(pickNeedTeaching(['a', 'b'], {'a', 'b'}, 'x'), isNull);
      expect(pickNeedTeaching(['a', 'b'], {'a'}, 'x'), 'b');
    });

    test('pas de suggestion dans les 24 h qui suivent une notification de publication', () async {
      expect(afterPublication(DateTime(2026, 12, 21, 18), DateTime(2026, 12, 21, 9)), isTrue);
      expect(afterPublication(DateTime(2026, 12, 22, 10), DateTime(2026, 12, 21, 9)), isFalse);
      expect(afterPublication(DateTime(2026, 12, 21, 8), DateTime(2026, 12, 21, 9)), isFalse); // avant
      expect(afterPublication(DateTime(2026, 12, 21, 8), null), isFalse);

      // Selon le serveur : publication reçue hier à 22 h → rien le 21, le 25 reste
      final s = await _setup(needs: ['deuil'], serverLastPublication: DateTime(2026, 12, 20, 22));
      await s.container.read(companionSchedulerProvider).sync();
      expect(_scheduledState(s.container).keys, ['2026-12-25']);
    });

    test('push de publication reçu app ouverte ou touché : noté sur le téléphone', () async {
      final s = await _setup(needs: ['deuil']);
      notePublicationPush(s.container.read(prefsProvider), DateTime(2026, 12, 21, 5));
      // Une date plus ancienne ne remplace pas la plus récente
      notePublicationPush(s.container.read(prefsProvider), DateTime(2026, 12, 19));
      await s.container.read(companionSchedulerProvider).sync();
      expect(_scheduledState(s.container).keys, ['2026-12-25']);
    });

    test('mesure : compteurs anonymes par jour et par type, effacés une fois acceptés', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))]);
      final scheduler = s.container.read(companionSchedulerProvider);
      await scheduler.sync();
      expect(uploads, isEmpty); // rien d'envoyé tant que rien n'est parti

      // Partie le 21 et touchée le soir : un envoi, une ouverture
      s.setNow(DateTime(2026, 12, 21, 20, 30));
      scheduler.open(companionPayload(CompanionLocalType.resume, '/t/m1').replaceFirst('/t/m1', ''));
      await scheduler.sync();
      expect(uploads, hasLength(1));
      final items = uploads.single['items'] as List;
      expect(uploads.single['platform'], anyOf('ios', 'android'));
      expect(items, [
        {'date': '2026-12-21', 'type': 'resume', 'sent': 1, 'opened': 1},
      ]);
      // Ni contenu ni besoin dans ce qui part
      expect(jsonEncode(uploads.single), isNot(contains('m1')));
      expect(scheduler.readPending(), isEmpty);
    });

    test('mesure : gardée pour plus tard si l’API ne répond pas', () async {
      final s = await _setup(history: [_entry('m1', _monday.subtract(const Duration(days: 2)))], uploadOk: false);
      final scheduler = s.container.read(companionSchedulerProvider);
      await scheduler.sync();
      s.setNow(DateTime(2026, 12, 21, 21));
      await scheduler.sync();
      expect(uploads, hasLength(1));
      expect(scheduler.readPending(), {
        '2026-12-21|resume': {'s': 1, 'o': 0},
      });
    });
  });
}
