import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/hls_playback.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hls_fixture.dart';

// Lecture HLS : choix de la source (HLS ou repli), repli automatique, plafonnement selon le mode
// « Économie de data », poids des téléchargements ; puis le même code contre un vrai HLS fabriqué
// par ffmpeg et servi en local (test/hls_fixture.dart, ports 8700+).

const _base = 'https://api.exemple.test/api/v1/hls/jeton';

Teaching _t({
  bool video = false,
  bool hls = true,
  bool audioHls = true,
  String? stream = 'https://exemple.test/a.m4a',
  String? videoUrl,
  String? downloadUrl,
  int? downloadSize,
  List<HlsQuality>? qualities,
}) =>
    Teaching(
      id: 't-1',
      title: 'La grâce',
      bibleReferences: const [],
      preacher: Person(id: 'p', firstName: 'Jean', lastName: 'Kouassi'),
      branchId: 'b',
      branchName: 'Cocody',
      org: OrgSummary(id: 'o', name: 'Source de Vie', slug: 'source'),
      mediaKind: video ? 'VIDEO' : 'AUDIO',
      streamUrl: stream,
      videoUrl: video ? (videoUrl ?? 'https://exemple.test/v.mp4') : null,
      hlsUrl: hls ? '$_base/${video ? 'video' : 'audio'}/master.m3u8' : null,
      audioHlsUrl: video && audioHls ? '$_base/audio/master.m3u8' : null,
      downloadUrl: downloadUrl,
      downloadSize: downloadSize,
      hlsQualities: qualities,
    );

const _qualities = [
  HlsQuality(id: 'light', type: 'audio', bitrate: 48000, peakBitrate: 52000),
  HlsQuality(id: 'standard', type: 'audio', bitrate: 64000, peakBitrate: 70000),
  HlsQuality(id: '240p', type: 'video', height: 240, bitrate: 200000, peakBitrate: 260000),
  HlsQuality(id: '360p', type: 'video', height: 360, bitrate: 400000, peakBitrate: 520000),
  HlsQuality(id: '480p', type: 'video', height: 480, bitrate: 700000, peakBitrate: 900000),
  HlsQuality(id: '720p', type: 'video', height: 720, bitrate: 1300000, peakBitrate: 1700000),
];

Future<List<String>> _labels(Teaching t, {required bool video, DataMode mode = DataMode.auto, NetworkKind net = NetworkKind.wifi, MasterFetcher? fetch}) async =>
    [for (final s in await resolvePlaybackSources(t, video: video, mode: mode, network: net, fetchMaster: fetch)) s.label];

Future<List<String>> _urls(Teaching t, {required bool video, DataMode mode = DataMode.auto, NetworkKind net = NetworkKind.wifi}) async =>
    [for (final s in await resolvePlaybackSources(t, video: video, mode: mode, network: net)) s.uri.toString()];

