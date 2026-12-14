import 'dart:convert';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/friendly_errors.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/player/background_handoff.dart';
import 'package:eclesify/core/player/playback_sync.dart';
import 'package:eclesify/core/player/progress_tracker.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Teaching teaching(String id, {int duration = 600, String kind = 'AUDIO'}) => Teaching(
      id: id,
      title: 'Message $id',
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'Jean', lastName: 'Kouassi'),
      branchId: 'b',
      branchName: 'Cocody',
      org: OrgSummary(id: 'o', name: 'Ministère de la Grâce', slug: 'grace', acronym: 'MG'),
      durationSec: duration,
      mediaKind: kind,
    );

HistoryEntry entry(String id, {required DateTime at, int pos = 0, int? dur = 600, bool completed = false, String? cover}) =>
    HistoryEntry(
      id: id,
      title: 'Message $id',
      orgId: 'o',
      orgName: 'Ministère',
      durationSec: dur,
      lastPlayedAt: at,
      positionSec: pos,
      completed: completed,
      coverUrl: cover,
    );

/// API factice : historique du serveur en mémoire, appels enregistrés.
class FakeApi extends ApiClient {
  FakeApi() : super(TokenStore());
  final calls = <String>[];
  final puts = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> remote = [];
  bool offline = false;

  void _check() {
    if (offline) throw ApiException(FriendlyMessages.offline);
  }

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    _check();
    calls.add('GET $path');
    return {'items': remote, 'total': remote.length} as T;
  }

  @override
  Future<T> put<T>(String path, [Object? body]) async {
    _check();
    calls.add('PUT $path');
    puts[path.split('/').last] = body as Map<String, dynamic>;
    return null as T;
  }

  @override
  Future<T> delete<T>(String path, [Object? body]) async {
    _check();
    calls.add('DELETE $path');
    return null as T;
  }
}

Map<String, dynamic> serverItem(String id, {required DateTime at, int pos = 0, bool completed = false}) => {
      'id': id,
      'title': 'Serveur $id',
      'bibleReferences': <String>[],
      'preacher': {'id': 'p', 'firstName': 'Jean', 'lastName': 'Kouassi'},
      'branch': {
        'id': 'b',
        'name': 'Cocody',
        'organization': {'id': 'o', 'name': 'Ministère', 'slug': 'm', 'acronym': null, 'logoUrl': null},
      },
      'mediaKind': 'AUDIO',
      'durationSec': 600,
      'coverUrl': 'https://cdn/cover-$id.jpg?sig=1',
      'progress': {'positionSec': pos, 'durationSec': 600, 'completed': completed, 'updatedAt': at.toUtc().toIso8601String()},
    };

