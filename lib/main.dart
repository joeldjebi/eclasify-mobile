import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/engagement_state.dart';
import 'core/player/playback_sync.dart';
import 'core/player/progress_tracker.dart';
import 'core/storage/account_scope.dart';
import 'core/storage/local_store.dart';
import 'router.dart';
import 'ui/banner.dart';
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
  final prefs = await SharedPreferences.getInstance();

  runApp(ProviderScope(
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: const EclesifyApp(),
  ));
}

class EclesifyApp extends ConsumerWidget {
  const EclesifyApp({super.key});

  static final _light = buildTheme(Brightness.light);
  static final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Synchronisation de l'historique d'écoute avec le compte (active pendant toute la vie de l'app)
    ref.watch(playbackSyncProvider);
    // Abonnements et J'aime : fusion téléphone ↔ compte à la connexion
    ref.watch(engagementSyncProvider);
    // Données locales par compte : suivies dès le lancement (reprise des anciennes données au
    // premier compte connecté, même si aucun écran ne les affiche encore)
    ref.listen(accountScopeProvider, (_, _) {});
    ref.listen(resumeNoticeProvider, (_, message) {
      if (message == null) return;
      showBanner(null, message);
      ref.read(resumeNoticeProvider.notifier).clear();
    });
    return MaterialApp.router(
      title: 'Eclesify',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      // Automatique (réglage du téléphone) par défaut ; Clair ou Sombre au choix dans le profil
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('fr', 'FR'),
      routerConfig: ref.watch(routerProvider),
      // Taille du texte des réglages du téléphone (Dynamic Type, taille de police Android) :
      // respectée, mais bornée pour garder des mises en page lisibles
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Barre d'état lisible sur le fond clair ou sombre
        value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: AppTextScale.min,
          maxScaleFactor: AppTextScale.max,
          child: child!,
        ),
      ),
    );
  }
}
