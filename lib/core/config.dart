import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable;

/// API de production utilisée par défaut.
const _prodApiUrl = 'https://api.3virgules.online/api/v1';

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

  /// Accroche publicitaire.
  static const tagline = 'Écoutez les prédications de vos églises sur Eclesify';

  /// Annonce de la sortie de l'app, à la place du lien de téléchargement.
  static const comingSoon = 'Bientôt sur l’App Store et Google Play';

  /// Adresse sans « https:// » ni « / » final (« front.3virgules.online »).
  static String displayUrl(String url) => url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/$'), '');

  /// Adresse affichée sur l'image (lien de téléchargement, sinon le site).
  String get imageUrl => displayUrl(available ? (downloadUrl ?? webUrl) : webUrl);

  /// Lignes du bandeau de l'image, sous l'accroche ; l'adresse ([imageUrl]) termine la dernière.
  List<String> get imageLines =>
      available ? ['Téléchargez l’app : $imageUrl'] : [comingSoon, 'En attendant : $imageUrl'];

  /// Bandeau de l'image sur une ligne.
  String get imageLine => imageLines.join(' · ');

  /// Ligne ajoutée au texte partagé.
  String get shareLine {
    if (!available) return '$tagline — bientôt sur l’App Store et Google Play. En attendant : $webUrl';
    final links = downloadUrl != null
        ? [downloadUrl!]
        : [
            if (appStoreUrl != null) 'App Store : $appStoreUrl',
            if (playStoreUrl != null) 'Google Play : $playStoreUrl',
          ];
    return '$tagline — téléchargez l’app : ${links.join(' · ')}';
  }
}

/// Liens de l'app : à mettre à jour à la publication sur les stores
/// (`available: true` et les adresses des fiches).
const storeLinks = StoreLinks(
  available: false,
  appStoreUrl: null,
  playStoreUrl: null,
  downloadUrl: null,
  webUrl: 'https://front.3virgules.online',
);
