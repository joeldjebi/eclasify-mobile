import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/catalog.dart';
import '../api/counts.dart';
import '../api/models.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';
import 'audio_language.dart';
import 'hls_playback.dart';
import 'subtitles.dart';
import '../i18n/i18n.dart';

/// Enseignement disponible hors ligne.
class Download {
  Download({
    required this.id,
    required this.path,
    required this.title,
    required this.orgName,
    required this.preacher,
    this.durationSec,
    required this.sizeBytes,
    this.language,
    this.audioTracks = const [],
  });
  final String id;
  final String path;
  final String title;
  final String orgName;
  final String preacher;
  final int? durationSec;
  final int sizeBytes;

  /// Langue du son téléchargé (« fr », « en ») ; null pour un téléchargement d'avant le doublage
  /// (version originale).
  final String? language;

  /// Versions audio du message au moment du téléchargement (sans liens) : le menu « Langue audio »
  /// reste proposé hors ligne.
  final List<AudioTrack> audioTracks;

  Download copyWith({String? path}) => Download(
      id: id,
      path: path ?? this.path,
      title: title,
      orgName: orgName,
      preacher: preacher,
      durationSec: durationSec,
      sizeBytes: sizeBytes,
      language: language,
      audioTracks: audioTracks);

  Map<String, dynamic> toJson() => {
        'id': id, 'path': path, 'title': title, 'orgName': orgName,
        'preacher': preacher, 'durationSec': durationSec, 'sizeBytes': sizeBytes,
        'language': language,
        'audioTracks': [for (final a in audioTracks) a.toJson()],
      };

  factory Download.fromJson(Map<String, dynamic> j) => Download(
        id: j['id'] as String,
        path: j['path'] as String,
        title: j['title'] as String,
        orgName: j['orgName'] as String,
        preacher: j['preacher'] as String,
        durationSec: j['durationSec'] as int?,
        sizeBytes: j['sizeBytes'] as int,
        language: j['language'] as String?,
        audioTracks: [
          for (final a in (j['audioTracks'] as List?) ?? const [])
            if (a is Map) AudioTrack.fromJson(Map<String, dynamic>.from(a)),
        ],
      );
}

/// Dossier des fichiers téléchargés d'un compte : `<Documents>/telechargements/<identifiant>`.
/// Remplaçable dans les tests.
final downloadsDirProvider = Provider<Future<Directory> Function(String userId)>(
  (ref) => (userId) async => Directory('${(await getApplicationDocumentsDirectory()).path}/telechargements/$userId'),
);

/// Téléchargements enregistrés pour le compte [userId] (lus dans les préférences).
Map<String, Download> storedDownloads(SharedPreferences prefs, String userId) {
  final raw = prefs.getString(AccountData.key(AccountData.downloads, userId));
  if (raw == null) return {};
  try {
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    return map.map((k, v) => MapEntry(k, Download.fromJson(v as Map<String, dynamic>)));
  } catch (_) {
    return {};
  }
}

void _store(SharedPreferences prefs, String userId, Map<String, Download> downloads) => prefs.setString(
    AccountData.key(AccountData.downloads, userId), jsonEncode(downloads.map((k, v) => MapEntry(k, v.toJson()))));

/// Suppression du compte : ses fichiers téléchargés et leur liste sont effacés du téléphone.
Future<void> deleteAccountDownloads(Ref ref, String userId) async {
  final prefs = ref.read(prefsProvider);
  for (final d in storedDownloads(prefs, userId).values) {
    try {
      final f = File(d.path);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Fichier déjà absent ou inaccessible : rien à faire
    }
  }
  try {
    final dir = await ref.read(downloadsDirProvider)(userId);
    if (await dir.exists()) await dir.delete(recursive: true);
  } catch (_) {
    // Dossier absent
  }
  await prefs.remove(AccountData.key(AccountData.downloads, userId));
}

/// Téléchargements du compte connecté (vide sans compte). La liste suit le compte : à la
/// déconnexion elle disparaît, les fichiers restent sur le téléphone et réapparaissent si le
/// même compte se reconnecte.
class DownloadsNotifier extends Notifier<Map<String, Download>> {
  final progress = <String, double>{};

  /// Compte dont la liste est affichée.
  String? _userId;

  @override
  Map<String, Download> build() {
    final userId = _userId = ref.watch(accountScopeProvider);
    if (userId == null) return {};
    final map = storedDownloads(ref.read(prefsProvider), userId);
    // Fichiers d'avant la séparation par compte (dossier commun) : rangés dans le dossier du compte
    if (map.values.any((d) => !d.path.contains('/telechargements/$userId/'))) {
      Future<void>.microtask(() => _moveIntoAccountDir(userId));
    }
    return map;
  }

