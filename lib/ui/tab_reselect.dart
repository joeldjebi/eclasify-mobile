import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'motion.dart';

/// Onglet de la barre du bas touché alors qu'on est déjà à sa racine (comme sur iOS : la page
/// remonte en haut). [tick] change à chaque toucher, même sur le même onglet.
typedef TabReselect = ({int tab, int tick});

class TabReselectNotifier extends Notifier<TabReselect?> {
  @override
  TabReselect? build() => null;

  void reselect(int tab) => state = (tab: tab, tick: (state?.tick ?? 0) + 1);
}

final tabReselectProvider = NotifierProvider<TabReselectNotifier, TabReselect?>(TabReselectNotifier.new);

/// Durée et courbe du retour en haut (douce, comme UIScrollView.scrollsToTop).
const scrollToTopDuration = AppMotion.scrollToTop;
const scrollToTopCurve = AppMotion.enter;

/// Remonte [controller] en haut, en douceur (rien s'il n'est pas attaché ou déjà en haut).
void scrollToTop(ScrollController? controller) {
  if (controller == null || !controller.hasClients) return;
  for (final position in controller.positions.toList()) {
    if (position.pixels <= position.minScrollExtent) continue;
    position.animateTo(position.minScrollExtent, duration: scrollToTopDuration, curve: scrollToTopCurve);
  }
}

/// Écoute les re-touchers de l'onglet [tab] et remonte la page : [controller] s'il est donné,
/// sinon le défilement principal de la page (PrimaryScrollController).
class ScrollToTopOnReselect extends ConsumerWidget {
  const ScrollToTopOnReselect({super.key, required this.tab, required this.child, this.controller});
  final int tab;
  final ScrollController? controller;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<TabReselect?>(tabReselectProvider, (_, next) {
      if (next == null || next.tab != tab) return;
      scrollToTop(controller ?? PrimaryScrollController.maybeOf(context));
    });
    return child;
  }
}
