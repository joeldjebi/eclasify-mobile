import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../core/api/catalog.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/video_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

/// Lecteur vidéo (maquette « Lecteur vidéo »).
class VideoScreen extends ConsumerWidget {
  const VideoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(videoProvider);
    final video = ref.read(videoProvider.notifier);
    final t = session.teaching;
    if (t == null) return const Scaffold(backgroundColor: AppColors.bg, body: LoadingView());
    final following = ref.watch(followsProvider).any((o) => o.id == t.org.id);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
          children: [
            SizedBox(
              height: 48,
              child: Row(children: [
                CupertinoButton(
                  onPressed: () => context.pop(),
                  child: const Icon(CupertinoIcons.chevron_down, color: Colors.white, size: 26, semanticLabel: 'Réduire le lecteur'),
                ),
                Expanded(
                  child: Text(t.org.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
                CupertinoButton(
                  onPressed: () {
                    video.close();
                    context.pop();
                  },
                  child: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 22, semanticLabel: 'Fermer la vidéo'),
                ),
              ]),
            ),
            if (session.error != null)
              AspectRatio(aspectRatio: 16 / 9, child: ErrorView(error: session.error!))
            else if (session.audioOnly)
              const _AudioOnlyPanel()
            else
              const _VideoArea(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(CupertinoIcons.videocam_fill, size: 16, color: AppColors.gold),
                  SizedBox(width: 6),
                  Text('PRÉDICATION VIDÉO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.gold)),
                ]),
                const SizedBox(height: 6),
                Text(t.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.2)),
                const SizedBox(height: 12),
                Row(children: [
                  OrgAvatar(seed: t.preacher.id, name: t.preacher.fullName, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.preacher.fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      Text(t.branchName, style: AppText.caption),
                    ]),
                  ),
                  FollowButton(
                    following: following,
                    onPressed: () async {
                      if (!following && !await requireLogin(context, ref, reason: 'suivre ${t.org.name}')) return;
                      ref.read(followsProvider.notifier).toggle(t.org);
                    },
                  ),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  CupertinoSlidingSegmentedControl<bool>(
                    groupValue: session.audioOnly,
                    backgroundColor: AppColors.chip,
                    thumbColor: AppColors.gold,
                    onValueChanged: (v) {
                      if (v == true && t.streamUrl == null) {
                        showToast(context, 'Cette vidéo n’a pas de son à écouter seul.');
                        return;
                      }
                      if (v != null) video.setAudioOnly(v);
                    },
                    children: {
                      false: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('Vidéo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: session.audioOnly ? AppColors.text : AppColors.bg)),
                      ),
                      true: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('Audio seul', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: session.audioOnly ? AppColors.bg : AppColors.text)),
                      ),
                    },
                  ),
                  const SizedBox(width: 10),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 36),
                    color: AppColors.chip,
                    borderRadius: BorderRadius.circular(999),
                    onPressed: () => showToast(context, 'Qualité automatique (480p) : adaptée aux données mobiles.'),
                    child: const Text('Qualité : Auto', style: TextStyle(fontSize: 13, color: AppColors.text)),
                  ),
                ]),
                const SizedBox(height: 16),
                GoldButton(
                  label: 'Ce message m’a touché : semer',
                  icon: CupertinoIcons.leaf_arrow_circlepath,
                  height: 52,
                  onPressed: () => context.push('/seed/${t.id}'),
                ),
                if (t.bibleReferences.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final v in t.bibleReferences)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
                        child: Text(v, style: const TextStyle(fontSize: 13)),
                      ),
                  ]),
                ],
                if (t.series != null) _SameSeries(seriesId: t.series!.id, currentId: t.id),
                if (t.description != null && t.description!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(t.description!, style: AppText.caption.copyWith(height: 1.5)),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zone vidéo 16:9 : touche = afficher les commandes, double ±15 s, barre or.
class _VideoArea extends ConsumerStatefulWidget {
  const _VideoArea();
  @override
  ConsumerState<_VideoArea> createState() => _VideoAreaState();
}

class _VideoAreaState extends ConsumerState<_VideoArea> {
  bool _controls = true;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(videoProvider).controller;
    final video = ref.read(videoProvider.notifier);
    if (c == null) return const AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black, child: LoadingView()));
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: GestureDetector(
        onTap: () => setState(() => _controls = !_controls),
        child: ColoredBox(
          color: Colors.black,
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: c,
            builder: (_, v, _) => Stack(fit: StackFit.expand, children: [
              Center(child: v.isInitialized ? AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(c)) : const LoadingView()),
              if (_controls) ...[
                const ColoredBox(color: Color(0x59000000)),
                Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _Ctl(icon: CupertinoIcons.gobackward_15, label: 'Reculer de 15 secondes', onTap: () => video.seekBy(const Duration(seconds: -15))),
                    const SizedBox(width: 28),
                    v.isBuffering
                        ? const CupertinoActivityIndicator(color: Colors.white, radius: 16)
                        : _Ctl(
                            icon: v.isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                            label: v.isPlaying ? 'Pause' : 'Lecture',
                            size: 40,
                            onTap: video.toggle,
                          ),
                    const SizedBox(width: 28),
                    _Ctl(icon: CupertinoIcons.goforward_15, label: 'Avancer de 15 secondes', onTap: () => video.seekBy(const Duration(seconds: 15))),
                  ]),
                ),
              ],
              Positioned(
                left: 12,
                right: 8,
                bottom: 6,
                child: Row(children: [
                  Text(formatClock(v.position), style: const TextStyle(fontSize: 11, color: Color(0xFFE5E5E5))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VideoProgressIndicator(
                      c,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      colors: const VideoProgressColors(playedColor: AppColors.gold, bufferedColor: Color(0x66FFFFFF), backgroundColor: Color(0x33FFFFFF)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(formatClock(v.duration), style: const TextStyle(fontSize: 11, color: Color(0xFFE5E5E5))),
                  CupertinoButton(
                    padding: const EdgeInsets.only(left: 8),
                    minimumSize: const Size(32, 32),
                    onPressed: () => Navigator.of(context, rootNavigator: true).push(
                      PageRouteBuilder<void>(pageBuilder: (_, _, _) => _FullscreenVideo(controller: c), opaque: true),
                    ),
                    child: const Icon(CupertinoIcons.fullscreen, size: 18, color: Colors.white, semanticLabel: 'Plein écran'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Ctl extends StatelessWidget {
  const _Ctl({required this.icon, required this.label, required this.onTap, this.size = 28});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
        onPressed: onTap,
        child: Icon(icon, size: size, color: Colors.white, semanticLabel: label),
      );
}

/// Écran « Audio seul » à la place de l'image.
class _AudioOnlyPanel extends ConsumerWidget {
  const _AudioOnlyPanel();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerProvider);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: const Color(0xFF2A1F0C),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(color: const Color(0xFF8A5A12), borderRadius: BorderRadius.circular(8)),
            child: const Icon(CupertinoIcons.headphones, color: AppColors.gold, size: 44),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Audio seul', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('La vidéo est coupée pour économiser vos données. L’écoute continue écran verrouillé.',
                  style: TextStyle(fontSize: 13, color: AppColors.sand, height: 1.4)),
              const SizedBox(height: 8),
              Row(children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(36, 36),
                  onPressed: ref.read(playerProvider.notifier).toggle,
                  child: Icon(now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Expanded(child: ThinProgress(value: now.progress, color: AppColors.gold)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Autres épisodes de la même série.
class _SameSeries extends ConsumerWidget {
  const _SameSeries({required this.seriesId, required this.currentId});
  final String seriesId;
  final String currentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(seriesProvider(seriesId)).value;
    final others = s?.teachings.where((t) => t.id != currentId).toList() ?? [];
    if (others.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 20),
      const Text('Dans la même série', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      for (final t in others)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.openTeaching(ref, t),
          child: SizedBox(
            height: 60,
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  width: 80,
                  height: 45,
                  color: AppColors.coverFor(t.id),
                  alignment: Alignment.bottomRight,
                  padding: const EdgeInsets.all(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(3)),
                    child: Text(formatClock(Duration(seconds: t.durationSec ?? 0)), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  Text(t.isVideo ? 'Vidéo' : 'Audio', style: AppText.caption),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Plein écran paysage.
class _FullscreenVideo extends StatefulWidget {
  const _FullscreenVideo({required this.controller});
  final VideoPlayerController controller;
  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Center(
            child: AspectRatio(aspectRatio: widget.controller.value.aspectRatio, child: VideoPlayer(widget.controller)),
          ),
        ),
      );
}
