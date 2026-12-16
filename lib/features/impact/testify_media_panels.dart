import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/api/impact.dart';
import '../../core/i18n/i18n.dart';
import '../../core/testimony/recording.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

// Enregistrer une note vocale (2 min) ou une vidéo verticale (90 s), puis la réécouter / la
// revoir avant l'envoi. Le micro et la caméra passent par recording.dart (remplaçable dans les tests).

/// « 1:05 » : minutes et secondes.
String clockOf(int seconds) {
  final s = seconds.clamp(0, 359999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Forme d'onde stable : mêmes hauteurs pour un même identifiant (l'API ne fournit pas de pics).
List<double> stableWave(String seed, {int bars = 36}) {
  var h = 0x811c9dc5;
  for (final c in seed.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  final rand = math.Random(h);
  return [for (var i = 0; i < bars; i++) 0.25 + 0.75 * math.pow(rand.nextDouble(), 1.4).toDouble()];
}

/// Barres verticales : [levels] de 0 à 1, [progress] colore la partie déjà jouée.
class WavePainter extends CustomPainter {
  WavePainter({required this.levels, required this.active, required this.idle, this.progress});
  final List<double> levels;
  final Color active;
  final Color idle;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty) return;
    final slot = size.width / levels.length;
    final bar = math.max(2.0, slot * 0.58);
    for (var i = 0; i < levels.length; i++) {
      final h = math.max(3.0, levels[i].clamp(0.0, 1.0) * size.height);
      final x = i * slot + (slot - bar) / 2;
      final played = progress != null && (i + 0.5) / levels.length <= progress!;
      final paint = Paint()..color = progress == null || played ? active : idle;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, (size.height - h) / 2, bar, h), Radius.circular(bar / 2)), paint);
    }
  }

  @override
  bool shouldRepaint(WavePainter old) => old.levels != levels || old.progress != progress || old.active != active;
}

/// Message doux pour une erreur d'enregistrement.
String recordingErrorText(BuildContext context, Object e) =>
    e is RecordingDenied ? context.l10n.testifyRecDenied : (e is RecordingUnavailable ? context.l10n.testifyRecUnsupported : context.l10n.testifyRecFailed);

// ── Note vocale ──────────────────────────────────────────────────────

/// Note vocale : Enregistrer → compteur et niveau sonore → Terminer → réécoute et « Recommencer ».
class VoiceRecorderPanel extends ConsumerStatefulWidget {
  const VoiceRecorderPanel({super.key, required this.value, required this.onChanged, this.onNotice});
  final RecordedMedia? value;
  final ValueChanged<RecordedMedia?> onChanged;

  /// Message doux à afficher au-dessus du formulaire (refus du micro, durée atteinte…).
  final ValueChanged<String?>? onNotice;

  @override
  ConsumerState<VoiceRecorderPanel> createState() => _VoiceRecorderPanelState();
}

class _VoiceRecorderPanelState extends ConsumerState<VoiceRecorderPanel> {
  VoiceRecorder? _recorder;
  StreamSubscription<double>? _levels;
  Timer? _timer;
  var _starting = false;
  var _recording = false;
  var _elapsedMs = 0;
  final _bars = <double>[];
  static const _tick = Duration(milliseconds: 100);
  static const _barCount = 36;

