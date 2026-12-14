import 'dart:convert';
import 'dart:io';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/core/player/playback_sync.dart';
import 'package:eclesify/core/storage/account_scope.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Compte connecté simulé, modifiable pendant le test.
class _MeNotifier extends Notifier<Me?> {
  @override
  Me? build() => null;
  void set(Me? me) => state = me;
}

final _me = NotifierProvider<_MeNotifier, Me?>(_MeNotifier.new);

String _downloadsJson(Map<String, String> idToPath) => jsonEncode({
      for (final e in idToPath.entries)
        e.key: {
          'id': e.key,
          'path': e.value,
          'title': 'Message ${e.key}',
          'orgName': 'MIPVR',
          'preacher': 'Grâce',
          'durationSec': 600,
          'sizeBytes': 1000,
        },
    });

Future<ProviderContainer> _container(Map<String, Object> prefs, {Directory? root}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(p),
    meProvider.overrideWith((ref) => ref.watch(_me)),
    if (root != null) downloadsDirProvider.overrideWithValue((uid) async => Directory('${root.path}/telechargements/$uid')),
  ]);
  addTearDown(c.dispose);
  return c;
}

/// Jetons en mémoire (pas de trousseau dans les tests).
class _MemoryTokens extends TokenStore {
  String? a = 'acces';
  String? r = 'renouvellement';
  @override
  Future<String?> get access async => a;
  @override
  Future<String?> get refresh async => r;
  @override
  Future<void> save(String access, String refresh) async {
    a = access;
    r = refresh;
  }

  @override
  Future<void> clear() async => a = r = null;
}

/// API simulée : profil du compte courant, déconnexion, connexion, suppression.
class _AuthApi extends ApiClient {
  _AuthApi(super.tokens);
  String userId = 'A';
  bool offline = false;
  final calls = <String>[];

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    calls.add('GET $path');
    if (offline) throw ApiException('Pas de connexion');
    if (path == '/auth/me') return {'id': userId, 'firstName': 'Awa'} as T;
    return {'items': <Object>[], 'total': 0} as T;
  }

  @override
  Future<T> post<T>(String path, [Object? body]) async {
    calls.add('POST $path');
    if (path == '/auth/otp/verify') return {'accessToken': 'x', 'refreshToken': 'y'} as T;
    return <String, dynamic>{} as T;
  }

  @override
  Future<T> delete<T>(String path, [Object? body]) async {
    calls.add('DELETE $path');
    return {'status': 'deleted'} as T;
  }
}

