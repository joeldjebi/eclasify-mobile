import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../api/api_client.dart';
import '../auth/auth_controller.dart';
import '../config.dart';
import '../prayer/prayer_alerts.dart';
import 'live_alerts.dart';
import 'live_models.dart';
import 'lives_state.dart';

/// Reçoit les messages du temps réel : les événements de l'API, plus `connect` et `disconnect`.
typedef RealtimeListener = void Function(String event, Object? data);

/// Connexion temps réel (Socket.IO en vrai, fausse connexion dans les tests).
abstract class RealtimeConnection {
  void connect();
  void disconnect();
  void dispose();
}

/// Crée une connexion pour un jeton d'accès (facultatif).
typedef RealtimeConnector = RealtimeConnection Function({String? token, required RealtimeListener listener});

/// Adresse du temps réel : même hôte que l'API, sans `/api/v1`, espace « /realtime ».
String realtimeUrl([String? api]) {
  final base = (api ?? apiBaseUrl).replaceFirst(RegExp(r'/api/v\d+/?$'), '');
  return '${base.endsWith('/') ? base.substring(0, base.length - 1) : base}/realtime';
}

/// Événements de l'API écoutés.
const liveEvents = ['live.scheduled', 'live.started', 'live.updated', 'live.ended'];

/// Socket.IO (WebSocket seul) avec reconnexion automatique : attente croissante de 1 s à 30 s
/// (aléa ± 50 %) entre deux essais, sans limite tant que l'app est au premier plan.
class SocketIoConnection implements RealtimeConnection {
  SocketIoConnection({String? token, required RealtimeListener listener}) {
    final options = io.OptionBuilder()
        .setTransports(['websocket'])
        .setPath('/socket.io')
        .disableAutoConnect()
        .enableForceNew()
        .enableReconnection()
        .setReconnectionDelay(1000)
        .setReconnectionDelayMax(30000)
        .setRandomizationFactor(0.5)
        .setAuth({'token': ?token})
        .build();
    _socket = io.io(realtimeUrl(), options);
    _socket.onConnect((_) => listener('connect', null));
    _socket.onDisconnect((reason) => listener('disconnect', reason));
    for (final e in [...liveEvents, ...prayerEvents]) {
      _socket.on(e, (data) => listener(e, data));
    }
  }

  late final io.Socket _socket;

  @override
  void connect() => _socket.connect();

  @override
  void disconnect() => _socket.disconnect();

  @override
  void dispose() => _socket.dispose();
}

final realtimeConnectorProvider = Provider<RealtimeConnector>(
  (_) =>
      ({String? token, required RealtimeListener listener}) => SocketIoConnection(token: token, listener: listener),
);

/// Jeton d'accès transmis au temps réel (facultatif : le temps réel est public).
final realtimeTokenProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    try {
      return await ref.read(tokenStoreProvider).access;
    } catch (_) {
      return null;
    }
  },
);

/// Garde les directs à jour : connexion temps réel quand l'app est au premier plan, coupée après
/// [backgroundGrace] en arrière-plan ; au retour au premier plan (et à chaque reconnexion), la
/// liste est rechargée (GET /lives) pour rattraper ce qui a été manqué.
class LiveSync with WidgetsBindingObserver {
  LiveSync(this.ref, {this.backgroundGrace = const Duration(minutes: 2)});
  final Ref ref;

  /// Délai en arrière-plan avant de couper la connexion (Android la garde jusque-là ; iOS
  /// suspend l'app bien avant, la connexion est alors coupée par le système).
  final Duration backgroundGrace;

  RealtimeConnection? _connection;
  Timer? _backgroundTimer;
  Future<void>? _refreshing;
  bool _started = false;
  bool _disposed = false;

  /// Connexion ouverte (ou en cours de reconnexion).
  bool get active => _connection != null;

  void start({bool foreground = true}) {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    if (foreground) _open();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => onLifecycle(state);

  void onLifecycle(AppLifecycleState state) {
    if (_disposed) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _backgroundTimer?.cancel();
        _backgroundTimer = null;
        if (_connection == null) {
          _open(); // la reconnexion déclenche le rattrapage
        } else {
          refresh();
        }
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _backgroundTimer ??= Timer(backgroundGrace, _close);
      case AppLifecycleState.detached:
        _close();
      case AppLifecycleState.inactive:
        break;
    }
  }

  Future<void> _open() async {
    _close();
    final token = await ref.read(realtimeTokenProvider)();
    if (_disposed || _connection != null) return;
    final connection = ref.read(realtimeConnectorProvider)(token: token, listener: _onMessage);
    _connection = connection;
    connection.connect();
    // Liste à jour sans attendre la connexion (réseau lent, temps réel indisponible)
    refresh();
  }

  void _close() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    _connection?.disconnect();
    _connection?.dispose();
    _connection = null;
  }

  /// Nouvelle session (connexion, déconnexion) : la connexion est rouverte avec le bon jeton.
  void reconnect() {
    if (_connection != null) _open();
  }

  /// Recharge les directs en cours et à venir (un seul chargement à la fois).
  Future<void> refresh() => _refreshing ??= () async {
    try {
      final lives = await ref.read(livesRepositoryProvider).current();
      if (_disposed) return;
      ref.read(livesProvider.notifier).replaceAll(lives);
      await ref.read(liveAlertsProvider).syncReminders();
    } catch (_) {
      // Hors connexion ou API indisponible : la liste actuelle est gardée
    } finally {
      _refreshing = null;
    }
  }();

  void _onMessage(String event, Object? data) {
    if (_disposed) return;
    final lives = ref.read(livesProvider.notifier);
    final alerts = ref.read(liveAlertsProvider);
    switch (event) {
      case 'connect':
        refresh();
        ref.read(prayerAlertsProvider).onReconnect();
      case 'prayer.request.prayed' || 'prayer.wall.prayed':
        ref.read(prayerAlertsProvider).onEvent(event, data);
      case 'live.scheduled' || 'live.started' || 'live.updated':
        final live = LivePublic.tryParse(data is Map ? Map<String, dynamic>.from(data) : data);
        if (live == null) return;
        final wasLive = ref.read(livesProvider).byId[live.id]?.isLive ?? false;
        lives.upsert(live);
        if (live.isLive && (event == 'live.started' || !wasLive)) alerts.onStarted(live);
        alerts.syncReminders();
      case 'live.ended':
        final ended = LiveEnded.tryParse(data);
        if (ended == null) return;
        lives.remove(ended.id);
        alerts.syncReminders();
    }
  }

  void dispose() {
    _disposed = true;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _close();
  }
}

/// Temps réel des directs, actif pendant toute la vie de l'app (surveillé dans main.dart).
final liveSyncProvider = Provider<LiveSync>((ref) {
  final sync = LiveSync(ref);
  ref.onDispose(sync.dispose);
  ref.listen(meProvider.select((m) => m?.id), (prev, next) {
    if (prev != next) sync.reconnect();
  });
  sync.start(foreground: WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused);
  return sync;
});
