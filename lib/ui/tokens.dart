import 'package:flutter/cupertino.dart';

/// Couleurs et mesures de la maquette (fond sombre, accent or).
abstract final class AppColors {
  static const bg = Color(0xFF121212);
  static const surface = Color(0xFF1E1E1E);
  static const chip = Color(0xFF2A2A2A);
  static const divider = Color(0xFF242424);
  static const gold = Color(0xFFF2B544);
  static const goldSoft = Color(0x29F2B544); // or à 16 %
  static const text = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFA7A7A7);
  static const textMuted = Color(0xFF8A8A8A);
  static const sand = Color(0xFFD9C7A3); // texte sur fond doré
  static const danger = Color(0xFFFF6B6B);
  static const miniPlayer = Color(0xFF4A3713);
  static const outline = Color(0xFF727272);

  /// Teintes des couvertures (choisies par identifiant, stables).
  static const covers = [
    Color(0xFF8A5A12),
    Color(0xFF1F4E5F),
    Color(0xFF6B2737),
    Color(0xFF2E2A6B),
    Color(0xFF4A5A2A),
    Color(0xFF5A2A4A),
    Color(0xFF4A3713),
  ];

  static Color coverFor(String id) =>
      covers[id.codeUnits.fold<int>(0, (a, b) => a + b) % covers.length];
}

/// Échelle typographique dans l'esprit des styles de texte iOS (Large Title… Caption 2).
///
/// Police système uniquement : SF Pro sur iPhone, Roboto sur Android (aucune police embarquée).
/// Tailles, interlignage et espacement des lettres suivent les styles « Dynamic Type » d'Apple,
/// resserrés d'un cran pour l'app (grand titre à 28 au lieu de 34) ; le texte des grandes tailles
/// est légèrement serré (tracking négatif, comme SF Pro Display).
///
/// Graisses : gras pour le grand titre seulement ; semi-gras pour les titres (Title 1–3, Headline)
/// et les boutons ; moyen pour les variantes « Emphasized » (titre de ligne, pilules) ; normal sinon.
///
/// Les couleurs se changent avec les raccourcis de [AppTextStyleX] (`.secondary`, `.gold`…),
/// les chiffres à chasse fixe avec `.tabular` (durées, compteurs, montants).
abstract final class AppText {
  static const _even = TextLeadingDistribution.even;

  /// Large Title : titre de page (34/41 sur iOS ; 28 ici pour laisser respirer).
  static const largeTitle = TextStyle(
      fontSize: 28, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: -0.6, leadingDistribution: _even, color: AppColors.text);

  /// Title 1 : grand titre d'écran secondaire (montant, reçu).
  static const title1 = TextStyle(
      fontSize: 24, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -0.5, leadingDistribution: _even, color: AppColors.text);

  /// Title 2 : titre de feuille, titre d'un message dans le lecteur.
  static const title2 = TextStyle(
      fontSize: 22, height: 1.24, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even, color: AppColors.text);

  /// Title 3 : titre de section.
  static const title3 = TextStyle(
      fontSize: 20, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -0.35, leadingDistribution: _even, color: AppColors.text);

  /// Headline : intitulé court mis en avant, boutons pleins.
  static const headline = TextStyle(
      fontSize: 17, height: 1.29, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even, color: AppColors.text);

  /// Body : texte courant d'un paragraphe.
  static const body = TextStyle(
      fontSize: 17, height: 1.29, fontWeight: FontWeight.w400, letterSpacing: -0.4, leadingDistribution: _even, color: AppColors.text);

  /// Callout : texte d'appoint d'un bloc, boutons secondaires.
  static const callout = TextStyle(
      fontSize: 16, height: 1.31, fontWeight: FontWeight.w400, letterSpacing: -0.3, leadingDistribution: _even, color: AppColors.text);

  /// Subheadline : texte des listes et des descriptions (taille courante de l'app).
  static const subheadline = TextStyle(
      fontSize: 15, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: -0.2, leadingDistribution: _even, color: AppColors.text);

  /// Footnote : sous-titres, métadonnées.
  static const footnote = TextStyle(
      fontSize: 13, height: 1.38, fontWeight: FontWeight.w400, letterSpacing: -0.08, leadingDistribution: _even, color: AppColors.text);

  /// Caption 1 : légendes, durées.
  static const caption1 = TextStyle(
      fontSize: 12, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: 0, leadingDistribution: _even, color: AppColors.text);

  /// Caption 2 : plus petit texte (onglets, surtitres).
  static const caption2 = TextStyle(
      fontSize: 11, height: 1.2, fontWeight: FontWeight.w400, letterSpacing: 0.06, leadingDistribution: _even, color: AppColors.text);

  // Variantes « Emphasized » (graisse moyenne, jamais grasse)
  static final bodyEmphasized = body.copyWith(fontWeight: FontWeight.w500);
  static final calloutEmphasized = callout.copyWith(fontWeight: FontWeight.w500);

  /// Titre d'un élément de liste.
  static final subheadlineEmphasized = subheadline.copyWith(fontWeight: FontWeight.w500);
  static final footnoteEmphasized = footnote.copyWith(fontWeight: FontWeight.w500);
  static final caption1Emphasized = caption1.copyWith(fontWeight: FontWeight.w500);
  static final caption2Emphasized = caption2.copyWith(fontWeight: FontWeight.w500);
}

/// Raccourcis de couleur et de chiffres pour les styles de [AppText].
extension AppTextStyleX on TextStyle {
  TextStyle get secondary => copyWith(color: AppColors.textSecondary);
  TextStyle get muted => copyWith(color: AppColors.textMuted);
  TextStyle get gold => copyWith(color: AppColors.gold);
  TextStyle get sand => copyWith(color: AppColors.sand);
  TextStyle get danger => copyWith(color: AppColors.danger);

  /// Texte sombre posé sur un fond or (boutons, pilules sélectionnées).
  TextStyle get onGold => copyWith(color: AppColors.bg);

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
  final words = name
      .split(RegExp(r"\s+"))
      .where((w) => w.isNotEmpty && !skip.contains(w.toLowerCase()))
      .toList();
  if (words.isEmpty) return '?';
  final letters = words.take(2).map((w) => w.characters.first.toUpperCase());
  return letters.join();
}
