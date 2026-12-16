import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../api/impact.dart';

// Enregistrement des témoignages : note vocale (micro) et vidéo verticale (caméra).
//
// Tout passe par deux petites interfaces ([VoiceRecorder] et [VideoCapture]) : l'interface les
// obtient par un fournisseur, ce qui permet de les remplacer dans les tests (pas de micro ni de
// caméra sur la machine de test). La compression se fait à la source, sans paquet de plus :
//   - voix : AAC-LC mono 64 kbit/s en .m4a (le format qu'attend l'API, ~0,5 Mo par minute) ;
//   - vidéo : 720p H.264 à 2,5 Mbit/s (~28 Mo pour 90 s, sous la limite de 100 Mo).

/// Un enregistrement terminé, prêt à être réécouté puis envoyé.
class RecordedMedia {
  const RecordedMedia({required this.format, required this.path, required this.durationSec, required this.mime, this.sizeBytes = 0});
  final TestimonyFormat format;
  final String path;
  final int durationSec;
  final String mime;
  final int sizeBytes;

  /// Trop lourd pour l'API (10 Mo pour la voix, 100 Mo pour la vidéo).
  bool get tooLarge => sizeBytes > (format == TestimonyFormat.voice ? voiceMaxBytes : videoMaxBytes);
}

/// Le micro ou la caméra est refusé (autorisation).
class RecordingDenied implements Exception {
  const RecordingDenied();
  @override
  String toString() => 'Accès au micro ou à la caméra refusé';
}

/// Pas de micro ou de caméra utilisable, ou l'enregistrement a échoué.
class RecordingUnavailable implements Exception {
  const RecordingUnavailable([this.detail]);
  final Object? detail;
  @override
  String toString() => 'Enregistrement indisponible${detail == null ? '' : ' : $detail'}';
}

String mimeOfPath(String path, TestimonyFormat format) {
  final ext = path.split('.').last.toLowerCase();
  return switch (ext) {
    'm4a' || 'mp4' when format == TestimonyFormat.voice => 'audio/mp4',
    'aac' => 'audio/aac',
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'webm' => format == TestimonyFormat.voice ? 'audio/webm' : 'video/webm',
    'mov' => 'video/quicktime',
    'm4v' => 'video/x-m4v',
    _ => format == TestimonyFormat.voice ? 'audio/mp4' : 'video/mp4',
  };
}

/// Enregistreur de note vocale.
abstract class VoiceRecorder {
  /// Niveau sonore de 0 à 1 (forme d'onde simple pendant l'enregistrement).
  Stream<double> get level;

  /// Démarre l'enregistrement ; false si le micro est refusé.
  Future<bool> start();

  /// Termine et renvoie le fichier (null si rien n'a été enregistré).
  Future<RecordedMedia?> stop();

  /// Abandonne l'enregistrement en cours.
  Future<void> cancel();

  Future<void> dispose();
}

/// Capture vidéo verticale (caméra frontale par défaut, bascule possible).
abstract class VideoCapture {
  /// Ouvre la caméra (frontale d'abord). Lève [RecordingDenied] ou [RecordingUnavailable].
  Future<void> open();

  /// Une autre caméra existe (bascule avant / arrière).
  bool get canSwitch;

  /// Caméra frontale active.
  bool get isFront;

  /// Aperçu en direct, plein cadre vertical.
  Widget preview();

  Future<void> switchCamera();
  Future<void> start();
  Future<RecordedMedia?> stop();
  Future<void> dispose();
}

typedef VoiceRecorderFactory = VoiceRecorder Function();
typedef VideoCaptureFactory = VideoCapture Function();

final voiceRecorderFactoryProvider = Provider<VoiceRecorderFactory>((_) => RealVoiceRecorder.new);
final videoCaptureFactoryProvider = Provider<VideoCaptureFactory>((_) => RealVideoCapture.new);

/// Dossier des enregistrements en attente d'envoi (vidé après l'envoi ou en recommençant).
Future<String> _recordingPath(String ext) async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}/temoignage-${DateTime.now().millisecondsSinceEpoch}.$ext';
}

/// Efface un enregistrement (envoyé, ou remplacé par « Recommencer »).
Future<void> deleteRecording(String? path) async {
  if (path == null) return;
  try {
    final f = File(path);
    if (await f.exists()) await f.delete();
  } catch (_) {
    // Dossier temporaire : le système le nettoiera
  }
}

class RealVoiceRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();
  final _levels = StreamController<double>.broadcast();
  StreamSubscription<Amplitude>? _amp;
  final _clock = Stopwatch();
  String? _path;

  @override
  Stream<double> get level => _levels.stream;

  @override
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final path = _path = await _recordingPath('m4a');
    try {
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1),
        path: path,
      );
    } catch (e) {
      throw RecordingUnavailable(e);
    }
    _clock
      ..reset()
      ..start();
    _amp = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
      // −60 dB (silence) à 0 dB (fort) ramenés de 0 à 1
      _levels.add(((a.current + 60) / 60).clamp(0.0, 1.0));
    });
    return true;
  }

  @override
  Future<RecordedMedia?> stop() async {
    _clock.stop();
    await _amp?.cancel();
    final path = await _recorder.stop() ?? _path;
    if (path == null) return null;
    final file = File(path);
    final size = await file.exists() ? await file.length() : 0;
    if (size == 0) return null;
    return RecordedMedia(
      format: TestimonyFormat.voice,
      path: path,
      durationSec: math.max(1, (_clock.elapsedMilliseconds / 1000).round()),
      mime: mimeOfPath(path, TestimonyFormat.voice),
      sizeBytes: size,
    );
  }

  @override
  Future<void> cancel() async {
    _clock.stop();
    await _amp?.cancel();
    try {
      await _recorder.cancel();
    } catch (_) {
      // Déjà arrêté
    }
  }

  @override
  Future<void> dispose() async {
    await _amp?.cancel();
    await _levels.close();
    await _recorder.dispose();
  }
}

class RealVideoCapture implements VideoCapture {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  var _index = 0;
  final _clock = Stopwatch();

  @override
  bool get canSwitch => _cameras.length > 1;

  @override
  bool get isFront => _cameras.isNotEmpty && _cameras[_index].lensDirection == CameraLensDirection.front;

  @override
  Future<void> open() async {
    try {
      _cameras = await availableCameras();
    } on CameraException catch (e) {
      throw _map(e);
    }
    if (_cameras.isEmpty) throw const RecordingUnavailable('aucune caméra');
    final front = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
    _index = front >= 0 ? front : 0;
    await _init();
  }

  Future<void> _init() async {
    final old = _controller;
    _controller = null;
    await old?.dispose();
    final c = CameraController(
      _cameras[_index],
      ResolutionPreset.high, // 720p
      enableAudio: true,
      videoBitrate: 2500000,
      audioBitrate: 96000,
    );
    try {
      await c.initialize();
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } on CameraException catch (e) {
      await c.dispose();
      throw _map(e);
    }
    _controller = c;
  }

  Object _map(CameraException e) {
    const denied = {'CameraAccessDenied', 'CameraAccessDeniedWithoutPrompt', 'CameraAccessRestricted', 'AudioAccessDenied', 'AudioAccessDeniedWithoutPrompt', 'AudioAccessRestricted'};
    return denied.contains(e.code) ? const RecordingDenied() : RecordingUnavailable(e.code);
  }

  @override
  Future<void> switchCamera() async {
    if (!canSwitch || (_controller?.value.isRecordingVideo ?? false)) return;
    _index = (_index + 1) % _cameras.length;
    await _init();
  }

  @override
  Widget preview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const ColoredBox(color: Colors.black);
    // L'aperçu est en paysage : on le tourne en portrait et on remplit le cadre (miroir en frontal)
    final size = c.value.previewSize ?? const Size(1280, 720);
    final view = ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: size.height, height: size.width, child: CameraPreview(c)),
      ),
    );
    return view;
  }

  @override
  Future<void> start() async {
    final c = _controller;
    if (c == null) throw const RecordingUnavailable('caméra fermée');
    try {
      await c.startVideoRecording();
    } on CameraException catch (e) {
      throw _map(e);
    }
    _clock
      ..reset()
      ..start();
  }

  @override
  Future<RecordedMedia?> stop() async {
    final c = _controller;
    if (c == null || !c.value.isRecordingVideo) return null;
    _clock.stop();
    try {
      final f = await c.stopVideoRecording();
      final size = await File(f.path).length();
      return RecordedMedia(
        format: TestimonyFormat.video,
        path: f.path,
        durationSec: math.max(1, (_clock.elapsedMilliseconds / 1000).round()),
        mime: mimeOfPath(f.path, TestimonyFormat.video),
        sizeBytes: size,
      );
    } on CameraException catch (e) {
      throw RecordingUnavailable(e.code);
    }
  }

  @override
  Future<void> dispose() async {
    final c = _controller;
    _controller = null;
    await c?.dispose();
  }
}
