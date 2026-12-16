import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'tokens.dart';

/// Choix du flou, modifiable depuis le réglage caché « Mode léger » (Profil : appui long sur le logo).
enum BlurMode {
  /// Flou sur iOS, fond translucide simple sur Android (la plupart des Android d'entrée de gamme).
  auto,

  /// Mode léger forcé : jamais de flou.
  light,

  /// Flou forcé, même sur Android (téléphone puissant).
  full;

  static BlurMode parse(String? v) => BlurMode.values.firstWhere((m) => m.name == v, orElse: () => BlurMode.auto);
}

/// Politique de flou de l'app, lue par tous les [AdaptiveBlur] (aucune dépendance à Riverpod :
/// elle fonctionne aussi dans un test de widget isolé).
///
/// Pourquoi une heuristique plutôt qu'une mesure de l'appareil ? Un `BackdropFilter` oblige le
/// GPU à copier tout ce qui est sous la barre, à le flouter, puis à le recomposer à chaque image
/// pendant le défilement : ~2 à 3 ms sur un iPhone, mais 8 à 16 ms (donc des images perdues) sur
/// les GPU d'entrée de gamme Mali-G52 / PowerVR. La RAM et le GPU ne sont pas lisibles sans plugin
/// natif (device_info_plus) : on n'ajoute pas de dépendance. Règle retenue : Android = fond
/// translucide uni, iOS = flou, plus « Réduire les animations » = jamais de flou, plus un
/// réglage caché pour forcer l'un ou l'autre.
abstract final class BlurPolicy {
  static final ValueNotifier<BlurMode> mode = ValueNotifier(BlurMode.auto);

  /// Clé de préférence (SharedPreferences).
  static const prefsKey = 'blurMode';

  /// Faut-il dessiner le flou pour ce contexte ?
  static bool useBlur(BuildContext context) {
    if (AppMotion.reduced(context)) return false;
    return switch (mode.value) {
      BlurMode.light => false,
      BlurMode.full => true,
      BlurMode.auto => defaultTargetPlatform != TargetPlatform.android,
    };
  }
}

/// Verre dépoli adaptatif : `BackdropFilter` sur les appareils capables ; sinon (Android modeste,
/// « Réduire les animations », mode léger) un fond uni à peine translucide, bien plus économique.
///
/// [color] est la teinte du verre (par défaut `chrome`) ; sans flou, elle est rendue plus opaque
/// (≥ 98 %) pour que le contenu qui défile dessous ne gêne pas la lecture. [decoration] construit
/// le décor (couleur, filet, forme, ombre) à partir de la teinte choisie.
class AdaptiveBlur extends StatelessWidget {
  const AdaptiveBlur({super.key, required this.child, this.sigma = 24, this.color, this.decoration});
  final Widget child;
  final double sigma;
  final Color? color;

  /// Décor à partir de la teinte ; par défaut un simple aplat.
  final Decoration Function(Color fill)? decoration;

  /// Opacité minimale du fond quand il n'y a pas de flou.
  static const solidAlpha = 0.98;

  /// Teinte à utiliser pour une barre sans flou (aplat quasi opaque).
  static Color solidFill(Color c) => c.a >= solidAlpha ? c : c.withValues(alpha: solidAlpha);

  /// Couleur de fond d'une barre native (CupertinoSliverNavigationBar) : translucide avec flou,
  /// opaque sans. Cupertino ajoute lui-même un flou dès que la couleur est translucide.
  static Color barColor(BuildContext context, Color translucent, Color opaque) =>
      BlurPolicy.useBlur(context) ? translucent : opaque;

  @override
  Widget build(BuildContext context) {
    final blur = BlurPolicy.useBlur(context);
    final base = color ?? context.colors.chrome;
    final fill = blur ? base : solidFill(base);
    final deco = decoration?.call(fill) ?? BoxDecoration(color: fill);
    final body = DecoratedBox(decoration: deco, child: child);
    if (!blur) return body;
    return BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: body);
  }
}
