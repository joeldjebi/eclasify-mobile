import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../i18n/i18n.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';
import 'live_models.dart';
import 'lives_state.dart';

// Notifications LOCALES des directs (aucun push FCM/APNs pour l'instant) :
//  • « <Église> est en direct » à l'événement temps réel `live.started` d'une église suivie
//    (ou dont la branche est choisie comme « Mon église ») ;
//  • rappel programmé 10 min avant un direct à venir d'une église suivie (ou demandé avec
//    « Me prévenir »), annulé si le direct est supprimé, commence ou se termine.
// Une notification n'est jamais montrée deux fois pour le même direct (mémoire par compte).
//
// Limites (iOS surtout) : le temps réel ne vit que tant que l'app tourne. En arrière-plan, iOS
// suspend l'app (et la connexion) au bout de quelques secondes : « est en direct » n'arrive
// alors pas ; au retour au premier plan la liste est rechargée (rangée « En direct ») et les
// rappels, eux, sont programmés à l'avance par le système et partent même app fermée.

/// Avance du rappel avant un direct programmé.
const liveReminderLead = Duration(minutes: 10);

/// Fuseau par défaut des rappels (Côte d'Ivoire, UTC+0 sans heure d'été).
const defaultLiveTimeZone = 'Africa/Abidjan';

/// Charge les fuseaux horaires ; les rappels sont programmés à l'instant exact (UTC) du direct.
void initLiveTimeZones([String name = defaultLiveTimeZone]) {
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(name));
}

/// Identifiant stable (31 bits) d'une notification : FNV-1a de [key].
int notificationIdFor(String key) {
  var h = 0x811c9dc5;
  for (final c in utf8.encode(key)) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

int startedNotificationId(String liveId) => notificationIdFor('live.started:$liveId');
int reminderNotificationId(String liveId) => notificationIdFor('live.reminder:$liveId');

/// Contenu d'une notification touchée : l'écran du direct à ouvrir (lien de l'app).
String livePayload(String liveId) => '/live/$liveId';

/// Lien d'app qu'une notification peut ouvrir : un direct, une demande de prière, un push reçu au
/// premier plan ou une suggestion (companion:…).
bool isAppLocation(String payload) =>
    payload.startsWith('/live/') || payload.startsWith('/prayers/') || payload.startsWith('push:') || payload.startsWith('companion:');

/// Accès au système de notifications du téléphone (remplacé par un faux dans les tests).
abstract class LiveNotificationsBackend {
  /// Prépare le système ; [onOpen] reçoit le lien à ouvrir quand une notification est touchée.
  Future<void> init(void Function(String location) onOpen);

  /// Lien de la notification qui a lancé l'app (app fermée), sinon null.
  Future<String?> launchLocation();

  /// Demande l'autorisation (iOS, Android 13+) ; true si accordée.
  Future<bool> requestPermission();

  /// [prayer] : canal « Prière » plutôt que « Directs » (notification neutre, sans contenu de prière).
  Future<void> show({required int id, required String title, required String body, required String payload, bool prayer = false});

  /// [companion] : canal « Suggestions » (notifications d'accompagnement) plutôt que « Directs ».
  Future<void> schedule(
      {required int id, required String title, required String body, required DateTime at, required String payload, bool companion = false});

  Future<void> cancel(int id);
}

/// Notifications système via flutter_local_notifications.
class SystemLiveNotifications implements LiveNotificationsBackend {
  SystemLiveNotifications([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();
  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  /// Canal Android : nom et description dans la langue de l'app.
  static AndroidNotificationDetails get _channel => AndroidNotificationDetails(
        'com.eclesify.lives',
        AppLanguage.l10n.liveChannelName,
        channelDescription: AppLanguage.l10n.liveChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.event,
      );
  static NotificationDetails get _details => NotificationDetails(
        android: _channel,
        iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: true),
      );

  /// Canal Android des notifications de prière.
  static NotificationDetails get _prayerDetails => NotificationDetails(
        android: AndroidNotificationDetails(
          'com.eclesify.prayer',
          AppLanguage.l10n.prayerChannelName,
          channelDescription: AppLanguage.l10n.prayerChannelDescription,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          // Discrétion : rien de la demande sur l'écran verrouillé
          visibility: NotificationVisibility.private,
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: true),
      );

  /// Canal Android des suggestions (Reprendre, Pour ce que vous vivez) : discret, sans son forcé.
  static NotificationDetails get _companionDetails => NotificationDetails(
        android: AndroidNotificationDetails(
          'com.eclesify.companion',
          AppLanguage.l10n.companionChannelName,
          channelDescription: AppLanguage.l10n.companionChannelDescription,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          visibility: NotificationVisibility.private,
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: false),
      );

  @override
  Future<void> init(void Function(String location) onOpen) async {
    if (_ready) return;
    _ready = true;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_launcher_monochrome'),
        // Pas de demande d'autorisation au lancement : seulement quand on suit une église
        // ou qu'on touche « Me prévenir » (requestPermission).
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null && isAppLocation(p)) onOpen(p);
      },
    );
  }

  @override
  Future<String?> launchLocation() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final p = details!.notificationResponse?.payload;
    return (p != null && isAppLocation(p)) ? p : null;
  }

  @override
  Future<bool> requestPermission() async {
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    return false;
  }

  @override
  Future<void> show({required int id, required String title, required String body, required String payload, bool prayer = false}) =>
      _plugin.show(id: id, title: title, body: body, notificationDetails: prayer ? _prayerDetails : _details, payload: payload);

  @override
  Future<void> schedule(
          {required int id, required String title, required String body, required DateTime at, required String payload, bool companion = false}) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: companion ? _companionDetails : _details,
        // Rappel à la minute près : pas besoin de l'autorisation « alarmes exactes » d'Android.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}

