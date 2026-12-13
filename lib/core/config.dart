import 'dart:io' show Platform;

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
