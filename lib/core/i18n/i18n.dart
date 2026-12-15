import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter/widgets.dart' show BuildContext, Localizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../storage/local_store.dart';

export '../../l10n/generated/app_localizations.dart';

/// Langues de l'interface (V1) : français (langue modèle) et anglais.
const appLanguages = ['fr', 'en'];

/// Langue retenue pour une locale du téléphone : anglais si le téléphone est en anglais,
/// français sinon (public francophone d'abord).
String languageFor(Locale? locale) => locale?.languageCode == 'en' ? 'en' : 'fr';

/// Choix fait dans Profil → Langue.
enum LanguagePref {
  /// Langue du téléphone (par défaut, y compris au premier lancement).
  system,
  fr,
  en;

  /// Valeur envoyée au compte (`PATCH /auth/me { locale }`) : null = automatique.
  String? get accountLocale => this == system ? null : name;

  static LanguagePref parse(String? v) => switch (v) {
        'fr' => fr,
        'en' => en,
        _ => system,
      };
}

/// Langue courante, lisible hors des widgets (en-tête Accept-Language, notifications locales,
/// messages d'erreur, formats). Tenue à jour par [appLanguageProvider].
abstract final class AppLanguage {
  static String _current = 'fr';
  static String get current => _current;

  /// Textes traduits dans la langue courante.
  static AppLocalizations get l10n => lookupAppLocalizations(Locale(_current));

  /// Locale des formats `intl` (dates, nombres).
  static String get intlLocale => intlLocaleOf(_current);

  /// Langue du téléphone imposée (tests : les tests tournent en français par défaut).
  @visibleForTesting
  static String? debugDeviceLanguage;

  /// Remet la langue courante à [lang] (tests qui passent en anglais).
  @visibleForTesting
  static void debugReset([String lang = 'fr']) => _set(lang);

  static void _set(String lang) {
    _current = lang;
    Intl.defaultLocale = intlLocaleOf(lang);
  }
}

/// Locale `intl` d'une langue de l'app.
String intlLocaleOf(String lang) => lang == 'en' ? 'en_US' : 'fr_FR';

/// Langue du téléphone (« fr » ou « en »).
String deviceLanguage() => AppLanguage.debugDeviceLanguage ?? languageFor(PlatformDispatcher.instance.locale);

/// Langue du téléphone, relue quand l'utilisateur la change dans les réglages du système.
class DeviceLanguageNotifier extends Notifier<String> {
  @override
  String build() => deviceLanguage();

  void refresh() => state = deviceLanguage();
}

final deviceLanguageProvider = NotifierProvider<DeviceLanguageNotifier, String>(DeviceLanguageNotifier.new);

/// Choix de langue, gardé sur le téléphone et repris du compte à la connexion.
class LanguagePrefNotifier extends Notifier<LanguagePref> {
  static const key = 'eclesify.language';

  @override
  LanguagePref build() => LanguagePref.parse(ref.read(prefsProvider).getString(key));

  void _store(LanguagePref p) {
    state = p;
    ref.read(prefsProvider).setString(key, p.name);
  }

  /// Choix du fidèle : appliqué tout de suite, puis envoyé au compte s'il est connecté.
  /// Renvoie false si le compte n'a pas pu être mis à jour (hors connexion) : le choix reste
  /// appliqué sur ce téléphone.
  Future<bool> choose(LanguagePref p) async {
    _store(p);
    if (ref.read(meProvider) == null) return true;
    try {
      await ref.read(authProvider.notifier).setLocale(p.accountLocale);
      return true;
    } catch (e) {
      debugPrint('Langue non enregistrée sur le compte : $e');
      return false;
    }
  }

  /// Langue du compte (à la connexion) : reprise si elle existe ; sinon le choix fait sur le
  /// téléphone est enregistré sur le compte.
  void adoptAccount(String? accountLocale) {
    if (accountLocale == 'fr' || accountLocale == 'en') {
      final p = LanguagePref.parse(accountLocale);
      if (p != state) _store(p);
    } else if (state != LanguagePref.system) {
      final p = state;
      Future(() => ref.read(authProvider.notifier).setLocale(p.accountLocale)).catchError((Object e) {
        debugPrint('Langue non enregistrée sur le compte : $e');
      });
    }
  }
}

final languagePrefProvider = NotifierProvider<LanguagePrefNotifier, LanguagePref>(LanguagePrefNotifier.new);

/// Langue de l'interface (« fr » ou « en ») : le choix du profil, sinon celle du téléphone.
/// Les fournisseurs dont les données dépendent de la langue (thèmes, besoins, catalogue) la
/// suivent avec `ref.watch(appLanguageProvider)` : ils se rechargent quand elle change.
final appLanguageProvider = Provider<String>((ref) {
  final pref = ref.watch(languagePrefProvider);
  final lang = pref == LanguagePref.system ? ref.watch(deviceLanguageProvider) : pref.name;
  AppLanguage._set(lang);
  return lang;
});

/// Textes traduits hors des widgets (notifications, bannières lancées par un fournisseur).
final l10nProvider = Provider<AppLocalizations>((ref) => lookupAppLocalizations(Locale(ref.watch(appLanguageProvider))));

/// Libellé d'un choix de langue.
String languagePrefLabel(AppLocalizations l10n, LanguagePref p) => switch (p) {
      LanguagePref.system => l10n.languageAutomaticShort,
      LanguagePref.fr => l10n.languageFrench,
      LanguagePref.en => l10n.languageEnglish,
    };

extension L10nContext on BuildContext {
  /// Textes traduits. Hors d'une app localisée (certains tests), ceux de la langue courante.
  AppLocalizations get l10n => Localizations.of<AppLocalizations>(this, AppLocalizations) ?? AppLanguage.l10n;

  /// Locale `intl` des formats (dates, nombres) de l'interface affichée.
  String get intlLocale => intlLocaleOf(l10n.localeName);
}
