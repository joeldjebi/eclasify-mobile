import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/push/push_prompt_sheet.dart';
import '../../router.dart';
import '../../ui/banner.dart';
import '../api/api_client.dart';
import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import '../lives/live_alerts.dart';
import '../storage/local_store.dart';
import 'companion_notifications.dart' show notePublicationPush;
import 'push_backend.dart';

// Notifications push (Firebase Cloud Messaging). Contrat avec l'API :
//  • POST /me/devices { token, platform, locale, appVersion } (après connexion, à chaque nouveau jeton) ;
//    DELETE /me/devices/:token (déconnexion, réglage « Notifications » coupé) ;
//  • message : notification {title, body, image?} + data {type, route, campaignId?} ;
//  • ouverture : POST /push/opened { campaignId } (erreurs ignorées) ;
//  • préférence : GET/PUT /me/push { enabled }, branchée sur le réglage « Notifications ».
// Voir eclasify-back/docs/push-notifications.md.
// Sans fichiers de configuration Firebase, tout ceci est inactif et l'app fonctionne normalement.

final _safeId = RegExp(r'^[A-Za-z0-9._-]{1,100}$');

/// Lien de l'app correspondant au `route` d'un message push (chemin interne ou eclesify://…),
/// ou null s'il est inconnu (l'app s'ouvre alors simplement).
String? pushLocation(String? route) {
  if (route == null || route.trim().isEmpty) return null;
  var path = route.trim();
  if (path.contains('://')) {
    final uri = Uri.tryParse(path);
    if (uri == null || uri.scheme != 'eclesify') return null;
    path = uri.host == 'app' || uri.host.isEmpty ? uri.path : '/${uri.host}${uri.path}';
  }
  final uri = Uri.tryParse(path);
  if (uri == null) return null;
  final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (seg.isEmpty) return null;
  String? id() => seg.length == 2 && _safeId.hasMatch(seg[1]) ? Uri.encodeComponent(seg[1]) : null;
  switch (seg[0]) {
    case 'teachings' || 't':
      final i = id();
      return i == null ? null : '/t/$i';
    case 'series':
      final i = id();
      return i == null ? null : '/series/$i';
    case 'organizations' || 'org':
      final i = id();
      return i == null ? null : '/home/org/$i';
    case 'lives' || 'live':
      final i = id();
      return i == null ? null : '/live/$i';
    // eclesify://app/prayer/requests/<id> : le détail de ma demande de prière
    case 'prayer' when seg.length == 3 && seg[1] == 'requests':
      return _safeId.hasMatch(seg[2]) ? '/prayers/${Uri.encodeComponent(seg[2])}' : null;
    // eclesify://app/intercession/commitments[/<id>] : mes engagements ; …/profile : l'espace intercesseur
    // eclesify://app/intercessors/<id> : la page publique d'un intercesseur
    case 'intercessors':
      final i = id();
      return seg.length == 1 ? '/intercessors' : (i == null ? null : '/intercessors/$i');
    case 'intercession' when seg.length == 2 && seg[1] == 'wallet':
      return '/intercession/wallet';
    case 'intercession' when seg.length == 1 || (seg.length == 2 && seg[1] == 'profile'):
      return '/intercession';
    case 'intercession' when seg[1] == 'commitments' && (seg.length == 2 || (seg.length == 3 && _safeId.hasMatch(seg[2]))):
      return '/intercession/commitments';
    // eclesify://app/servants[/<adresse>] : l'annuaire ou la page d'un serviteur de Dieu
    // eclesify://app/servant : mon espace (profil validé) ou le suivi de ma demande
    case 'servants':
      final i = id();
      return seg.length == 1 ? '/servants' : (i == null ? null : '/servants/$i');
    case 'servant' when seg.length == 1:
      return '/servant';
    case 'prayer' || 'prayer-wall':
      return '/prayer-wall';
    case 'prayers':
      final i = id();
      return seg.length == 1 ? '/prayers' : (i == null ? null : '/prayers/$i');
    case 'home' when seg.length == 1:
      return '/home';
    case 'home' when seg.length == 3 && seg[1] == 'org' && _safeId.hasMatch(seg[2]):
      return '/home/org/${Uri.encodeComponent(seg[2])}';
  }
  return null;
}

const _payloadPrefix = 'push:';

/// Contenu d'une notification locale affichée pour un message push (route + campagne).
String pushPayload(String? route, String? campaignId) => '$_payloadPrefix${jsonEncode({'r': route, 'c': campaignId})}';

bool isPushPayload(String payload) => payload.startsWith(_payloadPrefix);

({String? route, String? campaignId}) parsePushPayload(String payload) {
  try {
    final m = jsonDecode(payload.substring(_payloadPrefix.length)) as Map;
    return (route: m['r'] as String?, campaignId: m['c'] as String?);
  } catch (_) {
    return (route: null, campaignId: null);
  }
}

final pushBackendProvider = Provider<PushBackend>((_) => FirebasePushBackend());

class PushController {
  PushController(this.ref);
  final Ref ref;

  static const promptedKey = 'eclesify.pushPrompted';
  static const registeredKey = 'eclesify.pushRegistered';

