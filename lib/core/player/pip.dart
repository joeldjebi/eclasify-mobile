import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../router.dart';

/// Image dans l'image (PiP) système, pour la vidéo seulement.
///
/// `video_player` ne sait pas faire de PiP : le natif s'en charge (canal « eclesify/pip »).
/// - iOS : un lecteur AVPlayer natif prend le relais (même lien, même seconde) dans la fenêtre
///   flottante ; à la fin du PiP, Flutter reprend à la seconde renvoyée.
/// - Android : c'est l'activité qui passe en PiP ; le lecteur Flutter continue, seule la vidéo
///   est affichée (voir [PipMode.activity]).
class PipService {
  PipService([MethodChannel? channel]) : _channel = channel ?? const MethodChannel(channelName) {
    _channel.setMethodCallHandler(_onCall);
  }

  static const channelName = 'eclesify/pip';
  final MethodChannel _channel;

  /// Appelé à chaque événement du natif (voir [PipEvent]).
  void Function(PipEvent event)? onEvent;

  Future<bool>? _supported;

  /// L'appareil (et la version du système) gèrent-ils le PiP ? Faux sans module natif.
  Future<bool> isSupported() => _supported ??= _channel.invokeMethod<bool>('isSupported').then((v) => v ?? false).catchError((_) => false);

  /// Démarre le PiP. Renvoie false si le système refuse (le relais audio prend alors le relais).
  Future<bool> start({required String url, required Duration position, required bool playing, required bool hls}) async {
    try {
      return await _channel.invokeMethod<bool>('start', {
            'url': url,
            'positionMs': position.inMilliseconds,
            'playing': playing,
            'hls': hls,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// iOS : ferme la fenêtre flottante (la lecture est fermée depuis l'app).
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {
      // Sans module natif : rien
    }
  }

  /// Android : l'activité passe d'elle-même en PiP quand on quitte l'app pendant que la vidéo joue.
  Future<void> setArmed(bool armed, {bool playing = true}) async {
    try {
      await _channel.invokeMethod<void>('setArmed', {'armed': armed, 'playing': playing});
    } catch (_) {
      // Sans module natif : rien
    }
  }

  Future<dynamic> _onCall(MethodCall call) async {
    final args = call.arguments is Map ? Map<Object?, Object?>.from(call.arguments as Map) : const <Object?, Object?>{};
    switch (call.method) {
      case 'pipStopped':
        onEvent?.call(PipStopped(
          position: Duration(milliseconds: (args['positionMs'] as num?)?.toInt() ?? 0),
          playing: args['playing'] as bool? ?? false,
          restore: args['restore'] as bool? ?? true,
          openScreen: args['openScreen'] as bool? ?? false,
        ));
      case 'pipMode':
        onEvent?.call(PipModeChanged(active: args['active'] as bool? ?? false));
      case 'pipClosed':
        onEvent?.call(const PipClosed());
      case 'pipToggle':
        onEvent?.call(const PipToggle());
    }
    return null;
  }
}

sealed class PipEvent {
  const PipEvent();
}

/// iOS : la fenêtre flottante est terminée. [restore] : retour dans l'app (bouton ou app rouverte) ;
/// sinon, elle a été fermée avec la croix. [openScreen] : bouton « retour » de la fenêtre (rouvrir l'écran vidéo).
class PipStopped extends PipEvent {
  const PipStopped({required this.position, required this.playing, required this.restore, this.openScreen = false});
  final Duration position;
  final bool playing;
  final bool restore;
  final bool openScreen;
}

/// Android : l'activité entre dans / sort du mode PiP.
class PipModeChanged extends PipEvent {
  const PipModeChanged({required this.active});
  final bool active;
}

/// Android : fenêtre PiP fermée avec la croix (l'activité s'arrête en PiP).
class PipClosed extends PipEvent {
  const PipClosed();
}

/// Android : bouton lecture/pause de la fenêtre PiP.
class PipToggle extends PipEvent {
  const PipToggle();
}

final pipServiceProvider = Provider<PipService>((ref) => PipService());

/// Le PiP est disponible sur cet appareil (le bouton est masqué sinon).
final pipSupportedProvider = FutureProvider<bool>((ref) => ref.read(pipServiceProvider).isSupported());

enum PipMode {
  off,

  /// iOS : fenêtre flottante gérée par un lecteur natif ; l'app reste utilisable.
  floating,

  /// Android : toute l'activité est dans la petite fenêtre ; on n'affiche que la vidéo.
  activity,
}

class PipModeNotifier extends Notifier<PipMode> {
  @override
  PipMode build() => PipMode.off;
  void set(PipMode mode) => state = mode;
}

final pipModeProvider = NotifierProvider<PipModeNotifier, PipMode>(PipModeNotifier.new);

/// Ouvre l'écran vidéo quand on revient du PiP (surchargé dans les tests).
final pipRestoreOpenerProvider = Provider<void Function()>((ref) => () {
      try {
        final router = ref.read(routerProvider);
        final path = router.routerDelegate.currentConfiguration.uri.path;
        if (path != '/video') router.push('/video');
      } catch (e) {
        debugPrint('[PiP] retour à la vidéo impossible : $e');
      }
    });

bool get pipIsIos => defaultTargetPlatform == TargetPlatform.iOS;