final liveNotificationsBackendProvider = Provider<LiveNotificationsBackend>((_) => SystemLiveNotifications());

/// L'app est-elle au premier plan ? (bannière dans l'app plutôt qu'une notification système)
final appInForegroundProvider = Provider<bool Function()>(
  (_) =>
      () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
);

/// Écran de direct ouvert (on ne notifie pas le direct qu'on regarde déjà).
class WatchingLiveNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;

  /// Quitte l'écran du direct [id] (sans effet si un autre direct est ouvert entre-temps).
  void clear(String id) {
    if (!ref.mounted) return;
    if (state == id) state = null;
  }
}

final watchingLiveProvider = NotifierProvider<WatchingLiveNotifier, String?>(WatchingLiveNotifier.new);

/// Présentation dans l'app d'un direct qui commence (bannière « Regarder ») : branchée dans
/// main.dart (navigation), sans effet par défaut.
final liveInAppNoticeProvider = Provider<void Function(LivePublic live)>((_) => (_) {});

/// Directs pour lesquels le fidèle a touché « Me prévenir » (par compte).
class LiveRemindersNotifier extends Notifier<Set<String>> {
  static const base = 'eclesify.liveRemind';

  String get _key => AccountData.key(base, ref.read(accountScopeProvider));

  @override
  Set<String> build() {
    ref.watch(accountScopeProvider);
    return (ref.read(prefsProvider).getStringList(_key) ?? const []).toSet();
  }

  bool contains(String id) => state.contains(id);

  void set(String id, bool on) {
    state = on ? {...state, id} : state.difference({id});
    ref.read(prefsProvider).setStringList(_key, state.toList());
  }

  /// Oublie les directs qui ne sont plus à venir.
  void retain(Set<String> ids) {
    final next = state.intersection(ids);
    if (next.length == state.length) return;
    state = next;
    ref.read(prefsProvider).setStringList(_key, state.toList());
  }
}

final liveRemindersProvider = NotifierProvider<LiveRemindersNotifier, Set<String>>(LiveRemindersNotifier.new);

