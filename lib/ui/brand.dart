import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'tokens.dart';

/// Logo Eclesify « La Parole qui résonne » (charte : brand/README.md).
///
/// Variante choisie selon le mode de l'app : livre anthracite + or profond sur fond clair,
/// livre ivoire + or sur fond sombre. Jamais d'ombre, de contour ni de déformation.
enum BrandLogoKind {
  /// Symbole seul (≥ 24 px ; en dessous, la version « petite taille » est prise d'office).
  symbol(92 / 70.27),

  /// Symbole au-dessus du logotype (≥ 64 px de large).
  vertical(318.5 / 222),

  /// Symbole à gauche du logotype (≥ 96 px de large).
  horizontal(467.44 / 110.25);

  const BrandLogoKind(this.aspectRatio);

  /// Largeur / hauteur du dessin.
  final double aspectRatio;
}

class BrandLogo extends StatelessWidget {
  const BrandLogo.symbol({super.key, required double height})
      : kind = BrandLogoKind.symbol,
        _height = height,
        _width = null;

  const BrandLogo.vertical({super.key, required double width})
      : kind = BrandLogoKind.vertical,
        _width = width,
        _height = null;

  const BrandLogo.horizontal({super.key, required double width})
      : kind = BrandLogoKind.horizontal,
        _width = width,
        _height = null;

  final BrandLogoKind kind;
  final double? _width;
  final double? _height;

  double get width => _width ?? _height! * kind.aspectRatio;
  double get height => _height ?? _width! / kind.aspectRatio;

  String _asset(bool dark) {
    final bg = dark ? 'fond-sombre' : 'fond-clair';
    return switch (kind) {
      BrandLogoKind.symbol when height < 24 => 'assets/brand/eclesify-symbole-petit-$bg.svg',
      BrandLogoKind.symbol => 'assets/brand/eclesify-symbole-couleur-$bg.svg',
      BrandLogoKind.vertical => 'assets/brand/eclesify-vertical-$bg.svg',
      BrandLogoKind.horizontal => 'assets/brand/eclesify-horizontal-$bg.svg',
    };
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Eclesify',
        image: true,
        excludeSemantics: true,
        child: SvgPicture.asset(
          _asset(context.colors.isDark),
          width: width,
          height: height,
          fit: BoxFit.contain,
        ),
      );
}
