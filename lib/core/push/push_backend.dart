import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/i18n.dart';

/// Canal Android des annonces des églises (distinct du canal des directs).
const announcementsChannelId = 'com.eclesify.announcements';

/// Message push reçu : `notification {title, body, image?}` + `data {type, route, campaignId?}`.
@immutable
class PushMessage {
  const PushMessage({this.title, this.body, this.image, this.data = const {}});
  final String? title;
  final String? body;
  final String? image;
  final Map<String, String> data;

  String? get route => data['route'];
  String? get campaignId => data['campaignId'];
  String? get type => data['type'];

  bool get hasContent => (title?.trim().isNotEmpty ?? false) || (body?.trim().isNotEmpty ?? false);
}

/// Accès à Firebase Cloud Messaging et aux autorisations du téléphone (remplacé par un faux
/// dans les tests). Sans fichiers de configuration Firebase, [init] renvoie false : le push est
/// simplement désactivé et l'app fonctionne normalement.
abstract class PushBackend {
  /// Initialise Firebase ; false si la configuration est absente ou invalide.
  Future<bool> init();

  String get platform;
  Future<String> appVersion();

  /// Jeton FCM de ce téléphone (null si indisponible).
  Future<String?> getToken();
  Stream<String> get onTokenRefresh;

  /// Message reçu l'app au premier plan.
  Stream<PushMessage> get onMessage;

  /// Notification système touchée (app en arrière-plan).
  Stream<PushMessage> get onOpened;

  /// Notification système qui a lancé l'app (app fermée).
  Future<PushMessage?> initialMessage();

  /// Les notifications sont-elles autorisées sur ce téléphone ?
  Future<bool> permissionGranted();

  /// Demande l'autorisation (iOS, Android 13+) et enregistre le téléphone auprès d'APNs.
  Future<bool> requestPermission();

  /// Ouvre les réglages de notifications du téléphone pour Eclesify ; false si impossible.
  Future<bool> openSettings();

  /// Crée le canal Android « Annonces » (sans effet ailleurs).
  Future<void> ensureChannel();

  /// Affiche une notification locale (message reçu au premier plan).
  Future<void> showLocal({required int id, required String title, required String body, required String payload});
}

/// Implémentation Firebase.
class FirebasePushBackend implements PushBackend {
  FirebasePushBackend([FlutterLocalNotificationsPlugin? local]) : _local = local ?? FlutterLocalNotificationsPlugin();
  final FlutterLocalNotificationsPlugin _local;
  static const _native = MethodChannel('com.eclesify/firebase');
  bool _ready = false;

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  @override
  Future<bool> init() async {
    if (_ready) return true;
    try {
      // iOS : sans GoogleService-Info.plist, FirebaseApp.configure() plante côté natif (non
      // rattrapable) : on vérifie d'abord sa présence (AppDelegate).
      if (Platform.isIOS) {
        final present = await _native.invokeMethod<bool>('isConfigured') ?? false;
        if (!present) return false;
      }
      await Firebase.initializeApp();
      _ready = true;
      return true;
    } catch (e) {
      // Android : sans google-services.json, l'initialisation échoue ici
      debugPrint('Push désactivé (Firebase non configuré) : $e');
      return false;
    }
  }

  @override
  String get platform => Platform.isIOS ? 'ios' : 'android';

  @override
  Future<String> appVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      return '';
    }
  }

  @override
  Future<String?> getToken() async {
    if (Platform.isIOS) {
      // Le jeton FCM n'existe qu'une fois le jeton APNs reçu (quelques instants après l'autorisation)
      for (var i = 0; i < 10 && await _fcm.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    // Jeton d'enregistrement FCM (celui qu'attend l'API) : getToken reste la bonne API malgré
    // la nouvelle voie register()/onRegistered, qui renvoie un identifiant d'installation.
    // ignore: deprecated_member_use
    return _fcm.getToken();
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _fcm.onTokenRefresh;

  static PushMessage _convert(RemoteMessage m) => PushMessage(
        title: m.notification?.title,
        body: m.notification?.body,
        image: m.notification?.android?.imageUrl ?? m.notification?.apple?.imageUrl,
        data: {for (final e in m.data.entries) e.key: '${e.value}'},
      );

  @override
  Stream<PushMessage> get onMessage => FirebaseMessaging.onMessage.map(_convert);

  @override
  Stream<PushMessage> get onOpened => FirebaseMessaging.onMessageOpenedApp.map(_convert);

  @override
  Future<PushMessage?> initialMessage() async {
    final m = await _fcm.getInitialMessage();
    return m == null ? null : _convert(m);
  }

  @override
  Future<bool> permissionGranted() async {
    final ios = _local.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return (await ios.checkPermissions())?.isEnabled ?? false;
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.areNotificationsEnabled() ?? false;
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    final s = await _fcm.requestPermission(alert: true, badge: false, sound: true);
    return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<bool> openSettings() async {
    try {
      if (Platform.isIOS) return await launchUrl(Uri.parse('app-settings:'));
      return await const MethodChannel('com.eclesify/system').invokeMethod<bool>('openNotificationSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> ensureChannel() async {
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    await android.createNotificationChannel(AndroidNotificationChannel(
      announcementsChannelId,
      AppLanguage.l10n.pushChannelName,
      description: AppLanguage.l10n.pushChannelDescription,
      importance: Importance.high,
    ));
  }

  @override
  Future<void> showLocal({required int id, required String title, required String body, required String payload}) => _local.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            announcementsChannelId,
            AppLanguage.l10n.pushChannelName,
            channelDescription: AppLanguage.l10n.pushChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: true),
        ),
      );
}
