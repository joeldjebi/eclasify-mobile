import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'playback_sheets.dart';
import 'player_parts.dart';

/// Lecteur audio plein écran (maquette « Lecteur »).
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});
  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    final t = now.teaching;
    if (t == null) {
      return const Scaffold(backgroundColor: AppColors.bg, body: LoadingView());
    }
    final sleep = ref.watch(sleepTimerProvider);
    final episodes = t.series == null
        ? null
        : ref.watch(seriesProvider(t.series!.id)).value?.teachings;
    final previous = episodes == null
        ? null
        : neighborInSeries(episodes, t.id, -1);
    final next = episodes == null ? null : neighborInSeries(episodes, t.id, 1);
    final color = AppColors.coverFor(t.org.id);
    final size = MediaQuery.sizeOf(context);
    // Couverture carrée : bornée par la largeur et, en paysage, par la hauteur de l'écran
    final coverSize = [
      size.width - 48,
      360.0,
      size.height * (size.height > size.width ? 0.36 : 0.45),
    ].reduce((a, b) => a < b ? a : b).clamp(120.0, 360.0);
    final progress = _dragging ?? now.progress;
    final shown = now.duration * progress;
    final clockStyle = AppText.caption1.tabular.copyWith(
      color: const Color(0xFFD0C4AD),
    );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.black, 0.1)!,
              Color.lerp(color, AppColors.bg, 0.6)!,
              AppColors.bg,
            ],
            stops: const [0, 0.45, 0.85],
          ),
        ),
        child: SafeArea(
          child: ListView(
            key: const PageStorageKey('audio-player'),
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              // Barre du haut : réduire, provenance de l'écoute
              Row(
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 44),
                    onPressed: () => context.pop(),
                    child: const Icon(
                      CupertinoIcons.chevron_down,
                      color: Colors.white,
                      size: 26,
                      semanticLabel: 'Réduire le lecteur',
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          t.series == null
                              ? 'EN LECTURE'
                              : 'EN LECTURE DEPUIS LA SÉRIE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppText.caption2.copyWith(
                            letterSpacing: 0.4,
                            color: const Color(0xFFE8D6B0),
                          ),
                        ),
                        Text(
                          t.series?.title ?? 'Message audio',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppText.footnoteEmphasized,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: 24),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 40,
                        offset: const Offset(0, 16),
                      ),
                    ],
                  ),
                  child: t.coverUrl != null
                      ? Cover(
                          seed: t.org.id,
                          imageUrl: t.coverUrl,
                          size: coverSize,
                          radius: 8,
                        )
                      : _TextCover(
                          title: t.title,
                          size: coverSize,
                          color: color,
                        ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title2,
              ),
              const SizedBox(height: 8),
              // Ministère : logo, nom, prédicateur ; une touche ouvre sa page
              MinistryRow(
                org: t.org,
                subtitle: '${t.preacher.fullName} · ${t.branchName}',
                subtitleStyle: AppText.caption1.sand,
                onTap: () => _openOrg(t),
                trailing: const Icon(
                  CupertinoIcons.chevron_right,
                  size: 18,
                  color: Color(0xFFE8D6B0),
                ),
              ),
              const SizedBox(height: 8),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: AppColors.gold,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                  overlayShape: SliderComponentShape.noOverlay,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                ),
                child: SizedBox(
                  height: 32,
                  child: Slider(
                    value: progress,
                    semanticFormatterCallback: (v) =>
                        formatClock(now.duration * v),
                    onChanged: (v) => setState(() => _dragging = v),
                    onChangeEnd: (v) {
                      player.seekTo(v);
                      setState(() => _dragging = null);
                    },
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatClock(shown), style: clockStyle),
                  Text(
                    '-${formatClock(now.duration - shown)}',
                    style: clockStyle,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Commandes principales : précédent, recul, lecture, avance, suivant
              Row(
                mainAxisAlignment: episodes == null
                    ? MainAxisAlignment.spaceEvenly
                    : MainAxisAlignment.spaceBetween,
                children: [
                  if (episodes != null)
                    _ControlButton(
                      icon: CupertinoIcons.backward_end_fill,
                      label: 'Épisode précédent',
                      size: 26,
                      onPressed: previous == null
                          ? null
                          : () => player.play(previous),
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
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: now.loading
                            ? const CupertinoActivityIndicator(
                                color: AppColors.bg,
                              )
                            : Icon(
                                now.playing
                                    ? CupertinoIcons.pause_fill
                                    : CupertinoIcons.play_fill,
                                color: AppColors.bg,
                                size: 32,
                              ),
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
                ],
              ),
              const SizedBox(height: 12),
              // Options sur le lecteur : vitesse, minuteur, boucle, file d'attente, et « … » pour le reste
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: PlayerShortcut(
                      label: 'Vitesse',
                      semanticLabel:
                          'Vitesse de lecture : ${PlaybackSpeed.label(options.speed)}',
                      active: options.speed != 1.0,
                      onPressed: () => showSpeedSheet(context),
                      child: Text(
                        PlaybackSpeed.label(options.speed),
                        maxLines: 1,
                        style: AppText.subheadlineEmphasized.tabular.copyWith(
                          color: options.speed != 1.0
                              ? AppColors.gold
                              : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: sleep.active
                        ? SleepCountdown(
                            builder: (left) => PlayerShortcut(
                              label: left == null
                                  ? 'Fin épisode'
                                  : formatClock(left),
                              semanticLabel:
                                  'Minuteur de sommeil : ${sleepLabel(sleep, left)}',
                              active: true,
                              onPressed: () => showSleepSheet(context, ref),
                              child: const Icon(CupertinoIcons.moon_fill),
                            ),
                          )
                        : PlayerShortcut(
                            label: 'Minuteur',
                            semanticLabel: 'Minuteur de sommeil : désactivé',
                            onPressed: () => showSleepSheet(context, ref),
                            child: const Icon(CupertinoIcons.moon),
                          ),
                  ),
                  Expanded(
                    child: PlayerShortcut(
                      label: 'Boucle',
                      semanticLabel: options.repeatOne
                          ? 'Lecture en boucle : activée'
                          : 'Lecture en boucle : désactivée',
                      active: options.repeatOne,
                      onPressed: () => ref
                          .read(playbackOptionsProvider.notifier)
                          .setRepeatOne(!options.repeatOne),
                      child: const Icon(CupertinoIcons.repeat_1),
                    ),
                  ),
                  Expanded(
                    child: PlayerShortcut(
                      label: 'À suivre',
                      semanticLabel: 'File d’attente',
                      active: t.series != null && options.autoplayNext,
                      onPressed: () =>
                          showQueueSheet(context, t, onPick: player.play),
                      child: const Icon(CupertinoIcons.list_bullet),
                    ),
                  ),
                  Expanded(
                    child: PlayerShortcut(
                      label: 'Plus',
                      semanticLabel: 'Plus d’options',
                      onPressed: () => _showOptions(context, t),
                      child: const Icon(CupertinoIcons.ellipsis),
                    ),
                  ),
                ],
              ),
              if (now.error != null) ...[
                const SizedBox(height: 8),
                Text(
                  now.error!,
                  textAlign: TextAlign.center,
                  style: AppText.footnote.danger,
                ),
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in t.bibleReferences)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(v, style: AppText.footnote.tabular),
                      ),
                  ],
                ),
              ],
              if (t.description != null && t.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  t.description!,
                  style: AppText.footnote.secondary.copyWith(height: 1.5),
                ),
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
  );
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.size = 34,
  });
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
      child: Icon(
        icon,
        size: size,
        color: onPressed == null ? Colors.white30 : Colors.white,
        semanticLabel: label,
      ),
    ),
  );
}

/// Couverture texte (maquette) quand le message n'a pas d'image.
class _TextCover extends StatelessWidget {
  const _TextCover({
    required this.title,
    required this.size,
    required this.color,
  });
  final String title;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size * 0.965,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Icon(CupertinoIcons.book, color: AppColors.gold, size: 40),
        // Visuel de couverture : sa taille suit la couverture, pas le réglage de taille du texte
        MediaQuery.withNoTextScaling(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.largeTitle.copyWith(
              fontSize: 30,
              height: 1.1,
              letterSpacing: -0.7,
            ),
          ),
        ),
      ],
    ),
  );
}
