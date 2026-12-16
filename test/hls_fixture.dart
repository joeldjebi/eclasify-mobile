import 'dart:io';

/// Vrai HLS fabriqué avec ffmpeg, à la structure du contrat (eclasify-back/docs/playback-hls.md) :
/// segments fMP4 de 6 s, variantes vidéo 240p / 360p / 480p (son 64 kbit/s mono intégré), variantes
/// audio `light` (48 kbit/s) et `standard` (64 kbit/s), masters avec BANDWIDTH et RESOLUTION triés du
/// plus léger au plus lourd. Le petit serveur imite l'API : jeton dans l'URL, variantes en URI
/// relatives, segments en URL absolues (« signées »), 403 sans bon jeton.
class HlsFixture {
  HlsFixture._(this.dir, this.server, this.token);
  final Directory dir;
  final HttpServer server;
  final String token;

  int get port => server.port;
  String get base => 'http://127.0.0.1:$port';
  String get videoMaster => '$base/api/v1/hls/$token/video/master.m3u8';
  String get audioMaster => '$base/api/v1/hls/$token/audio/master.m3u8';
  String get badTokenMaster => '$base/api/v1/hls/mauvais/video/master.m3u8';
  String get mp4 => '$base/files/video.mp4';
  String get m4a => '$base/files/audio.m4a';

  /// Poids réels (octets) des variantes, comme `hlsQualities[].sizeBytes`.
  final sizes = <String, int>{};
  final peaks = <String, int>{};
  final requests = <String>[];

