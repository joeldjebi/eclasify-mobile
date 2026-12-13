import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/downloads.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'playback_sheets.dart';

/// Lecteur audio plein écran (maquette « Lecteur »).
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});
  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  double? _dragging;
  bool _downloading = false;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    final t = now.teaching;
    if (t == null) {
      return const Scaffold(backgroundColor: AppColors.bg, body: LoadingView());
    }
    final downloaded = ref.watch(downloadsProvider).containsKey(t.id);
    final sleep = ref.watch(sleepTimerProvider);
    final episodes = t.series == null ? null : ref.watch(seriesProvider(t.series!.id)).value?.teachings;
    final previous = episodes == null ? null : neighborInSeries(episodes, t.id, -1);
    final next = episodes == null ? null : neighborInSeries(episodes, t.id, 1);
    final color = AppColors.coverFor(t.org.id);
    final width = MediaQuery.sizeOf(context).width;
    final coverSize = (width - 48).clamp(0, 360).toDouble();
    final progress = _dragging ?? now.progress;
    final shown = now.duration * progress;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.black, 0.1)!, Color.lerp(color, AppColors.bg, 0.6)!, AppColors.bg],
            stops: const [0, 0.45, 0.85],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Row(children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => context.pop(),
                  child: const Icon(CupertinoIcons.chevron_down, color: Colors.white, size: 26, semanticLabel: 'Réduire le lecteur'),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _openOrg(t),
                    child: Column(children: [
                      Text('EN LECTURE DEPUIS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption2.copyWith(letterSpacing: 0.4, color: const Color(0xFFE8D6B0))),
                      Text(t.org.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
                    ]),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => _showOptions(context, t),
                  child: const Icon(CupertinoIcons.ellipsis_circle, color: Colors.white, size: 26, semanticLabel: 'Plus d’options'),
                ),
              ]),
              const SizedBox(height: 26),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 40, offset: const Offset(0, 16))],
                  ),
                  child: t.coverUrl != null
                      ? Cover(seed: t.org.id, imageUrl: t.coverUrl, size: coverSize, radius: 8)
                      : _TextCover(title: t.title, size: coverSize, color: color),
                ),
              ),
              const SizedBox(height: 24),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
                    const SizedBox(height: 2),
                    Text('${t.preacher.fullName} · ${t.branchName}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadline.sand),
                  ]),
                ),
                const SizedBox(width: 12),
                _downloading
                    ? const SizedBox(width: 40, height: 40, child: CupertinoActivityIndicator(color: Colors.white))
                    : RoundIconButton(
                        icon: downloaded ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.arrow_down_circle,
                        label: downloaded ? 'Téléchargé' : 'Télécharger',
                        background: Colors.transparent,
                        size: 40,
                        iconSize: 32,
                        onPressed: downloaded ? () => showToast(context, 'Disponible hors ligne.') : () => _download(t),
                      ),
              ]),
              const SizedBox(height: 12),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                  overlayShape: SliderComponentShape.noOverlay,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                ),
                child: Slider(
                  value: progress,
                  semanticFormatterCallback: (v) => formatClock(now.duration * v),
                  onChanged: (v) => setState(() => _dragging = v),
                  onChangeEnd: (v) {
                    player.seekTo(v);
                    setState(() => _dragging = null);
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(formatClock(shown), style: AppText.caption1.tabular.copyWith(color: const Color(0xFFD0C4AD))),
                Text('-${formatClock(now.duration - shown)}', style: AppText.caption1.tabular.copyWith(color: const Color(0xFFD0C4AD))),
              ]),
              const SizedBox(height: 8),
              // Commandes principales : précédent, recul, lecture, avance, suivant
              Row(mainAxisAlignment: episodes == null ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.spaceBetween, children: [
                if (episodes != null)
                  _ControlButton(
                    icon: CupertinoIcons.backward_end_fill,
                    label: 'Épisode précédent',
                    size: 26,
                    onPressed: previous == null ? null : () => player.play(previous),
                  ),
                _ControlButton(
                  icon: skipBackIcon(options.skipBack),
                  label: 'Reculer de ${options.skipBack} secondes',
                  onPressed: player.skipBackward,
                  onLongPress: () => showSkipSheet(context),
                ),
                Semantics(
                  button: true,
                  label: now.playing ? 'Pause' : 'Lecture',
                  child: GestureDetector(
                    onTap: player.toggle,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: now.loading
                          ? const CupertinoActivityIndicator(color: AppColors.bg)
                          : Icon(now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: AppColors.bg, size: 32),
                    ),
                  ),
                ),
                _ControlButton(
                  icon: skipForwardIcon(options.skipForward),
                  label: 'Avancer de ${options.skipForward} secondes',
                  onPressed: player.skipForward,
                  onLongPress: () => showSkipSheet(context),
                ),
                if (episodes != null)
                  _ControlButton(
                    icon: CupertinoIcons.forward_end_fill,
                    label: 'Épisode suivant',
                    size: 26,
                    onPressed: next == null ? null : () => player.play(next),
                  ),
              ]),
              const SizedBox(height: 12),
              // Réglages rapides : vitesse, minuteur, répétition, file d'attente, partage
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
                  onPressed: () => showQueueSheet(context, t, onPick: player.play),
                  child: Icon(CupertinoIcons.list_bullet,
                      size: 22, color: t.series != null && options.autoplayNext ? AppColors.gold : Colors.white),
                ),
                PlayerToolButton(
                  label: 'Partager',
                  onPressed: () => shareTeaching(context, t),
                  child: const Icon(CupertinoIcons.share, size: 22, color: Colors.white),
                ),
              ]),
              if (now.error != null) ...[
                const SizedBox(height: 8),
                Text(now.error!, textAlign: TextAlign.center, style: AppText.footnote.danger),
              ],
              const SizedBox(height: 20),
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
              if (t.description != null && t.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(t.description!, style: AppText.footnote.secondary.copyWith(height: 1.5)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openOrg(Teaching t) {
    context.pop();
    context.openOrg(t.org.slug);
  }

  Future<void> _download(Teaching t) async {
    setState(() => _downloading = true);
    try {
      await downloadTeaching(context, ref, t);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _showOptions(BuildContext context, Teaching t) => showPlayerOptions(
        context,
        ref,
        teaching: t,
        isVideo: false,
        onOpenOrg: () => _openOrg(t),
        onOpenSeries: () {
          context.pop();
          context.openSeries(t.series!.id);
        },
        onStop: () {
          ref.read(playerProvider.notifier).stop();
          context.pop();
        },
        onPick: ref.read(playerProvider.notifier).play,
      );
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({required this.icon, required this.label, required this.onPressed, this.onLongPress, this.size = 34});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onLongPress: onLongPress,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(48, 48),
          onPressed: onPressed,
          child: Icon(icon, size: size, color: onPressed == null ? Colors.white30 : Colors.white, semanticLabel: label),
        ),
      );
}

/// Couverture texte (maquette) quand le message n'a pas d'image.
class _TextCover extends StatelessWidget {
  const _TextCover({required this.title, required this.size, required this.color});
  final String title;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size * 0.965,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Icon(CupertinoIcons.book, color: AppColors.gold, size: 40),
          // Visuel de couverture : sa taille suit la couverture, pas le réglage de taille du texte
          MediaQuery.withNoTextScaling(
            child: Text(title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.largeTitle.copyWith(fontSize: 30, height: 1.1, letterSpacing: -0.7)),
          ),
        ]),
      );
}
