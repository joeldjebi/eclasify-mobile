import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/api/impact.dart';
import '../../core/i18n/i18n.dart';
import '../../core/testimony/main_playback.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'testify_media_panels.dart' show WavePainter, clockOf, stableWave;

// Affichage public des témoignages voix et vidéo : « Ce message a touché des vies », page d'un
// message ou d'une série. Voix : petit lecteur intégré (forme d'onde stable d'après l'identifiant
// du fichier, durée) ; vidéo : carte verticale 9:16 qui s'ouvre en plein écran. Dans les deux cas,
// le lecteur principal est mis en pause en douceur, puis repris à la fin (main_playback.dart).

/// « 0:54 » d'un fichier de témoignage (durée annoncée par l'API, mesurée par le serveur).
String mediaClock(TestimonyMedia m) => clockOf(m.durationSec ?? 0);

// ── Note vocale ──────────────────────────────────────────────────────

/// Petit lecteur d'une note vocale publiée : lecture / pause, forme d'onde qui avance, durée.
class VoiceNotePlayer extends ConsumerStatefulWidget {
  const VoiceNotePlayer({super.key, required this.testimony});
  final TestimonyPublic testimony;

  @override
  ConsumerState<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends ConsumerState<VoiceNotePlayer> {
  VideoPlayerController? _c;
  var _loading = false;
  var _failed = false;
  var _holding = false;
  var _wasPlaying = false;
  late final MainPlaybackGuard _guard = ref.read(mainPlaybackGuardProvider);
  late final ActiveVoiceNote _active = ref.read(activeVoiceNoteProvider.notifier);

  TestimonyMedia get _media => widget.testimony.media!;
  String get _id => _media.id;

  @override
  void initState() {
    super.initState();
    // Une autre note démarre : celle-ci se met en pause
    ref.listenManual<String?>(activeVoiceNoteProvider, (_, id) {
      if (id != _id && (_c?.value.isPlaying ?? false)) unawaited(_c!.pause());
    });
  }

  @override
  void dispose() {
    final c = _c;
    _c = null;
    c?.removeListener(_onTick);
    c?.dispose();
    if (_holding) {
      _holding = false;
      unawaited(_guard.release());
    }
    super.dispose();
  }

  void _onTick() {
    final c = _c;
    if (c == null || !mounted) return;
    final v = c.value;
    // Fin de la note (ou pause) : le lecteur principal reprend s'il avait été interrompu
    if (_holding && _wasPlaying && !v.isPlaying) {
      _holding = false;
      unawaited(_guard.release());
    }
    _wasPlaying = v.isPlaying;
    setState(() {});
  }

  Future<void> _toggle() async {
    final url = _media.url;
    if (url == null || url.isEmpty || _loading) return;
    Haptics.selection();
    var c = _c;
    if (c != null && c.value.isInitialized) {
      if (c.value.isPlaying) {
        await c.pause();
        return;
      }
      if (c.value.isCompleted) await c.seekTo(Duration.zero);
      await _play(c);
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      c = _c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      c.addListener(_onTick);
      if (!mounted) return;
      setState(() => _loading = false);
      await _play(c);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _play(VideoPlayerController c) async {
    _active.set(_id);
    if (!_holding) {
      _holding = true;
      await _guard.acquire();
    }
    if (!mounted) return;
    await c.play();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final v = _c?.value;
    final totalMs = (_media.durationSec ?? 0) * 1000;
    final shownTotal = v != null && v.isInitialized && v.duration > Duration.zero ? v.duration.inMilliseconds : totalMs;
    final ratio = v == null || shownTotal <= 0 ? 0.0 : (v.position.inMilliseconds / shownTotal).clamp(0.0, 1.0);
    final playing = v?.isPlaying ?? false;
    final t = widget.testimony;
    return Semantics(
      container: true,
      label: l10n.testimonyVoiceSemantics(t.displayName, mediaClock(_media)),
      child: Container(
        key: ValueKey('voice-note-${t.id}'),
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
        child: Row(children: [
          Semantics(
            button: true,
            label: playing ? l10n.testifyPause : l10n.testifyPlay,
            excludeSemantics: true,
            child: Pressable(
              scale: 0.92,
              onTap: _toggle,
              child: Container(
                key: const ValueKey('voice-toggle'),
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                child: _loading
                    ? const CupertinoActivityIndicator(color: Color(0xFFFFFFFF), radius: 9)
                    : Icon(playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 18, color: c.onAccent),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 28,
              child: CustomPaint(
                painter: WavePainter(levels: stableWave(_id), active: c.accentText, idle: c.accentText.withValues(alpha: 0.28), progress: ratio),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _failed
              ? Text(l10n.testimonyVoiceFailed, style: AppText.caption1.tint(c.secondaryLabel))
              : Text(
                  playing || ratio > 0 ? clockOf((v?.position.inSeconds ?? 0)) : mediaClock(_media),
                  key: const ValueKey('voice-clock'),
                  style: AppText.footnoteEmphasized.tint(c.accentText).tabular,
                ),
        ]),
      ),
    );
  }
}

// ── Vidéo verticale ──────────────────────────────────────────────────

/// Dégradé stable d'une carte vidéo (l'API ne fournit pas de vignette) : deux teintes tirées de l'identifiant.
List<Color> posterColors(String seed) {
  var h = 0;
  for (final u in seed.codeUnits) {
    h = (h * 31 + u) & 0xFFFFFF;
  }
  final hue = (h % 360).toDouble();
  return [
    HSLColor.fromAHSL(1, hue, 0.38, 0.30).toColor(),
    HSLColor.fromAHSL(1, (hue + 38) % 360, 0.45, 0.16).toColor(),
  ];
}

/// Carte verticale (9:16) d'un témoignage vidéo : visuel, bouton lecture, durée, prénom. Toucher : plein écran.
class VideoTestimonyCard extends ConsumerWidget {
  const VideoTestimonyCard({super.key, required this.testimony, this.width = 132, this.showName = true, this.subtitle});
  final TestimonyPublic testimony;
  final double width;
  final bool showName;

  /// Sous le prénom : le titre du message (accueil).
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = testimony;
    final media = t.media!;
    final colors = posterColors(media.id);
    return Semantics(
      button: true,
      label: l10n.testimonyVideoSemantics(t.displayName, mediaClock(media)),
      excludeSemantics: true,
      child: Pressable(
        scale: 0.97,
        onTap: () => showVideoTestimony(context, t),
        child: SizedBox(
          width: width,
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: DecoratedBox(
                key: ValueKey('video-card-${t.id}'),
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
                child: Stack(fit: StackFit.expand, children: [
                  Center(
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                      child: const Icon(CupertinoIcons.play_fill, size: 22, color: AppColors.onMedia),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if ((subtitle ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(AppColors.onMedia).copyWith(height: 1.2)),
                        ),
                      Row(children: [
                        if (showName)
                          Expanded(
                            child: Text(t.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(AppColors.onMediaSecondary)),
                          )
                        else
                          const Spacer(),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: ShapeDecoration(color: const Color(0x80000000), shape: AppRadius.shape(6)),
                          child: Text(mediaClock(media), key: const ValueKey('video-duration'), style: AppText.caption2Emphasized.tint(AppColors.onMedia).tabular),
                        ),
                      ]),
                    ]),
                  ),
                  const Positioned(top: 8, left: 8, child: Icon(CupertinoIcons.videocam_fill, size: 16, color: AppColors.onMedia)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ouvre un témoignage vidéo en plein écran.
Future<void> showVideoTestimony(BuildContext context, TestimonyPublic t) {
  Haptics.light();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: true,
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => VideoTestimonyViewer(testimony: t),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
}

/// Lecteur plein écran d'un témoignage vidéo : lecture automatique, toucher = pause, fermer en haut.
class VideoTestimonyViewer extends ConsumerStatefulWidget {
  const VideoTestimonyViewer({super.key, required this.testimony});
  final TestimonyPublic testimony;

  @override
  ConsumerState<VideoTestimonyViewer> createState() => _VideoTestimonyViewerState();
}

class _VideoTestimonyViewerState extends ConsumerState<VideoTestimonyViewer> {
  VideoPlayerController? _c;
  var _failed = false;
  var _holding = false;
  late final MainPlaybackGuard _guard = ref.read(mainPlaybackGuardProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    // Hors de la construction de l'écran : le lecteur principal change d'état (pause douce)
    await Future<void>.microtask(() {});
    if (!mounted) return;
    final url = widget.testimony.media?.url;
    if (url == null || url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    _holding = true;
    await _guard.acquire();
    if (!mounted) return;
    try {
      final c = _c = VideoPlayerController.networkUrl(Uri.parse(url));
      c.addListener(() {
        if (mounted) setState(() {});
      });
      await c.initialize();
      if (!mounted) return;
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    if (_holding) {
      _holding = false;
      unawaited(_guard.release());
    }
    super.dispose();
  }

  Future<void> _toggle() async {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.isCompleted) await c.seekTo(Duration.zero);
      await c.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = widget.testimony;
    final v = _c?.value;
    final ready = v != null && v.isInitialized;
    final ratio = ready && v.duration > Duration.zero ? (v.position.inMilliseconds / v.duration.inMilliseconds).clamp(0.0, 1.0) : 0.0;
    return Scaffold(
      key: const ValueKey('video-viewer'),
      backgroundColor: AppColors.videoBackground,
      body: Stack(fit: StackFit.expand, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: Center(
            child: _failed
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(l10n.testimonyVideoFailed, textAlign: TextAlign.center, style: AppText.subheadline.tint(AppColors.onMedia)),
                  )
                : ready
                    ? AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_c!))
                    : const CupertinoActivityIndicator(color: AppColors.onMedia, radius: 14),
          ),
        ),
        if (ready && !v.isPlaying)
          IgnorePointer(
            child: Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.play_fill, size: 34, color: AppColors.onMedia),
              ),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(t.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline.tint(AppColors.onMedia)),
                  ),
                ),
                RoundIconButton(
                  key: const ValueKey('video-close'),
                  icon: CupertinoIcons.xmark,
                  label: l10n.testimonyVideoClose,
                  size: 40,
                  iconSize: 20,
                  color: AppColors.onMedia,
                  background: const Color(0x66000000),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ]),
              const Spacer(),
              if (t.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Text(l10n.testimonyQuote(t.text), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadline.tint(AppColors.onMedia).copyWith(height: 1.35)),
                ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ThinProgress(value: ratio, height: 3)),
            ]),
          ),
        ),
      ]),
    );
  }
}
