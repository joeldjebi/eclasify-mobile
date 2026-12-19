import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Logo Eclesify « Se connecter à la vie » : deux mains qui tiennent un téléphone
/// (charte : brand/nouveau-logo/README.md).
///
/// Le symbole est une illustration en couleur avec un contour blanc : le même dessin sert sur
/// fond clair et sur fond sombre. Seul le nom change : en Inter, à l'encre de la charte
/// (#0E1116 sur fond clair, #F3F5F8 sur fond sombre). Jamais d'ombre, de contour ajouté ni de déformation.
enum BrandLogoKind {
  /// Symbole seul.
  symbol(482 / 512),

  /// Symbole au-dessus du nom (≥ 64 px de large).
  vertical(443 / 509),

  /// Symbole à gauche du nom (≥ 96 px de large).
  horizontal(579 / 192);

  const BrandLogoKind(this.aspectRatio);

  /// Largeur / hauteur de l'image.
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
    final v = dark ? 'sombre' : 'clair';
    return switch (kind) {
      BrandLogoKind.symbol => 'assets/brand/eclesify-symbole.png',
      BrandLogoKind.vertical => 'assets/brand/eclesify-vertical-$v.png',
      BrandLogoKind.horizontal => 'assets/brand/eclesify-horizontal-$v.png',
    };
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Eclesify',
        image: true,
        excludeSemantics: true,
        child: Image.asset(
          _asset(context.colors.isDark),
          width: width,
          height: height,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      );
}
