import 'package:flutter/cupertino.dart';

import 'motion.dart';

/// Roue de chargement de l'app. Avec « Réduire les animations », elle ne tourne pas (graduations
/// fixes) : un chargement reste visible sans mouvement continu.
class AppSpinner extends StatelessWidget {
  const AppSpinner({super.key, this.radius = 10, this.color});
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      CupertinoActivityIndicator(radius: radius, color: color, animating: !AppMotion.reduced(context));
}
