import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/downloads.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../core/player/video_controller.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../core/api/impact.dart';
import '../common/teaching_actions.dart';
import '../servants/servant_widgets.dart' show reportServantTeaching;
import 'audio_language_ui.dart';
import '../../core/player/audio_language.dart';
import '../impact/impact_widgets.dart';
import '../../core/i18n/i18n.dart';

// Feuilles d'options du lecteur (audio et vidéo), dans le style des feuilles iOS.


/// Cadre d'une feuille iOS sombre (coins arrondis, poignée, titre centré, bouton OK).
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(color: context.colors.secondaryBackground, shape: AppRadius.shape(14)),
        child: Material(
          type: MaterialType.transparency,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
                    if (subtitle != null)
                      Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(context.colors.secondaryLabel)),
                  ]),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 44),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.l10n.commonOk, style: AppText.headline.tint(context.colors.accentText)),
                ),
              ]),
            ),
            Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: child)),
          ]),
        ),
      ),
    );
  }
}

Future<void> _showFrame(BuildContext context, Widget sheet) => showCupertinoModalPopup<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => sheet,
    );

// ── Vitesse ──

/// Vitesse de 0,5× à 2× : − / + par 0,1, curseur par 0,05, raccourcis. Mémorisée.
Future<void> showSpeedSheet(BuildContext context) => _showFrame(context, const _SpeedSheet());

class _SpeedSheet extends ConsumerWidget {
  const _SpeedSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speed = ref.watch(playbackOptionsProvider.select((o) => o.speed));
    final options = ref.read(playbackOptionsProvider.notifier);
    return _SheetFrame(
      title: context.l10n.playbackSpeedTitle,
      subtitle: context.l10n.playbackSpeedSubtitle,
      child: Column(children: [
        Text(PlaybackSpeed.label(speed),
            semanticsLabel: context.l10n.playerSpeedValueSemantics(PlaybackSpeed.label(speed)), style: AppText.largeTitle.tint(context.colors.accentText).tabular),
        const SizedBox(height: 8),
        Row(children: [
          _StepButton(
            icon: CupertinoIcons.tortoise,
            label: context.l10n.playbackSpeedSlower,
            onPressed: speed <= PlaybackSpeed.min ? null : () => options.setSpeed(PlaybackSpeed.stepFrom(speed, -1)),
          ),
          Expanded(
            child: CupertinoSlider(
              value: speed,
              min: PlaybackSpeed.min,
              max: PlaybackSpeed.max,
              divisions: 30,
              activeColor: context.colors.accentText,
              onChanged: options.setSpeed,
            ),
          ),
          _StepButton(
            icon: CupertinoIcons.hare,
            label: context.l10n.playbackSpeedFaster,
            onPressed: speed >= PlaybackSpeed.max ? null : () => options.setSpeed(PlaybackSpeed.stepFrom(speed, 1)),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (final p in PlaybackSpeed.presets)
            FilterPill(
              label: PlaybackSpeed.label(p),
              selected: (p - speed).abs() < 0.001,
              onTap: () => options.setSpeed(p),
            ),
        ]),
      ]),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onPressed,
        child: Icon(icon, size: 24, color: onPressed == null ? context.colors.opaqueSeparator : context.colors.label, semanticLabel: label),
      );
}

// ── Sauts ──

/// Durée des sauts en arrière et en avant (10, 15 ou 30 s). Mémorisée.
Future<void> showSkipSheet(BuildContext context) => _showFrame(context, const _SkipSheet());

class _SkipSheet extends ConsumerWidget {
  const _SkipSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(playbackOptionsProvider);
    final n = ref.read(playbackOptionsProvider.notifier);
    return _SheetFrame(
      title: context.l10n.playbackSkipTitle,
      subtitle: context.l10n.playbackSkipSubtitle,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SkipRow(label: context.l10n.playbackSkipBackBy, icon: skipBackIcon(o.skipBack), value: o.skipBack, onChanged: n.setSkipBack),
        const SizedBox(height: 16),
        _SkipRow(label: context.l10n.playbackSkipForwardBy, icon: skipForwardIcon(o.skipForward), value: o.skipForward, onChanged: n.setSkipForward),
      ]),
    );
  }
}

