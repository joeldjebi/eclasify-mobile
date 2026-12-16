import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import 'tokens.dart';
import 'motion.dart';
import '../core/i18n/i18n.dart';

/// « Tirer pour actualiser » avec le symbole Eclesify (le livre ouvert et ses deux ondes).
///
/// À placer dans un [CustomScrollView] (physique rebondissante), juste sous la barre du haut
/// (barre de navigation épinglée, ou [SliverTopInset]), comme un [CupertinoSliverRefreshControl]
/// dont il reprend la mécanique :
/// - en tirant, le symbole apparaît (grandit et se dévoile, le livre puis les ondes) ;
/// - au seuil, un retour haptique (impact du système) marque le déclenchement ;
/// - pendant l'actualisation, le livre et les deux ondes se soulèvent l'un après l'autre, en
///   boucle (immobile si « Réduire les animations » est activé) ;
/// - à la fin, le symbole s'efface avec le repli.
class LogoSliverRefreshControl extends StatelessWidget {
  const LogoSliverRefreshControl({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  /// Distance à tirer pour déclencher.
  static const triggerDistance = 100.0;

  /// Hauteur gardée pendant l'actualisation.
  static const indicatorExtent = 64.0;

  @override
  Widget build(BuildContext context) => CupertinoSliverRefreshControl(
        refreshTriggerPullDistance: triggerDistance,
        refreshIndicatorExtent: indicatorExtent,
        onRefresh: onRefresh,
        builder: (context, mode, pulledExtent, trigger, extent) =>
            LogoRefreshIndicator(mode: mode, pulledExtent: pulledExtent, triggerDistance: trigger, indicatorExtent: extent),
      );
}

/// Espace en haut d'une liste (sous la barre d'état) qui reste épinglé : posé AVANT un
/// [LogoSliverRefreshControl], il laisse passer le « tirer » jusqu'à lui (un simple
/// SliverToBoxAdapter le bloquerait : l'actualisation ne se déclencherait jamais) et le logo
/// apparaît sous la barre d'état. Transparent, il ne capte aucune touche.
class SliverTopInset extends StatelessWidget {
  const SliverTopInset(this.height, {super.key});
  final double height;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(pinned: true, delegate: _TopInsetDelegate(height));
}

class _TopInsetDelegate extends SliverPersistentHeaderDelegate {
  _TopInsetDelegate(this.height);
  final double height;
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => const SizedBox.expand();
  @override
  bool shouldRebuild(_TopInsetDelegate old) => old.height != height;
}

/// Indicateur dessiné dans la zone tirée (voir [LogoSliverRefreshControl]).
class LogoRefreshIndicator extends StatefulWidget {
  const LogoRefreshIndicator({
    super.key,
    required this.mode,
    required this.pulledExtent,
    this.triggerDistance = LogoSliverRefreshControl.triggerDistance,
    this.indicatorExtent = LogoSliverRefreshControl.indicatorExtent,
  });

  final RefreshIndicatorMode mode;
  final double pulledExtent;
  final double triggerDistance;
  final double indicatorExtent;

  /// Largeur du symbole une fois entièrement apparu.
  static const logoWidth = 34.0;

  @override
  State<LogoRefreshIndicator> createState() => _LogoRefreshIndicatorState();
}

class _LogoRefreshIndicatorState extends State<LogoRefreshIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: AppMotion.logoLoopPeriod);

  bool get _refreshing => widget.mode == RefreshIndicatorMode.refresh || widget.mode == RefreshIndicatorMode.armed;

