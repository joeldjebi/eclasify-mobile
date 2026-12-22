import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/prefetch.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Net extends NetworkKindNotifier {
  static NetworkKind kind = NetworkKind.wifi;
  @override
  NetworkKind build() => kind;
  @override
  Future<void> refresh() async {}
}

/// Catalogue simulé : compte les détails demandés (sans liens de lecture : rien n'est téléchargé).
class _Catalog implements CatalogRepository {
  final calls = <String>[];
  @override
  Future<Teaching> teaching(String id) async {
    calls.add(id);
    return Teaching(
      id: id,
      title: id,
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'A', lastName: 'B'),
      branchId: 'b',
      branchName: 'B',
      org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<(ProviderContainer, _Catalog)> _setup(NetworkKind kind) async {
  SharedPreferences.setMockInitialValues({});
  _Net.kind = kind;
  final catalog = _Catalog();
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
    networkKindProvider.overrideWith(_Net.new),
    catalogProvider.overrideWithValue(catalog),
  ]);
  addTearDown(c.dispose);
  return (c, catalog);
}

void main() {
  test('Wi-Fi : les 3 premiers messages à reprendre sont préparés, une seule fois', () async {
    final (c, catalog) = await _setup(NetworkKind.wifi);
    final warmer = c.read(nextEpisodePrefetcherProvider);
    await warmer.warmLikely(['a', 'b', 'c', 'd']);
    expect(catalog.calls, ['a', 'b', 'c']);
    await warmer.warmLikely(['a', 'b', 'c']);
    expect(catalog.calls, hasLength(3)); // déjà prêts
    // Au toucher : le détail est pris sans appel à l'API, une seule fois
    expect(warmer.take('a')?.id, 'a');
    expect(warmer.take('a'), isNull);
  });

  test('données mobiles : un seul message ; mode Économie ou réseau inconnu : aucun', () async {
    var (c, catalog) = await _setup(NetworkKind.mobile);
    await c.read(nextEpisodePrefetcherProvider).warmLikely(['a', 'b']);
    expect(catalog.calls, ['a']);

    (c, catalog) = await _setup(NetworkKind.wifi);
    c.read(playbackOptionsProvider.notifier).setDataMode(DataMode.saver);
    await c.read(nextEpisodePrefetcherProvider).warmLikely(['a']);
    expect(catalog.calls, isEmpty);

    (c, catalog) = await _setup(NetworkKind.unknown);
    await c.read(nextEpisodePrefetcherProvider).warmLikely(['a']);
    expect(catalog.calls, isEmpty);
  });
}