class _SkipRow extends StatelessWidget {
  const _SkipRow({required this.label, required this.icon, required this.value, required this.onChanged});
  final String label;
  final IconData icon;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 22, color: context.colors.accentText),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: AppText.subheadline)),
        ]),
        const SizedBox(height: 8),
        CupertinoSlidingSegmentedControl<int>(
          groupValue: value,
          backgroundColor: context.colors.fill,
          thumbColor: context.colors.accentText,
          onValueChanged: (v) {
            if (v != null) onChanged(v);
          },
          children: {
            for (final s in skipChoices)
              s: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('$s s', style: (s == value ? AppText.footnoteEmphasized.tint(context.colors.onAccent) : AppText.footnoteEmphasized).tabular),
              ),
          },
        ),
      ]);
}

/// Icône iOS du saut en arrière (10, 15 ou 30 s).
IconData skipBackIcon(int s) => switch (s) {
      10 => CupertinoIcons.gobackward_10,
      30 => CupertinoIcons.gobackward_30,
      _ => CupertinoIcons.gobackward_15,
    };

/// Icône iOS du saut en avant (10, 15 ou 30 s).
IconData skipForwardIcon(int s) => switch (s) {
      10 => CupertinoIcons.goforward_10,
      30 => CupertinoIcons.goforward_30,
      _ => CupertinoIcons.goforward_15,
    };

// ── Minuteur de sommeil ──

/// Minuteur de sommeil : 5 à 60 min, ou fin de l'épisode ; affiche le temps restant.
Future<void> showSleepSheet(BuildContext context, WidgetRef ref) {
  final timer = ref.read(sleepTimerProvider.notifier);
  return showCupertinoModalPopup<void>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => Consumer(builder: (_, ref, _) {
      final s = ref.watch(sleepTimerProvider);
      Widget choice(String label, VoidCallback onPressed, {bool selected = false}) => CupertinoActionSheetAction(
            onPressed: () {
              onPressed();
              Navigator.pop(sheet);
            },
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.tint(context.colors.accentText))),
              if (selected) ...[const SizedBox(width: 8), Icon(CupertinoIcons.checkmark_alt, size: 18, color: context.colors.accentText)],
            ]),
          );
      return CupertinoActionSheet(
        title: Text(context.l10n.sleepTimerTitle, style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
        message: s.active
            ? SleepCountdown(builder: (left) => Text(
                  s.endOfEpisode
                      ? (left == null ? context.l10n.sleepStopEndOfEpisode : context.l10n.sleepStopEndOfEpisodeIn(formatClock(left)))
                      : context.l10n.sleepStopIn(formatClock(left ?? Duration.zero)),
                  style: AppText.footnote.tint(context.colors.secondaryLabel).tabular,
                ))
            : Text(context.l10n.sleepHint, style: AppText.footnote.tint(context.colors.secondaryLabel)),
        actions: [
          for (final m in [5, 10, 15, 30, 45, 60]) choice(context.l10n.sleepMinutes(m), () => timer.setDuration(Duration(minutes: m))),
          choice(context.l10n.sleepEndOfEpisode, timer.setEndOfEpisode, selected: s.endOfEpisode),
          if (s.active)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                timer.cancel();
                Navigator.pop(sheet);
              },
              child: Text(context.l10n.sleepTurnOff, style: AppText.body.tint(context.colors.danger)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet),
          child: Text(context.l10n.commonCancel, style: AppText.headline.tint(context.colors.accentText)),
        ),
      );
    }),
  );
}

/// Temps restant du minuteur, rafraîchi chaque seconde (null : inconnu ou inactif).
class SleepCountdown extends ConsumerStatefulWidget {
  const SleepCountdown({super.key, required this.builder});
  final Widget Function(Duration? remaining) builder;

  @override
  ConsumerState<SleepCountdown> createState() => _SleepCountdownState();
}

class _SleepCountdownState extends ConsumerState<SleepCountdown> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sleepTimerProvider);
    final session = ref.read(videoProvider);
    final speed = ref.read(playbackOptionsProvider).speed;
    Duration position;
    Duration duration;
    if (session.showingVideo) {
      final v = session.controller!.value;
      position = v.position;
      duration = v.duration;
    } else {
      final now = ref.read(playerProvider);
      position = now.position;
      duration = now.duration;
    }
    return widget.builder(sleepRemaining(s, DateTime.now(), position: position, duration: duration, speed: speed));
  }
}

// ── File d'attente ──

/// Lecture automatique et épisodes de la série en cours (la boucle est déjà sur le lecteur).
Future<void> showQueueSheet(BuildContext context, Teaching current, {required void Function(Teaching) onPick}) =>
    _showFrame(context, _QueueSheet(current: current, onPick: onPick));