  void _sync(bool reduceMotion) {
    final run = _refreshing && !reduceMotion;
    if (run && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!run && _loop.isAnimating) {
      _loop.stop();
      _loop.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(MediaQuery.disableAnimationsOf(context));
  }

  @override
  void didUpdateWidget(LogoRefreshIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _sync(MediaQuery.disableAnimationsOf(context));
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pulledExtent <= 0 || widget.mode == RefreshIndicatorMode.inactive) return const SizedBox.shrink();

    // 0 → 1 en tirant jusqu'au seuil ; pendant le repli final, suit la hauteur restante
    final reveal = switch (widget.mode) {
      RefreshIndicatorMode.drag => (widget.pulledExtent / widget.triggerDistance).clamp(0.0, 1.0),
      RefreshIndicatorMode.done => (widget.pulledExtent / widget.indicatorExtent).clamp(0.0, 1.0),
      _ => 1.0,
    };
    final color = context.colors.isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final logoHeight = LogoRefreshIndicator.logoWidth / EclesifySymbolPainter.aspectRatio;

    return Semantics(
      liveRegion: _refreshing,
      label: _refreshing ? context.l10n.uiRefreshing : context.l10n.uiPullToRefresh,
      child: ExcludeSemantics(
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            minHeight: 0,
            maxHeight: math.max(widget.pulledExtent, logoHeight + 8),
            child: Center(
              child: Opacity(
                opacity: AppMotion.enter.transform(reveal),
                child: Transform.scale(
                  scale: 0.55 + 0.45 * AppMotion.enter.transform(reveal),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, _) => CustomPaint(
                      key: const ValueKey('logo-refresh'),
                      size: Size(LogoRefreshIndicator.logoWidth, logoHeight),
                      painter: EclesifySymbolPainter(
                        color: color,
                        reveal: widget.mode == RefreshIndicatorMode.drag ? reveal : 1,
                        phase: _loop.isAnimating ? _loop.value : null,
                      ),
                    ),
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

/// Symbole Eclesify dessiné en trois parties (livre, onde du milieu, onde du haut), d'après
/// assets/brand/eclesify-symbole-noir.svg (viewBox 4 19.74 92 70.27).
///
/// [reveal] (0 → 1) : les parties apparaissent l'une après l'autre en montant à leur place.
/// [phase] (0 → 1, en boucle) : chaque partie se soulève à tour de rôle ; null = immobile.
class EclesifySymbolPainter extends CustomPainter {
  EclesifySymbolPainter({required this.color, this.reveal = 1, this.phase});

  final Color color;
  final double reveal;
  final double? phase;

  static const aspectRatio = 92 / 70.27;

  static final Path _book = Path()
    ..moveTo(20, 62.5)
    ..cubicTo(31.4, 56, 43.4, 57, 50, 70)
    ..cubicTo(56.6, 57, 68.6, 56, 80, 62.5)
    ..lineTo(80, 80.5)
    ..cubicTo(68.6, 74, 56.6, 75, 50, 88)
    ..cubicTo(43.4, 75, 31.4, 74, 20, 80.5)
    ..close();

  static final Path _middle = Path()
    ..moveTo(14, 45.75)
    ..cubicTo(27.68, 38.6, 42.08, 39.7, 50, 54)
    ..cubicTo(57.92, 39.7, 72.32, 38.6, 86, 45.75);

  static final Path _top = Path()
    ..moveTo(8, 28.62)
    ..cubicTo(23.96, 20.5, 40.76, 21.75, 50, 38)
    ..cubicTo(59.24, 21.75, 76.04, 20.5, 92, 28.62);

  /// Visibilité (0 → 1) de la partie [i] (0 livre, 1 onde du milieu, 2 onde du haut).
  double partReveal(int i) => ((reveal - i * 0.22) / 0.56).clamp(0.0, 1.0);

  /// Soulèvement (0 → 1 → 0) de la partie [i] à l'instant [phase] : le livre, puis les ondes.
  double partLift(int i) {
    final p = phase;
    if (p == null) return 0;
    final local = ((p - i * 0.16) / 0.52);
    if (local <= 0 || local >= 1) return 0;
    return math.sin(math.pi * local);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 92, size.height / 70.27);
    canvas.save();
    canvas.translate((size.width - 92 * scale) / 2, (size.height - 70.27 * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-4, -19.74);

    void part(int i, Path path, Paint paint, [Paint? fill]) {
      final v = partReveal(i);
      if (v <= 0) return;
      final lift = partLift(i);
      final alpha = v * (1 - 0.3 * lift);
      canvas.save();
      // Montée à sa place en apparaissant ; petit soulèvement pendant l'actualisation
      canvas.translate(0, (1 - v) * 10 - lift * 6);
      if (fill != null) canvas.drawPath(path, fill..color = color.withValues(alpha: alpha));
      canvas.drawPath(path, paint..color = color.withValues(alpha: alpha));
      canvas.restore();
    }

    part(
      0,
      _book,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
      Paint()..style = PaintingStyle.fill,
    );
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    part(1, _middle, wave);
    part(2, _top, wave);
    canvas.restore();
  }

  @override
  bool shouldRepaint(EclesifySymbolPainter old) => old.color != color || old.reveal != reveal || old.phase != phase;
}
