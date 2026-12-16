import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'motion.dart';

/// Du chargement au contenu en fondu : quand les données remplacent le squelette (ou l'erreur),
/// elles apparaissent par un fondu court ([AppMotion.fast]) au lieu d'un saut. Un seul endroit
/// pour toute l'app : on appelle [AsyncFadeX.whenFade] (widget) ou [AsyncFadeX.whenSlivers]
/// (liste de slivers) à la place de `when`.
///
/// Les mises à jour d'un contenu déjà affiché (même état « données ») ne rejouent pas le fondu.
extension AsyncFadeX<T> on AsyncValue<T> {
  /// Comme `when`, avec fondu enchaîné entre chargement, erreur et données.
  Widget whenFade({
    required Widget Function() loading,
    required Widget Function(Object error, StackTrace stack) error,
    required Widget Function(T data) data,
  }) {
    return _FadeSwitcher(
      stateKey: when(data: (_) => 'data', loading: () => 'loading', error: (_, _) => 'error'),
      child: when(data: data, loading: loading, error: error),
    );
  }

  /// Comme `when` pour des slivers (listes paresseuses : pas de widget de transition qui les
  /// construirait tous) : le contenu arrive par un fondu depuis le squelette.
  List<Widget> whenSlivers({
    required List<Widget> Function() loading,
    required List<Widget> Function(Object error, StackTrace stack) error,
    required List<Widget> Function(T data) data,
  }) =>
      when(
        loading: loading,
        error: error,
        data: (v) => [SliverFadeIn(key: const ValueKey('async-fade-data'), child: SliverMainAxisGroup(slivers: data(v)))],
      );

  /// Variante d'un seul sliver.
  Widget whenSliver({
    required Widget Function() loading,
    required Widget Function(Object error, StackTrace stack) error,
    required Widget Function(T data) data,
  }) =>
      when(
        loading: loading,
        error: error,
        data: (v) => SliverFadeIn(key: const ValueKey('async-fade-data'), child: data(v)),
      );
}

class _FadeSwitcher extends StatelessWidget {
  const _FadeSwitcher({required this.stateKey, required this.child});
  final String stateKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: AppMotion.fade(context),
        // Les contraintes de la page passent telles quelles (page pleine, liste…)
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.passthrough,
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: KeyedSubtree(key: ValueKey(stateKey), child: child),
      );
}

/// Fondu d'entrée d'un sliver, joué une fois à sa création ([AppMotion.fast]).
class SliverFadeIn extends StatefulWidget {
  const SliverFadeIn({super.key, required this.child});
  final Widget child;

  @override
  State<SliverFadeIn> createState() => _SliverFadeInState();
}

class _SliverFadeInState extends State<SliverFadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.fast);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _c.duration = AppMotion.fade(context);
    if (_c.status == AnimationStatus.dismissed) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverFadeTransition(opacity: _c, sliver: widget.child);
}
