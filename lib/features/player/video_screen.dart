import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../core/player/video_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'playback_sheets.dart';

/// Lecteur vidéo (maquette « Lecteur vidéo »).
class VideoScreen extends ConsumerWidget {
  const VideoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Séance terminée ailleurs (épisode suivant en audio, fermeture depuis la feuille) : on referme l'écran
    ref.listen(videoProvider.select((v) => v.active), (was, active) {
      if (was == true && !active && context.canPop()) context.pop();
    });
    final session = ref.watch(videoProvider);
    final video = ref.read(videoProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    final sleep = ref.watch(sleepTimerProvider);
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
            Row(children: [
              CupertinoButton(
                minimumSize: const Size(44, 44),
                onPressed: () => context.pop(),
                child: const Icon(CupertinoIcons.chevron_down, color: Colors.white, size: 26, semanticLabel: 'Réduire le lecteur'),
              ),
              Expanded(
                child: Text(t.org.name,
                    textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
                onPressed: () => _showOptions(context, ref, t),
                child: const Icon(CupertinoIcons.ellipsis_circle, color: Colors.white, size: 24, semanticLabel: 'Plus d’options'),
              ),
              CupertinoButton(
                padding: const EdgeInsets.only(left: 4, right: 12),
                minimumSize: const Size(44, 44),
                onPressed: () {
                  video.close();
                  context.pop();
                },
                child: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 22, semanticLabel: 'Fermer la vidéo'),
              ),
            ]),
            if (session.error != null)
              AspectRatio(aspectRatio: 16 / 9, child: ErrorView(error: session.error!))
            else if (session.audioOnly)
              const _AudioOnlyPanel()
            else
              const _VideoArea(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(CupertinoIcons.videocam_fill, size: 16, color: AppColors.gold),
                  const SizedBox(width: 6),
                  Expanded(child: Text('PRÉDICATION VIDÉO', maxLines: 1, style: AppText.caption1Emphasized.gold)),
                ]),
                const SizedBox(height: 6),
                Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
                const SizedBox(height: 12),
                Row(children: [
                  OrgAvatar(seed: t.preacher.id, name: t.preacher.fullName, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                      Text(t.branchName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.secondary),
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
                Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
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
                        child: Text('Vidéo', style: session.audioOnly ? AppText.footnoteEmphasized : AppText.footnoteEmphasized.onGold),
                      ),
                      true: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('Audio seul', style: session.audioOnly ? AppText.footnoteEmphasized.onGold : AppText.footnoteEmphasized),
                      ),
                    },
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 36),
                    color: AppColors.chip,
                    borderRadius: BorderRadius.circular(999),
                    onPressed: () => showQualitySheet(context),
                    child: Text('Qualité : 480p', style: AppText.footnote.tabular),
                  ),
                ]),
                const SizedBox(height: 12),
                // Réglages rapides, comme dans le lecteur audio
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  PlayerToolButton(
                    label: 'Vitesse ${PlaybackSpeed.label(options.speed)}',
                    active: options.speed != 1.0,
                    onPressed: () => showSpeedSheet(context),
                    child: Text(PlaybackSpeed.label(options.speed),
                        maxLines: 1,
                        style: AppText.subheadlineEmphasized.tabular.copyWith(color: options.speed != 1.0 ? AppColors.gold : Colors.white)),
                  ),
                  PlayerToolButton(
                    label: 'Minuteur de sommeil',
                    active: sleep.active,
                    onPressed: () => showSleepSheet(context, ref),
                    child: sleep.active
                        ? SleepCountdown(
                            builder: (left) => Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(CupertinoIcons.moon_fill, size: 20, color: AppColors.gold),
                              if (left != null) ...[
                                const SizedBox(width: 4),
                                Text(formatClock(left), maxLines: 1, style: AppText.caption1Emphasized.gold.tabular),
                              ],
                            ]),
                          )
                        : const Icon(CupertinoIcons.moon, size: 22, color: Colors.white),
                  ),
                  PlayerToolButton(
                    label: options.repeatOne ? 'Répétition activée' : 'Répéter l’épisode',
                    active: options.repeatOne,
                    onPressed: () => ref.read(playbackOptionsProvider.notifier).setRepeatOne(!options.repeatOne),
                    child: Icon(CupertinoIcons.repeat_1, size: 22, color: options.repeatOne ? AppColors.gold : Colors.white),
                  ),
                  PlayerToolButton(
                    label: 'File d’attente',
                    active: t.series != null && options.autoplayNext,
                    onPressed: () => showQueueSheet(context, t, onPick: (next) => context.openTeaching(ref, next)),
                    child: Icon(CupertinoIcons.list_bullet,
                        size: 22, color: t.series != null && options.autoplayNext ? AppColors.gold : Colors.white),
                  ),
                  PlayerToolButton(
                    label: 'Partager',
                    onPressed: () => shareTeaching(context, t),
                    child: const Icon(CupertinoIcons.share, size: 22, color: Colors.white),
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
                        child: Text(v, style: AppText.footnote.tabular),
                      ),
                  ]),
                ],
                if (t.series != null) _SameSeries(seriesId: t.series!.id, currentId: t.id),
                if (t.description != null && t.description!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(t.description!, style: AppText.caption1.secondary.copyWith(height: 1.5)),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }

  void _showOptions(BuildContext context, WidgetRef ref, Teaching t) => showPlayerOptions(
        context,
        ref,
        teaching: t,
        isVideo: true,
        onOpenOrg: () {
          context.pop();
          context.openOrg(t.org.slug);
        },
        onOpenSeries: () {
          context.pop();
          context.openSeries(t.series!.id);
        },
        onStop: () {
          ref.read(videoProvider.notifier).close();
          if (context.canPop()) context.pop();
        },
        onPick: (next) => context.openTeaching(ref, next),
      );
}

