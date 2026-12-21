import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/engagement_state.dart';
import 'core/i18n/i18n.dart';
import 'core/lives/live_alerts.dart';
import 'core/lives/live_models.dart';
import 'core/lives/live_sync.dart';
import 'core/player/playback_sync.dart';
import 'core/push/companion_notifications.dart';
import 'core/push/companion_rules.dart' show isCompanionPayload;
import 'core/push/push_service.dart';
import 'core/prayer/prayer_alerts.dart';
import 'core/player/progress_tracker.dart';
import 'core/storage/account_scope.dart';
import 'core/storage/local_store.dart';
import 'router.dart';
import 'ui/adaptive_blur.dart';
import 'ui/banner.dart';
import 'features/player/pip_overlay.dart';
import 'ui/net_image.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  // Flou adaptatif (réglage caché « Mode léger ») et cache mémoire des images borné
  BlurPolicy.mode.value = BlurMode.parse(prefs.getString(BlurPolicy.prefsKey));
  configureImageCache();
  // Langue de départ (choix enregistré, sinon celle du téléphone) : nom du canal de notification
  final pref = LanguagePref.parse(prefs.getString(LanguagePrefNotifier.key));
  final startL10n = lookupAppLocalizations(Locale(pref == LanguagePref.system ? deviceLanguage() : pref.name));

  // Lecture en arrière-plan : commandes sur l'écran verrouillé et dans les notifications
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.eclesify.audio',
    androidNotificationChannelName: startL10n.audioNotificationChannelName,
    androidNotificationOngoing: true,
  );
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());

  // Formats des dates dans les langues de l'app (français, anglais)
  await initializeDateFormatting();
  // Rappels des directs : fuseau de la Côte d'Ivoire par défaut
  initLiveTimeZones();

  runApp(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        // Direct d'une église suivie qui commence pendant qu'on utilise l'app : bannière « Regarder »
        liveInAppNoticeProvider.overrideWith(
          (ref) =>
              (LivePublic live) => showBanner(
                null,
                ref.read(l10nProvider).liveInAppNotice(live.org.name, live.title),
                action: ref.read(l10nProvider).liveInAppNoticeWatch,
                onAction: () => ref.read(routerProvider).push('/live/${live.id}'),
                duration: const Duration(seconds: 6),
              ),
        ),
        // L'église a prié pendant qu'on utilise l'app : bannière neutre « Voir » (aucun contenu de prière)
        prayerInAppNoticeProvider.overrideWith(
          (ref) =>
              (String title, String location) => showBanner(
                null,
                title,
                action: ref.read(l10nProvider).prayerInAppNoticeView,
                onAction: () => ref.read(routerProvider).push(location),
                duration: const Duration(seconds: 6),
              ),
        ),
      ],
      child: const EclesifyApp(),
    ),
  );
}

class EclesifyApp extends ConsumerStatefulWidget {
  const EclesifyApp({super.key});

  @override
  ConsumerState<EclesifyApp> createState() => _EclesifyAppState();
}

class _EclesifyAppState extends ConsumerState<EclesifyApp> with WidgetsBindingObserver {
  static final _light = buildTheme(Brightness.light);
  static final _dark = buildTheme(Brightness.dark);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initLiveNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Langue du téléphone changée dans les réglages : suivie si le choix est « Automatique ».
  @override
  void didChangeLocales(List<Locale>? locales) => ref.read(deviceLanguageProvider.notifier).refresh();

  /// Notifications des directs : une notification touchée ouvre l'écran du direct, y compris
  /// quand elle a lancé l'app.
  Future<void> _initLiveNotifications() async {
    final backend = ref.read(liveNotificationsBackendProvider);
    void open(String location) => isPushPayload(location)
        ? ref.read(pushProvider).openPayload(location)
        : isCompanionPayload(location)
        ? ref.read(companionSchedulerProvider).open(location)
        : ref.read(routerProvider).push(location);
    try {
      await backend.init(open);
      // Système prêt : suggestions programmées (la première passe a pu arriver avant)
      ref.read(companionSchedulerProvider).refresh();
      final launch = await backend.launchLocation();
      if (launch != null && mounted) WidgetsBinding.instance.addPostFrameCallback((_) => open(launch));
    } catch (_) {
      // Notifications indisponibles sur ce téléphone : l'app fonctionne sans
    }
    // Push FCM (inactif sans fichiers de configuration Firebase)
    try {
      await ref.read(pushProvider).start();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // Directs en temps réel (connexion au premier plan, rattrapage au retour)
    ref.watch(liveSyncProvider);
    // Notifications push : jeton enregistré selon le compte et le réglage
    ref.watch(pushSyncProvider);
    // Suggestions programmées sur le téléphone (Reprendre, Pour ce que vous vivez)
    ref.watch(companionSyncProvider);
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
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      // Automatique (réglage du téléphone) par défaut ; Clair ou Sombre au choix dans le profil
      themeMode: ref.watch(themeModeProvider),
      // Langue choisie dans Profil → Langue (par défaut celle du téléphone : anglais ou français)
      locale: Locale(ref.watch(appLanguageProvider)),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateTitle: (context) => context.l10n.appTitle,
      routerConfig: ref.watch(routerProvider),
      // Taille du texte des réglages du téléphone (Dynamic Type, taille de police Android) :
      // respectée, mais bornée pour garder des mises en page lisibles
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Barre d'état lisible sur le fond clair ou sombre
        value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: AppTextScale.min,
          maxScaleFactor: AppTextScale.max,
          // Android en image dans l'image : toute l'activité est dans la petite fenêtre, on n'y montre que la vidéo
          child: PipOverlay(child: child!),
        ),
      ),
    );
  }
}