class _QueueSheet extends ConsumerWidget {
  const _QueueSheet({required this.current, required this.onPick});
  final Teaching current;
  final void Function(Teaching) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(playbackOptionsProvider);
    final n = ref.read(playbackOptionsProvider.notifier);
    final seriesId = current.series?.id;
    final series = seriesId == null ? null : ref.watch(seriesProvider(seriesId));
    return _SheetFrame(
      title: context.l10n.playerQueue,
      subtitle: current.series?.title,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SwitchRow(
          icon: CupertinoIcons.forward_end_alt,
          label: context.l10n.playbackAutoplay,
          detail: context.l10n.playbackAutoplayDetail,
          value: o.autoplayNext,
          onChanged: n.setAutoplayNext,
        ),
        const SizedBox(height: 8),
        if (seriesId == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(context.l10n.playbackQueueNoSeries, style: AppText.footnote.tint(context.colors.secondaryLabel)),
          )
        else
          series!.when(
            loading: () => const LoadingView(),
            error: (_, _) => Text(context.l10n.playbackQueueOffline, style: AppText.footnote.tint(context.colors.secondaryLabel)),
            data: (s) => Column(children: [
              for (final t in s.teachings)
                _QueueRow(
                  teaching: t,
                  current: t.id == current.id,
                  onTap: t.id == current.id
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          onPick(t);
                        },
                ),
            ]),
          ),
      ]),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.icon, required this.label, required this.detail, required this.value, required this.onChanged});
  final IconData icon;
  final String label;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.separator, width: 0.5))),
          child: Row(children: [
            Icon(icon, size: 22, color: context.colors.accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: AppText.subheadline),
                  Text(detail, style: AppText.caption1.tint(context.colors.secondaryLabel)),
                ]),
              ),
            ),
            CupertinoSwitch(value: value, activeTrackColor: context.colors.accent, onChanged: onChanged),
          ]),
        ),
      );
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.teaching, required this.current, this.onTap});
  final Teaching teaching;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = teaching;
    final meta = [
      if (t.episodeNumber != null) context.l10n.playerEpisodeNumber(t.episodeNumber!),
      if (t.isVideo) context.l10n.playerVideo,
      formatDuration(t.durationSec),
    ].where((s) => s.isNotEmpty).join(' · ');
    return Semantics(
      button: onTap != null,
      selected: current,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            SizedBox(
              width: 28,
              child: current
                  ? Icon(CupertinoIcons.speaker_2_fill, size: 18, color: context.colors.accentText, semanticLabel: context.l10n.playerCurrent)
                  : Text(t.episodeNumber?.toString() ?? '•', textAlign: TextAlign.center, style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: current ? AppText.subheadlineEmphasized.tint(context.colors.accentText) : AppText.subheadlineEmphasized),
                if (meta.isNotEmpty) Text(meta, style: AppText.caption1.tint(context.colors.secondaryLabel).tabular),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Raccourci du lecteur audio : icône (ou valeur) au-dessus d'un petit libellé, comme sous
/// les commandes de YouTube Music. Bleu quand l’option est active ; 44 pt de zone de touche au moins.
class PlayerShortcut extends StatelessWidget {
  const PlayerShortcut({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    required this.child,
    this.active = false,
  });

  /// Libellé court affiché sous l'icône (« Vitesse », « 12:30 »…).
  final String label;

  /// Libellé lu par VoiceOver (plus complet que le libellé affiché).
  final String semanticLabel;
  final VoidCallback onPressed;
  final Widget child;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? context.colors.accentText : context.colors.secondaryLabel;
    return Semantics(
      button: true,
      selected: active,
      label: semanticLabel,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 4),
        minimumSize: const Size(44, 52),
        onPressed: onPressed,
        // Rangée de hauteur fixe : la taille du texte y est bornée à 1,2×
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 26,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: active ? context.colors.accentText : context.colors.label, size: 22),
                  child: FittedBox(fit: BoxFit.scaleDown, child: child),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption2Emphasized.tabular.copyWith(color: color)),
          ]),
        ),
      ),
    );
  }
}

