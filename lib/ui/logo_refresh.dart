import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import 'motion.dart';
import '../core/i18n/i18n.dart';

/// « Tirer pour actualiser » avec le symbole Eclesify (les mains qui tiennent le téléphone).
///
/// À placer dans un [CustomScrollView] (physique rebondissante), juste sous la barre du haut
/// (barre de navigation épinglée, ou [SliverTopInset]), comme un [CupertinoSliverRefreshControl]
/// dont il reprend la mécanique :
/// - en tirant, le symbole apparaît (grandit, se dévoile et monte à sa place) ;
/// - au seuil, un retour haptique (impact du système) marque le déclenchement ;
/// - pendant l'actualisation, le symbole se soulève doucement, en boucle (immobile si
///   « Réduire les animations » est activé) ;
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
    final logoHeight = LogoRefreshIndicator.logoWidth / RefreshSymbol.aspectRatio;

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
                    builder: (context, _) => RefreshSymbol(
                      key: const ValueKey('logo-refresh'),
                      width: LogoRefreshIndicator.logoWidth,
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
    );
  }
}

/// Symbole Eclesify (assets/brand/eclesify-symbole.png) animé pour « tirer pour actualiser ».
///
/// [reveal] (0 → 1) : le symbole monte à sa place en apparaissant.
/// [phase] (0 → 1, en boucle) : il se soulève puis redescend ; null = immobile.
class RefreshSymbol extends StatelessWidget {
  const RefreshSymbol({super.key, required this.width, this.reveal = 1, this.phase});

  final double width;
  final double reveal;
  final double? phase;

  /// Largeur / hauteur de l'image du symbole.
  static const aspectRatio = 482 / 512;

  /// Soulèvement (0 → 1 → 0) à l'instant [phase] : une montée douce par période.
  static double liftAt(double? phase) => phase == null ? 0 : math.sin(math.pi * phase.clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final lift = liftAt(phase);
    return SizedBox(
      width: width,
      height: width / aspectRatio,
      child: Transform.translate(
        offset: Offset(0, (1 - reveal) * 8 - lift * 4),
        child: Transform.scale(
          scale: 1 + 0.05 * lift,
          child: Image.asset('assets/brand/eclesify-symbole.png', fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}
