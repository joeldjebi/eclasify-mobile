import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'tokens.dart';

/// Logo Eclesify « La Parole qui résonne » (charte : brand/README.md).
///
/// Dans l'interface (direction « Blanc épuré »), le logo est monochrome : noir sur fond clair,
/// blanc sur fond sombre. La version couleur (page or) reste réservée à l'icône de l'app.
/// Jamais d'ombre, de contour ni de déformation.
enum BrandLogoKind {
  /// Symbole seul.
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
    final v = dark ? 'blanc' : 'noir';
    return switch (kind) {
      BrandLogoKind.symbol => 'assets/brand/eclesify-symbole-$v.svg',
      BrandLogoKind.vertical => 'assets/brand/eclesify-vertical-$v.svg',
      BrandLogoKind.horizontal => 'assets/brand/eclesify-horizontal-$v.svg',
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