/// Pilule d'action sous la vidéo (J'aime, Partager, Audio seul…), comme la rangée d'actions de YouTube :
/// une icône, suivie d'un compteur compact ([count], masqué à 0) ou d'un court [label]
/// (compte à rebours du minuteur). Sans libellé visible, [semanticLabel] dit l'action en toutes
/// lettres (« Partager, 12 partages »).
/// [primary] : pilule pleine bleue ; [active] : option en cours (fond bleu pâle, icône bleue).
class PlayerActionPill extends StatelessWidget {
  const PlayerActionPill({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.label,
    this.count,
    this.primary = false,
    this.active = false,
  });
  final IconData icon;
  final String? label;
  final int? count;
  final VoidCallback onPressed;
  final bool primary;
  final bool active;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final background = primary ? context.colors.accent : (active ? context.colors.accentSoft : context.colors.fill);
    final foreground = primary ? context.colors.onAccent : (active ? context.colors.accentText : context.colors.label);
    final text = label ?? ((count ?? 0) > 0 ? formatCount(count!) : null);
    return Semantics(
      button: true,
      selected: active,
      label: semanticLabel,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36, minWidth: 44),
          padding: EdgeInsets.symmetric(horizontal: text == null ? 12 : 14, vertical: 6),
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: foreground),
            if (text != null) ...[
              const SizedBox(width: 6),
              Text(text, maxLines: 1, style: AppText.footnoteEmphasized.tabular.copyWith(color: foreground)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// « Faire un don » compact, bleu d'action (lecteur vidéo, à côté de « Suivre ») : toujours visible.
/// [iconOnly] : pastille ronde sans libellé (colonne étroite, en paysage).
class SeedPill extends StatelessWidget {
  const SeedPill({super.key, required this.onPressed, this.iconOnly = false});
  final VoidCallback onPressed;
  final bool iconOnly;

  /// Largeur de la pastille avec « Faire un don » (texte agrandi plafonné à 1,2×, comme la rangée) :
  /// en dessous, la rangée passe en pastille ronde plutôt que de déborder.
  static double fullWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: context.l10n.playerSow, style: AppText.footnote.copyWith(fontWeight: FontWeight.w800)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
    )..layout();
    final w = painter.width;
    painter.dispose();
    return 12 + 16 + 5 + w + 12 + 1;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: context.l10n.playerSow,
      hint: context.l10n.playerSowHint,
      excludeSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('seed-button'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 44),
        onPressed: () {
          Haptics.light();
          onPressed();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 32, minWidth: 32),
          padding: EdgeInsets.symmetric(horizontal: iconOnly ? 8 : 12),
          decoration: ShapeDecoration(color: c.accent, shape: const StadiumBorder()),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(donateIcon, size: 16, color: c.onAccent),
            if (!iconOnly) ...[
              const SizedBox(width: 5),
              Text(context.l10n.playerSow, maxLines: 1, style: AppText.footnote.copyWith(fontWeight: FontWeight.w800, color: c.onAccent)),
            ],
          ]),
        ),
      ),
    );
  }
}

// ── Réglages (roue dentée) ──

/// Réglages de lecture, comme la roue dentée de YouTube : une ligne par réglage avec sa valeur ;
/// une touche ouvre la feuille détaillée, les interrupteurs agissent sur place.
/// [isVideo] ajoute la qualité ; [onClose] ajoute « Fermer la vidéo ».
Future<void> showPlaybackSettings(BuildContext context, {required bool isVideo, VoidCallback? onClose}) =>
    showCupertinoModalPopup<void>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => _SettingsSheet(
        isVideo: isVideo,
        onClose: onClose,
        open: (show) {
          Navigator.pop(sheet);
          show(context);
        },
      ),
    );

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet({required this.isVideo, required this.open, this.onClose});
  final bool isVideo;
  final VoidCallback? onClose;

  /// Ferme les réglages puis ouvre une feuille détaillée depuis l'écran du lecteur.
  final void Function(void Function(BuildContext) show) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(playbackOptionsProvider);
    final n = ref.read(playbackOptionsProvider.notifier);
    final sleep = ref.watch(sleepTimerProvider);
    return _SheetFrame(
      title: context.l10n.playbackSettingsTitle,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (isVideo)
          _SettingRow(icon: CupertinoIcons.slider_horizontal_3, label: context.l10n.playbackQuality, value: '480p', onTap: () => open(showQualitySheet)),
        _SettingRow(
          icon: CupertinoIcons.speedometer,
          label: context.l10n.playbackSpeedTitle,
          value: o.speed == 1.0 ? context.l10n.playbackSpeedNormal : PlaybackSpeed.label(o.speed),
          onTap: () => open(showSpeedSheet),
        ),
        _SettingRow(
          icon: skipForwardIcon(o.skipForward),
          label: context.l10n.playbackSkipTitle,
          value: '${o.skipBack} s / ${o.skipForward} s',
          onTap: () => open(showSkipSheet),
        ),
        SleepCountdown(
          builder: (left) => _SettingRow(
            icon: sleep.active ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
            label: context.l10n.sleepTimerTitle,
            value: sleepLabel(sleep, left),
            onTap: () => open((c) => showSleepSheet(c, ref)),
          ),
        ),
        _SwitchRow(
          icon: CupertinoIcons.repeat_1,
          label: context.l10n.playbackLoop,
          detail: context.l10n.playbackLoopDetail,
          value: o.repeatOne,
          onChanged: n.setRepeatOne,
        ),
        _SwitchRow(
          icon: CupertinoIcons.forward_end_alt,
          label: context.l10n.playbackAutoplay,
          detail: context.l10n.playbackAutoplayDetail,
          value: o.autoplayNext,
          onChanged: n.setAutoplayNext,
        ),
        if (onClose != null)
          _SettingRow(
            icon: CupertinoIcons.xmark_circle,
            label: isVideo ? context.l10n.playbackCloseVideo : context.l10n.playbackStop,
            destructive: true,
            onTap: () {
              Navigator.pop(context);
              onClose!();
            },
          ),
      ]),
    );
  }
}

