import 'dart:async';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/push/push_backend.dart';
import 'package:eclesify/core/push/push_service.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePush implements PushBackend {
  bool ready = true;
  bool granted = true;
  String? token = 'tok-1';
  final refresh = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final shown = <String>[];

  @override
  Future<bool> init() async => ready;
  @override
  String get platform => 'android';
  @override
  Future<String> appVersion() async => '1.2.3';
  @override
  Future<String?> getToken() async => token;
  @override
  Stream<String> get onTokenRefresh => refresh.stream;
  @override
  Stream<PushMessage> get onMessage => foreground.stream;
  @override
  Stream<PushMessage> get onOpened => const Stream.empty();
  @override
  Future<PushMessage?> initialMessage() async => null;
  @override
  Future<bool> permissionGranted() async => granted;
  @override
  Future<bool> requestPermission() async => granted;
  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }

  int settingsOpened = 0;
  @override
  Future<void> ensureChannel() async {}
  @override
  Future<void> showLocal({required int id, required String title, required String body, required String payload}) async =>
      shown.add('$title|$body|$payload');
}

class FakeApi extends ApiClient {
  FakeApi() : super(TokenStore());
  final calls = <String>[];
  final bodies = <Object?>[];
  @override
  Future<T> post<T>(String path, [Object? body]) async {
    calls.add('POST $path');
    bodies.add(body);
    return null as T;
  }

  @override
  Future<T> delete<T>(String path, [Object? body]) async {
    calls.add('DELETE $path');
    return null as T;
  }
}

Future<({ProviderContainer c, FakePush push, FakeApi api})> setup({Me? me}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final push = FakePush();
  final api = FakeApi();
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    pushBackendProvider.overrideWithValue(push),
    apiProvider.overrideWithValue(api),
    meProvider.overrideWithValue(me),
  ]);
  addTearDown(c.dispose);
  return (c: c, push: push, api: api);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('route du message vers la navigation de l’app', () {
    expect(pushLocation('/teachings/abc'), '/t/abc');
    expect(pushLocation('/series/s1'), '/series/s1');
    expect(pushLocation('/organizations/o1'), '/home/org/o1');
    expect(pushLocation('/lives/l1'), '/live/l1');
    expect(pushLocation('/prayer'), '/prayer-wall');
    expect(pushLocation('eclesify://app/home/org/mipvr'), '/home/org/mipvr');
    expect(pushLocation('eclesify://app/prayers'), '/prayers');
    expect(pushLocation('eclesify://app/home'), '/home');
    expect(pushLocation('eclesify://app/live/l1'), '/live/l1');
    expect(pushLocation('eclesify://teachings/t9'), '/t/t9');
    // Intercesseurs
    expect(pushLocation('eclesify://app/prayer/requests/r1'), '/prayers/r1');
    expect(pushLocation('/prayer/requests/r1'), '/prayers/r1');
    expect(pushLocation('eclesify://app/prayer/requests/../x'), '/prayer-wall'); // normalisé en /prayer/x
    expect(pushLocation('eclesify://app/prayer/requests/a b'), isNull);
    expect(pushLocation('eclesify://app/intercession/commitments'), '/intercession/commitments');
    expect(pushLocation('eclesify://app/intercession/commitments/c9'), '/intercession/commitments');
    expect(pushLocation('eclesify://app/intercession/profile'), '/intercession');
    expect(pushLocation('eclesify://app/intercession'), '/intercession');
    expect(pushLocation('eclesify://app/intercession/inconnu'), isNull);
    expect(pushLocation('eclesify://app/intercession/commitments/../x'), isNull);
    expect(pushLocation('eclesify://app/prayer-wall'), '/prayer-wall');
    expect(pushLocation('eclesify://app/intercession/wallet'), '/intercession/wallet');
    expect(pushLocation('eclesify://app/intercession/wallet/x'), isNull);
    expect(pushLocation('eclesify://app/intercessors/ic1'), '/intercessors/ic1');
    expect(pushLocation('eclesify://app/intercessors'), '/intercessors');
    expect(pushLocation('eclesify://app/intercessors/a b'), isNull);
    expect(pushLocation('https://evil.example/x'), isNull);
    expect(pushLocation('/teachings/../../x'), isNull);
    expect(pushLocation('/inconnu'), isNull);
    expect(pushLocation(null), isNull);
  });

  test('contenu d’une notification locale', () {
    final p = parsePushPayload(pushPayload('/lives/l1', 'c1'));
    expect((p.route, p.campaignId), ('/lives/l1', 'c1'));
    expect(isPushPayload(pushPayload(null, null)), isTrue);
  });

  test('jeton enregistré après connexion, retiré à la déconnexion', () async {
    final t = await setup(me: Me(id: 'u1'));
    final push = t.c.read(pushProvider);
    await push.start();
    expect(t.api.calls, ['POST /me/devices']);
    expect(t.api.bodies.single, {'token': 'tok-1', 'platform': 'android', 'locale': 'fr', 'appVersion': '1.2.3'});
    await push.sync(); // identique dans la même exécution : pas de nouvel envoi
    expect(t.api.calls.length, 1);
    await push.unregister();
    expect(t.api.calls.last, 'DELETE /me/devices/tok-1');
  });

  test('sans Firebase, sans compte ou sans autorisation : rien n’est envoyé', () async {
    final off = await setup(me: Me(id: 'u1'));
    off.push.ready = false;
    await off.c.read(pushProvider).start();
    final anon = await setup();
    await anon.c.read(pushProvider).start();
    final denied = await setup(me: Me(id: 'u1'));
    denied.push.granted = false;
    await denied.c.read(pushProvider).start();
    for (final t in [off, anon, denied]) {
      expect(t.api.calls, isEmpty);
    }
  });

  test('message au premier plan : notification locale ; ouverture comptée une fois', () async {
    final t = await setup(me: Me(id: 'u1'));
    final push = t.c.read(pushProvider);
    await push.onForeground(const PushMessage(title: 'Culte', body: 'Ce soir', data: {'route': '/lives/l1', 'campaignId': 'c1'}));
    expect(t.push.shown.single, startsWith('Culte|Ce soir|push:'));
    // campagne sans route : seulement l’appel « opened », une seule fois
    push.open(const PushMessage(data: {'campaignId': 'c1'}));
    push.open(const PushMessage(data: {'campaignId': 'c1'}));
    await Future<void>.delayed(Duration.zero);
    expect(t.api.calls, ['POST /push/opened']);
  });
}
