import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;

import 'adaptive_blur.dart';
import 'haptics.dart';
import 'tokens.dart';
import 'motion.dart';

/// Navigateur racine de l'app (les bannières s'affichent dans sa couche).
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Nature d'un message : succès (coche bleue), information, ou [notice] quand une action
/// n'a pas abouti. Règle d'Eclesify : jamais de rouge ni de croix, un ton doux et rassurant
/// (étincelles bleues, fond neutre) avec, si utile, une action « Réessayer ».
enum BannerKind { success, info, notice }

/// Bannière en haut de l'écran, à la manière des notifications iOS : arrondie, translucide et
/// floutée, glisse depuis le haut (sous l'encoche / Dynamic Island), disparaît seule après ~3 s,
/// se chasse vers le haut. Une seule à la fois. [action] : bouton (ex : « Annuler »).
void showBanner(
  BuildContext? context,
  String message, {
  BannerKind kind = BannerKind.info,
  String? action,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
  OverlayState? overlay,
}) {
  // [overlay] : couche racine capturée à l'avance (le widget d'origine a pu disparaître depuis)
  overlay = (overlay != null && overlay.mounted ? overlay : null) ??
      (context != null && context.mounted ? Overlay.maybeOf(context, rootOverlay: true) : null) ??
      rootNavigatorKey.currentState?.overlay;
  if (overlay == null) return;
  _BannerHost.current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopBanner(
      message: message,
      kind: kind,
      action: action,
      onAction: onAction,
      duration: duration,
      onGone: () {
        if (_BannerHost.current == entry) _BannerHost.current = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _BannerHost.current = entry;
  overlay.insert(entry);
  Haptics.light();
}

/// Ferme la bannière affichée (s'il y en a une).
void hideBanner() {
  _BannerHost.current?.remove();
  _BannerHost.current = null;
}

/// Message bref en haut de l'écran (raccourci de [showBanner]).
void showToast(BuildContext context, String message, {BannerKind kind = BannerKind.info, String? action, VoidCallback? onAction}) =>
    showBanner(context, message, kind: kind, action: action, onAction: onAction);

abstract final class _BannerHost {
  static OverlayEntry? current;
}

class _TopBanner extends StatefulWidget {
  const _TopBanner(
      {required this.message, required this.kind, required this.duration, required this.onGone, this.action, this.onAction});
  final String message;
  final BannerKind kind;
  final String? action;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onGone;

  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: AppMotion.slow, reverseDuration: AppMotion.normal);
  Timer? _timer;
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    _anim.forward();
    _timer = Timer(widget.duration + (widget.action == null ? Duration.zero : const Duration(seconds: 1)), _dismiss);
  }

  Future<void> _dismiss() async {
    _timer?.cancel();
    if (!mounted) return;
    await _anim.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, tint) = switch (widget.kind) {
      BannerKind.success => (CupertinoIcons.checkmark_circle_fill, c.accent),
      BannerKind.notice => (CupertinoIcons.sparkles, c.accentText),
      BannerKind.info => (CupertinoIcons.info_circle_fill, c.accentText),
    };
    final top = MediaQuery.paddingOf(context).top;
    // « Réduire les animations » : la bannière apparaît par un fondu, sans glisser depuis le haut
    final still = AppMotion.reduced(context);
    final slide = CurvedAnimation(parent: _anim, curve: AppMotion.spring, reverseCurve: AppMotion.exit);
    return Positioned(
      left: 10,
      right: 10,
      top: top + 6,
      child: AnimatedBuilder(
        animation: slide,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (still ? 0 : (slide.value - 1) * (top + 90)) + _drag.clamp(-200.0, 12.0)),
          child: FadeTransition(opacity: _anim, child: child),
        ),
        child: GestureDetector(
          onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
          onVerticalDragEnd: (d) {
            if (_drag < -18 || (d.primaryVelocity ?? 0) < -200) {
              _dismiss();
            } else {
              setState(() => _drag = 0);
            }
          },
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Material(
              type: MaterialType.transparency,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(AppRadius.sheet),
                child: AdaptiveBlur(
                  sigma: 28,
                  color: Color.alphaBlend(c.accent.withValues(alpha: 0.06), c.chrome),
                  decoration: (fill) => ShapeDecoration(
                    color: fill,
                    shape: AppRadius.shape(20, side: BorderSide(color: c.separator, width: 0.5)),
                    shadows: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8))],
                  ),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      child: Row(children: [
                        Icon(icon, color: tint, size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(widget.message,
                              maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(c.label)),
                        ),
                        if (widget.action != null)
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(44, 44),
                            onPressed: () {
                              widget.onAction?.call();
                              _dismiss();
                            },
                            child: Text(widget.action!, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                          )
                        else
                          const SizedBox(width: 6),
                      ]),
                    ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
