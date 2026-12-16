import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../player/player_controller.dart';
import '../player/video_controller.dart';

/// Une note vocale ou une vidéo de témoignage ne doit pas couper brutalement le lecteur principal :
/// celui-ci est mis en pause en douceur (le volume descend), puis repris à la fin du témoignage si
/// c'est lui qu'on avait interrompu. Plusieurs témoignages peuvent s'enchaîner : le lecteur
/// principal n'est repris qu'à la fin du dernier.
class MainPlaybackGuard {
  MainPlaybackGuard(this.ref);
  final Ref ref;

  int _holders = 0;
  bool _resumeAudio = false;
  bool _resumeVideo = false;
  Future<void>? _pausing;

  /// Un témoignage démarre : le lecteur principal se met en pause (une seule fois pour tous).
  Future<void> acquire() async {
    _holders++;
    if (_holders > 1) return _pausing;
    return _pausing = () async {
      try {
        _resumeAudio = await ref.read(playerProvider.notifier).pauseGently();
        _resumeVideo = await ref.read(videoProvider.notifier).pauseGently();
      } catch (e) {
        debugPrint('Pause en douceur impossible : $e');
      }
    }();
  }

  /// Le témoignage s'est terminé (ou a été mis en pause, ou fermé) : reprise si on avait interrompu quelque chose.
  Future<void> release() async {
    if (_holders == 0) return;
    _holders--;
    if (_holders > 0) return;
    await _pausing;
    final audio = _resumeAudio;
    final video = _resumeVideo;
    _resumeAudio = _resumeVideo = false;
    try {
      if (audio) await ref.read(playerProvider.notifier).resumeGently();
      if (video) await ref.read(videoProvider.notifier).resumeGently();
    } catch (e) {
      debugPrint('Reprise impossible : $e');
    }
  }
}

final mainPlaybackGuardProvider = Provider<MainPlaybackGuard>((ref) => MainPlaybackGuard(ref));

/// Note vocale en cours de lecture dans une liste (une seule à la fois).
class ActiveVoiceNote extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

final activeVoiceNoteProvider = NotifierProvider<ActiveVoiceNote, String?>(ActiveVoiceNote.new);