/// Zone vidéo 16:9 avec ses commandes.
class _VideoArea extends ConsumerWidget {
  const _VideoArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(videoProvider).controller;
    if (c == null) return const AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black, child: LoadingView()));
    return AspectRatio(aspectRatio: 16 / 9, child: VideoControls(controller: c));
  }
}

/// Image et commandes de la vidéo : une touche affiche ou masque les commandes,
/// une double-touche à gauche recule, à droite avance (durées réglées dans les options).
class VideoControls extends ConsumerStatefulWidget {
  const VideoControls({super.key, required this.controller, this.fullscreen = false});
  final VideoPlayerController controller;
  final bool fullscreen;

  @override
  ConsumerState<VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends ConsumerState<VideoControls> {
  bool _visible = true;
  Timer? _hide;

  /// Retour visuel d'une double-touche : -1 recul, +1 avance.
  int _flashSide = 0;
  int _flashSeconds = 0;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.controller.value.isPlaying) setState(() => _visible = false);
    });
  }

  void _toggleVisible() {
    setState(() => _visible = !_visible);
    if (_visible) _scheduleHide();
  }

  void _doubleTap(int side) {
    final o = ref.read(playbackOptionsProvider);
    final video = ref.read(videoProvider.notifier);
    side < 0 ? video.skipBackward() : video.skipForward();
    _flashTimer?.cancel();
    setState(() {
      // Plusieurs double-touches de suite s'additionnent, comme sur YouTube
      _flashSeconds = (_flashSide == side ? _flashSeconds : 0) + (side < 0 ? o.skipBack : o.skipForward);
      _flashSide = side;
    });
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _flashSide = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final video = ref.read(videoProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    return ColoredBox(
      color: Colors.black,
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: c,
        builder: (_, v, _) => Stack(fit: StackFit.expand, children: [
          Center(child: v.isInitialized ? AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(c)) : const LoadingView()),
          // Zones de touche : gauche / droite
          Row(children: [
            for (final side in [-1, 1])
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleVisible,
                  onDoubleTap: () => _doubleTap(side),
                ),
              ),
          ]),
          if (_flashSide != 0)
            Align(
              alignment: _flashSide < 0 ? const Alignment(-0.6, 0) : const Alignment(0.6, 0),
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_flashSide < 0 ? CupertinoIcons.backward_fill : CupertinoIcons.forward_fill, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text('${_flashSide < 0 ? '−' : '+'}$_flashSeconds s', style: AppText.footnoteEmphasized.tabular),
                  ]),
                ),
              ),
            ),
          if (_visible) ...[
            const IgnorePointer(child: ColoredBox(color: Color(0x59000000))),
            Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _Ctl(
                  icon: skipBackIcon(options.skipBack),
                  label: 'Reculer de ${options.skipBack} secondes',
                  onTap: () {
                    video.skipBackward();
                    _scheduleHide();
                  },
                ),
                const SizedBox(width: 28),
                v.isBuffering
                    ? const CupertinoActivityIndicator(color: Colors.white, radius: 16)
                    : _Ctl(
                        icon: v.isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                        label: v.isPlaying ? 'Pause' : 'Lecture',
                        size: 40,
                        onTap: () {
                          video.toggle();
                          _scheduleHide();
                        },
                      ),
                const SizedBox(width: 28),
                _Ctl(
                  icon: skipForwardIcon(options.skipForward),
                  label: 'Avancer de ${options.skipForward} secondes',
                  onTap: () {
                    video.skipForward();
                    _scheduleHide();
                  },
                ),
              ]),
            ),
            if (widget.fullscreen) _FullscreenTopBar(onSpeed: () => showSpeedSheet(context)),
          ],
          // Barre de progression toujours visible (fine), avec les temps quand les commandes sont affichées
          Positioned(
            left: widget.fullscreen ? 24 : 12,
            right: widget.fullscreen ? 16 : 8,
            bottom: widget.fullscreen ? 12 : 6,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(children: [
                if (_visible) ...[
                  Text(formatClock(v.position), style: AppText.caption2.tabular.copyWith(color: const Color(0xFFE5E5E5))),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: VideoProgressIndicator(
                    c,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    colors: const VideoProgressColors(
                        playedColor: AppColors.gold, bufferedColor: Color(0x66FFFFFF), backgroundColor: Color(0x33FFFFFF)),
                  ),
                ),
                if (_visible) ...[
                  const SizedBox(width: 10),
                  Text(formatClock(v.duration), style: AppText.caption2.tabular.copyWith(color: const Color(0xFFE5E5E5))),
                  CupertinoButton(
                    padding: const EdgeInsets.only(left: 8),
                    minimumSize: const Size(36, 36),
                    onPressed: widget.fullscreen
                        ? () => Navigator.of(context).pop()
                        : () => Navigator.of(context, rootNavigator: true).push(
                              PageRouteBuilder<void>(pageBuilder: (_, _, _) => _FullscreenVideo(controller: c), opaque: true),
                            ),
                    child: Icon(widget.fullscreen ? CupertinoIcons.fullscreen_exit : CupertinoIcons.fullscreen,
                        size: 18, color: Colors.white, semanticLabel: widget.fullscreen ? 'Quitter le plein écran' : 'Plein écran'),
                  ),
                ],
              ]),
            ),
          ),
        ]),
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
    final player = ref.read(playerProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: const Color(0xFF2A1F0C),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: const Color(0xFF8A5A12), borderRadius: BorderRadius.circular(8)),
            child: const Icon(CupertinoIcons.headphones, color: AppColors.gold, size: 40),
          ),
          const SizedBox(width: 16),
          Expanded(
            // Le panneau garde un format 16:9 : son texte reste compact même avec un très grand texte
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Audio seul', maxLines: 1, style: AppText.callout.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('La vidéo est coupée pour économiser vos données. L’écoute continue écran verrouillé.',
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.footnote.sand),
                const SizedBox(height: 4),
                Row(children: [
                  _Ctl(icon: skipBackIcon(options.skipBack), label: 'Reculer de ${options.skipBack} secondes', size: 22, onTap: player.skipBackward),
                  _Ctl(icon: now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, label: now.playing ? 'Pause' : 'Lecture', size: 24, onTap: player.toggle),
                  _Ctl(icon: skipForwardIcon(options.skipForward), label: 'Avancer de ${options.skipForward} secondes', size: 22, onTap: player.skipForward),
                ]),
                ThinProgress(value: now.progress, color: AppColors.gold),
              ]),
            ),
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
      Text('Dans la même série', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
      const SizedBox(height: 4),
      for (final t in others)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.openTeaching(ref, t),
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  width: 80,
                  height: 45,
                  color: AppColors.coverFor(t.id),
                  alignment: Alignment.bottomRight,
                  padding: const EdgeInsets.all(4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(3)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      child: MediaQuery.withNoTextScaling(
                        child: Text(formatClock(Duration(seconds: t.durationSec ?? 0)), style: AppText.caption2Emphasized.tabular),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                  Text(t.isVideo ? 'Vidéo' : 'Audio', style: AppText.caption1.secondary),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Barre du haut en plein écran : titre, verrouillage de l'orientation, vitesse.
class _FullscreenTopBar extends ConsumerWidget {
  const _FullscreenTopBar({required this.onSpeed});
  final VoidCallback onSpeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(videoProvider).teaching;
    final speed = ref.watch(playbackOptionsProvider.select((o) => o.speed));
    final lock = _OrientationLock.of(context);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(children: [
            CupertinoButton(
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).pop(),
              child: const Icon(CupertinoIcons.chevron_down, color: Colors.white, size: 24, semanticLabel: 'Quitter le plein écran'),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(t?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
            ),
            CupertinoButton(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              onPressed: onSpeed,
              child: Text(PlaybackSpeed.label(speed),
                  style: AppText.subheadlineEmphasized.tabular.copyWith(color: speed == 1.0 ? Colors.white : AppColors.gold)),
            ),
            if (lock != null)
              CupertinoButton(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: lock.toggle,
                child: Icon(
                  lock.locked ? CupertinoIcons.lock_rotation : CupertinoIcons.lock_rotation_open,
                  color: lock.locked ? AppColors.gold : Colors.white,
                  size: 24,
                  semanticLabel: lock.locked ? 'Déverrouiller l’orientation' : 'Verrouiller l’orientation',
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Verrouillage de l'orientation transmis aux commandes du plein écran.
class _OrientationLock extends InheritedWidget {
  const _OrientationLock({required this.locked, required this.toggle, required super.child});
  final bool locked;
  final VoidCallback toggle;

  static _OrientationLock? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_OrientationLock>();

  @override
  bool updateShouldNotify(_OrientationLock old) => old.locked != locked;
}

/// Plein écran. Orientation verrouillée par défaut en paysage ; déverrouillée, l'image suit
/// la rotation du téléphone (portrait compris) ; re-verrouillée, elle garde l'orientation du moment.
class _FullscreenVideo extends StatefulWidget {
  const _FullscreenVideo({required this.controller});
  final VideoPlayerController controller;
  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  static const _landscape = [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];
  bool _locked = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(_landscape);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleLock() {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    setState(() => _locked = !_locked);
    SystemChrome.setPreferredOrientations(
      _locked ? (portrait ? const [DeviceOrientation.portraitUp] : _landscape) : DeviceOrientation.values,
    );
    showToast(context, _locked ? 'Orientation verrouillée.' : 'L’image suit la rotation du téléphone.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: _OrientationLock(
          locked: _locked,
          toggle: _toggleLock,
          child: VideoControls(controller: widget.controller, fullscreen: true),
        ),
      );
}