/// Décide quelles notifications de direct montrer ou programmer (voir l'en-tête du fichier).
class LiveAlerts {
  LiveAlerts(this.ref, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final Ref ref;
  final DateTime Function() _now;

  /// Directs déjà annoncés « en direct », par compte : {id du direct: date}.
  static const notifiedBase = 'eclesify.liveNotified';

  /// Rappels programmés sur ce téléphone : {id du direct: heure du rappel (ISO)}.
  static const scheduledKey = 'eclesify.liveReminders';

  /// Demande d'autorisation déjà faite automatiquement (au premier « Suivre »).
  static const askedKey = 'eclesify.liveNotifAsked';

  LiveNotificationsBackend get _backend => ref.read(liveNotificationsBackendProvider);

  bool get enabled => ref.read(settingsProvider)['notifications'] ?? true;

  /// L'église du direct est suivie, ou sa branche est « Mon église ».
  bool isFollowed(LivePublic live) {
    if (ref.read(followsProvider).any((o) => o.id == live.org.id)) return true;
    final branch = live.branch;
    return branch != null && ref.read(localChurchProvider).values.contains(branch.id);
  }

  /// Un rappel sera envoyé avant ce direct (église suivie ou « Me prévenir »).
  bool willRemind(LivePublic live) => enabled && (isFollowed(live) || ref.read(liveRemindersProvider).contains(live.id));

  String get _notifiedKey => AccountData.key(notifiedBase, ref.read(accountScopeProvider));

  Map<String, int> _readMap(String key) {
    final raw = ref.read(prefsProvider).getString(key);
    if (raw == null) return {};
    try {
      return Map<String, int>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Map<String, String> _scheduled() {
    final raw = ref.read(prefsProvider).getString(scheduledKey);
    if (raw == null) return {};
    try {
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  /// Ce direct a déjà été annoncé à ce compte.
  bool wasNotified(String liveId) => _readMap(_notifiedKey).containsKey(liveId);

  /// Note ce direct comme annoncé (notification locale ou push reçu au premier plan).
  void markNotified(String liveId) {
    final now = _now().millisecondsSinceEpoch;
    // Une semaine de mémoire suffit (un direct ne recommence pas)
    final map = _readMap(_notifiedKey)..removeWhere((_, at) => now - at > const Duration(days: 7).inMilliseconds);
    map[liveId] = now;
    ref.read(prefsProvider).setString(_notifiedKey, jsonEncode(map));
  }

  /// Un direct vient de commencer (`live.started`, ou passage à LIVE vu par `live.updated`).
  Future<void> onStarted(LivePublic live) async {
    if (!live.isLive || !enabled || !isFollowed(live) || wasNotified(live.id)) return;
    markNotified(live.id);
    if (ref.read(watchingLiveProvider) == live.id) return;
    if (ref.read(appInForegroundProvider)()) {
      ref.read(liveInAppNoticeProvider)(live);
      return;
    }
    await _backend.show(
      id: startedNotificationId(live.id),
      title: AppLanguage.l10n.liveNotificationStarted(live.org.name),
      body: live.title,
      payload: livePayload(live.id),
    );
  }

  Future<void> _queue = Future.value();

  /// Met les rappels en accord avec les directs à venir connus : programme les nouveaux,
  /// déplace ceux dont l'heure a changé, annule ceux qui n'ont plus lieu d'être. Les appels
  /// sont faits l'un après l'autre (jamais deux programmations du même rappel).
  Future<void> syncReminders() => _queue = _queue.then((_) => _syncReminders()).catchError((Object _) {});

  Future<void> _syncReminders() async {
    final lives = ref.read(livesProvider);
    if (!lives.loaded) return; // liste inconnue (hors connexion) : on garde ce qui est prévu
    final now = _now();
    final desired = <String, (LivePublic, DateTime)>{};
    for (final l in lives.upcoming) {
      final at = l.scheduledAt;
      if (at == null || !willRemind(l)) continue;
      final fire = at.subtract(liveReminderLead);
      if (fire.isAfter(now)) desired[l.id] = (l, fire);
    }
    ref.read(liveRemindersProvider.notifier).retain(lives.upcoming.map((l) => l.id).toSet());

    final current = _scheduled();
    final next = <String, String>{};
    for (final MapEntry(key: id, value: at) in current.entries) {
      final want = desired[id];
      if (want != null && want.$2.toUtc().toIso8601String() == at) {
        next[id] = at;
      } else {
        await _backend.cancel(reminderNotificationId(id));
      }
    }
    for (final MapEntry(key: id, value: (live, fire)) in desired.entries) {
      if (next.containsKey(id)) continue;
      await _backend.schedule(
        id: reminderNotificationId(id),
        title: AppLanguage.l10n.liveNotificationReminder(live.org.name),
        body: live.title,
        at: fire,
        payload: livePayload(id),
      );
      next[id] = fire.toUtc().toIso8601String();
    }
    ref.read(prefsProvider).setString(scheduledKey, jsonEncode(next));
  }

  /// Demande l'autorisation des notifications. Automatiquement (au premier « Suivre »), une
  /// seule fois ; [explicit] (« Me prévenir », réglage activé) : à chaque fois.
  Future<bool> requestPermission({bool explicit = false}) async {
    final prefs = ref.read(prefsProvider);
    if (!explicit && (prefs.getBool(askedKey) ?? false)) return true;
    await prefs.setBool(askedKey, true);
    try {
      return await _backend.requestPermission();
    } catch (_) {
      return false;
    }
  }

  /// « Me prévenir » : active ou retire le rappel d'un direct à venir. Renvoie true si un rappel
  /// est prévu ensuite.
  Future<bool> toggleReminder(LivePublic live) async {
    final reminders = ref.read(liveRemindersProvider.notifier);
    if (reminders.contains(live.id)) {
      reminders.set(live.id, false);
      await syncReminders();
      return willRemind(live);
    }
    if (!enabled) ref.read(settingsProvider.notifier).toggle('notifications');
    reminders.set(live.id, true);
    final granted = await requestPermission(explicit: true);
    await syncReminders();
    return granted;
  }
}

/// Politique des notifications de direct ; se resynchronise quand les églises suivies, l'église
/// locale, le réglage « notifications » ou le compte changent.
final liveAlertsProvider = Provider<LiveAlerts>((ref) {
  final alerts = LiveAlerts(ref);
  ref.listen(followsProvider, (_, _) => alerts.syncReminders());
  ref.listen(localChurchProvider, (_, _) => alerts.syncReminders());
  ref.listen(settingsProvider.select((s) => s['notifications']), (_, _) => alerts.syncReminders());
  ref.listen(accountScopeProvider, (_, _) => alerts.syncReminders());
  ref.listen(liveRemindersProvider, (_, _) => alerts.syncReminders());
  return alerts;
});
