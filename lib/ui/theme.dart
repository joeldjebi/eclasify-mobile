import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'tokens.dart';

/// Thème sombre de style Apple : police système (SF Pro sur iPhone),
/// transitions iOS sur toutes les plateformes, accent or.
ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    // Polices officielles : SF Pro (iOS), Roboto (Android) — aucune police embarquée
    typography: Typography.material2021(platform: defaultTargetPlatform),
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.bg,
      surface: AppColors.bg,
      onSurface: AppColors.text,
      error: AppColors.danger,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    cupertinoOverrideTheme: const CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: AppColors.gold,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.gold,
      selectionHandleColor: AppColors.gold,
    ),
  );
}
