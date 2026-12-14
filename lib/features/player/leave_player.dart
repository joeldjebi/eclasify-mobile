import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Réduit le lecteur plein écran (vidéo ou audio) : la lecture continue dans le mini-lecteur
/// du cadre principal.
///
/// Ouvert depuis un lien (partage WhatsApp, eclesify://app/t/…), le lecteur est seul dans la
/// pile de navigation : un simple « pop » est impossible (le chevron et le glissement vers le bas
/// ne faisaient rien). On ouvre alors l'accueil, où le mini-lecteur prend le relais.
void reducePlayer(BuildContext context) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
  } else {
    router.go('/home');
  }
}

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