/// Ligne de réglage : icône, intitulé, valeur actuelle et chevron.
class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.label, required this.onTap, this.value, this.destructive = false});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: value == null ? label : context.l10n.playbackLabelValue(label, value!),
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.separator, width: 0.5))),
            child: Row(children: [
              Icon(icon, size: 22, color: destructive ? context.colors.danger : context.colors.accentText),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: destructive ? AppText.subheadline.tint(context.colors.danger) : AppText.subheadline),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(value!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppText.subheadline.tint(context.colors.secondaryLabel).tabular),
                ),
                const SizedBox(width: 4),
                Icon(CupertinoIcons.chevron_right, size: 16, color: context.colors.tertiaryLabel),
              ],
            ]),
          ),
        ),
      );
}

// ── Qualité vidéo ──

/// Qualité vidéo : une seule existe côté serveur (480p) ; on l'affiche sans en inventer d'autres.
Future<void> showQualitySheet(BuildContext context) => showCupertinoModalPopup<void>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(context.l10n.playbackQualityTitle, style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
        message: Text(
          context.l10n.playbackQualityMessage,
          style: AppText.footnote.tint(context.colors.secondaryLabel),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheet),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('480p', style: AppText.body.tint(context.colors.accentText).tabular),
              const SizedBox(width: 8),
              Icon(CupertinoIcons.checkmark_alt, size: 18, color: context.colors.accentText),
            ]),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet),
          child: Text(context.l10n.commonOk, style: AppText.headline.tint(context.colors.accentText)),
        ),
      ),
    );

// ── Feuille « Plus d'options » ──

/// Une ligne de la feuille d'options : icône, intitulé, valeur actuelle.
class OptionAction extends StatelessWidget {
  const OptionAction({super.key, required this.icon, required this.label, required this.onPressed, this.value, this.destructive = false});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? context.colors.danger : context.colors.label;
    return CupertinoActionSheetAction(
      isDestructiveAction: destructive,
      onPressed: onPressed,
      child: Row(children: [
        Icon(icon, size: 22, color: destructive ? context.colors.danger : context.colors.accentText),
        const SizedBox(width: 14),
        Expanded(
          child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(color: color)),
        ),
        if (value != null) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppText.subheadline.tint(context.colors.secondaryLabel).tabular),
          ),
        ],
      ]),
    );
  }
}

/// Libellé court de l'état du minuteur pour la feuille d'options.
String sleepLabel(SleepTimerState s, Duration? left) {
  if (s.endOfEpisode) return AppLanguage.l10n.sleepEndOfEpisode;
  if (s.endsAt != null) return formatClock(left ?? Duration.zero);
  return AppLanguage.l10n.sleepOff;
}

