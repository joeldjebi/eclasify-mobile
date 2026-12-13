import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme, ThemeExtension;

/// Couleurs sémantiques de l'app, résolues selon le mode clair ou sombre (comme les couleurs
/// système d'iOS : systemBackground, label, separator…). Aucune couleur « sombre » ne doit être
/// écrite en dur dans un écran : on passe toujours par `context.colors`.
///
/// Clair : fond ivoire chaud (proche de systemGroupedBackground), cellules blanc cassé.
/// Sombre : anthracite chaud (jamais noir pur), cellules un cran plus claires.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.secondaryBackground,
    required this.tertiaryBackground,
    required this.label,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.separator,
    required this.opaqueSeparator,
    required this.fill,
    required this.secondaryFill,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.accentSoft,
    required this.danger,
    required this.chrome,
    required this.shadow,
  });

  final Brightness brightness;

  /// Fond des écrans (ivoire chaud / anthracite chaud).
  final Color background;

  /// Fond des cellules, cartes et feuilles posées sur [background].
  final Color secondaryBackground;

  /// Fond d'un élément posé sur une cellule (champ, puce non sélectionnée dans une feuille).
  final Color tertiaryBackground;

  /// Texte principal.
  final Color label;

  /// Texte secondaire (métadonnées, sous-titres).
  final Color secondaryLabel;

  /// Texte tertiaire (indications, compteurs discrets, icônes inactives).
  final Color tertiaryLabel;

  /// Filet fin (hairline) entre les lignes d'une liste.
  final Color separator;

  /// Filet opaque (bordures de contrôles).
  final Color opaqueSeparator;

  /// Remplissage des contrôles (puces, boutons secondaires, champ de recherche).
  final Color fill;

  /// Remplissage plus léger (pistes de progression, fonds d'icônes).
  final Color secondaryFill;

  /// Or de la marque, pour les surfaces pleines (bouton, puce sélectionnée, barre de progression).
  final Color accent;

  /// Or lisible pour le texte et les icônes (plus foncé en mode clair pour le contraste).
  final Color accentText;

  /// Texte posé sur [accent].
  final Color onAccent;

  /// Or très léger (fond d'icône, pastille).
  final Color accentSoft;

  final Color danger;

  /// Fond translucide des barres (onglets, navigation, mini-lecteur), sous un flou.
  final Color chrome;

  final Color shadow;

  bool get isDark => brightness == Brightness.dark;

  // Valeurs de la maquette (design system Eclesify)
  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFBF7EE),
    secondaryBackground: Color(0xFFFFFFFF),
    tertiaryBackground: Color(0xFFF0E8D7),
    label: Color(0xFF1D1912),
    secondaryLabel: Color(0xFF574E3F),
    tertiaryLabel: Color(0xFF6B6250),
    separator: Color(0xFFE4DAC6),
    opaqueSeparator: Color(0xFFE4DAC6),
    fill: Color(0xFFF0E8D7),
    secondaryFill: Color(0x99F0E8D7),
    accent: AppColors.gold,
    accentText: Color(0xFF8A5D00),
    onAccent: Color(0xFF1F1606),
    accentSoft: Color(0x33F2B544),
    danger: Color(0xFFC8442B),
    chrome: Color(0xD9FFFDF8),
    shadow: Color(0x383C280A),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF16130E),
    secondaryBackground: Color(0xFF211D16),
    tertiaryBackground: Color(0xFF2D281F),
    label: Color(0xFFF6F0E4),
    secondaryLabel: Color(0xFFBDB29D),
    tertiaryLabel: Color(0xFF978C77),
    separator: Color(0xFF3A3428),
    opaqueSeparator: Color(0xFF3A3428),
    fill: Color(0xFF2D281F),
    secondaryFill: Color(0x992D281F),
    accent: AppColors.gold,
    accentText: AppColors.gold,
    onAccent: Color(0xFF1F1606),
    accentSoft: Color(0xFF3A2E12),
    danger: Color(0xFFE0614A),
    chrome: Color(0xD91B1812),
    shadow: Color(0x80000000),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: l(background, other.background),
      secondaryBackground: l(secondaryBackground, other.secondaryBackground),
      tertiaryBackground: l(tertiaryBackground, other.tertiaryBackground),
      label: l(label, other.label),
      secondaryLabel: l(secondaryLabel, other.secondaryLabel),
      tertiaryLabel: l(tertiaryLabel, other.tertiaryLabel),
      separator: l(separator, other.separator),
      opaqueSeparator: l(opaqueSeparator, other.opaqueSeparator),
      fill: l(fill, other.fill),
      secondaryFill: l(secondaryFill, other.secondaryFill),
      accent: l(accent, other.accent),
      accentText: l(accentText, other.accentText),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      danger: l(danger, other.danger),
      chrome: l(chrome, other.chrome),
      shadow: l(shadow, other.shadow),
    );
  }
}