Future<ProviderContainer> container({Map<String, Object> prefs = const {}, Me? me, FakeApi? api}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(p),
    meProvider.overrideWithValue(me),
    if (api != null) apiProvider.overrideWithValue(api),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  final t0 = DateTime.utc(2026, 12, 1, 10);

  group('règles de reprise', () {
    test('terminé à 95 % de la durée ou à moins de 5 s de la fin', () {
      expect(isFinished(570, 600), isTrue); // 95 %
      expect(isFinished(569, 600), isFalse);
      expect(isFinished(56, 60), isTrue); // 4 s restantes
      expect(isFinished(55, 60), isFalse); // 5 s restantes
      expect(isFinished(5000, null), isFalse);
    });

    test('reprend à la position mémorisée, sinon du début', () {
      expect(resumePosition(null), Duration.zero);
      expect(resumePosition(entry('a', at: t0, pos: 754, dur: 3600)), const Duration(seconds: 754));
      // Presque fini : du début
      expect(resumePosition(entry('a', at: t0, pos: 580)), Duration.zero);
      expect(resumePosition(entry('a', at: t0, pos: 597)), Duration.zero);
      // Terminé : du début
      expect(resumePosition(entry('a', at: t0, pos: 100, completed: true)), Duration.zero);
      // Quelques secondes à peine : du début
      expect(resumePosition(entry('a', at: t0, pos: 3)), Duration.zero);
      // La durée du catalogue l'emporte sur celle mémorisée
      expect(resumePosition(entry('a', at: t0, pos: 580, dur: null), durationSec: 600), Duration.zero);
    });

    test('libellés : temps restant, terminé, reprise', () {
      expect(entry('a', at: t0, pos: 120).statusLabel, 'Il reste 8 min');
      expect(entry('a', at: t0, pos: 590, completed: true).statusLabel, 'Terminé');
      expect(entry('a', at: t0, pos: 754, dur: null).statusLabel, 'Reprendre à 12:34');
      expect(entry('a', at: t0, pos: 120).inProgress, isTrue);
      expect(entry('a', at: t0, pos: 590).inProgress, isFalse);
    });
  });

  group('liste de l’historique', () {
    test('du plus récent au plus ancien, sans doublon', () {
      var list = <HistoryEntry>[];
      list = upsertEntry(list, entry('a', at: t0));
      list = upsertEntry(list, entry('b', at: t0.add(const Duration(minutes: 1))));
      list = upsertEntry(list, entry('a', at: t0.add(const Duration(minutes: 2)), pos: 30));
      expect(list.map((e) => e.id), ['a', 'b']);
      expect(list.first.positionSec, 30);
    });

    test('limité à 200 enseignements (les plus anciens sortent)', () {
      var list = <HistoryEntry>[];
      for (var i = 0; i < 250; i++) {
        list = upsertEntry(list, entry('t$i', at: t0.add(Duration(minutes: i))));
      }
      expect(list, hasLength(historyCap));
      expect(list.first.id, 't249');
      expect(list.last.id, 't50');
    });

    test('fusion : la dernière écoute l’emporte, pochette fraîche gardée', () {
      final local = [
        entry('a', at: t0.add(const Duration(hours: 2)), pos: 100),
        entry('b', at: t0, pos: 10),
        entry('c', at: t0, pos: 5),
      ];
      final remote = [
        entry('a', at: t0, pos: 400, cover: 'https://cdn/a.jpg'),
        entry('b', at: t0.add(const Duration(hours: 3)), pos: 300),
        entry('d', at: t0.add(const Duration(hours: 1)), pos: 50),
      ];
      final merged = mergeHistories(local, remote);
      expect(merged.map((e) => e.id), ['b', 'a', 'd', 'c']);
      expect(merged.firstWhere((e) => e.id == 'a').positionSec, 100);
      expect(merged.firstWhere((e) => e.id == 'a').coverUrl, 'https://cdn/a.jpg');
      expect(merged.firstWhere((e) => e.id == 'b').positionSec, 300);
    });
  });

  group('historique sur le téléphone', () {
    test('enregistre, retire, efface et persiste', () async {
      final c = await container();
      final h = c.read(playbackHistoryProvider.notifier);
      h.record(teaching('a'), position: const Duration(seconds: 120));
      h.record(teaching('b', kind: 'VIDEO'), position: const Duration(seconds: 30));
      expect(c.read(playbackHistoryProvider).map((e) => e.id), ['b', 'a']);
      expect(c.read(playbackHistoryProvider).first.isVideo, isTrue);

      // Relu depuis les préférences
      final raw = c.read(prefsProvider).getString(PlaybackHistoryNotifier.keyFor(null))!;
      expect((jsonDecode(raw) as List).length, 2);

      h.remove('b');
      expect(c.read(playbackHistoryProvider).map((e) => e.id), ['a']);
      h.clear();
      expect(c.read(playbackHistoryProvider), isEmpty);
    });

    test('pochettes (liens signés) rafraîchies depuis le catalogue, sans changer l’ordre', () async {
      final c = await container();
      final h = c.read(playbackHistoryProvider.notifier);
      h.record(teaching('a'), position: const Duration(seconds: 60));
      h.record(teaching('b'), position: const Duration(seconds: 60));
      final before = c.read(playbackHistoryProvider);
      final fresh = Teaching(
        id: 'a',
        title: 'Message a',
        bibleReferences: const [],
        preacher: Person(id: 'p'),
        branchId: 'b',
        branchName: 'Cocody',
        org: OrgSummary(id: 'o', name: 'M', slug: 'm'),
        coverUrl: 'https://cdn/a.jpg?sig=neuf',
        coverWideUrl: 'https://cdn/a-wide.jpg?sig=neuf',
        coverSource: CoverSource.video,
      );
      h.refreshFrom([fresh]);
      final after = c.read(playbackHistoryProvider);
      expect(after.map((e) => e.id), before.map((e) => e.id));
      final a = after.firstWhere((e) => e.id == 'a');
      expect(a.coverUrl, 'https://cdn/a.jpg?sig=neuf');
      expect(a.coverWideUrl, 'https://cdn/a-wide.jpg?sig=neuf');
      expect(a.coverSource, CoverSource.video);
      expect(a.positionSec, 60);
      expect(a.lastPlayedAt, before.firstWhere((e) => e.id == 'a').lastPlayedAt);
    });

    test('marque terminé à 95 %', () async {
      final c = await container();
      final e = c.read(playbackHistoryProvider.notifier).record(teaching('a'), position: const Duration(seconds: 575));
      expect(e.completed, isTrue);
      expect(c.read(continueListeningProvider), isEmpty);
    });

    test('reprend l’ancien historique et les anciennes positions (premier compte connecté)', () async {
      final c = await container(me: Me(id: 'u1'), prefs: {
        'eclesify.history': jsonEncode([
          {'id': 'x', 'title': 'Ancien X', 'subtitle': 'Ministère', 'seed': 'o', 'durationSec': 600},
          {'id': 'y', 'title': 'Ancien Y', 'subtitle': 'Ministère', 'seed': 'o', 'durationSec': 600},
        ]),
        'eclesify.positions': jsonEncode({'x': 200}),
      });
      final list = c.read(playbackHistoryProvider);
      expect(list.map((e) => e.id), ['x', 'y']);
      expect(list.first.positionSec, 200);
      expect(c.read(continueListeningProvider).map((e) => e.id), ['x']);
      // Anciennes clés reprises puis supprimées
      expect(c.read(prefsProvider).getString('eclesify.history'), isNull);
      expect(c.read(prefsProvider).getString('eclesify.positions'), isNull);
    });

    test('ouverture d’un enseignement presque fini : du début, marqué terminé', () async {
      final c = await container();
      final h = c.read(playbackHistoryProvider.notifier);
      h.record(teaching('a'), position: const Duration(seconds: 300), completed: false);
      final tracker = ProgressTracker(c.read(Provider((ref) => ref)));
      expect(tracker.startPosition(teaching('a')), const Duration(seconds: 300));

      // Position à 4 s de la fin, enregistrée sans le drapeau « terminé »
      c.read(prefsProvider).setString(
          PlaybackHistoryNotifier.keyFor(null), jsonEncode([entry('b', at: t0, pos: 596).toJson()]));
      c.invalidate(playbackHistoryProvider);
      expect(tracker.startPosition(teaching('b')), Duration.zero);
      expect(c.read(playbackHistoryProvider.notifier).entry('b')!.completed, isTrue);

      // Relancé du début, il reste « terminé » tant que l'écoute n'avance pas
      tracker.begin(teaching('b'), Duration.zero, const Duration(seconds: 600));
      expect(c.read(playbackHistoryProvider.notifier).entry('b')!.completed, isTrue);
    });
  });

  group('synchronisation avec le compte', () {
    final me = Me(id: 'u1', firstName: 'Awa');

    test('fusion à la connexion puis envoi des écoutes plus récentes du téléphone', () async {
      final api = FakeApi()
        ..remote = [
          serverItem('a', at: t0.add(const Duration(hours: 5)), pos: 400),
          serverItem('b', at: t0, pos: 50),
        ];
      final c = await container(api: api, me: me);
      c.read(prefsProvider).setString(
        PlaybackHistoryNotifier.key,
        jsonEncode([
          entry('a', at: t0, pos: 100).toJson(),
          entry('b', at: t0.add(const Duration(hours: 2)), pos: 250).toJson(),
          entry('c', at: t0.add(const Duration(hours: 1)), pos: 30).toJson(),
        ]),
      );
      final sync = c.read(playbackSyncProvider);
      await sync.syncNow();
      final list = c.read(playbackHistoryProvider);
      expect(list.map((e) => e.id), ['a', 'b', 'c']);
      expect(list.first.positionSec, 400); // serveur plus récent
      expect(list.first.title, 'Serveur a');
      expect(list[1].positionSec, 250); // téléphone plus récent
      // Envoyés au serveur : b (plus récent ici) et c (absent du serveur), pas a
      expect(api.puts.keys.toSet(), {'b', 'c'});
      expect(api.puts['b']!['positionSec'], 250);
      expect(sync.pending.isEmpty, isTrue);
    });

    test('hors ligne : les envois attendent et sont réessayés', () async {
      final api = FakeApi()..offline = true;
      final c = await container(api: api, me: me);
      final sync = c.read(playbackSyncProvider);
      c.read(playbackHistoryProvider.notifier).record(teaching('a'), position: const Duration(seconds: 60));
      sync.progressChanged('a', force: true);
      await sync.flush();
      expect(sync.pending.dirty, {'a'});

      sync.removed('z');
      await sync.flush();
      expect(sync.pending.deleted, {'z'});

      api.offline = false;
      await sync.flush();
      expect(sync.pending.isEmpty, isTrue);
      expect(api.calls, containsAll(['DELETE /me/history/z', 'PUT /me/progress/a']));
    });

    test('« Effacer l’historique » est répercuté sur le serveur', () async {
      final api = FakeApi();
      final c = await container(api: api, me: me);
      c.read(playbackSyncProvider).cleared();
      await c.read(playbackSyncProvider).flush();
      expect(api.calls, contains('DELETE /me/history'));
    });

    test('sans compte : rien n’est envoyé', () async {
      final api = FakeApi();
      final c = await container(api: api);
      c.read(playbackHistoryProvider.notifier).record(teaching('a'), position: const Duration(seconds: 60));
      c.read(playbackSyncProvider).progressChanged('a', force: true);
      await c.read(playbackSyncProvider).flush();
      expect(api.calls, isEmpty);
    });
  });

  group('relais vidéo ↔ audio en arrière-plan', () {
    Handoff step(BackgroundHandoff h, AppLifecycleState s,
            {bool playing = false, bool audioOnly = false, bool autoAudio = false, bool hasAudio = true,
             int video = 0, int audio = 0}) =>
        h.onLifecycle(s,
            videoPlaying: playing,
            audioOnly: audioOnly,
            autoAudio: autoAudio,
            hasAudioTrack: hasAudio,
            videoPosition: Duration(seconds: video),
            audioPosition: Duration(seconds: audio));

    test('vidéo en cours puis téléphone verrouillé : l’audio prend le relais à la même seconde', () {
      final h = BackgroundHandoff();
      expect(step(h, AppLifecycleState.inactive, playing: true, video: 754).kind, HandoffKind.none);
      final out = step(h, AppLifecycleState.hidden, playing: true, video: 755);
      expect(out.kind, HandoffKind.toAudio);
      expect(out.at, const Duration(seconds: 755));
      // « paused » qui suit : déjà en audio seul, pas de second relais
      expect(step(h, AppLifecycleState.paused, audioOnly: true, autoAudio: true).kind, HandoffKind.none);
    });

    test('vidéo déjà suspendue par le système avant « paused » : relais quand même', () {
      final h = BackgroundHandoff();
      step(h, AppLifecycleState.inactive, playing: true, video: 100);
      final out = step(h, AppLifecycleState.paused, playing: false, video: 101);
      expect(out.kind, HandoffKind.toAudio);
      expect(out.at, const Duration(seconds: 101));
    });

    test('retour dans l’app : la vidéo reprend à la position atteinte par l’audio', () {
      final h = BackgroundHandoff();
      step(h, AppLifecycleState.hidden, playing: true, video: 60);
      final back = step(h, AppLifecycleState.resumed, audioOnly: true, autoAudio: true, video: 60, audio: 905);
      expect(back.kind, HandoffKind.toVideo);
      expect(back.at, const Duration(seconds: 905));
    });

    test('pas de relais : vidéo en pause, sans piste audio, ou « Audio seul » choisi', () {
      expect(step(BackgroundHandoff(), AppLifecycleState.paused, playing: false).kind, HandoffKind.none);
      expect(step(BackgroundHandoff(), AppLifecycleState.paused, playing: true, hasAudio: false).kind, HandoffKind.none);
      expect(step(BackgroundHandoff(), AppLifecycleState.paused, playing: true, audioOnly: true).kind, HandoffKind.none);
      // « Audio seul » choisi par l'utilisateur : on ne rebascule pas en vidéo au retour
      expect(step(BackgroundHandoff(), AppLifecycleState.resumed, audioOnly: true).kind, HandoffKind.none);
    });

    test('centre de contrôle ouvert puis refermé : rien ne change', () {
      final h = BackgroundHandoff();
      step(h, AppLifecycleState.inactive, playing: true);
      expect(step(h, AppLifecycleState.resumed, playing: true).kind, HandoffKind.none);
      // L'état retenu est oublié : une pause ensuite ne déclenche pas de relais
      expect(step(h, AppLifecycleState.paused, playing: false).kind, HandoffKind.none);
    });
  });
}
