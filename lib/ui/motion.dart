import 'package:flutter/widgets.dart';

/// Système d'animation unique de l'app : trois durées, quelques courbes, et la prise en compte
/// du réglage « Réduire les animations » du téléphone (MediaQuery.disableAnimations).
///
/// Règle : aucune `Duration(milliseconds: …)` ni `Curves.…` écrits en dur dans un écran. On
/// choisit une durée ([fast], [normal], [slow]) et une courbe ([enter], [exit], [standard],
/// [spring]) ; avec « Réduire les animations », on passe par [duration] / [curve] qui retirent
/// les mouvements (les fondus restent, mais courts).
///
/// Exceptions documentées (valeurs précises conservées) :
///  - [scrollToTop] : 450 ms, retour en haut d'une page (tab_reselect.dart), plus long que [slow]
///    car le trajet est long ;
///  - [press] : 90 ms, retour tactile d'un bouton pressé ;
///  - [shimmerPeriod], [logoLoopPeriod], [pulsePeriod] : périodes de boucle (chargement, rafraîchissement,
///    pastille « direct »), qui ne sont pas des transitions.
abstract final class AppMotion {
  /// Retours discrets : apparition d'une image, surbrillance, bascule d'un contrôle.
  static const fast = Duration(milliseconds: 150);

  /// Transitions d'interface courantes : barre qui apparaît, section qui se déplie.
  static const normal = Duration(milliseconds: 250);

  /// Éléments qui « arrivent » : mini-lecteur, bannière, grandes surfaces.
  static const slow = Duration(milliseconds: 400);

  /// Retour tactile d'un bouton pressé (réduction d'échelle immédiate).
  static const press = Duration(milliseconds: 90);

  /// Retour en haut d'une page en retouchant l'onglet : durée historique conservée telle quelle.
  static const scrollToTop = Duration(milliseconds: 450);

  /// Périodes de boucle (animations de chargement, pas des transitions).
  static const shimmerPeriod = Duration(milliseconds: 1400);
  static const logoLoopPeriod = Duration(milliseconds: 1300);
  static const pulsePeriod = Duration(milliseconds: 1100);

  /// Entrée (ralentit en arrivant, comme iOS) : un élément qui apparaît ou se déplace vers sa place.
  static const Curve enter = Curves.easeOutCubic;

  /// Sortie (accélère en partant) : un élément qui disparaît.
  static const Curve exit = Curves.easeInCubic;

  /// Déplacement d'un point à un autre sans apparition ni disparition.
  static const Curve standard = Curves.easeInOutCubic;

  /// Ressort léger pour les éléments qui « poppent » (mini-lecteur, bannière, coche) : un petit dépassement.
  static const Curve spring = Curves.easeOutBack;

  /// Le téléphone demande de réduire les animations.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Durée d'un mouvement (déplacement, mise à l'échelle) : disparaît si les animations sont réduites.
  static Duration move(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;

  /// Durée d'un fondu : au plus [fast] si les animations sont réduites (un fondu court reste agréable).
  static Duration fade(BuildContext context, [Duration d = fast]) =>
      reduced(context) && d > fast ? fast : d;

  /// Courbe d'un mouvement : le ressort (dépassement) devient une courbe douce sans rebond.
  static Curve curve(BuildContext context, Curve c) => reduced(context) && identical(c, spring) ? enter : c;
}
