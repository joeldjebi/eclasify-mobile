import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/player/sleep_timer.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Teaching episode(String id, {int? n}) => Teaching(
      id: id,
      title: 'Épisode $id',
      bibleReferences: const [],
      episodeNumber: n,
      preacher: Person(id: 'p', firstName: 'Jean', lastName: 'Kouassi'),
      branchId: 'b',
      branchName: 'Cocody',
      org: OrgSummary(id: 'o', name: 'Ministère de la Grâce', slug: 'grace'),
    );

Future<ProviderContainer> containerWith(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(p)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('vitesse', () {
    test('bornée de 0,5× à 2×, arrondie au 0,05', () {
      expect(PlaybackSpeed.clamp(0.2), 0.5);
      expect(PlaybackSpeed.clamp(3), 2.0);
      expect(PlaybackSpeed.clamp(1.2000000000000002), 1.2);
      expect(PlaybackSpeed.clamp(1.26), 1.25);
    });

    test('pas de 0,1 avec − / +', () {
      expect(PlaybackSpeed.stepFrom(1.0, 1), 1.1);
      expect(PlaybackSpeed.stepFrom(1.0, -1), 0.9);
      expect(PlaybackSpeed.stepFrom(1.25, 1), 1.3);
      expect(PlaybackSpeed.stepFrom(1.25, -1), 1.2);
      expect(PlaybackSpeed.stepFrom(2.0, 1), 2.0);
      expect(PlaybackSpeed.stepFrom(0.5, -1), 0.5);
      // Pas d'erreur d'arrondi en enchaînant les pas
      var s = 0.5;
      for (var i = 0; i < 15; i++) {
        s = PlaybackSpeed.stepFrom(s, 1);
      }
      expect(s, 2.0);
    });

    test('libellés à la française', () {
      expect(PlaybackSpeed.label(1), '1×');
      expect(PlaybackSpeed.label(1.25), '1,25×');
      expect(PlaybackSpeed.label(0.5), '0,5×');
      expect(PlaybackSpeed.label(1.7000000000000002), '1,7×');
    });
  });

  group('réglages mémorisés', () {
    test('valeurs par défaut', () async {
      final c = await containerWith({});
      final o = c.read(playbackOptionsProvider);
      expect(o.speed, 1.0);
      expect(o.skipBack, 15);
      expect(o.skipForward, 15);
      expect(o.autoplayNext, isTrue);
      expect(o.repeatOne, isFalse);
    });

    test('vitesse, sauts et options persistés', () async {
      final c = await containerWith({});
      final n = c.read(playbackOptionsProvider.notifier);
      n.setSpeed(1.35);
      n.setSkipBack(10);
      n.setSkipForward(30);
      n.setRepeatOne(true);
      n.setAutoplayNext(false);
      // Relecture depuis les préférences, comme au prochain lancement
      final prefs = await SharedPreferences.getInstance();
      final c2 = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c2.dispose);
      final o = c2.read(playbackOptionsProvider);
      expect(o.speed, 1.35);
      expect(o.skipBack, 10);
      expect(o.skipForward, 30);
      expect(o.repeatOne, isTrue);
      expect(o.autoplayNext, isFalse);
    });

    test('valeurs invalides ignorées', () async {
      final c = await containerWith({'eclesify.playback': '{"speed": 9, "skipBack": 7, "skipForward": 30}'});
      final o = c.read(playbackOptionsProvider);
      expect(o.speed, 2.0);
      expect(o.skipBack, 15);
      expect(o.skipForward, 30);
      final broken = await containerWith({'eclesify.playback': 'pas du json'});
      expect(broken.read(playbackOptionsProvider).speed, 1.0);
    });
  });

  group('sauts', () {
    test('bornés entre 0 et la durée', () {
      const d = Duration(minutes: 10);
      expect(skipTarget(const Duration(seconds: 5), const Duration(seconds: -15), d), Duration.zero);
      expect(skipTarget(const Duration(minutes: 9, seconds: 50), const Duration(seconds: 30), d), d);
      expect(skipTarget(const Duration(minutes: 2), const Duration(seconds: 30), d), const Duration(minutes: 2, seconds: 30));
      // Durée encore inconnue : pas de borne haute
      expect(skipTarget(const Duration(seconds: 10), const Duration(seconds: 30), Duration.zero), const Duration(seconds: 40));
    });
  });

  group('file d’attente', () {
    final series = [episode('a', n: 1), episode('b', n: 2), episode('c', n: 3)];

    test('épisode suivant et précédent', () {
      expect(neighborInSeries(series, 'a', 1)?.id, 'b');
      expect(neighborInSeries(series, 'b', -1)?.id, 'a');
      expect(neighborInSeries(series, 'c', 1), isNull);
      expect(neighborInSeries(series, 'a', -1), isNull);
      expect(neighborInSeries(series, 'inconnu', 1), isNull);
    });
  });

  group('minuteur de sommeil', () {
    final now = DateTime(2026, 12, 13, 22);

    test('temps restant d’un minuteur en minutes', () {
      final s = SleepTimerState(endsAt: now.add(const Duration(minutes: 15)));
      expect(sleepRemaining(s, now), const Duration(minutes: 15));
      expect(sleepRemaining(s, now.add(const Duration(minutes: 20))), Duration.zero);
    });

    test('fin de l’épisode : reste de l’épisode, selon la vitesse', () {
      const s = SleepTimerState(endOfEpisode: true);
      expect(
        sleepRemaining(s, now, position: const Duration(minutes: 30), duration: const Duration(minutes: 40)),
        const Duration(minutes: 10),
      );
      expect(
        sleepRemaining(s, now, position: const Duration(minutes: 30), duration: const Duration(minutes: 40), speed: 2),
        const Duration(minutes: 5),
      );
      expect(sleepRemaining(s, now), isNull); // durée inconnue
      expect(sleepRemaining(const SleepTimerState(), now), isNull);
    });

    test('déclenchement, fin d’épisode et annulation', () async {
      var fired = 0;
      final c = ProviderContainer(overrides: [sleepActionProvider.overrideWithValue(() => fired++)]);
      addTearDown(c.dispose);
      final timer = c.read(sleepTimerProvider.notifier);

      timer.setDuration(const Duration(milliseconds: 20));
      expect(c.read(sleepTimerProvider).active, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fired, 1);
      expect(c.read(sleepTimerProvider).active, isFalse);

      timer.setEndOfEpisode();
      expect(c.read(sleepTimerProvider).endOfEpisode, isTrue);
      expect(timer.consumeEpisodeEnd(), isTrue); // le lecteur ne doit rien enchaîner
      expect(c.read(sleepTimerProvider).active, isFalse);
      expect(timer.consumeEpisodeEnd(), isFalse);

      timer.setDuration(const Duration(milliseconds: 20));
      timer.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fired, 1);
    });
  });

  test('lien de partage', () {
    final t = episode('abc');
    expect(shareLinkFor('abc'), 'eclesify://app/t/abc');
    expect(shareTextFor(t), '« Épisode abc » — Jean Kouassi · Ministère de la Grâce\neclesify://app/t/abc');
  });
}
