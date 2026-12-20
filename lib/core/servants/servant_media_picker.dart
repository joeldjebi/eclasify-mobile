import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'servant_channel_models.dart';

/// Fichier choisi sur le téléphone, avant envoi.
class PickedMedia {
  const PickedMedia({required this.path, required this.name, required this.sizeBytes, required this.contentType, this.durationSec});
  final String path;
  final String name;
  final int sizeBytes;
  final String contentType;

  /// Durée connue d'avance (enregistrement fait dans l'app) ; sinon mesurée par [ServantMediaPicker.durationSec].
  final int? durationSec;

  PickedMedia withDuration(int sec) => PickedMedia(path: path, name: name, sizeBytes: sizeBytes, contentType: contentType, durationSec: sec);
}

/// Types MIME attendus par l'API d'après l'extension (ceux de `media-rules.ts`).
String servantContentType(String path, ServantMediaKind kind) {
  final ext = path.split('.').last.toLowerCase();
  return switch (ext) {
    'mp3' => 'audio/mpeg',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'wav' => 'audio/wav',
    'ogg' || 'oga' => 'audio/ogg',
    'flac' => 'audio/flac',
    'webm' => kind == ServantMediaKind.audio ? 'audio/webm' : 'video/webm',
    'mp4' => kind == ServantMediaKind.audio ? 'audio/mp4' : 'video/mp4',
    'm4v' => 'video/x-m4v',
    'mov' => 'video/quicktime',
    'mkv' => 'video/x-matroska',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'jpg' || 'jpeg' || 'heic' => 'image/jpeg',
    _ => switch (kind) { ServantMediaKind.audio => 'audio/mp4', ServantMediaKind.video => 'video/mp4', ServantMediaKind.image => 'image/jpeg' },
  };
}

/// Choix d'un fichier et mesure de sa durée. Interface remplaçable dans les tests.
abstract class ServantMediaPicker {
  /// Ouvre le sélecteur du téléphone ; null si la personne annule.
  Future<PickedMedia?> pick(ServantMediaKind kind);

  /// Plusieurs audios ou vidéos d'un coup (épisodes d'une série) ; liste vide si la personne annule.
  Future<List<PickedMedia>> pickMany(ServantMediaKind kind);

  /// Durée en secondes (arrondie au-dessus) ; null si le fichier est illisible.
  Future<int?> durationSec(String path);
}

class RealServantMediaPicker implements ServantMediaPicker {
  @override
  Future<PickedMedia?> pick(ServantMediaKind kind) async {
    String? path;
    switch (kind) {
      case ServantMediaKind.audio:
        // Liste d'extensions plutôt que FileType.audio : sur iOS, ce dernier n'ouvre que la musique Apple
        final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'mp4']);
        path = r.isEmpty ? null : r.first.path;
      case ServantMediaKind.video:
        path = (await ImagePicker().pickVideo(source: ImageSource.gallery))?.path;
      case ServantMediaKind.image:
        path = (await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 88))?.path;
    }
    if (path == null) return null;
    final size = await File(path).length();
    return PickedMedia(path: path, name: path.split('/').last, sizeBytes: size, contentType: servantContentType(path, kind));
  }

  @override
  Future<List<PickedMedia>> pickMany(ServantMediaKind kind) async {
    final List<String> paths;
    if (kind == ServantMediaKind.video) {
      paths = [for (final x in await ImagePicker().pickMultiVideo()) x.path];
    } else {
      final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'mp4']);
      paths = [for (final f in r) ?f.path];
    }
    return [
      for (final path in paths)
        PickedMedia(path: path, name: path.split('/').last, sizeBytes: await File(path).length(), contentType: servantContentType(path, kind)),
    ];
  }

  @override
  Future<int?> durationSec(String path) async {
    // video_player lit aussi les audios et ne touche pas au lecteur de messages en cours
    final c = VideoPlayerController.file(File(path));
    try {
      await c.initialize().timeout(const Duration(seconds: 20));
      final ms = c.value.duration.inMilliseconds;
      return ms <= 0 ? null : (ms / 1000).ceil();
    } catch (_) {
      return null;
    } finally {
      unawaited(c.dispose());
    }
  }
}

final servantMediaPickerProvider = Provider<ServantMediaPicker>((_) => RealServantMediaPicker());

/// Ce qui empêche d'envoyer un fichier, vu avant tout envoi.
enum ServantFileProblem { tooHeavy, unreadable, tooLong }

/// Contrôle local d'un audio ou d'une vidéo : taille, lisibilité, durée (limites de l'API,
/// `GET /me/servant/channel`). Null : le fichier peut partir.
ServantFileProblem? checkServantFile({required ServantMediaKind kind, required int sizeBytes, required int? durationSec, required ServantLimits limits}) {
  if (sizeBytes > limits.maxBytes(kind)) return ServantFileProblem.tooHeavy;
  if (kind != ServantMediaKind.image) {
    if (durationSec == null || durationSec <= 0) return ServantFileProblem.unreadable;
    // 5 s de tolérance, comme l'API après conversion
    if (durationSec > limits.maxSec(kind) + 5) return ServantFileProblem.tooLong;
  }
  return null;
}
