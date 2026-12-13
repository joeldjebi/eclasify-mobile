import 'package:flutter/services.dart';

/// Retours haptiques à la manière d'iOS : sélection (puces, segments, onglets), impact léger
/// (J'aime, Suivre, boutons principaux), impact moyen (ouverture d'un menu contextuel).
abstract final class Haptics {
  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
}
