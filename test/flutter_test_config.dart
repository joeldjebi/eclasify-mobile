import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Configuration commune des tests : l'app tourne en français (langue du téléphone simulée),
/// sauf dans les tests qui choisissent l'anglais.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppLanguage.debugDeviceLanguage = 'fr';
  await initializeDateFormatting();
  await testMain();
}
