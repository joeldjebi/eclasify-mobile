import 'package:eclesify/core/api/catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Graine d'ordre aléatoire : nouvelle à chaque ouverture (démarrage, retour après 30 min), stable
// pendant une même visite.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late ProviderContainer container;

  setUp(() {
    now = DateTime(2026, 12, 15, 9);
    container = ProviderContainer(overrides: [catalogSeedClockProvider.overrideWithValue(() => now)]);
    addTearDown(container.dispose);
  });

  String seed() => container.read(catalogSeedProvider);
  void leave(Duration d) {
    final n = container.read(catalogSeedProvider.notifier);
    n.onLifecycle(AppLifecycleState.paused);
    now = now.add(d);
    n.onLifecycle(AppLifecycleState.resumed);
  }

  test('format accepté par l’API (1 à 64 lettres, chiffres, - et _)', () {
    expect(seed(), matches(RegExp(r'^[a-z0-9]{12}$')));
  });

  test('deux ouvertures (démarrages à froid) tirent deux graines différentes', () {
    final other = ProviderContainer();
    addTearDown(other.dispose);
    expect(other.read(catalogSeedProvider), isNot(seed()));
  });

  test('reste la même pendant la visite, y compris après une courte pause', () {
    final first = seed();
    leave(const Duration(minutes: 10));
    leave(const Duration(minutes: 30)); // pile 30 min : pas encore une nouvelle visite
    expect(seed(), first);
    container.read(catalogSeedProvider.notifier).onLifecycle(AppLifecycleState.inactive);
    expect(seed(), first);
  });

  test('change au retour après plus de 30 minutes en arrière-plan', () {
    final first = seed();
    leave(const Duration(minutes: 31));
    expect(seed(), isNot(first));
  });

  test('tirer pour actualiser change la graine', () {
    final first = seed();
    container.read(catalogSeedProvider.notifier).reshuffle();
    expect(seed(), isNot(first));
  });

  test('sous-graine : propre à chaque liste et dans les 64 caractères', () {
    expect(subSeed('abc', 'eglises'), 'abc-eglises');
    expect(subSeed('abc', 'a'), isNot(subSeed('abc', 'b')));
    expect(subSeed('a' * 60, 'need-${'x' * 30}').length, 64);
    expect(subSeed('abc', 'thème é!'), 'abc-thme');
  });

  test('« À la une » : ordre conservé (décalage circulaire), premier élément variable', () {
    const l = ['a', 'b', 'c', 'd', 'e'];
    final r = rotateBySeed(l, 'g1');
    expect(rotateBySeed(l, 'g1'), r);
    expect([...r, ...r].join(), contains(l.join()));
    expect({for (var i = 0; i < 40; i++) rotateBySeed(l, 'g$i').first}.length, greaterThan(1));
    expect(rotateBySeed(['a'], 'x'), ['a']);
  });

  test('mélange stable d’une liste courte', () {
    final l = [for (var i = 0; i < 20; i++) 's$i'];
    final a = shuffleBySeed(l, 'v1', (s) => s);
    expect(shuffleBySeed(l.reversed.toList(), 'v1', (s) => s), a);
    expect(shuffleBySeed(l, 'v2', (s) => s), isNot(a));
    expect(a.toSet(), l.toSet());
  });
}
