import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/storage/local_store.dart';
import 'router.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lecture en arrière-plan : commandes sur l'écran verrouillé et dans les notifications
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.eclesify.audio',
    androidNotificationChannelName: 'Lecture Eclesify',
    androidNotificationOngoing: true,
  );
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());

  await initializeDateFormatting('fr_FR');
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final prefs = await SharedPreferences.getInstance();

  runApp(ProviderScope(
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: const EclesifyApp(),
  ));
}

class EclesifyApp extends ConsumerWidget {
  const EclesifyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Eclesify',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      locale: const Locale('fr', 'FR'),
      routerConfig: ref.watch(routerProvider),
      // Taille du texte des réglages du téléphone (Dynamic Type, taille de police Android) :
      // respectée, mais bornée pour garder des mises en page lisibles
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: AppTextScale.min,
        maxScaleFactor: AppTextScale.max,
        child: child!,
      ),
    );
  }
}
