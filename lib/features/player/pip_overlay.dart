import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/player/pip.dart';
import '../../core/player/video_controller.dart';
import '../../ui/tokens.dart';

/// Android, activité en image dans l'image : toute l'app tient dans la petite fenêtre, on n'y
/// montre que la vidéo (ni commandes, ni texte, ni barre d'onglets) ; l'interface normale est
/// gardée dessous et réapparaît à la sortie du PiP.
class PipOverlay extends ConsumerWidget {
  const PipOverlay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inPip = ref.watch(pipModeProvider) == PipMode.activity;
    final c = ref.watch(videoProvider.select((s) => s.controller));
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        Positioned.fill(child: child),
        if (inPip && c != null)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.videoBackground,
              child: Center(
                child: AspectRatio(
                  aspectRatio: c.value.isInitialized ? c.value.aspectRatio : 16 / 9,
                  child: VideoPlayer(c),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
