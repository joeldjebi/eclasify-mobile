import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../core/api/models.dart' show imageCacheKey;
import 'motion.dart';
import 'tokens.dart';

/// Image réseau commune (pochettes, avatars, logos) : seul endroit qui appelle
/// `CachedNetworkImage`.
///
///  - décodée à la taille d'affichage × densité de pixels (`memCacheWidth`/`memCacheHeight`), au lieu de
///    la taille d'origine (une pochette 1500 px décodée pour une vignette de 56 pt = ~9 Mo de RAM
///    au lieu de ~150 Ko ; c'est ce qui fait ramer le défilement des Android d'entrée de gamme) ;
///  - fondu d'apparition [AppMotion.fast] (le placeholder s'efface au même rythme, au lieu de la seconde
///    par défaut de la bibliothèque) ;
///  - clé de cache stable (les liens signés changent à chaque appel).
class NetImage extends StatelessWidget {
  const NetImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.error,
  });
  final String url;

  /// Taille d'affichage ; à défaut, celle des contraintes reçues de la mise en page.
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Affiché pendant le chargement (couleur d'attente) ; par défaut rien.
  final Widget? placeholder;

  /// Affiché si le chargement échoue ; par défaut le [placeholder].
  final Widget? error;

  /// Plafond de décodage (pixels) : même un grand écran n'a pas besoin de plus.
  static const maxDecodePx = 1200;

  /// Taille de décodage pour [logical] points d'affichage à la densité [dpr] ; null si inconnue.
  static int? decodeSize(double? logical, double dpr) {
    if (logical == null || !logical.isFinite || logical <= 0) return null;
    return (logical * dpr).round().clamp(1, maxDecodePx);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    if (width != null || height != null) return _build(context, width, height, dpr);
    return LayoutBuilder(builder: (context, box) => _build(context, box.maxWidth, box.maxHeight, dpr));
  }

  Widget _build(BuildContext context, double? w, double? h, double dpr) {
    // Une seule dimension imposée au décodeur : le rapport de l'image est conservé
    final cw = decodeSize(w, dpr);
    final ch = cw == null ? decodeSize(h, dpr) : null;
    final fade = AppMotion.fade(context);
    return CachedNetworkImage(
      imageUrl: url,
      cacheKey: imageCacheKey(url),
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: cw,
      memCacheHeight: ch,
      fadeInDuration: fade,
      fadeOutDuration: fade,
      placeholder: placeholder == null ? null : (_, _) => placeholder!,
      errorWidget: (error ?? placeholder) == null ? null : (_, _, _) => (error ?? placeholder)!,
    );
  }
}

/// Cache mémoire des images décodées : 120 images et 48 Mo (valeurs par défaut de Flutter :
/// 1000 images et 100 Mo, trop pour un téléphone de 2 Go de RAM). À appeler une fois au démarrage.
void configureImageCache([ImageCache? cache]) {
  final c = cache ?? PaintingBinding.instance.imageCache;
  c.maximumSize = 120;
  c.maximumSizeBytes = 48 << 20;
}

/// Couleur d'attente d'une pochette : le dégradé de la pochette générée de cet [seed], sans titre
/// ni disque. Déterministe (même identifiant, même couleur, en clair comme en sombre) et dans la
/// palette Eclesify : l'image se fond ensuite par-dessus, la couleur ne « saute » pas.
///
/// L'API ne renvoie pas de couleur dominante ni de blurhash : amélioration possible (voir
/// docs/audit-design.md).
class CoverPlaceholder extends StatelessWidget {
  const CoverPlaceholder({super.key, required this.seed});
  final String seed;

  /// La couleur de départ du dégradé pour [seed].
  static Color colorFor(String seed) => AppColors.coverFor(seed);

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.coverGradientFor(seed)),
        child: const SizedBox.expand(),
      );
}