  int get _max => TestimonyFormat.voice.maxSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    _levels?.cancel();
    final r = _recorder;
    if (r != null) {
      if (_recording) unawaited(r.cancel());
      unawaited(r.dispose());
    }
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting || _recording) return;
    setState(() => _starting = true);
    widget.onNotice?.call(null);
    final r = _recorder = ref.read(voiceRecorderFactoryProvider)();
    try {
      final ok = await r.start();
      if (!mounted) return;
      if (!ok) {
        widget.onNotice?.call(context.l10n.testifyRecDenied);
        setState(() => _starting = false);
        return;
      }
    } catch (e) {
      if (!mounted) return;
      widget.onNotice?.call(recordingErrorText(context, e));
      setState(() => _starting = false);
      return;
    }
    Haptics.light();
    _bars.clear();
    _elapsedMs = 0;
    _levels = r.level.listen((v) {
      if (!mounted) return;
      setState(() {
        _bars.add(v);
        if (_bars.length > _barCount) _bars.removeAt(0);
      });
    });
    _timer = Timer.periodic(_tick, (_) {
      if (!mounted) return;
      setState(() => _elapsedMs += _tick.inMilliseconds);
      if (_elapsedMs >= _max * 1000) unawaited(_stop(timeUp: true));
    });
    setState(() {
      _starting = false;
      _recording = true;
    });
  }

  Future<void> _stop({bool timeUp = false}) async {
    final r = _recorder;
    if (r == null || !_recording) return;
    final l10n = context.l10n;
    _timer?.cancel();
    unawaited(_levels?.cancel()); // pas d'attente : l'annulation d'un abonnement n'a rien à finir
    setState(() => _recording = false);
    try {
      final m = await r.stop();
      if (!mounted) return;
      if (m == null || m.durationSec < TestimonyFormat.minRecordingSeconds) {
        unawaited(deleteRecording(m?.path));
        widget.onNotice?.call(l10n.testifyRecTooShort(TestimonyFormat.minRecordingSeconds));
        return;
      }
      widget.onNotice?.call(timeUp ? l10n.testifyRecTimeUp : null);
      // Jamais plus long que la limite : le serveur mesure lui-même la durée
      widget.onChanged(RecordedMedia(
        format: m.format,
        path: m.path,
        durationSec: math.min(m.durationSec, _max),
        mime: m.mime,
        sizeBytes: m.sizeBytes,
      ));
    } catch (e) {
      if (mounted) widget.onNotice?.call(recordingErrorText(context, e));
    }
  }

  Future<void> _retake() async {
    final old = widget.value;
    widget.onChanged(null);
    unawaited(deleteRecording(old?.path));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final value = widget.value;
    if (value != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.testifyReviewVoice, style: AppText.footnote.tint(c.secondaryLabel)),
        const SizedBox(height: 8),
        RecordingReview(key: ValueKey(value.path), media: value),
        _RetakeButton(onPressed: _retake),
      ]);
    }
    final seconds = _elapsedMs ~/ 1000;
    return Container(
      key: const ValueKey('voice-panel'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
      child: Column(children: [
        if (!_recording) ...[
          Text(l10n.testifyLimitVoice, textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 12),
          _RecordButton(
            key: const ValueKey('record-start'),
            label: _starting ? l10n.testifyRecStarting : l10n.testifyRecord,
            icon: CupertinoIcons.mic_fill,
            onPressed: _starting ? null : _start,
          ),
        ] else ...[
          Semantics(
            liveRegion: true,
            label: l10n.testifyRecording,
            child: Text('${clockOf(seconds)} / ${clockOf(_max)}',
                key: const ValueKey('record-counter'), style: AppText.title2.tint(c.label).tabular),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            width: double.infinity,
            child: CustomPaint(
              key: const ValueKey('record-level'),
              painter: WavePainter(
                levels: [for (var i = 0; i < _barCount; i++) i < _barCount - _bars.length ? 0.08 : _bars[i - (_barCount - _bars.length)]],
                active: c.accentText,
                idle: c.separator,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _RecordButton(key: const ValueKey('record-stop'), label: l10n.testifyRecStop, icon: CupertinoIcons.stop_fill, onPressed: () => _stop(), recording: true),
        ],
      ]),
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({super.key, required this.label, required this.icon, required this.onPressed, this.recording = false});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool recording;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PrimaryButton(
      label: label,
      icon: icon,
      height: 48,
      // Jamais de rouge vif : la couleur d'action de l'app, plus soutenue pendant l'enregistrement
      color: recording ? c.accentText : null,
      onPressed: onPressed,
    );
  }
}

class _RetakeButton extends StatelessWidget {
  const _RetakeButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
        child: CupertinoButton(
          key: const ValueKey('record-retake'),
          onPressed: onPressed,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.arrow_counterclockwise, size: 16, color: context.colors.accentText),
            const SizedBox(width: 6),
            Text(context.l10n.testifyRetake, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
          ]),
        ),
      );
}

// ── Réécoute / revisionnage ──────────────────────────────────────────

