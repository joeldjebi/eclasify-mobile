import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/haptics.dart';
import '../../ui/shell.dart' show stopPlaybackIn;

/// Réduit le lecteur plein écran (vidéo ou audio) : la lecture continue dans le mini-lecteur
/// du cadre principal.
///
/// Ouvert depuis un lien (partage WhatsApp, eclesify://app/t/…), le lecteur est seul dans la
/// pile de navigation : un simple « pop » est impossible (le chevron et le glissement vers le bas
/// ne faisaient rien). On ouvre alors l'accueil, où le mini-lecteur prend le relais.
void reducePlayer(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router == null) {
    // Lecteur affiché hors du routeur de l'app (aperçus, tests) : simple retour
    Navigator.maybeOf(context)?.maybePop();
  } else if (router.canPop()) {
    router.pop();
  } else {
    router.go('/home');
  }
}

/// Croix (✕) du lecteur plein écran : quitte d'abord l'écran (page précédente, ou l'accueil
/// quand le lecteur était seul dans la pile), puis arrête la lecture en gardant la position,
/// avec la bannière « Lecture arrêtée · Annuler ».
///
/// La navigation a lieu tout de suite, avant l'arrêt : rien n'est attendu (lecteur natif,
/// séance de l'écran verrouillé, réseau), l'écran ne peut donc pas rester bloqué sur un
/// chargement. L'arrêt des lecteurs natifs se termine en arrière-plan.
void closePlayer(BuildContext context, WidgetRef ref) {
  Haptics.light();
  final container = ProviderScope.containerOf(context, listen: false);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  reducePlayer(context);
  stopPlaybackIn(container, overlay: overlay);
}

/// Lecteur plein écran sans séance (lecture fermée ailleurs, épisode terminé, lien direct vers
/// /player ou /video au démarrage) : on le quitte au lieu d'afficher un chargement sans fin.
/// À appeler pendant la construction ; la sortie a lieu après l'image, et seulement si l'écran
/// est au premier plan (sinon à son retour au premier plan : [ModalRoute.of] reconstruit l'écran).
void leaveEmptyPlayer(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isCurrent || _leaving[route] == true) return;
  _leaving[route] = true;
  void leave() {
    _leaving[route] = null;
    if (context.mounted && route.isCurrent) reducePlayer(context);
  }

  // Sortie après l'animation d'apparition, et deux images plus tard. Lecteur seul dans la pile
  // (lien direct vers /player ou /video) : la page qu'il a remplacée (l'accueil) termine encore
  // sa sortie ; on attend la durée d'une transition avant de rouvrir l'accueil, sinon il serait
  // deux fois dans l'arbre.
  final scheduler = WidgetsBinding.instance;
  final alone = !(GoRouter.maybeOf(context)?.canPop() ?? true);
  final settle = alone ? route.transitionDuration + route.reverseTransitionDuration : Duration.zero;
  void leaveLater() => scheduler.endOfFrame
      .then((_) => scheduler.endOfFrame)
      .then((_) => settle == Duration.zero ? null : Future<void>.delayed(settle))
      .then((_) => leave());
  final animation = route.animation;
  if (animation == null || !animation.isAnimating) {
    leaveLater();
    return;
  }
  late final AnimationStatusListener listener;
  listener = (status) {
    if (status.isAnimating) return;
    animation.removeStatusListener(listener);
    leaveLater();
  };
  animation.addStatusListener(listener);
}

/// Écrans déjà en train d'être quittés (une seule sortie, même si l'écran se reconstruit).
final _leaving = Expando<bool>('leaving');

/// Quitte le lecteur pour ouvrir une page (pasteur, série, ministère) : [open] après la
/// réduction, ou directement [location] quand le lecteur était seul dans la pile.
void leavePlayerTo(BuildContext context, VoidCallback open, String location) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
    open();
  } else {
    router.go(location);
  }
}