  PushBackend get _backend => ref.read(pushBackendProvider);

  /// Firebase est configuré et initialisé.
  bool available = false;
  bool _started = false;
  bool _prompting = false;
  String? _lastSig;
  final _opened = <String>{};
  final _subs = <StreamSubscription<Object?>>[];

  bool get enabled => ref.read(settingsProvider)['notifications'] ?? true;

  /// Initialise Firebase et écoute les messages ; sans configuration, ne fait rien de plus.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await _backend.ensureChannel();
    } catch (_) {}
    try {
      available = await _backend.init();
    } catch (_) {
      available = false;
    }
    if (!available) return;
    try {
      _subs.add(_backend.onTokenRefresh.listen((_) => sync()));
      _subs.add(_backend.onMessage.listen(onForeground));
      _subs.add(_backend.onOpened.listen(open));
      final initial = await _backend.initialMessage();
      if (initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => open(initial));
    } catch (_) {}
    await sync();
  }

  /// Les notifications sont-elles autorisées dans les réglages du téléphone ? null si le
  /// téléphone ne répond pas (état inconnu : ni rappel ni libellé « désactivées »).
  Future<bool?> permissionGranted() async {
    try {
      return await _backend.permissionGranted();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _granted() async {
    try {
      return await _backend.permissionGranted();
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic>? _registration() {
    final raw = ref.read(prefsProvider).getString(registeredKey);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteRemote(String token) async {
    try {
      await ref.read(apiProvider).delete<dynamic>('/me/devices/${Uri.encodeComponent(token)}');
    } catch (_) {}
  }

  /// Met l'enregistrement du jeton en accord avec l'état : connecté + réglage actif + autorisé.
  Future<void> sync() async {
    if (!available) return;
    try {
      final me = ref.read(meProvider);
      final reg = _registration();
      if (me == null || !enabled || !await _granted()) {
        // Réglage coupé (toujours connecté) : le jeton est retiré du compte
        if (me != null && reg != null && reg['userId'] == me.id) await unregister();
        return;
      }
      final token = await _backend.getToken();
      if (token == null || token.isEmpty) return;
      final locale = ref.read(appLanguageProvider);
      final version = await _backend.appVersion();
      final sig = '${me.id}|$token|$locale|$version';
      // Enregistré à chaque lancement (la date de dernière activité sert aux audiences) :
      // une seule fois par exécution tant que rien ne change
      if (_lastSig == sig) return;
      // Jeton d'un autre compte sur ce téléphone : retiré avant de réenregistrer
      if (reg != null && reg['userId'] != me.id) await unregister();
      await ref.read(apiProvider).post<dynamic>('/me/devices', {
        'token': token,
        'platform': _backend.platform,
        'locale': locale,
        'appVersion': version,
      });
      _lastSig = sig;
      await ref.read(prefsProvider).setString(registeredKey, jsonEncode({'userId': me.id, 'token': token}));
    } catch (_) {
      // Hors connexion : nouvel essai au prochain changement d'état ou lancement
    }
  }

  /// Retire ce téléphone du compte (déconnexion, réglage coupé). À appeler avant d'effacer la session.
  Future<void> unregister() async {
    final reg = _registration();
    if (reg == null) return;
    _lastSig = null;
    await ref.read(prefsProvider).remove(registeredKey);
    final token = reg['token'];
    if (token is String && token.isNotEmpty) await _deleteRemote(token);
  }

  /// Envoie le réglage « Notifications » au compte : PUT /me/push { enabled }.
  Future<void> pushPreference() async {
    if (ref.read(meProvider) == null) return;
    try {
      await ref.read(apiProvider).put<dynamic>('/me/push', {'enabled': enabled});
    } catch (_) {}
  }

  /// À la connexion : reprend la préférence du compte (réglage coupé sur un autre téléphone).
  Future<void> adoptAccountPreference() async {
    try {
      final res = await ref.read(apiProvider).get<Map<String, dynamic>>('/me/push');
      final remote = res['enabled'];
      if (remote is bool && remote != enabled) ref.read(settingsProvider.notifier).toggle('notifications');
    } catch (_) {}
  }

  /// Notification de publication (message, direct) : pas de suggestion de l'app dans les 24 h.
  void _notePublication(PushMessage m) {
    if (m.type == 'teaching' || m.type == 'live') notePublicationPush(ref.read(prefsProvider), DateTime.now());
  }

  /// Message reçu au premier plan : notification locale (canal « Annonces »).
  Future<void> onForeground(PushMessage m) async {
    _notePublication(m);
    if (!enabled || !m.hasContent) return;
    // Direct déjà annoncé par une notification locale (même direct) : pas de seconde notification
    if (m.type == 'live') {
      final loc = pushLocation(m.route);
      final id = loc != null && loc.startsWith('/live/') ? loc.substring(6) : null;
      if (id != null) {
        final alerts = ref.read(liveAlertsProvider);
        if (alerts.wasNotified(id)) return;
        // Le push passe en premier : l'annonce locale du même direct n'aura pas lieu
        alerts.markNotified(id);
      }
    }
    try {
      await _backend.showLocal(
        id: notificationIdFor('push:${m.campaignId ?? '${m.title}|${m.body}'}'),
        title: m.title ?? '',
        body: m.body ?? '',
        payload: pushPayload(m.route, m.campaignId),
      );
    } catch (_) {}
  }

  /// Notification touchée : ouverture comptée, puis navigation vers la destination.
  void open(PushMessage m) {
    _notePublication(m);
    _openRoute(m.route, m.campaignId);
  }

  /// Notification locale (premier plan) touchée.
  void openPayload(String payload) {
    final p = parsePushPayload(payload);
    _openRoute(p.route, p.campaignId);
  }

  void _openRoute(String? route, String? campaignId) {
    if (campaignId != null && _safeId.hasMatch(campaignId) && _opened.add(campaignId)) {
      ref.read(apiProvider).post<dynamic>('/push/opened', {'campaignId': campaignId}).then((_) {}, onError: (Object _) {});
    }
    final location = pushLocation(route);
    if (location == null) return;
    final router = ref.read(routerProvider);
    if (location == '/home') {
      router.go(location);
    } else {
      router.push(location);
    }
  }

  /// Demande l'autorisation du téléphone.
  Future<bool> _requestOs() async {
    await ref.read(prefsProvider).setBool(LiveAlerts.askedKey, true);
    try {
      final ok = available ? await _backend.requestPermission() : await ref.read(liveAlertsProvider).requestPermission(explicit: true);
      if (ok) await sync();
      await ref.read(pushPermissionProvider.notifier).refresh();
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Au bon moment (après connexion ou après avoir suivi une église) : écran d'explication
  /// Eclesify, puis demande du téléphone. Une seule fois ; un refus est respecté.
  Future<void> suggestPermission({Duration delay = const Duration(milliseconds: 800)}) async {
    final prefs = ref.read(prefsProvider);
    if (_prompting || !enabled || (prefs.getBool(promptedKey) ?? false)) return;
    _prompting = true;
    try {
      await Future<void>.delayed(delay);
      if (await _granted()) {
        await sync();
        return;
      }
      await prefs.setBool(promptedKey, true);
      final context = rootNavigatorKey.currentContext;
      if (context == null || !context.mounted) {
        await prefs.setBool(promptedKey, false);
        return;
      }
      if (await showPushPrimingSheet(context) == true) await _requestOs();
    } finally {
      _prompting = false;
    }
  }

  /// Réglage « Notifications » activé à la main, ou « Activer » de l'accueil : demande
  /// l'autorisation du téléphone ; si elle a déjà été refusée (le système ne redemande plus),
  /// ouvre les réglages de notifications du téléphone. Renvoie true si elles sont autorisées.
  Future<bool> enableFromSettings() async {
    final prefs = ref.read(prefsProvider);
    await prefs.setBool(promptedKey, true);
    if (await _granted()) {
      await sync();
      await ref.read(pushPermissionProvider.notifier).refresh();
      return true;
    }
    final askedBefore = prefs.getBool(LiveAlerts.askedKey) ?? false;
    if (askedBefore) {
      // Refusée auparavant : seul le téléphone peut la rétablir (l'état est relu au retour dans l'app)
      if (!await _backend.openSettings()) showBanner(null, AppLanguage.l10n.pushDeniedHint);
      return false;
    }
    final ok = await _requestOs();
    if (!ok) showBanner(null, AppLanguage.l10n.pushDeniedHint);
    return ok;
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
  }
}

final pushProvider = Provider<PushController>((ref) {
  final c = PushController(ref);
  ref.onDispose(c.dispose);
  return c;
});

/// Garde l'enregistrement du jeton à jour (compte, réglage, langue) et propose l'autorisation
/// après une connexion ; à observer depuis l'app.
final pushSyncProvider = Provider<void>((ref) {
  final c = ref.read(pushProvider);
  ref.listen(authProvider, (prev, next) {
    if (prev?.value?.id != next.value?.id) {
      c.sync();
      if (next.value != null && prev is AsyncData && prev?.value == null) c.adoptAccountPreference();
    }
    // Connexion à l'instant (et non session restaurée au lancement) : bon moment pour demander
    if (prev is AsyncData && prev?.value == null && next.value != null) c.suggestPermission();
  });
  ref.listen(settingsProvider.select((s) => s['notifications']), (_, _) {
    c.pushPreference();
    c.sync();
  });
  ref.listen(appLanguageProvider, (_, _) => c.sync());
});

/// Autorisation des notifications dans les réglages du téléphone : null tant qu'elle n'est pas
/// connue, puis true (autorisées) ou false. Relue au retour dans l'app (réglages du téléphone).
class PushPermissionNotifier extends Notifier<bool?> with WidgetsBindingObserver {
  @override
  bool? build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    Future.microtask(refresh);
    return null;
  }

  Future<void> refresh() async {
    final granted = await ref.read(pushProvider).permissionGranted();
    if (ref.mounted) state = granted;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
      ref.read(pushProvider).sync();
    }
  }
}

final pushPermissionProvider = NotifierProvider<PushPermissionNotifier, bool?>(PushPermissionNotifier.new);
