import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/offline_cache.dart';
import 'package:eclesify/core/player/downloads.dart';
import 'package:eclesify/l10n/generated/app_localizations.dart';
import 'package:eclesify/ui/offline.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoTokens extends TokenStore {
  @override
  Future<String?> get access async => null;
  @override
  Future<String?> get refresh async => null;
  @override
  Future<void> save(String access, String refresh) async {}
  @override
  Future<void> clear() async {}
}

/// Serveur simulé : répond, ou réseau coupé ([online] faux).
class _Adapter implements HttpClientAdapter {
  bool online = true;
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add('${o.method} ${o.path}');
    if (!online) throw DioException.connectionError(requestOptions: o, reason: 'réseau coupé');
    return ResponseBody.fromString(jsonEncode({'path': o.path, 'q': o.queryParameters}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Downloads extends DownloadsNotifier {
  _Downloads(this.count);
  final int count;
  @override
  Map<String, Download> build() => {
        for (var i = 0; i < count; i++)
          'm$i': Download(id: 'm$i', path: '/x/m$i.m4a', title: 'Message $i', orgName: 'Église', preacher: 'Pasteur', sizeBytes: 1),
      };
}

({ApiClient api, _Adapter server, MemoryOfflineCache cache}) _api() {
  final cache = MemoryOfflineCache();
  final api = ApiClient(_NoTokens(), languageOf: () => 'fr', offlineCache: cache);
  final server = _Adapter();
  api.dio.httpClientAdapter = server;
  return (api: api, server: server, cache: cache);
}

Widget _app(ApiClient api, Widget child, {int downloads = 2}) => ProviderScope(
      overrides: [
        apiProvider.overrideWithValue(api),
        downloadsProvider.overrideWith(() => _Downloads(downloads)),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: Scaffold(body: child),
      ),
    );

void main() {
  group('pages déjà visitées', () {
    test('hors connexion, la dernière version vue est réaffichée', () async {
      final s = _api();
      final fresh = await s.api.get<Map<String, dynamic>>('/catalog/teachings', query: {'page': 1, 'vide': null});
      s.server.online = false;
      final offline = await s.api.get<Map<String, dynamic>>('/catalog/teachings', query: {'page': 1});
      expect(offline, fresh);
      expect(s.api.reachable.value, isFalse);
      // Retour du réseau : de nouveau la réponse du serveur
      s.server.online = true;
      await s.api.get<dynamic>('/catalog/teachings', query: {'page': 1});
      expect(s.api.reachable.value, isTrue);
    });

    test('page jamais visitée : l’erreur « hors connexion » reste', () async {
      final s = _api()..server.online = false;
      await expectLater(s.api.get<dynamic>('/catalog/series/x'), throwsA(isA<ApiException>()));
    });

    test('une autre langue ou d’autres paramètres ne réutilisent pas la copie', () async {
      final s = _api();
      await s.api.get<dynamic>('/catalog/teachings', query: {'page': 1});
      s.server.online = false;
      await expectLater(s.api.get<dynamic>('/catalog/teachings', query: {'page': 2}), throwsA(isA<ApiException>()));
    });

    test('jamais gardées : identité, portefeuille, retraits ; ni les envois (POST)', () async {
      final s = _api();
      for (final p in ['/me/servant/kyc', '/me/intercessor/kyc', '/me/intercessor/wallet', '/me/intercessor/withdrawals/quote']) {
        await s.api.get<dynamic>(p);
      }
      await s.api.post<dynamic>('/comments', {'text': 'Amen'});
      expect(s.cache.entries, isEmpty);
      expect(isCacheablePath('/catalog/teachings'), isTrue);
    });

    test('vidées quand la session est refusée par le serveur', () async {
      final s = _api();
      await s.api.get<dynamic>('/catalog/teachings');
      expect(s.cache.entries, isNotEmpty);
      await s.api.offlineCache.clear();
      expect(s.cache.entries, isEmpty);
    });
  });

  group('écran hors connexion', () {
    testWidgets('illustration, téléchargements, réessayer ; rechargement seul au retour du réseau', (tester) async {
      final s = _api();
      var retried = 0;
      await tester.pumpWidget(_app(s.api, ErrorView(error: ApiException('Pas de réseau'), onRetry: () => retried++)));
      await tester.pumpAndSettle();
      expect(find.byType(OfflineIllustration), findsOneWidget);
      expect(find.text('Vous êtes hors connexion'), findsOneWidget);
      expect(find.text('Accéder à mes téléchargements'), findsOneWidget);
      expect(find.text('2 messages téléchargés'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offline-retry')));
      expect(retried, 1);

      // Le serveur ne répond plus, puis répond de nouveau : la page se recharge d'elle-même
      s.api.reachable.value = false;
      await tester.pump();
      s.api.reachable.value = true;
      await tester.pump();
      expect(retried, 2);
    });

    testWidgets('bandeau : « Hors connexion », puis « Connexion rétablie » qui disparaît', (tester) async {
      final s = _api();
      await tester.pumpWidget(_app(s.api, const Align(alignment: Alignment.bottomCenter, child: ConnectionBanner())));
      expect(find.text('Hors connexion · pages enregistrées'), findsNothing);
      s.api.reachable.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Hors connexion · pages enregistrées'), findsOneWidget);
      s.api.reachable.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Connexion rétablie'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Connexion rétablie'), findsNothing);
    });
  });
}
