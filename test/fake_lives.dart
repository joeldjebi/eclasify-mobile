import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/lives/live_models.dart';
import 'package:eclesify/core/lives/live_sync.dart';
import 'package:eclesify/core/lives/lives_state.dart';

/// Direct au format de l'API (contrat LivePublic).
Map<String, dynamic> liveJson(
  String id, {
  String platform = 'YOUTUBE',
  String status = 'LIVE',
  String orgId = 'org-1',
  String orgName = 'Ministère International de la Parole de Vie et de la Restauration',
  String? sigle = 'MIPVR',
  Map<String, dynamic>? branch,
  DateTime? scheduledAt,
  String title = 'Culte d’adoration et de louange du dimanche : la grâce qui transforme nos vies',
}) => {
  'id': id,
  'platform': platform,
  'url': switch (platform) {
    'YOUTUBE' => 'https://www.youtube.com/watch?v=abcdefghijk',
    'FACEBOOK' => 'https://www.facebook.com/mipvr/videos/123456',
    _ => 'https://www.tiktok.com/@mipvr/live',
  },
  'embedUrl': switch (platform) {
    'YOUTUBE' => 'https://www.youtube.com/embed/abcdefghijk',
    'FACEBOOK' => 'https://www.facebook.com/plugins/video.php?href=https%3A%2F%2Fwww.facebook.com%2Fmipvr%2Fvideos%2F123456',
    _ => null,
  },
  'title': title,
  'description': 'Rejoignez-nous pour un temps de prière, de louange et de méditation de la Parole.',
  'status': status,
  'scheduledAt': scheduledAt?.toUtc().toIso8601String(),
  'startedAt': status == 'LIVE' ? DateTime.now().toUtc().subtract(const Duration(minutes: 12)).toIso8601String() : null,
  'endedAt': null,
  'org': {'id': orgId, 'name': orgName, 'sigle': sigle, 'logoUrl': null},
  'branch': branch,
};

LivePublic live(
  String id, {
  String platform = 'YOUTUBE',
  String status = 'LIVE',
  String orgId = 'org-1',
  DateTime? scheduledAt,
  Map<String, dynamic>? branch,
}) => LivePublic.fromJson(liveJson(id, platform: platform, status: status, orgId: orgId, scheduledAt: scheduledAt, branch: branch));

/// Système de notifications factice : garde ce qui est montré, programmé, annulé.
class FakeNotifications implements LiveNotificationsBackend {
  final shown = <({int id, String title, String body, String payload})>[];
  final scheduled = <int, DateTime>{};
  final scheduleCalls = <int>[];
  final cancelled = <int>[];
  int permissionRequests = 0;
  bool grant = true;

  @override
  Future<void> init(void Function(String location) onOpen) async {}

  @override
  Future<String?> launchLocation() async => null;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return grant;
  }

  @override
  Future<void> show({required int id, required String title, required String body, required String payload, bool prayer = false}) async =>
      shown.add((id: id, title: title, body: body, payload: payload));

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String payload,
    bool companion = false,
  }) async {
    scheduleCalls.add(id);
    scheduled[id] = at;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }
}

/// API des directs factice (GET /lives, GET /lives/:id).
class FakeLivesRepository extends LivesRepository {
  FakeLivesRepository([List<LivePublic>? initial]) : lives = [...?initial], super(ApiClient(TokenStore()));
  List<LivePublic> lives;
  int calls = 0;
  bool offline = false;

  @override
  Future<List<LivePublic>> current() async {
    calls++;
    if (offline) throw ApiException('Pas de connexion');
    return lives;
  }

  @override
  Future<LivePublic> byId(String id) async {
    if (offline) throw ApiException('Pas de connexion');
    return lives.firstWhere((l) => l.id == id, orElse: () => throw ApiException('Introuvable', 404));
  }
}

/// Faux Socket.IO : l'événement « reçu » est poussé par le test.
class FakeSocket implements RealtimeConnection {
  FakeSocket(this.token, this.listener);
  final String? token;
  final RealtimeListener listener;
  bool connected = false;
  bool disposed = false;

  @override
  void connect() {
    connected = true;
    listener('connect', null);
  }

  @override
  void disconnect() {
    if (connected) listener('disconnect', 'io client disconnect');
    connected = false;
  }

  @override
  void dispose() => disposed = true;

  void emit(String event, Object? data) => listener(event, data);
}

/// Fabrique de faux sockets (garde chacun pour les vérifications).
class FakeSockets {
  final all = <FakeSocket>[];
  FakeSocket get last => all.last;

  RealtimeConnection call({String? token, required RealtimeListener listener}) {
    final s = FakeSocket(token, listener);
    all.add(s);
    return s;
  }
}
