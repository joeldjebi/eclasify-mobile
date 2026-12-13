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

/// Échelle typographique : police système (SF Pro sur iPhone, Roboto sur Android).
/// Gras réservé aux grands titres ; semi-gras pour les titres de section et les boutons ;
/// moyen pour les titres de liste ; normal pour le texte courant.
abstract final class AppText {
  /// Grand titre de page (34 pt sur iOS ; 28 ici pour laisser respirer)
  static const largeTitle = TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: AppColors.text);

  /// Titre de section
  static const title = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: AppColors.text);

  /// Titre d'élément de liste
  static const headline = TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.text);

  static const body = TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: AppColors.text);
  static const subhead = TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
  static const caption = TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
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
