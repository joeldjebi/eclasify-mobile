import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable;

import 'i18n/i18n.dart';

/// API de production utilisée par défaut.
const _prodApiUrl = 'https://api.eclesify.com/api/v1';

/// Adresse de l'API.
/// - par défaut : la production ;
/// - `--dart-define=API_URL=local` : l'API lancée sur la machine
///   (localhost depuis le simulateur iOS, 10.0.2.2 depuis l'émulateur Android) ;
/// - `--dart-define=API_URL=https://…/api/v1` : toute autre adresse.
String get apiBaseUrl {
  const fromEnv = String.fromEnvironment('API_URL');
  if (fromEnv == 'local') {
    return Platform.isAndroid
        ? 'http://10.0.2.2:3000/api/v1'
        : 'http://localhost:3000/api/v1';
  }
  if (fromEnv.isNotEmpty) return fromEnv;
  return _prodApiUrl;
}

/// Envoie `acceptTerms: true` dans POST /auth/otp/verify (case des conditions cochée à l'étape numéro).
/// L'API (forbidNonWhitelisted) déclare ce champ facultatif dans VerifyOtpDto ; repasser à false
/// refuserait la connexion si une API plus ancienne ne le connaît pas.
const sendAcceptTerms = true;

/// Pages web des conditions générales d'utilisation et de la politique de confidentialité.
/// Espace des ministères (inscription et gestion d'une église) : les responsables et prédicateurs d'église
/// passent par là, pas par un profil de serviteur.
final proUrl = Uri.parse('https://pro.eclesify.com');
final termsUrl = Uri.parse('https://eclesify.com/cgu');
final privacyUrl = Uri.parse('https://eclesify.com/confidentialite');

/// Liens de téléchargement de l'app et textes d'appel à l'action (image et texte de partage
/// du verset du jour). Tant que l'app n'est pas publiée, [storeLinks] annonce sa sortie et
/// renvoie vers le site ; le jour de la publication, il suffit de remplir les liens ici.
@immutable
class StoreLinks {
  const StoreLinks({
    required this.available,
    this.appStoreUrl,
    this.playStoreUrl,
    this.downloadUrl,
    required this.webUrl,
  }) : assert(!available || appStoreUrl != null || playStoreUrl != null || downloadUrl != null,
            'Liens publiés : au moins un lien de téléchargement');

  /// L'app est publiée sur les stores.
  final bool available;

  /// Fiche App Store (iPhone).
  final String? appStoreUrl;

  /// Fiche Google Play (Android).
  final String? playStoreUrl;

  /// Lien unique de téléchargement (page qui envoie vers le bon store), affiché sur l'image.
  /// À défaut, l'image affiche l'adresse du site.
  final String? downloadUrl;

  /// Site web d'Eclesify.
  final String webUrl;

  /// Accroche publicitaire (langue de l'app).
  static String get tagline => taglineIn(AppLanguage.l10n);
  static String taglineIn(AppLocalizations l10n) => l10n.storeTagline;

  /// Annonce de la sortie de l'app, à la place du lien de téléchargement (langue de l'app).
  static String get comingSoon => AppLanguage.l10n.storeComingSoon;

  /// Adresse sans « https:// » ni « / » final (« eclesify.com »).
  static String displayUrl(String url) => url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/$'), '');

  /// Adresse affichée sur l'image (lien de téléchargement, sinon le site).
  String get imageUrl => displayUrl(available ? (downloadUrl ?? webUrl) : webUrl);

  /// Lignes du bandeau de l'image, sous l'accroche ; l'adresse ([imageUrl]) termine la dernière.
  List<String> get imageLines => imageLinesIn(AppLanguage.l10n);

  /// Lignes du bandeau dans une langue donnée (celle du verset de l'image).
  List<String> imageLinesIn(AppLocalizations l10n) => available
      ? [l10n.storeDownloadLine(imageUrl)]
      : [l10n.storeComingSoon, l10n.storeMeanwhileLine(imageUrl)];

  /// Bandeau de l'image sur une ligne.
  String get imageLine => imageLines.join(' · ');

  /// Ligne ajoutée au texte partagé (langue de l'app).
  String get shareLine => shareLineIn(AppLanguage.l10n);

  /// Ligne ajoutée au texte partagé, dans une langue donnée.
  String shareLineIn(AppLocalizations l10n) {
    final tagline = taglineIn(l10n);
    if (!available) return l10n.storeShareComingSoon(tagline, webUrl);
    final links = downloadUrl != null
        ? [downloadUrl!]
        : [
            if (appStoreUrl != null) l10n.storeAppStoreLink(appStoreUrl!),
            if (playStoreUrl != null) l10n.storePlayStoreLink(playStoreUrl!),
          ];
    return l10n.storeShareAvailable(tagline, links.join(' · '));
  }
}

/// Liens de l'app : à mettre à jour à la publication sur les stores
/// (`available: true` et les adresses des fiches). App Store : publiée le 19/12/2026 ;
/// Google Play : à ajouter dès la publication.
const storeLinks = StoreLinks(
  available: true,
  appStoreUrl: 'https://apps.apple.com/app/eclesify/id6848227623',
  playStoreUrl: null,
  downloadUrl: null,
  webUrl: 'https://eclesify.com',
);