void main() {
  group('choix de la source', () {
    test('hlsUrl présent : HLS d’abord, m4a en repli', () async {
      expect(await _urls(_t(), video: false), ['$_base/audio/master.m3u8', 'https://exemple.test/a.m4a']);
    });

    test('hlsUrl absent (pas encore prêt) : les liens actuels, comme avant', () async {
      expect(await _urls(_t(hls: false), video: false), ['https://exemple.test/a.m4a']);
      expect(await _urls(_t(video: true, hls: false), video: true), ['https://exemple.test/v.mp4']);
    });

    test('vidéo : le lecteur vidéo lit hlsUrl puis videoUrl', () async {
      expect(await _urls(_t(video: true), video: true), ['$_base/video/master.m3u8', 'https://exemple.test/v.mp4']);
    });

    test('vidéo en audio seul : audioHlsUrl puis streamUrl (jamais le HLS vidéo)', () async {
      expect(await _urls(_t(video: true), video: false), ['$_base/audio/master.m3u8', 'https://exemple.test/a.m4a']);
      // Pas de version audio HLS : repli direct sur streamUrl
      expect(await _urls(_t(video: true, audioHls: false), video: false), ['https://exemple.test/a.m4a']);
    });

    test('vidéo muette (ni audioHlsUrl ni streamUrl) : aucune source audio', () async {
      expect(await _urls(_t(video: true, audioHls: false, stream: null), video: false), isEmpty);
      expect(_t(video: true, audioHls: false, stream: null).hasAudioTrack, isFalse);
      expect(_t(video: true, audioHls: true, stream: null).hasAudioTrack, isTrue);
    });

    test('le détail est reconnu à ses liens, y compris HLS seul', () {
      expect(_t(stream: null, hls: true).hasPlaybackLinks, isTrue);
      expect(_t(stream: null, hls: false).hasPlaybackLinks, isFalse);
    });

    test('Teaching.fromJson lit les nouveaux champs, et reste valide sans eux', () {
      final base = {
        'id': 't-1',
        'title': 'x',
        'preacher': {'id': 'p', 'firstName': 'A', 'lastName': 'B'},
        'branch': {'id': 'b', 'name': 'B', 'organization': {'id': 'o', 'name': 'O', 'slug': 'o'}},
      };
      final old = Teaching.fromJson(base);
      expect([old.hlsUrl, old.audioHlsUrl, old.downloadUrl, old.downloadSize, old.hlsQualities], [null, null, null, null, null]);
      final t = Teaching.fromJson({
        ...base,
        'hlsUrl': '$_base/audio/master.m3u8',
        'downloadUrl': 'https://exemple.test/d.m4a',
        'downloadSize': 18874368,
        'hlsQualities': [
          {'id': 'light', 'type': 'audio', 'height': null, 'bitrate': 48000, 'peakBitrate': 52000, 'sizeBytes': 100, 'codec': 'aac-lc'},
        ],
      });
      expect(t.downloadSize, 18874368);
      expect(t.hlsQualities!.single.id, 'light');
      expect(t.hlsQualities!.single.isAudio, isTrue);
      expect(t.ranked(1).hlsUrl, t.hlsUrl); // les classements gardent les liens
    });
  });

  group('plafonnement selon le mode', () {
    test('règle : Économie, Auto (Wi-Fi / mobile / inconnu), Max', () {
      expect(capFor(DataMode.saver, NetworkKind.wifi), const PlaybackCap(audio: AudioPick.lightest, maxVideoHeight: 240));
      expect(capFor(DataMode.saver, NetworkKind.mobile), const PlaybackCap(audio: AudioPick.lightest, maxVideoHeight: 240));
      expect(capFor(DataMode.auto, NetworkKind.wifi), const PlaybackCap());
      expect(capFor(DataMode.auto, NetworkKind.unknown), const PlaybackCap());
      expect(capFor(DataMode.auto, NetworkKind.mobile), const PlaybackCap(audio: AudioPick.lightest, maxVideoHeight: 360));
      expect(capFor(DataMode.max, NetworkKind.mobile), const PlaybackCap(audio: AudioPick.best));
    });

    test('Économie : audio `light`, vidéo 240p (variantes choisies d’après hlsQualities, sans requête)', () async {
      final audio = _t(qualities: _qualities);
      final video = _t(video: true, qualities: _qualities);
      expect(await _urls(audio, video: false, mode: DataMode.saver), ['$_base/audio/light.m3u8', 'https://exemple.test/a.m4a']);
      expect(await _urls(video, video: true, mode: DataMode.saver), ['$_base/video/240p.m3u8', 'https://exemple.test/v.mp4']);
      expect(await _urls(video, video: false, mode: DataMode.saver), ['$_base/audio/light.m3u8', 'https://exemple.test/a.m4a']);
    });

    test('Auto : master adaptatif en Wi-Fi, plafonné à 360p / `light` sur données mobiles', () async {
      final video = _t(video: true, qualities: _qualities);
      expect((await _labels(video, video: true)).first, 'hls-master');
      expect(await _urls(video, video: true, net: NetworkKind.mobile), ['$_base/video/360p.m3u8', 'https://exemple.test/v.mp4']);
      expect(await _urls(_t(qualities: _qualities), video: false, net: NetworkKind.mobile), ['$_base/audio/light.m3u8', 'https://exemple.test/a.m4a']);
    });

    test('Qualité max : audio `standard`, vidéo en master complet (jusqu’à 720p)', () async {
      expect((await _urls(_t(qualities: _qualities), video: false, mode: DataMode.max, net: NetworkKind.mobile)).first, '$_base/audio/standard.m3u8');
      expect((await _urls(_t(video: true, qualities: _qualities), video: true, mode: DataMode.max)).first, '$_base/video/master.m3u8');
    });

    test('plafond sous la plus petite variante : on prend la plus légère', () {
      final variants = variantsFromQualities(Uri.parse('$_base/video/master.m3u8'), _qualities.where((q) => q.height != null && q.height! >= 360).toList(), audio: false);
      expect(pickVideoVariant(variants, 240)!.uri.pathSegments.last, '360p.m3u8');
      expect(pickVideoVariant(variants, 480)!.uri.pathSegments.last, '480p.m3u8');
      expect(pickVideoVariant(variants, 1080)!.uri.pathSegments.last, '720p.m3u8');
    });

    test('sans hlsQualities : le master est lu et analysé ; s’il est illisible en mode plafonné, repli sur le fichier', () async {
      const master = '#EXTM3U\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=300000,RESOLUTION=426x240,CODECS="avc1.4d4015,mp4a.40.2"\n240p.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=600000,RESOLUTION=640x360,CODECS="avc1.4d401e,mp4a.40.2"\n360p.m3u8\n';
      var fetched = 0;
      final labels = await _labels(_t(video: true), video: true, mode: DataMode.saver, fetch: (_) async {
        fetched++;
        return master;
      });
      expect(labels, ['hls-variant', 'file']);
      expect(fetched, 1);
      final urls = await resolvePlaybackSources(_t(video: true), video: true, mode: DataMode.saver, network: NetworkKind.wifi, fetchMaster: (_) async => master);
      expect(urls.first.uri.toString(), '$_base/video/240p.m3u8');
      // Master illisible : ne PAS se rabattre sur le master (plus lourd que demandé)
      expect(await _labels(_t(video: true), video: true, mode: DataMode.saver, fetch: (_) async => throw StateError('réseau')), ['file']);
      // Master adaptatif (sans plafond) : aucune requête de playlist côté app
      fetched = 0;
      await _labels(_t(video: true), video: true, fetch: (_) async {
        fetched++;
        return master;
      });
      expect(fetched, 0);
    });

    test('analyse d’un master : CODECS entre guillemets avec virgule, AVERAGE-BANDWIDTH, URI relatives', () {
      final v = parseMasterPlaylist(
          '#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-STREAM-INF:BANDWIDTH=900000,AVERAGE-BANDWIDTH=700000,RESOLUTION=854x480,FRAME-RATE=25.000,CODECS="avc1.4d401f,mp4a.40.2"\n480p.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=52000,CODECS="mp4a.40.2"\nlight.m3u8\n',
          Uri.parse('https://h.test/api/v1/hls/tok/video/master.m3u8'));
      expect(v.map((e) => (e.uri.toString(), e.bandwidth, e.height)).toList(),
          [('https://h.test/api/v1/hls/tok/video/480p.m3u8', 700000, 480), ('https://h.test/api/v1/hls/tok/video/light.m3u8', 52000, null)]);
    });
  });

  group('repli automatique', () {
    final sources = [
      PlaybackSource(Uri.parse('https://h.test/master.m3u8'), hls: true, label: 'hls-master'),
      PlaybackSource(Uri.parse('https://h.test/a.m4a'), hls: false, label: 'file'),
    ];

    test('le HLS échoue au démarrage : le fichier se charge, sans erreur', () async {
      final tried = <String>[];
      final failures = <String>[];
      final loaded = await loadWithFallback<String>(sources, (s) async {
        tried.add(s.label);
        if (s.hls) throw StateError('403');
        return s.label;
      }, onFailure: (s, _) => failures.add(s.label));
      expect(loaded, 'file');
      expect(tried, ['hls-master', 'file']);
      expect(failures, ['hls-master']);
    });

    test('le HLS marche : le fichier n’est pas touché', () async {
      final tried = <String>[];
      await loadWithFallback<void>(sources, (s) async => tried.add(s.label));
      expect(tried, ['hls-master']);
    });

    test('tout échoue : la dernière erreur remonte (le seul cas d’un message au fidèle)', () async {
      await expectLater(loadWithFallback<void>(sources, (s) async => throw StateError(s.label)), throwsA(isA<StateError>().having((e) => e.message, 'message', 'file')));
      await expectLater(loadWithFallback<void>(const [], (s) async {}), throwsStateError);
    });

    test('lecture fermée pendant le repli : on n’essaie plus rien', () async {
      var tries = 0;
      var cancelled = false;
      await expectLater(
        loadWithFallback<void>(sources, (s) async {
          tries++;
          cancelled = true;
          throw StateError('x');
        }, cancelled: () => cancelled),
        throwsStateError,
      );
      expect(tries, 1);
    });
  });

  group('téléchargements légers', () {
    test('audio : downloadUrl et son poids exact, annoncés avant le téléchargement', () {
      final s = downloadSourceFor(_t(downloadUrl: 'https://exemple.test/d.m4a?sig=1', downloadSize: 18874368))!;
      expect((s.url, s.size, s.ext), ('https://exemple.test/d.m4a?sig=1', 18874368, 'm4a'));
    });

    test('sans downloadUrl : le fichier actuel (poids à demander au serveur)', () {
      final s = downloadSourceFor(_t())!;
      expect((s.url, s.size), ('https://exemple.test/a.m4a', null));
      expect(downloadSourceFor(_t(stream: null)), isNull);
    });

    test('vidéo : l’audio historique reste préféré au MP4 360p (la bibliothèque hors ligne se lit en audio)', () {
      final t = _t(video: true, downloadUrl: 'https://exemple.test/d.mp4', downloadSize: 400000000);
      expect(downloadSourceFor(t)!.url, 'https://exemple.test/a.m4a');
      // Pas d'audio : le MP4 léger est la seule piste
      final only = downloadSourceFor(_t(video: true, stream: null, downloadUrl: 'https://exemple.test/d.mp4', downloadSize: 5))!;
      expect((only.url, only.size, only.ext), ('https://exemple.test/d.mp4', 5, 'mp4'));
    });
  });

  group('réglages', () {
    test('mode et audio seul en données mobiles : mémorisés, valeurs inconnues ignorées', () {
      const o = PlaybackOptions(dataMode: DataMode.saver, videoAudioOnMobile: true);
      final back = PlaybackOptions.fromJson(o.toJson());
      expect((back.dataMode, back.videoAudioOnMobile), (DataMode.saver, true));
      final d = PlaybackOptions.fromJson({'dataMode': 'turbo'});
      expect((d.dataMode, d.videoAudioOnMobile), (DataMode.auto, false));
      expect(PlaybackOptions.fromJson({'speed': 1.5}).dataMode, DataMode.auto); // anciens réglages
    });

    test('réseau : Wi-Fi, données mobiles, hors ligne', () {
      expect(networkKindOf([ConnectivityResult.wifi]), NetworkKind.wifi);
      expect(networkKindOf([ConnectivityResult.mobile]), NetworkKind.mobile);
      expect(networkKindOf([ConnectivityResult.mobile, ConnectivityResult.wifi]), NetworkKind.wifi);
      expect(networkKindOf([ConnectivityResult.ethernet]), NetworkKind.wifi);
      expect(networkKindOf([ConnectivityResult.none]), NetworkKind.offline);
      expect(networkKindOf([ConnectivityResult.vpn]), NetworkKind.unknown);
    });
  });

  // ── Vrai HLS (ffmpeg + serveur local) ──
  final ffmpeg = HlsFixture.ffmpegAvailable;
  group('contre un vrai HLS fMP4 (ffmpeg + serveur local)', skip: ffmpeg ? null : 'ffmpeg absent', () {
    late HlsFixture hls;
    final dio = Dio(BaseOptions(validateStatus: (_) => true));
    Future<String> fetch(Uri u) async => (await dio.getUri<String>(u, options: Options(responseType: ResponseType.plain))).data!;

    Teaching teaching({bool video = true, bool withQualities = true, String? master, String? audioMaster}) => Teaching(
          id: 't-1',
          title: 'x',
          bibleReferences: const [],
          preacher: Person(id: 'p', firstName: 'A', lastName: 'B'),
          branchId: 'b',
          branchName: 'B',
          org: OrgSummary(id: 'o', name: 'O', slug: 'o'),
          mediaKind: video ? 'VIDEO' : 'AUDIO',
          streamUrl: hls.m4a,
          videoUrl: video ? hls.mp4 : null,
          hlsUrl: master ?? (video ? hls.videoMaster : hls.audioMaster),
          audioHlsUrl: video ? (audioMaster ?? hls.audioMaster) : null,
          hlsQualities: withQualities ? [for (final q in hls.qualitiesJson()) HlsQuality.fromJson(q)] : null,
        );

    setUpAll(() async {
      HttpOverrides.global = null; // vrai réseau local (le harnais de test le bloque sinon)
      hls = await HlsFixture.create();
    });
    tearDownAll(() async => hls.close());

    test('le serveur sert bien du HLS fMP4 : master trié, EXT-X-MAP, segments moof/styp', () async {
      final text = await fetch(Uri.parse(hls.videoMaster));
      expect(text, contains('BANDWIDTH='));
      expect(text, contains('RESOLUTION='));
      final v = parseMasterPlaylist(text, Uri.parse(hls.videoMaster));
      expect(v.map((e) => e.height), [240, 360, 480]);
      expect(v.map((e) => e.bandwidth).toList(), [...v.map((e) => e.bandwidth)]..sort()); // du plus léger au plus lourd
      final variant = await fetch(v.first.uri);
      expect(variant, contains('#EXT-X-MAP:URI="http://127.0.0.1:${hls.port}/seg/video/240p/init.mp4"'));
      final seg = RegExp(r'^(http://\S+seg_00000\.m4s)$', multiLine: true).firstMatch(variant)!.group(1)!;
      final bytes = (await dio.get<List<int>>(seg, options: Options(responseType: ResponseType.bytes))).data!;
      expect(String.fromCharCodes(bytes.sublist(4, 8)), anyOf('styp', 'moof'));
    });

    test('plafonnement réel : Économie → 240p, Auto mobile → 360p, qualités et master analysé donnent la même variante', () async {
      for (final withQualities in [true, false]) {
        final t = teaching(withQualities: withQualities);
        final saver = await resolvePlaybackSources(t, video: true, mode: DataMode.saver, network: NetworkKind.wifi, fetchMaster: fetch);
        expect(saver.map((s) => s.label), ['hls-variant', 'file']);
        expect(saver.first.uri.toString(), '${hls.base}/api/v1/hls/${hls.token}/video/240p.m3u8');
        final mobile = await resolvePlaybackSources(t, video: true, mode: DataMode.auto, network: NetworkKind.mobile, fetchMaster: fetch);
        expect(mobile.first.uri.pathSegments.last, '360p.m3u8');
        final wifi = await resolvePlaybackSources(t, video: true, mode: DataMode.auto, network: NetworkKind.wifi, fetchMaster: fetch);
        expect(wifi.first.uri.toString(), hls.videoMaster);
        // La variante choisie est lisible (200 + EXT-X-MAP)
        expect(await fetch(saver.first.uri), contains('#EXT-X-MAP'));
      }
    });

    test('audio : Économie → `light` (le moins lourd), Max → `standard`, et le poids annoncé suit', () async {
      final t = teaching(video: false);
      final light = await resolvePlaybackSources(t, video: false, mode: DataMode.saver, network: NetworkKind.mobile, fetchMaster: fetch);
      final best = await resolvePlaybackSources(t, video: false, mode: DataMode.max, network: NetworkKind.mobile, fetchMaster: fetch);
      expect(light.first.uri.pathSegments.last, 'light.m3u8');
      expect(best.first.uri.pathSegments.last, 'standard.m3u8');
      expect(hls.sizes['audio/light']!, lessThan(hls.sizes['audio/standard']!));
      expect(hls.sizes['video/240p']!, lessThan(hls.sizes['video/480p']!));
    });

    test('jeton refusé (403) : repli automatique sur le MP4 / m4a, qui se charge', () async {
      Future<int> get(Uri u) async => (await dio.getUri<List<int>>(u, options: Options(responseType: ResponseType.bytes, headers: {'Range': 'bytes=0-15'}))).statusCode!;
      Future<String> start(Teaching t, {required bool video}) async {
        final sources = await resolvePlaybackSources(t, video: video, mode: DataMode.auto, network: NetworkKind.wifi);
        return loadWithFallback<String>(sources, (s) async {
          final code = await get(s.uri);
          if (code >= 400) throw StateError('HTTP $code');
          return s.label;
        });
      }

      expect(await start(teaching(master: hls.videoMaster), video: true), 'hls-master'); // jeton valide : HLS
      expect(await start(teaching(master: hls.badTokenMaster), video: true), 'file'); // 403 : MP4
      expect(await start(teaching(video: false, master: '${hls.base}/api/v1/hls/jeton-test/audio/absent.m3u8'), video: false), 'file'); // 404
      expect(hls.requests.where((r) => r.endsWith('video.mp4')), isNotEmpty);
    });

    test('ffprobe : les segments servis sont bien du H.264 240p avec son', () async {
      final probe = await Process.run('ffprobe', ['-v', 'error', '-show_entries', 'stream=codec_name,height', '-of', 'csv=p=0', '${hls.base}/api/v1/hls/${hls.token}/video/240p.m3u8']);
      if (probe.exitCode != 0) return markTestSkipped('ffprobe ne lit pas les URL ici : ${probe.stderr}');
      expect(probe.stdout.toString(), allOf(contains('h264,240'), contains('aac')));
    });
  });
}
