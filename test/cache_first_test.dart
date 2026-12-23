import 'dart:async';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/offline_cache.dart';
import 'package:flutter_test/flutter_test.dart';

/// API factice : réponse du serveur réglable, appels comptés, réseau retardable.
class _Api extends ApiClient {
  _Api(OfflineCache cache, {String lang = 'fr'}) : super(TokenStore(), languageOf: () => lang, offlineCache: cache);
  Map<String, dynamic> remote = {'items': ['A']};
  int calls = 0;
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    calls++;
    await gate?.future;
    if (fail) throw ApiException('hors ligne');
    return Map<String, dynamic>.of(remote) as T;
  }
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('sans copie : attend le serveur, puis garde la réponse', () async {
    final cache = MemoryOfflineCache();
    final api = _Api(cache);
    var fresh = 0;
    final r = await api.getCacheFirst<Map<String, dynamic>>('/catalog/teachings', query: {'seed': 's1'}, onFresh: () => fresh++);
    expect(r['items'], ['A']);
    expect(fresh, 0);
    // Même requête dans la minute : mémoire, pas de nouvel appel
    await api.getCacheFirst<Map<String, dynamic>>('/catalog/teachings', query: {'seed': 's1'}, onFresh: () => fresh++);
    expect(api.calls, 1);
  });

  test('avec copie : affichée tout de suite, rechargement si le serveur a changé', () async {
    final cache = MemoryOfflineCache();
    final first = _Api(cache);
    await first.getCacheFirst<Map<String, dynamic>>('/catalog/teachings', query: {'seed': 's1'}, onFresh: () {});
    await _settle();

    // Nouvelle ouverture de l'app (autre graine), serveur lent et contenu changé
    final api = _Api(cache)
      ..remote = {'items': ['B']}
      ..gate = Completer<void>();
    var fresh = 0;
    final r = await api.getCacheFirst<Map<String, dynamic>>('/catalog/teachings', query: {'seed': 's2'}, onFresh: () => fresh++);
    expect(r['items'], ['A'], reason: 'copie de la visite précédente, sans attendre le réseau');
    expect(fresh, 0);

    api.gate!.complete();
    await _settle();
    await _settle();
    expect(fresh, 1);
    // Le fournisseur se recharge : il reçoit la version fraîche sans nouvel appel
    final again = await api.getCacheFirst<Map<String, dynamic>>('/catalog/teachings', query: {'seed': 's2'}, onFresh: () => fresh++);
    expect(again['items'], ['B']);
    expect(api.calls, 1);
  });

  test('serveur identique ou injoignable : pas de rechargement', () async {
    final cache = MemoryOfflineCache();
    await _Api(cache).getCacheFirst<Map<String, dynamic>>('/catalog/series', query: {'type': 'DRAMA'}, onFresh: () {});
    await _settle();

    var fresh = 0;
    final same = _Api(cache);
    expect((await same.getCacheFirst<Map<String, dynamic>>('/catalog/series', query: {'type': 'DRAMA'}, onFresh: () => fresh++))['items'], ['A']);
    await _settle();
    final down = _Api(cache)..fail = true;
    expect((await down.getCacheFirst<Map<String, dynamic>>('/catalog/series', query: {'type': 'DRAMA'}, onFresh: () => fresh++))['items'], ['A']);
    await _settle();
    expect(fresh, 0);
  });

  test('la copie est propre à la langue et effacée au changement de compte', () async {
    final cache = MemoryOfflineCache();
    final api = _Api(cache);
    await api.getCacheFirst<Map<String, dynamic>>('/catalog/featured', onFresh: () {});
    await _settle();
    await api.clearCaches();
    final after = _Api(cache)..remote = {'items': ['C']};
    var fresh = 0;
    expect((await after.getCacheFirst<Map<String, dynamic>>('/catalog/featured', onFresh: () => fresh++))['items'], ['C']);
    expect(fresh, 0);

    await _settle();

    // Autre langue de l'app : pas la copie française
    final en = _Api(cache, lang: 'en')..remote = {'items': ['EN']};
    expect((await en.getCacheFirst<Map<String, dynamic>>('/catalog/featured', onFresh: () => fresh++))['items'], ['EN']);
    expect(fresh, 0);
  });
}
