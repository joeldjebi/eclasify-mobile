import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../api/catalog.dart';
import '../api/models.dart';
import '../storage/local_store.dart';

/// Enseignement disponible hors ligne.
class Download {
  Download({required this.id, required this.path, required this.title, required this.orgName, required this.preacher, this.durationSec, required this.sizeBytes});
  final String id;
  final String path;
  final String title;
  final String orgName;
  final String preacher;
  final int? durationSec;
  final int sizeBytes;

  Map<String, dynamic> toJson() => {
        'id': id, 'path': path, 'title': title, 'orgName': orgName,
        'preacher': preacher, 'durationSec': durationSec, 'sizeBytes': sizeBytes,
      };

  factory Download.fromJson(Map<String, dynamic> j) => Download(
        id: j['id'] as String,
        path: j['path'] as String,
        title: j['title'] as String,
        orgName: j['orgName'] as String,
        preacher: j['preacher'] as String,
        durationSec: j['durationSec'] as int?,
        sizeBytes: j['sizeBytes'] as int,
      );
}

class DownloadsNotifier extends Notifier<Map<String, Download>> {
  static const _key = 'eclesify.downloads';
  final progress = <String, double>{};

  @override
  Map<String, Download> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return {};
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    return map.map((k, v) => MapEntry(k, Download.fromJson(v as Map<String, dynamic>)));
  }

  int get totalBytes => state.values.fold(0, (a, d) => a + d.sizeBytes);

  /// Taille du fichier avant téléchargement (« 18 Mo ») : demandée au serveur (premier octet,
  /// en-tête Content-Range), sinon estimée d'après la durée (≈ 64 kbit/s pour la parole).
  Future<int?> sizeOf(Teaching teaching) async {
    try {
      final full = teaching.streamUrl != null ? teaching : await ref.read(catalogProvider).teaching(teaching.id);
      final res = await Dio().get<List<int>>(
        full.streamUrl!,
        options: Options(
          headers: {'Range': 'bytes=0-0'},
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (s) => s != null && s < 400,
        ),
      );
      final range = res.headers.value('content-range');
      final total = range == null ? null : int.tryParse(range.split('/').last);
      if (total != null && total > 0) return total;
      final length = int.tryParse(res.headers.value('content-length') ?? '');
      if (res.statusCode == 200 && length != null && length > 1) return length;
    } catch (_) {
      // Pas de réponse : estimation
    }
    final d = teaching.durationSec;
    return d == null || d <= 0 ? null : d * 64000 ~/ 8;
  }

  Future<void> download(Teaching teaching) async {
    if (state.containsKey(teaching.id)) return;
    final full = teaching.streamUrl != null ? teaching : await ref.read(catalogProvider).teaching(teaching.id);
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/telechargements');
    await dir.create(recursive: true);
    final path = '${dir.path}/${full.id}.m4a';
    await Dio().download(full.streamUrl!, path);
    final d = Download(
      id: full.id,
      path: path,
      title: full.title,
      orgName: full.org.name,
      preacher: full.preacher.fullName,
      durationSec: full.durationSec,
      sizeBytes: await File(path).length(),
    );
    state = {...state, d.id: d};
    _save();
  }

  Future<void> remove(String id) async {
    final d = state[id];
    if (d == null) return;
    final f = File(d.path);
    if (await f.exists()) await f.delete();
    state = {...state}..remove(id);
    _save();
  }

  void _save() => ref.read(prefsProvider).setString(_key, jsonEncode(state.map((k, v) => MapEntry(k, v.toJson()))));
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, Map<String, Download>>(DownloadsNotifier.new);
