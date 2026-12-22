import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jetons en mémoire (pas de trousseau dans les tests).
class _MemoryTokens extends TokenStore {
  String? a = 'acces-expire';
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

/// Réponse simulée : statut et corps, ou panne réseau (status null).
typedef _Reply = ({int? status, Object body});

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final _Reply Function(RequestOptions o) reply;
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    paths.add(options.path);
    final r = reply(options);
    if (r.status == null) {
      throw DioException.connectionError(requestOptions: options, reason: 'réseau coupé');
    }
    return ResponseBody.fromString(jsonEncode(r.body), r.status!, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  /// API dont la requête /auth/me répond 401 (jeton d'accès expiré) ; [refresh] décide du renouvellement.
  ({ApiClient api, _MemoryTokens tokens, List<String> expired}) setUp(_Reply Function() refresh) {
    final tokens = _MemoryTokens();
    final api = ApiClient(tokens, languageOf: () => 'fr');
    final expired = <String>[];
    api.onSessionExpired = () => expired.add('expirée');
    api.dio.httpClientAdapter = _Adapter((o) => tokens.a == 'acces-neuf'
        ? (status: 200, body: {'id': 'A'})
        : (status: 401, body: {'message': 'Session expirée'}));
    api.refreshDio.httpClientAdapter = _Adapter((_) => refresh());
    return (api: api, tokens: tokens, expired: expired);
  }

  test('renouvellement réussi : la requête est rejouée avec le nouveau jeton', () async {
    final s = setUp(() => (status: 200, body: {'accessToken': 'acces-neuf', 'refreshToken': 'renouvellement-neuf'}));
    expect(await s.api.get<Map<String, dynamic>>('/auth/me'), {'id': 'A'});
    expect(s.tokens.r, 'renouvellement-neuf');
    expect(s.expired, isEmpty);
  });

  test('réseau coupé pendant le renouvellement : la session est gardée', () async {
    final s = setUp(() => (status: null, body: const {}));
    await expectLater(s.api.get<dynamic>('/auth/me'), throwsA(isA<ApiException>()));
    expect(s.tokens.a, 'acces-expire');
    expect(s.tokens.r, 'renouvellement');
    expect(s.expired, isEmpty);
  });

  test('serveur indisponible ou saturé (500, 502, 429) : la session est gardée', () async {
    for (final status in [500, 502, 429]) {
      final s = setUp(() => (status: status, body: {'message': 'indisponible'}));
      await expectLater(s.api.get<dynamic>('/auth/me'), throwsA(isA<ApiException>()));
      expect(s.tokens.r, 'renouvellement', reason: 'statut $status');
      expect(s.expired, isEmpty, reason: 'statut $status');
    }
  });

  test('session refusée par le serveur (401, 403, 400) : déconnexion', () async {
    for (final status in [401, 403, 400]) {
      final s = setUp(() => (status: status, body: {'message': 'Session expirée, reconnectez-vous.'}));
      await expectLater(s.api.get<dynamic>('/auth/me'), throwsA(isA<ApiException>()));
      expect(s.tokens.a, isNull, reason: 'statut $status');
      expect(s.tokens.r, isNull, reason: 'statut $status');
      expect(s.expired, ['expirée'], reason: 'statut $status');
    }
  });

  test('après une coupure, le renouvellement suivant réussit', () async {
    var online = false;
    final s = setUp(() => online
        ? (status: 200, body: {'accessToken': 'acces-neuf', 'refreshToken': 'renouvellement-neuf'})
        : (status: null, body: const {}));
    await expectLater(s.api.get<dynamic>('/auth/me'), throwsA(isA<ApiException>()));
    online = true;
    expect(await s.api.get<Map<String, dynamic>>('/auth/me'), {'id': 'A'});
    expect(s.expired, isEmpty);
  });
}
