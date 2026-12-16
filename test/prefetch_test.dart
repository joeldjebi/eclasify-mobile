import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/prefetch.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Préchargement léger de l'épisode suivant : détail + début du flux, jamais en mode Économie.

class _Adapter implements HttpClientAdapter {
  final requests = <({String url, String? range})>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final url = options.uri.toString();
    requests.add((url: url, range: options.headers['Range'] as String?));
    final body = switch (url) {
      _ when url.endsWith('/master.m3u8') =>
        '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=854x480\n480p.m3u8\n#EXT-X-STREAM-INF:BANDWIDTH=260000,RESOLUTION=426x240\n240p.m3u8\n',
      _ when url.endsWith('/240p.m3u8') => '#EXTM3U\n#EXT-X-MAP:URI="init.mp4"\n#EXTINF:6,\nseg_00000.m4s\n#EXTINF:6,\nseg_00001.m4s\n',
      _ => 'octets',
    };
    return ResponseBody.fromString(body, 200, headers: {Headers.contentTypeHeader: ['text/plain']});
  }

  @override
  void close({bool force = false}) {}
}

class _Catalog implements CatalogRepository {
  int details = 0;
  @override
  Future<Teaching> teaching(String id) async {
    details++;
    return _t(id, withLinks: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Teaching _t(String id, {bool withLinks = false}) => Teaching(
      id: id,
      title: id,
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'A', lastName: 'B'),
      series: SeriesSummary(id: 's-1', title: 'Série', type: 'PODCAST'),
      branchId: 'b',
      branchName: 'B',
      org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
      durationSec: 3000,
      streamUrl: withLinks ? 'https://exemple.test/$id.m4a' : null,
      hlsUrl: withLinks ? 'https://api.exemple.test/hls/jeton/audio/master.m3u8' : null,
    );

void main() {
  late _Adapter adapter;
  late _Catalog catalog;
  late ProviderContainer c;
  late NextEpisodePrefetcher prefetcher;

  Future<void> setup(String options) async {
    SharedPreferences.setMockInitialValues({'eclesify.playback': options});
    adapter = _Adapter();
    catalog = _Catalog();
    final dio = Dio()..httpClientAdapter = adapter;
    late NextEpisodePrefetcher made;
    final provider = Provider((ref) => made = NextEpisodePrefetcher(ref, dio: dio));
    c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
      catalogProvider.overrideWithValue(catalog),
      networkKindProvider.overrideWith(() => _Net()),
      seriesProvider.overrideWith((ref, id) async => SeriesDetail(
            series: SeriesSummary(id: 's-1', title: 'Série', type: 'PODCAST'),
            org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
            teachings: [_t('e1'), _t('e2'), _t('e3')],
          )),
    ]);
    addTearDown(c.dispose);
    c.read(provider);
    prefetcher = made;
  }

  const duration = Duration(minutes: 50);

  test('loin de la fin : rien n’est chargé', () async {
    await setup('{}');
    await prefetcher.maybe(_t('e1', withLinks: true), const Duration(minutes: 10), duration);
    expect(adapter.requests, isEmpty);
    expect(catalog.details, 0);
  });

  test('dans les 90 dernières secondes : détail de l’épisode suivant, playlist la plus légère, premier segment seulement', () async {
    await setup('{}');
    await prefetcher.maybe(_t('e1', withLinks: true), duration - const Duration(seconds: 60), duration);
    expect(catalog.details, 1);
    expect(prefetcher.take('e2')?.hlsUrl, isNotNull); // détail prêt : l'enchaînement n'attend pas l'API
    expect(prefetcher.take('e2'), isNull); // à usage unique
    expect(adapter.requests.map((r) => r.url), [
      'https://api.exemple.test/hls/jeton/audio/master.m3u8',
      'https://api.exemple.test/hls/jeton/audio/240p.m3u8', // la plus légère, pas 480p
      'https://api.exemple.test/hls/jeton/audio/seg_00000.m4s', // un seul segment
    ]);
    expect(adapter.requests.last.range, 'bytes=0-${NextEpisodePrefetcher.warmBytes - 1}');
    // Une seule fois par épisode
    await prefetcher.maybe(_t('e1', withLinks: true), duration - const Duration(seconds: 30), duration);
    expect(catalog.details, 1);
  });

  test('mode Économie : aucun préchargement', () async {
    await setup('{"dataMode":"saver"}');
    await prefetcher.maybe(_t('e1', withLinks: true), duration - const Duration(seconds: 30), duration);
    expect(adapter.requests, isEmpty);
    expect(catalog.details, 0);
  });

  test('enchaînement coupé, ou épisode répété : aucun préchargement', () async {
    await setup('{"autoplayNext":false}');
    await prefetcher.maybe(_t('e1', withLinks: true), duration - const Duration(seconds: 30), duration);
    expect(adapter.requests, isEmpty);
    await setup('{"repeatOne":true}');
    await prefetcher.maybe(_t('e1', withLinks: true), duration - const Duration(seconds: 30), duration);
    expect(adapter.requests, isEmpty);
  });

  test('dernier épisode de la série, ou hors série : rien', () async {
    await setup('{}');
    await prefetcher.maybe(_t('e3', withLinks: true), duration - const Duration(seconds: 30), duration);
    expect(adapter.requests, isEmpty);
    final alone = Teaching(
      id: 'x',
      title: 'x',
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'A', lastName: 'B'),
      branchId: 'b',
      branchName: 'B',
      org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
    );
    await prefetcher.maybe(alone, duration - const Duration(seconds: 30), duration);
    expect(adapter.requests, isEmpty);
  });
}

class _Net extends NetworkKindNotifier {
  @override
  NetworkKind build() => NetworkKind.wifi;
  @override
  Future<void> refresh() async {}
}
