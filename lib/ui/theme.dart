import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/local_store.dart';
import 'tokens.dart';
import '../core/i18n/i18n.dart';

/// Thème de style Apple, clair ou sombre : police système (SF Pro sur iPhone), transitions iOS
/// (avec retour par glissement) sur toutes les plateformes, action bleue, couleurs sémantiques.
ThemeData buildTheme([Brightness brightness = Brightness.dark]) {
  final c = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    surface: c.background,
    onSurface: c.label,
    error: c.danger,
    onError: c.background,
  );
  final base = ThemeData(
    brightness: brightness,
    // Polices officielles : SF Pro (iOS), Roboto (Android) — aucune police embarquée
    typography: Typography.material2021(platform: defaultTargetPlatform),
    useMaterial3: true,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    colorScheme: scheme,
    dividerColor: c.separator,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    extensions: [c],
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: c.accentText,
      primaryContrastingColor: c.onAccent,
      scaffoldBackgroundColor: c.background,
      barBackgroundColor: c.chrome,
      textTheme: CupertinoTextThemeData(
        primaryColor: c.accentText,
        navLargeTitleTextStyle: AppText.largeTitle.copyWith(color: c.label, inherit: false),
        navTitleTextStyle: AppText.headline.copyWith(color: c.label, inherit: false),
        navActionTextStyle: AppText.body.copyWith(color: c.accentText, inherit: false),
      ),
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.label, displayColor: c.label),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accentText,
      selectionHandleColor: c.accentText,
      selectionColor: c.accentSoft,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.inverseBackground,
      behavior: SnackBarBehavior.floating,
      shape: AppRadius.shape(AppRadius.md),
    ),
  );
}

/// Thème toujours sombre des lecteurs plein écran (commandes opaques, contraste maximal).
/// (Le thème Material installe aussi le thème Cupertino correspondant.)
class DarkScope extends StatelessWidget {
  const DarkScope({super.key, required this.child});
  final Widget child;

  static final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => Theme(data: _dark, child: child);
}

/// Apparence choisie dans le profil : Automatique (réglage du téléphone), Clair ou Sombre.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'eclesify.appearance';

  @override
  ThemeMode build() => switch (ref.read(prefsProvider).getString(_key)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  void set(ThemeMode mode) {
    state = mode;
    ref.read(prefsProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Libellé d'une apparence.
String themeModeLabel(ThemeMode m) => switch (m) {
      ThemeMode.system => AppLanguage.l10n.themeModeAutomatic,
      ThemeMode.light => AppLanguage.l10n.themeModeLight,
      ThemeMode.dark => AppLanguage.l10n.themeModeDark,
    };
