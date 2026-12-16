import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/push/push_backend.dart';
import 'package:eclesify/core/push/push_reminder.dart';
import 'package:eclesify/core/push/push_service.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'push_test.dart' show FakePush;

Future<({ProviderContainer c, FakePush push, SharedPreferences prefs})> make({
  bool granted = false,
  Map<String, Object> initial = const {},
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final push = FakePush()..granted = granted;
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    pushBackendProvider.overrideWithValue(push),
  ]);
  addTearDown(c.dispose);
  return (c: c, push: push, prefs: prefs);
}

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('rythme de 3 jours', () {
    final now = DateTime(2026, 12, 16, 10);
    int ago(Duration d) => now.subtract(d).millisecondsSinceEpoch;

    test('jamais montré : visible ; moins de 3 jours : masqué ; 3 jours ou plus : visible', () {
      expect(shouldShowPushReminder(now: now, lastMs: null, granted: false), isTrue);
      expect(shouldShowPushReminder(now: now, lastMs: ago(const Duration(days: 2, hours: 23)), granted: false), isFalse);
      expect(shouldShowPushReminder(now: now, lastMs: ago(const Duration(days: 3)), granted: false), isTrue);
      expect(shouldShowPushReminder(now: now, lastMs: ago(const Duration(days: 10)), granted: false), isTrue);
    });

    test('jamais si autorisées (ou état inconnu)', () {
      expect(shouldShowPushReminder(now: now, lastMs: null, granted: true), isFalse);
      expect(shouldShowPushReminder(now: now, lastMs: null, granted: null), isFalse);
    });
  });

  test('non autorisées : la carte s’affiche une fois et la date est notée ; « Plus tard » la masque', () async {
    final t = await make();
    expect(t.c.read(pushReminderProvider), isFalse);
    await settle();
    expect(t.c.read(pushReminderProvider), isTrue);
    expect(t.prefs.getInt(pushReminderKey), isNotNull);
    t.c.read(pushReminderProvider.notifier).later();
    expect(t.c.read(pushReminderProvider), isFalse);
  });

  test('relancée trop tôt : rien ; après 3 jours : revient', () async {
    final recent = DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
    final soon = await make(initial: {pushReminderKey: recent});
    soon.c.read(pushReminderProvider);
    await settle();
    expect(soon.c.read(pushReminderProvider), isFalse);

    final old = DateTime.now().subtract(const Duration(days: 4)).millisecondsSinceEpoch;
    final due = await make(initial: {pushReminderKey: old});
    due.c.read(pushReminderProvider);
    await settle();
    expect(due.c.read(pushReminderProvider), isTrue);
  });

  test('déjà autorisées : jamais de carte ; réglage coupé dans l’app : pas de carte', () async {
    final granted = await make(granted: true);
    granted.c.read(pushReminderProvider);
    await settle();
    expect(granted.c.read(pushReminderProvider), isFalse);
    expect(granted.prefs.getInt(pushReminderKey), isNull);

    final off = await make();
    off.c.read(settingsProvider.notifier).toggle('notifications');
    off.c.read(pushReminderProvider);
    await settle();
    expect(off.c.read(pushReminderProvider), isFalse);
  });

  test('« Activer » : demande du téléphone ; refus déjà donné : ouvre les réglages du téléphone', () async {
    final first = await make();
    first.c.read(pushReminderProvider);
    await settle();
    await first.c.read(pushReminderProvider.notifier).enable();
    expect(first.c.read(pushReminderProvider), isFalse);
    expect(first.push.settingsOpened, 0);

    final denied = await make(initial: {LiveAlerts.askedKey: true});
    await denied.c.read(pushProvider).enableFromSettings();
    expect(denied.push.settingsOpened, 1);
  });

  test('push « live » au premier plan : pas de seconde notification pour un direct déjà annoncé', () async {
    final t = await make();
    const msg = PushMessage(title: 'En direct', body: 'Culte', data: {'type': 'live', 'route': 'eclesify://app/live/l1'});
    t.c.read(liveAlertsProvider).markNotified('l1'); // annoncé par la notification locale
    await t.c.read(pushProvider).onForeground(msg);
    expect(t.push.shown, isEmpty);
    // autre direct : affiché, puis la notification locale du même direct n'aura plus lieu
    await t.c.read(pushProvider).onForeground(const PushMessage(title: 'En direct', body: 'Prière', data: {'type': 'live', 'route': 'eclesify://app/live/l2'}));
    expect(t.push.shown, hasLength(1));
    expect(t.c.read(liveAlertsProvider).wasNotified('l2'), isTrue);
    // un enseignement n'est jamais dédoublonné
    await t.c.read(pushProvider).onForeground(const PushMessage(title: 'Nouveau', body: 'Message', data: {'type': 'teaching', 'route': 'eclesify://app/t/t1'}));
    expect(t.push.shown, hasLength(2));
  });
}
