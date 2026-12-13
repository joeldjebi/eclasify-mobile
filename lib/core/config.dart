import 'dart:io' show Platform;

/// Adresse de l'API. En développement : localhost depuis le simulateur iOS,
/// 10.0.2.2 depuis l'émulateur Android. À surcharger avec --dart-define=API_URL=…
String get apiBaseUrl {
  const fromEnv = String.fromEnvironment('API_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  return Platform.isAndroid
      ? 'http://10.0.2.2:3000/api/v1'
      : 'http://localhost:3000/api/v1';
}