/// Feuille « Plus d'options » (bouton « … » du lecteur audio) : ce qui n'a pas sa place sur le
/// lecteur lui-même. Vitesse, minuteur, boucle et file d'attente sont déjà à l'écran : pas de doublon.
/// [isVideo] masque le téléchargement (seul l'audio se télécharge).
Future<void> showPlayerOptions(
  BuildContext context,
  WidgetRef ref, {
  required Teaching teaching,
  required bool isVideo,
  required VoidCallback onOpenOrg,
  required VoidCallback onOpenSeries,
  required VoidCallback onStop,
}) {
  final t = teaching;
  return showCupertinoModalPopup<void>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => Consumer(builder: (_, ref, _) {
      final o = ref.watch(playbackOptionsProvider);
      final downloaded = ref.watch(downloadsProvider).containsKey(t.id);
      final helped = watchImpact(ref, t).helpedCount;
      void then(void Function() action) {
        Navigator.pop(sheet);
        action();
      }

      return CupertinoActionSheet(
        title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
        // Nom complet du ministère s'il tient sur la ligne, sinon son sigle (la feuille mesure ses
        // enfants : pas de LayoutBuilder ici, la largeur est estimée d'après l'écran)
        message: Text(
          OrgName.label(context,
              name: t.org.name,
              acronym: t.org.acronym,
              prefix: '${t.preacher.fullName} · ',
              style: AppText.footnote.tint(context.colors.secondaryLabel),
              maxWidth: MediaQuery.sizeOf(context).width - 64),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.footnote.tint(context.colors.secondaryLabel),
        ),
        actions: [
          OptionAction(
            icon: CupertinoIcons.quote_bubble,
            label: context.l10n.playbackTestimonies,
            value: helped > 0 ? context.l10n.playbackHelpedCount(helped, formatCount(helped)) : null,
            onPressed: () => then(() => showTestimoniesSheet(context, t)),
          ),
          OptionAction(
            icon: CupertinoIcons.share,
            label: context.l10n.commonShare,
            onPressed: () => then(() => shareTeaching(context, ref, t)),
          ),
          if (hasAudioChoice(ref, t))
            OptionAction(
              key: const ValueKey('audio-language-option'),
              icon: CupertinoIcons.globe,
              label: context.l10n.audioLanguageTitle,
              value: audioLanguageName(currentAudioLanguage(ref, t, audio: true) ?? ''),
              onPressed: () => then(() => showAudioLanguageSheet(context, ref, t, audio: true)),
            ),
          if (!isVideo)
            OptionAction(
              icon: downloaded ? CupertinoIcons.trash : CupertinoIcons.arrow_down_circle,
              label: downloaded ? context.l10n.playbackRemoveFromPhone : context.l10n.playerDownload,
              value: downloaded ? context.l10n.playbackOffline : null,
              onPressed: () => then(() => downloaded ? _removeDownload(context, ref, t) : downloadTeaching(context, ref, t)),
            ),
          if (t.servant != null) ...[
            OptionAction(
              icon: CupertinoIcons.person_crop_circle,
              label: context.l10n.playbackViewServant,
              value: t.servant!.displayName,
              onPressed: () => then(onOpenOrg),
            ),
            OptionAction(
              icon: CupertinoIcons.flag,
              label: context.l10n.servantReportTeaching,
              onPressed: () => then(() => reportServantTeaching(context, ref, t)),
            ),
          ] else
            OptionAction(
              icon: CupertinoIcons.building_2_fill,
              label: context.l10n.playbackViewMinistry,
              // Colonne de valeur étroite : le sigle s'il existe
              value: (t.org.acronym ?? '').isNotEmpty ? t.org.acronym : t.org.name,
              onPressed: () => then(onOpenOrg),
            ),
          if (t.series != null)
            OptionAction(
              icon: CupertinoIcons.square_stack,
              label: context.l10n.playbackViewSeries,
              value: t.series!.title,
              onPressed: () => then(onOpenSeries),
            ),
          OptionAction(
            icon: skipForwardIcon(o.skipForward),
            label: context.l10n.playbackSkipTitle,
            value: '${o.skipBack} s / ${o.skipForward} s',
            onPressed: () => then(() => showSkipSheet(context)),
          ),
          OptionAction(
            icon: CupertinoIcons.stop_circle,
            label: isVideo ? context.l10n.playbackCloseVideo : context.l10n.playbackStop,
            destructive: true,
            onPressed: () => then(onStop),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet),
          child: Text(context.l10n.commonCancel, style: AppText.headline.tint(context.colors.accentText)),
        ),
      );
    }),
  );
}

Future<void> _removeDownload(BuildContext context, WidgetRef ref, Teaching t) async {
  await ref.read(downloadsProvider.notifier).remove(t.id);
  if (context.mounted) showToast(context, context.l10n.playbackRemovedFromPhone);
}