/// Accès aux couleurs sémantiques : `context.colors.label`, `context.colors.accentText`…
extension AppColorsContext on BuildContext {
  AppPalette get colors {
    final fromTheme = Theme.of(this).extension<AppPalette>();
    if (fromTheme != null) return fromTheme;
    return CupertinoTheme.brightnessOf(this) == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }
}

/// Couleurs fixes, indépendantes du mode : la marque et les teintes des couvertures générées.
abstract final class AppColors {
  /// Or de la marque (#F2B544).
  static const gold = Color(0xFFF2B544);

  /// Texte et icônes posés sur une image (badges de durée, pastilles vidéo).
  static const onMedia = Color(0xFFFFFFFF);

  /// Voile sombre sous un badge posé sur une image.
  static const mediaScrim = Color(0x99000000);

  /// Teintes des couvertures générées (fond + disque plus clair), choisies par identifiant.
  static const covers = [
    Color(0xFF1E4A52), // sarcelle
    Color(0xFF8C3F24), // terre
    Color(0xFF4C5A24), // olive
    Color(0xFF4E2843), // prune
    Color(0xFF1F2F55), // nuit
    Color(0xFF7A5410), // ocre
  ];
  static const coverDiscs = [
    Color(0xFF2F6B74),
    Color(0xFFB5603A),
    Color(0xFF6E7D35),
    Color(0xFF74405F),
    Color(0xFF34497A),
    Color(0xFFB07A1E),
  ];

  static int _coverIndex(String id) => id.codeUnits.fold<int>(0, (a, b) => a + b) % covers.length;
  static Color coverDiscFor(String id) => coverDiscs[_coverIndex(id)];
  static Color coverFor(String id) => covers[_coverIndex(id)];
}

/// Rayons des coins continus (superellipse, comme les icônes et cartes iOS).
abstract final class AppRadius {
  static const xs = 6.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 22.0;

  /// Forme « coin continu » d'iOS pour un rayon donné.
  static RoundedSuperellipseBorder shape(double r, {BorderSide side = BorderSide.none}) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);
}

/// Échelle typographique dans l'esprit des styles de texte iOS (Large Title… Caption 2).
///
/// Police système uniquement : SF Pro sur iPhone, Roboto sur Android (aucune police embarquée).
/// Tailles, interlignage et espacement des lettres suivent les styles « Dynamic Type » d'Apple,
/// resserrés d'un cran pour l'app (grand titre à 28 au lieu de 34) ; le texte des grandes tailles
/// est légèrement serré (tracking négatif, comme SF Pro Display).
///
/// Les styles n'ont pas de couleur : le texte prend la couleur « label » du thème (clair ou
/// sombre). Une autre couleur se pose avec `.tint(context.colors.secondaryLabel)`, les chiffres
/// à chasse fixe avec `.tabular` (durées, compteurs, montants).
abstract final class AppText {
  static const _even = TextLeadingDistribution.even;

  /// Large Title : titre de page (34/41 sur iOS ; 28 ici pour laisser respirer).
  static const largeTitle =
      TextStyle(fontSize: 28, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: -0.6, leadingDistribution: _even);