/// Réécoute (voix) ou revisionnage (vidéo) de l'enregistrement local, avant l'envoi.
class RecordingReview extends StatefulWidget {
  const RecordingReview({super.key, required this.media});
  final RecordedMedia media;

  @override
  State<RecordingReview> createState() => _RecordingReviewState();
}

class _RecordingReviewState extends State<RecordingReview> {
  VideoPlayerController? _c;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    final c = _c = VideoPlayerController.file(File(widget.media.path));
    c.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
    c.addListener(_onTick);
  }

  void _onTick() {
    final c = _c;
    if (c == null || !mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _c?.removeListener(_onTick);
    _c?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.position >= c.value.duration && c.value.duration > Duration.zero) await c.seekTo(Duration.zero);
      await c.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final ctrl = _c!;
    final v = ctrl.value;
    final total = widget.media.durationSec;
    final elapsed = v.position.inSeconds;
    final ratio = total <= 0 ? 0.0 : (v.position.inMilliseconds / (total * 1000)).clamp(0.0, 1.0);
    final isVideo = widget.media.format == TestimonyFormat.video;
    final playing = v.isPlaying;
    final bar = Row(children: [
      Semantics(
        button: true,
        label: playing ? l10n.testifyPause : l10n.testifyPlay,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.92,
          onTap: _toggle,
          child: Container(
            key: const ValueKey('review-toggle'),
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Icon(playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 20, color: c.onAccent),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!isVideo)
            SizedBox(
              height: 32,
              child: CustomPaint(
                painter: WavePainter(levels: stableWave(widget.media.path), active: c.accent, idle: c.separator, progress: ratio),
              ),
            )
          else
            ThinProgress(value: ratio, height: 4),
          const SizedBox(height: 4),
          Text(l10n.testifyDuration(clockOf(elapsed), clockOf(total)),
              key: const ValueKey('review-clock'), style: AppText.caption1.tint(c.secondaryLabel).tabular),
        ]),
      ),
    ]);
    if (!isVideo) {
      return Container(
        key: const ValueKey('review-voice'),
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
        child: _failed ? Text(l10n.testimonyVoiceFailed, style: AppText.footnote.tint(c.secondaryLabel)) : bar,
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: AspectRatio(
            key: const ValueKey('review-video'),
            aspectRatio: 9 / 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: ColoredBox(
                color: AppColors.videoBackground,
                child: GestureDetector(
                  onTap: _toggle,
                  child: Stack(fit: StackFit.expand, children: [
                    if (v.isInitialized)
                      FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(ctrl)))
                    else
                      Center(child: _failed ? Text(l10n.testimonyVideoFailed, style: AppText.footnote.tint(AppColors.onMedia)) : const CupertinoActivityIndicator()),
                    if (v.isInitialized && !playing)
                      Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                          child: const Icon(CupertinoIcons.play_fill, size: 26, color: AppColors.onMedia),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      bar,
    ]);
  }
}

// ── Vidéo verticale ──────────────────────────────────────────────────

/// Vidéo verticale : caméra frontale par défaut (bascule possible), compteur, Terminer, puis revisionnage.
class VideoRecorderPanel extends ConsumerStatefulWidget {
  const VideoRecorderPanel({super.key, required this.value, required this.onChanged, this.onNotice});
  final RecordedMedia? value;
  final ValueChanged<RecordedMedia?> onChanged;
  final ValueChanged<String?>? onNotice;

  @override
  ConsumerState<VideoRecorderPanel> createState() => _VideoRecorderPanelState();
}

class _VideoRecorderPanelState extends ConsumerState<VideoRecorderPanel> {
  VideoCapture? _capture;
  Timer? _timer;
  var _opening = false;
  var _open = false;
  var _recording = false;
  var _elapsedMs = 0;
  static const _tick = Duration(milliseconds: 100);

  int get _max => TestimonyFormat.video.maxSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    final c = _capture;
    if (c != null) unawaited(c.dispose());
    super.dispose();
  }

  Future<void> _openCamera() async {
    if (_opening) return;
    setState(() => _opening = true);
    widget.onNotice?.call(null);
    final capture = _capture = ref.read(videoCaptureFactoryProvider)();
    try {
      await capture.open();
      if (!mounted) return;
      setState(() {
        _opening = false;
        _open = true;
      });
    } catch (e) {
      if (!mounted) return;
      widget.onNotice?.call(recordingErrorText(context, e));
      setState(() => _opening = false);
    }
  }

  Future<void> _start() async {
    final c = _capture;
    if (c == null || _recording) return;
    try {
      await c.start();
    } catch (e) {
      if (mounted) widget.onNotice?.call(recordingErrorText(context, e));
      return;
    }
    if (!mounted) return;
    Haptics.light();
    _elapsedMs = 0;
    _timer = Timer.periodic(_tick, (_) {
      if (!mounted) return;
      setState(() => _elapsedMs += _tick.inMilliseconds);
      if (_elapsedMs >= _max * 1000) unawaited(_stop(timeUp: true));
    });
    setState(() => _recording = true);
  }

  Future<void> _stop({bool timeUp = false}) async {
    final c = _capture;
    if (c == null || !_recording) return;
    _timer?.cancel();
    setState(() => _recording = false);
    final l10n = context.l10n;
    try {
      final m = await c.stop();
      if (!mounted) return;
      if (m == null || m.durationSec < TestimonyFormat.minRecordingSeconds) {
        unawaited(deleteRecording(m?.path));
        widget.onNotice?.call(l10n.testifyRecTooShort(TestimonyFormat.minRecordingSeconds));
        return;
      }
      widget.onNotice?.call(timeUp ? l10n.testifyRecTimeUp : null);
      // La caméra se libère pendant le revisionnage
      await c.dispose();
      _capture = null;
      setState(() => _open = false);
      widget.onChanged(RecordedMedia(
        format: m.format,
        path: m.path,
        durationSec: math.min(m.durationSec, _max),
        mime: m.mime,
        sizeBytes: m.sizeBytes,
      ));
    } catch (e) {
      if (mounted) widget.onNotice?.call(recordingErrorText(context, e));
    }
  }

  Future<void> _switch() async {
    final c = _capture;
    if (c == null || _recording) return;
    try {
      await c.switchCamera();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) widget.onNotice?.call(recordingErrorText(context, e));
    }
  }

  Future<void> _retake() async {
    final old = widget.value;
    widget.onChanged(null);
    unawaited(deleteRecording(old?.path));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final value = widget.value;
    if (value != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.testifyReviewVideo, style: AppText.footnote.tint(c.secondaryLabel)),
        const SizedBox(height: 8),
        RecordingReview(key: ValueKey(value.path), media: value),
        _RetakeButton(onPressed: _retake),
      ]);
    }
    if (!_open) {
      return Container(
        key: const ValueKey('video-panel'),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
        child: Column(children: [
          Text(l10n.testifyLimitVideo, textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 12),
          _RecordButton(
            key: const ValueKey('camera-open'),
            label: _opening ? l10n.testifyRecStarting : l10n.testifyRecord,
            icon: CupertinoIcons.videocam_fill,
            onPressed: _opening ? null : _openCamera,
          ),
        ]),
      );
    }
    final capture = _capture!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 210),
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Stack(fit: StackFit.expand, children: [
                Semantics(label: l10n.testifyLivePreview, child: capture.preview()),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: ShapeDecoration(color: const Color(0x99000000), shape: const StadiumBorder()),
                    child: Text('${clockOf(_elapsedMs ~/ 1000)} / ${clockOf(_max)}',
                        key: const ValueKey('record-counter'), style: AppText.footnoteEmphasized.tint(AppColors.onMedia).tabular),
                  ),
                ),
                if (capture.canSwitch && !_recording)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: RoundIconButton(
                      key: const ValueKey('camera-switch'),
                      icon: CupertinoIcons.camera_rotate,
                      label: l10n.testifySwitchCamera,
                      size: 40,
                      iconSize: 22,
                      color: AppColors.onMedia,
                      background: const Color(0x66000000),
                      onPressed: _switch,
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (!_recording)
        _RecordButton(key: const ValueKey('record-start'), label: l10n.testifyRecord, icon: CupertinoIcons.circle_fill, onPressed: _start)
      else
        _RecordButton(key: const ValueKey('record-stop'), label: l10n.testifyRecStop, icon: CupertinoIcons.stop_fill, onPressed: () => _stop(), recording: true),
    ]);
  }
}
