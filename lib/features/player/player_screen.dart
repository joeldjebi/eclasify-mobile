import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/player/downloads.dart';
import '../../core/player/player_controller.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

/// Minuteur de sommeil : met la lecture en pause après le délai choisi.
final sleepTimerProvider = NotifierProvider<SleepTimer, DateTime?>(SleepTimer.new);

class SleepTimer extends Notifier<DateTime?> {
  Timer? _timer;
  @override
  DateTime? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void set(Duration? d) {
    _timer?.cancel();
    if (d == null) {
      state = null;
      return;
    }
    state = DateTime.now().add(d);
    _timer = Timer(d, () {
      final player = ref.read(playerProvider.notifier);
      if (ref.read(playerProvider).playing) player.toggle();
      state = null;
    });
  }
}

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
    final t = now.teaching;
    if (t == null) {
      return const Scaffold(backgroundColor: AppColors.bg, body: LoadingView());
    }
    final downloaded = ref.watch(downloadsProvider).containsKey(t.id);
    final sleeping = ref.watch(sleepTimerProvider) != null;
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
                  minimumSize: const Size(40, 40),
                  onPressed: () => context.pop(),
                  child: const Icon(CupertinoIcons.chevron_down, color: Colors.white, size: 26, semanticLabel: 'Réduire le lecteur'),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      context.pop();
                      context.openOrg(t.org.slug);
                    },
                    child: Column(children: [
                      const Text('EN LECTURE DEPUIS', style: TextStyle(fontSize: 11, letterSpacing: 0.4, color: Color(0xFFE8D6B0))),
                      Text(t.org.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 40),
                  onPressed: () => _showOptions(context),
                  child: const Icon(CupertinoIcons.ellipsis, color: Colors.white, size: 24, semanticLabel: 'Plus d’options'),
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
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${t.preacher.fullName} · ${t.branchName}', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, color: AppColors.sand)),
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
                        onPressed: downloaded ? () => showToast(context, 'Disponible hors ligne.') : () => _download(context),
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
                  onChanged: (v) => setState(() => _dragging = v),
                  onChangeEnd: (v) {
                    player.seekTo(v);
                    setState(() => _dragging = null);
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(formatClock(shown), style: const TextStyle(fontSize: 12, color: Color(0xFFD0C4AD))),
                Text('-${formatClock(now.duration - shown)}', style: const TextStyle(fontSize: 12, color: Color(0xFFD0C4AD))),
              ]),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 48),
                  onPressed: player.cycleSpeed,
                  child: Text('${_speedLabel(now.speed)}×',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                ),
                _ControlButton(icon: CupertinoIcons.gobackward_15, label: 'Reculer de 15 secondes', onPressed: () => player.seekBy(const Duration(seconds: -15))),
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
                _ControlButton(icon: CupertinoIcons.goforward_15, label: 'Avancer de 15 secondes', onPressed: () => player.seekBy(const Duration(seconds: 15))),
                _ControlButton(
                  icon: sleeping ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
                  label: 'Minuteur de sommeil',
                  color: sleeping ? AppColors.gold : Colors.white,
                  size: 24,
                  onPressed: () => _sleepTimer(context),
                ),
              ]),
              if (now.error != null) ...[
                const SizedBox(height: 8),
                Text(now.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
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
                      child: Text(v, style: const TextStyle(fontSize: 13)),
                    ),
                ]),
              ],
              if (t.description != null && t.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(t.description!, style: AppText.subhead.copyWith(height: 1.5)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _speedLabel(double s) => s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString().replaceAll('.', ',');

  Future<void> _download(BuildContext context) async {
    final t = ref.read(playerProvider).teaching!;
    if (!await requireLogin(context, ref, reason: 'télécharger ce message')) return;
    setState(() => _downloading = true);
    try {
      await ref.read(downloadsProvider.notifier).download(t);
      if (context.mounted) showToast(context, 'Disponible hors ligne.');
    } catch (_) {
      if (context.mounted) showToast(context, 'Téléchargement impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _sleepTimer(BuildContext context) {
    final timer = ref.read(sleepTimerProvider.notifier);
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheet) => CupertinoActionSheet(
        title: const Text('Arrêter la lecture dans'),
        actions: [
          for (final m in [15, 30, 45, 60])
            CupertinoActionSheetAction(
              onPressed: () {
                timer.set(Duration(minutes: m));
                Navigator.pop(sheet);
              },
              child: Text('$m minutes'),
            ),
          if (ref.read(sleepTimerProvider) != null)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                timer.set(null);
                Navigator.pop(sheet);
              },
              child: const Text('Désactiver le minuteur'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: const Text('Annuler')),
      ),
    );
  }

  void _showOptions(BuildContext context) {
    final t = ref.read(playerProvider).teaching!;
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(t.title),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheet);
              context.pop();
              context.openOrg(t.org.slug);
            },
            child: Text('Voir ${t.org.name}'),
          ),
          if (t.series != null)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(sheet);
                context.pop();
                context.openSeries(t.series!.id);
              },
              child: Text('Voir la série « ${t.series!.title} »'),
            ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(sheet);
              ref.read(playerProvider.notifier).stop();
              context.pop();
            },
            child: const Text('Arrêter la lecture'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: const Text('Annuler')),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({required this.icon, required this.label, required this.onPressed, this.color = Colors.white, this.size = 34});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
        onPressed: onPressed,
        child: Icon(icon, size: size, color: color, semanticLabel: label),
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
          Text(title,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -0.6)),
        ]),
      );
}