  /// Title 1 : grand titre d'écran secondaire (montant, reçu, nom d'une chaîne).
  static const title1 =
      TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -0.5, leadingDistribution: _even);

  /// Title 2 : titre de feuille, titre d'un message dans le lecteur.
  static const title2 =
      TextStyle(fontSize: 22, height: 1.24, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even);

  /// Title 3 : titre de section.
  static const title3 =
      TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -0.35, leadingDistribution: _even);

  /// Headline : intitulé court mis en avant, boutons pleins.
  static const headline =
      TextStyle(fontSize: 17, height: 1.29, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even);

  /// Body : texte courant d'un paragraphe.
  static const body =
      TextStyle(fontSize: 17, height: 1.29, fontWeight: FontWeight.w400, letterSpacing: -0.4, leadingDistribution: _even);

  /// Callout : texte d'appoint d'un bloc, boutons secondaires.
  static const callout =
      TextStyle(fontSize: 16, height: 1.31, fontWeight: FontWeight.w400, letterSpacing: -0.3, leadingDistribution: _even);

  /// Subheadline : texte des listes et des descriptions (taille courante de l'app).
  static const subheadline =
      TextStyle(fontSize: 15, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: -0.2, leadingDistribution: _even);

  /// Footnote : sous-titres, métadonnées.
  static const footnote =
      TextStyle(fontSize: 13, height: 1.38, fontWeight: FontWeight.w400, letterSpacing: -0.08, leadingDistribution: _even);

  /// Caption 1 : légendes, durées.
  static const caption1 =
      TextStyle(fontSize: 12, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: 0, leadingDistribution: _even);

  /// Caption 2 : plus petit texte (onglets, surtitres).
  static const caption2 =
      TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w400, letterSpacing: 0.06, leadingDistribution: _even);

  // Variantes « Emphasized » (graisse moyenne ou semi-grasse)
  static final bodyEmphasized = body.copyWith(fontWeight: FontWeight.w500);
  static final calloutEmphasized = callout.copyWith(fontWeight: FontWeight.w500);

  /// Titre d'un élément de liste.
  static final subheadlineEmphasized = subheadline.copyWith(fontWeight: FontWeight.w500);
  static final footnoteEmphasized = footnote.copyWith(fontWeight: FontWeight.w500);
  static final caption1Emphasized = caption1.copyWith(fontWeight: FontWeight.w500);
  static final caption2Emphasized = caption2.copyWith(fontWeight: FontWeight.w500);

  /// Titre imprimé sur une pochette générée : serif système (New York sur iPhone).
  static const coverTitle = TextStyle(
      fontFamily: '.New York',
      fontFamilyFallback: ['Georgia', 'Noto Serif', 'serif'],
      fontWeight: FontWeight.w700,
      height: 1.12,
      letterSpacing: -0.2);

  /// Chiffre de classement (« 1 », « 2 », « 3 ») : grand, gras, serré.
  static const rank =
      TextStyle(fontSize: 34, height: 1.0, fontWeight: FontWeight.w800, letterSpacing: -1.2, leadingDistribution: _even);
}

/// Raccourcis de couleur et de chiffres pour les styles de [AppText].
extension AppTextStyleX on TextStyle {
  /// Même style, autre couleur : `AppText.footnote.tint(c.secondaryLabel)`.
  TextStyle tint(Color color) => copyWith(color: color);

  /// Chiffres à chasse fixe : les durées et montants ne « dansent » pas pendant la lecture.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Taille du texte choisie dans les réglages du téléphone : respectée, mais bornée pour que
/// les mises en page (lecteur, mini-lecteur, onglets) restent lisibles.
abstract final class AppTextScale {
  static const min = 0.85;
  static const max = 1.6;
}

/// Initiales d'un nom : « Ministère de la Grâce » → « MG ».
String initialsOf(String name) {
  const skip = {'de', 'la', 'le', 'les', 'du', 'des', 'd’', "d'"};
  final words =
      name.split(RegExp(r"\s+")).where((w) => w.isNotEmpty && !skip.contains(w.toLowerCase())).toList();
  if (words.isEmpty) return '?';
  final letters = words.take(2).map((w) => w.characters.first.toUpperCase());
  return letters.join();
}