void main() {
  test('téléchargements isolés : chaque compte ne voit que les siens, rien sans compte', () async {
    final c = await _container({
      'eclesify.downloads.A': _downloadsJson({'t-a': '/docs/telechargements/A/t-a.m4a'}),
      'eclesify.downloads.B': _downloadsJson({'t-b': '/docs/telechargements/B/t-b.m4a'}),
    });
    c.listen(downloadsProvider, (_, _) {});
    expect(c.read(downloadsProvider), isEmpty, reason: 'sans compte : aucun téléchargement visible');

    c.read(_me.notifier).set(Me(id: 'A'));
    expect(c.read(downloadsProvider).keys, ['t-a']);

    c.read(_me.notifier).set(Me(id: 'B'));
    expect(c.read(downloadsProvider).keys, ['t-b']);

    c.read(_me.notifier).set(null);
    expect(c.read(downloadsProvider), isEmpty);

    // Le même compte revient : ses téléchargements réapparaissent
    c.read(_me.notifier).set(Me(id: 'A'));
    expect(c.read(downloadsProvider).keys, ['t-a']);
  });

  test('historique « Récents » et positions isolés par compte', () async {
    final c = await _container({});
    c.listen(playbackHistoryProvider, (_, _) {});
    final t = Teaching(
      id: 't-1',
      title: 'Message',
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'Jean'),
      branchId: 'b',
      branchName: 'Cocody',
      org: OrgSummary(id: 'o', name: 'Ministère', slug: 'm'),
      durationSec: 600,
    );
    c.read(_me.notifier).set(Me(id: 'A'));
    c.read(playbackHistoryProvider.notifier).record(t, position: const Duration(seconds: 120));
    expect(c.read(historyEntryProvider('t-1'))?.positionSec, 120);

    c.read(_me.notifier).set(Me(id: 'B'));
    expect(c.read(playbackHistoryProvider), isEmpty);
    expect(c.read(historyEntryProvider('t-1')), isNull, reason: 'pas de reprise avec la position d’un autre compte');

    c.read(_me.notifier).set(null);
    expect(c.read(playbackHistoryProvider), isEmpty);

    c.read(_me.notifier).set(Me(id: 'A'));
    expect(c.read(historyEntryProvider('t-1'))?.positionSec, 120);
  });

  test('migration : les anciennes données globales vont au premier compte connecté, puis la clé globale disparaît', () async {
    final legacyHistory = jsonEncode([
      HistoryEntry(id: 'h-1', title: 'Ancien', orgId: 'o', orgName: 'M', lastPlayedAt: DateTime.utc(2026), positionSec: 90, durationSec: 600)
          .toJson(),
    ]);
    final c = await _container({
      'eclesify.downloads': _downloadsJson({'t-old': '/docs/telechargements/t-old.m4a'}),
      PlaybackHistoryNotifier.key: legacyHistory,
      'eclesify.playbackSync': jsonEncode({'dirty': ['h-1'], 'deleted': <String>[], 'clearAll': false}),
    });
    final prefs = c.read(prefsProvider);
    c.listen(downloadsProvider, (_, _) {});
    c.listen(playbackHistoryProvider, (_, _) {});

    // Sans compte : rien n'est montré, rien n'est attribué
    expect(c.read(downloadsProvider), isEmpty);
    expect(c.read(playbackHistoryProvider), isEmpty);
    expect(prefs.containsKey('eclesify.downloads'), isTrue);

    // Premier compte connecté : il reçoit tout
    c.read(_me.notifier).set(Me(id: 'A'));
    expect(c.read(downloadsProvider).keys, ['t-old']);
    expect(c.read(playbackHistoryProvider).map((e) => e.id), ['h-1']);
    expect(c.read(playbackSyncProvider).pending.dirty, {'h-1'});
    for (final k in AccountData.legacyKeys) {
      expect(prefs.containsKey(k), isFalse, reason: '$k supprimée');
    }

    // Un autre compte ensuite : rien
    c.read(_me.notifier).set(Me(id: 'B'));
    expect(c.read(downloadsProvider), isEmpty);
    expect(c.read(playbackHistoryProvider), isEmpty);
    expect(c.read(playbackSyncProvider).pending.isEmpty, isTrue);
  });

  test('anciens fichiers du dossier commun rangés dans le dossier du compte', () async {
    final root = await Directory.systemTemp.createTemp('eclesify-dl');
    addTearDown(() => root.delete(recursive: true));
    final old = File('${root.path}/telechargements/t-old.m4a')..createSync(recursive: true);
    final c = await _container({'eclesify.downloads': _downloadsJson({'t-old': old.path})}, root: root);
    c.listen(downloadsProvider, (_, _) {});
    c.read(_me.notifier).set(Me(id: 'A'));
    c.read(downloadsProvider);
    // Déplacement en arrière-plan
    for (var i = 0; i < 50 && c.read(downloadsProvider)['t-old']!.path == old.path; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final moved = c.read(downloadsProvider)['t-old']!.path;
    expect(moved, '${root.path}/telechargements/A/t-old.m4a');
    expect(File(moved).existsSync(), isTrue);
    expect(old.existsSync(), isFalse);
  });

  group('session réelle (AuthController)', () {
    late Directory root;
    late _MemoryTokens tokens;
    late _AuthApi api;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('eclesify-auth');
      tokens = _MemoryTokens();
      api = _AuthApi(tokens);
    });
    tearDown(() => root.delete(recursive: true));

    Future<ProviderContainer> session(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      final p = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(p),
        tokenStoreProvider.overrideWithValue(tokens),
        apiProvider.overrideWithValue(api),
        downloadsDirProvider.overrideWithValue((uid) async => Directory('${root.path}/telechargements/$uid')),
      ]);
      addTearDown(c.dispose);
      c.listen(downloadsProvider, (_, _) {});
      await c.read(authProvider.future);
      return c;
    }

    test('déconnexion : la liste disparaît, les fichiers restent et reviennent avec le même compte', () async {
      final file = File('${root.path}/telechargements/A/t-a.m4a')..createSync(recursive: true);
      final c = await session({'eclesify.downloads.A': _downloadsJson({'t-a': file.path})});
      expect(c.read(downloadsProvider).keys, ['t-a']);

      await c.read(authProvider.notifier).logout();
      expect(c.read(meProvider), isNull);
      expect(c.read(downloadsProvider), isEmpty);
      expect(file.existsSync(), isTrue);
      expect(c.read(prefsProvider).getString(AccountData.ownerKey), isNull);

      await c.read(authProvider.notifier).verifyCode('CI', '0700000000', '1234');
      expect(c.read(downloadsProvider).keys, ['t-a']);
    });

    test('hors connexion au démarrage : la session reste, les téléchargements du compte aussi', () async {
      api.offline = true;
      final c = await session({
        AccountData.ownerKey: 'A',
        'eclesify.downloads.A': _downloadsJson({'t-a': '${root.path}/telechargements/A/t-a.m4a'}),
      });
      // Profil injoignable : pas de « me », mais le compte mémorisé garde ses données visibles
      expect(c.read(meProvider), isNull);
      expect(c.read(accountScopeProvider), 'A');
      expect(c.read(downloadsProvider).keys, ['t-a']);
    });

    test('suppression du compte : ses fichiers et ses données locales sont effacés, pas ceux des autres', () async {
      final mine = File('${root.path}/telechargements/A/t-a.m4a')..createSync(recursive: true);
      final other = File('${root.path}/telechargements/B/t-b.m4a')..createSync(recursive: true);
      final c = await session({
        'eclesify.downloads.A': _downloadsJson({'t-a': mine.path}),
        'eclesify.downloads.B': _downloadsJson({'t-b': other.path}),
        PlaybackHistoryNotifier.keyFor('A'): '[]',
      });
      expect(c.read(downloadsProvider).keys, ['t-a']);

      await c.read(authProvider.notifier).confirmDeletion(code: '1234', immediate: true);
      final prefs = c.read(prefsProvider);
      expect(mine.existsSync(), isFalse);
      expect(Directory('${root.path}/telechargements/A').existsSync(), isFalse);
      expect(prefs.containsKey('eclesify.downloads.A'), isFalse);
      expect(prefs.containsKey(PlaybackHistoryNotifier.keyFor('A')), isFalse);
      expect(other.existsSync(), isTrue);
      expect(prefs.containsKey('eclesify.downloads.B'), isTrue);
      expect(c.read(downloadsProvider), isEmpty);
    });
  });
}