  static bool get ffmpegAvailable {
    try {
      return Process.runSync('ffmpeg', ['-version']).exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<HlsFixture> create() async {
    final dir = await Directory.systemTemp.createTemp('eclesify-hls-');
    Future<void> ff(List<String> args) async {
      final r = await Process.run('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args]);
      if (r.exitCode != 0) throw StateError('ffmpeg : ${r.stderr}');
    }

    final src = '${dir.path}/src.mp4';
    await ff([
      '-f', 'lavfi', '-i', 'testsrc=size=1280x720:rate=25', //
      '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=44100',
      '-t', '14', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-c:a', 'aac', src,
    ]);
    final fixture = HlsFixture._(dir, await _bind(), 'jeton-test');

    List<String> hlsOut(String kind, String id) => [
          '-f', 'hls', '-hls_time', '6', '-hls_playlist_type', 'vod', '-hls_segment_type', 'fmp4',
          '-hls_flags', 'independent_segments', '-hls_fmp4_init_filename', 'init.mp4',
          '-hls_segment_filename', '${dir.path}/$kind/$id/seg_%05d.m4s', '${dir.path}/$kind/$id/$id.m3u8',
        ];

    // Vidéo : image + son 64 kbit/s mono dans chaque variante
    const video = [('240p', 240, 220), ('360p', 360, 450), ('480p', 480, 800)];
    for (final (id, h, maxrate) in video) {
      await Directory('${dir.path}/video/$id').create(recursive: true);
      await ff([
        '-i', src, '-vf', 'scale=-2:$h', '-c:v', 'libx264', '-profile:v', 'main', '-preset', 'veryfast',
        '-crf', '29', '-maxrate', '${maxrate}k', '-bufsize', '${maxrate * 2}k', '-g', '150', '-keyint_min', '150',
        '-sc_threshold', '0', '-c:a', 'aac', '-b:a', '64k', '-ac', '1',
        ...hlsOut('video', id),
      ]);
    }
    // Audio seul (version « audio » d'une vidéo, ou enseignement audio)
    const audio = [('light', 48), ('standard', 64)];
    for (final (id, kbps) in audio) {
      await Directory('${dir.path}/audio/$id').create(recursive: true);
      await ff(['-i', src, '-vn', '-c:a', 'aac', '-b:a', '${kbps}k', '-ac', '1', '-ar', '44100', ...hlsOut('audio', id)]);
    }
    // Fichiers historiques (repli)
    await ff(['-i', src, '-vf', 'scale=-2:480', '-c:v', 'libx264', '-c:a', 'aac', '${dir.path}/video.mp4']);
    await ff(['-i', src, '-vn', '-c:a', 'aac', '-b:a', '64k', '${dir.path}/audio.m4a']);

    // Masters écrits à la main (comme l'API) : BANDWIDTH = pic réel d'un segment
    Future<int> peak(String kind, String id) async {
      var biggest = 0;
      var total = 0;
      await for (final f in Directory('${dir.path}/$kind/$id').list()) {
        if (f is File && f.path.endsWith('.m4s')) {
          final n = await f.length();
          total += n;
          if (n > biggest) biggest = n;
        }
      }
      fixture.sizes['$kind/$id'] = total;
      return biggest * 8 ~/ 6;
    }

    final v = StringBuffer('#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-INDEPENDENT-SEGMENTS\n');
    for (final (id, h, _) in video) {
      final bw = fixture.peaks['video/$id'] = await peak('video', id);
      v.write('#EXT-X-STREAM-INF:BANDWIDTH=$bw,AVERAGE-BANDWIDTH=${bw * 8 ~/ 10},RESOLUTION=${h * 16 ~/ 9 ~/ 2 * 2}x$h,'
          'FRAME-RATE=25.000,CODECS="avc1.4d401f,mp4a.40.2"\n$id.m3u8\n');
    }
    await File('${dir.path}/video/master.m3u8').writeAsString(v.toString());
    final a = StringBuffer('#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-INDEPENDENT-SEGMENTS\n');
    for (final (id, _) in audio) {
      final bw = fixture.peaks['audio/$id'] = await peak('audio', id);
      a.write('#EXT-X-STREAM-INF:BANDWIDTH=$bw,AVERAGE-BANDWIDTH=${bw * 8 ~/ 10},CODECS="mp4a.40.2"\n$id.m3u8\n');
    }
    await File('${dir.path}/audio/master.m3u8').writeAsString(a.toString());

    fixture.server.listen(fixture._handle);
    return fixture;
  }

  /// Premier port libre à partir de 8700.
  static Future<HttpServer> _bind() async {
    for (var port = 8700; port < 8800; port++) {
      try {
        return await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      } on SocketException {
        continue;
      }
    }
    throw StateError('Aucun port libre entre 8700 et 8799');
  }

  Future<void> _handle(HttpRequest req) async {
    final path = req.uri.path;
    requests.add(path);
    final res = req.response;
    Future<void> send(File f, String type) async {
      res.headers.contentType = ContentType.parse(type);
      await res.addStream(f.openRead());
      await res.close();
    }

    Future<void> status(int code) async {
      res.statusCode = code;
      await res.close();
    }

    final hls = RegExp(r'^/api/v1/hls/([^/]+)/(audio|video)/(.+\.m3u8)$').firstMatch(path);
    if (hls != null) {
      if (hls.group(1) != token) return status(403);
      final name = hls.group(3)!;
      final kind = hls.group(2);
      final id = name.replaceFirst('.m3u8', '');
      final target = File(name == 'master.m3u8' ? '${dir.path}/$kind/master.m3u8' : '${dir.path}/$kind/$id/$id.m3u8');
      if (!await target.exists()) return status(404);
      var text = await target.readAsString();
      if (hls.group(3) != 'master.m3u8') {
        // L'API réécrit init et segments en URL absolues signées
        final prefix = '$base/seg/${hls.group(2)}/$id';
        text = text.replaceAllMapped(RegExp(r'URI="([^"]+)"'), (m) => 'URI="$prefix/${m.group(1)}"').replaceAllMapped(
            RegExp(r'^(seg_\d+\.m4s)$', multiLine: true), (m) => '$prefix/${m.group(1)}');
      }
      res.headers.set('content-type', 'application/vnd.apple.mpegurl');
      res.headers.set('cache-control', 'private, max-age=600');
      res.write(text);
      return res.close();
    }
    final seg = RegExp(r'^/seg/(audio|video)/([^/]+)/(.+)$').firstMatch(path);
    if (seg != null) {
      final f = File('${dir.path}/${seg.group(1)}/${seg.group(2)}/${seg.group(3)}');
      return await f.exists() ? send(f, 'video/mp4') : status(404);
    }
    if (path == '/files/video.mp4') return send(File('${dir.path}/video.mp4'), 'video/mp4');
    if (path == '/files/audio.m4a') return send(File('${dir.path}/audio.m4a'), 'audio/mp4');
    return status(404);
  }

  Future<void> close() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  }

  /// `hlsQualities` tel que l'API le renverrait pour cette fixture.
  List<Map<String, Object?>> qualitiesJson() => [
        for (final id in ['light', 'standard'])
          {'id': id, 'type': 'audio', 'height': null, 'bitrate': peaks['audio/$id']! * 8 ~/ 10, 'peakBitrate': peaks['audio/$id'], 'sizeBytes': sizes['audio/$id'], 'codec': 'aac-lc'},
        for (final (id, h) in [('240p', 240), ('360p', 360), ('480p', 480)])
          {'id': id, 'type': 'video', 'height': h, 'bitrate': peaks['video/$id']! * 8 ~/ 10, 'peakBitrate': peaks['video/$id'], 'sizeBytes': sizes['video/$id'], 'codec': 'h264'},
      ];
}