  Future<void> _moveIntoAccountDir(String userId) async {
    try {
      final dir = await ref.read(downloadsDirProvider)(userId);
      await dir.create(recursive: true);
      final moved = <String, Download>{};
      for (final d in storedDownloads(ref.read(prefsProvider), userId).values) {
        if (d.path.startsWith('${dir.path}/')) continue;
        final f = File(d.path);
        if (!await f.exists()) continue;
        final target = '${dir.path}/${d.path.split('/').last}';
        await f.rename(target);
        moved[d.id] = d.copyWith(path: target);
      }
      if (moved.isEmpty || !ref.mounted) return;
      _put(userId, moved.values);
    } catch (_) {
      // Déplacement impossible : les fichiers restent lisibles à leur ancienne place
    }
  }

  /// Ajoute ou remplace des téléchargements du compte [userId], même s'il n'est plus affiché
  /// (téléchargement terminé après un changement de compte).
  void _put(String userId, Iterable<Download> items) {
    final prefs = ref.read(prefsProvider);
    if (_userId == userId) {
      state = {...state, for (final d in items) d.id: d};
      _store(prefs, userId, state);
    } else {
      _store(prefs, userId, {...storedDownloads(prefs, userId), for (final d in items) d.id: d});
    }
  }

  int get totalBytes => state.values.fold(0, (a, d) => a + d.sizeBytes);

  /// Taille du fichier avant téléchargement (« 18 Mo ») : `downloadSize` de l'API (poids exact du
  /// fichier léger, sans requête) ; à défaut demandée au serveur (premier octet, en-tête
  /// Content-Range), sinon estimée d'après la durée (≈ 64 kbit/s pour la parole).
  Future<int?> sizeOf(Teaching teaching) async {
    try {
      final full = teaching.hasPlaybackLinks ? teaching : await ref.read(catalogProvider).teaching(teaching.id);
      final source = downloadSourceFor(full);
      if (source == null) return null;
      if (source.size != null && source.size! > 0) return source.size;
      final res = await Dio().get<List<int>>(
        source.url,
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

  /// Télécharge pour le compte connecté (rien sans compte : le bouton demande de se connecter).
  /// Fichier léger `downloadUrl` s'il existe (voir [downloadSourceFor]), sinon l'audio historique.
  Future<void> download(Teaching teaching) async {
    final userId = _userId;
    if (userId == null || state.containsKey(teaching.id)) return;
    // Vidéo YouTube : lue en ligne seulement (conditions de YouTube)
    if (teaching.isYoutube) throw StateError('Pas de fichier à télécharger.');
    final full = teaching.hasPlaybackLinks ? teaching : await ref.read(catalogProvider).teaching(teaching.id);
    // Langue audio préférée : version doublée si elle existe (la route de téléchargement renvoie le fichier
    // de cette langue), sinon l'original
    final preferred = preferredAudioLanguage(ref);
    final track = resolveAudioTrack(full, preferred);
    var language = track != null && track.language.isNotEmpty ? track.language : full.language;
    ({String url, int? size, String ext})? source;
    int? dubbedTotal;
    var gotDubbed = false;
    if (track != null && track.dubbed) {
      final receipt = await ref.read(catalogProvider).downloadVersion(full.id, track.language, deviceId: ref.read(deviceIdProvider));
      final url = receipt?.url;
      if (url != null) {
        source = (url: url, size: receipt?.size, ext: Uri.parse(url).path.toLowerCase().endsWith('.mp4') ? 'mp4' : 'm4a');
        dubbedTotal = receipt?.total;
        gotDubbed = true;
      } else {
        language = (full.audioTracks.where((a) => a.original).firstOrNull)?.language ?? full.language;
      }
    }
    source ??= downloadSourceFor(full);
    if (source == null) throw StateError('Pas de fichier à télécharger.');
    final dir = await ref.read(downloadsDirProvider)(userId);
    await dir.create(recursive: true);
    final path = '${dir.path}/${full.id}.${source.ext}';
    await Dio().download(source.url, path);
    // Sous-titres de la langue de l'app : petite piste, pour qu'ils marchent sans réseau
    await downloadSubtitlesFor(full, path, AppLanguage.current, fetch: ref.read(subtitleDownloaderProvider));
    final d = Download(
      id: full.id,
      path: path,
      title: full.title,
      orgName: full.org.name,
      preacher: full.preacher.fullName,
      durationSec: full.durationSec,
      sizeBytes: await File(path).length(),
      language: language,
      audioTracks: full.audioTracks,
    );
    if (!ref.mounted) return;
    _put(userId, [d]);
    // Compteur public : le serveur compte chaque personne une fois (sans bloquer en cas d'échec) ;
    // pour une version doublée, la demande de fichier l'a déjà compté
    final total = gotDubbed ? dubbedTotal : await ref.read(catalogProvider).recordDownload(d.id, deviceId: ref.read(deviceIdProvider));
    if (total != null && ref.mounted) ref.read(countOverridesProvider.notifier).downloaded(d.id, total);
  }

  Future<void> remove(String id) async {
    final userId = _userId;
    final d = state[id];
    if (userId == null || d == null) return;
    final f = File(d.path);
    if (await f.exists()) await f.delete();
    await deleteSubtitleFiles(d.path);
    if (!ref.mounted || _userId != userId) return;
    state = {...state}..remove(id);
    _store(ref.read(prefsProvider), userId, state);
  }
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, Map<String, Download>>(DownloadsNotifier.new);
