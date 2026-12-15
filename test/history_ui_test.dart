import 'package:eclesify/core/i18n/i18n.dart';
import 'package:flutter/cupertino.dart';
import 'dart:convert';

import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/common/history_widgets.dart';
import 'package:eclesify/features/library/library_screen.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// « Récents » (Bibliothèque) et « Reprendre la lecture » (Accueil) : rendu sans débordement
/// à la plus grande taille de texte permise, sur un téléphone de 375 px.
void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  const longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
  const longOrg = 'Ministère International de la Parole de Vie et de la Restauration';
  final now = DateTime.now();

  HistoryEntry e(String id, {int pos = 0, bool done = false, String kind = 'AUDIO', int minutesAgo = 0, int? dur = 4100}) =>
      HistoryEntry(
        id: id,
        title: '$longTitle $id',
        orgId: 'org-1',
        orgName: longOrg,
        mediaKind: kind,
        durationSec: dur,
        seriesTitle: 'Les fondements de la foi chrétienne',
        lastPlayedAt: now.subtract(Duration(minutes: minutesAgo)),
        positionSec: pos,
        completed: done,
      );

  final entries = [
    e('t-1', pos: 754, minutesAgo: 1),
    e('t-2', pos: 4100, done: true, minutesAgo: 2),
    e('t-3', pos: 30, kind: 'VIDEO', minutesAgo: 3),
    e('t-4', pos: 754, dur: null, minutesAgo: 4),
    e('t-5', minutesAgo: 5),
  ];

  Future<ProviderContainer> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      PlaybackHistoryNotifier.keyFor(null): jsonEncode(entries.map((x) => x.toJson()).toList()),
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      meProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(AppTextScale.max)),
          child: child!,
        ),
        home: home,
      ),
    ));
    await tester.pump();
    return container;
  }

  Future<void> expectNoOverflow(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('Bibliothèque : « Récents » du plus récent au plus ancien, avec avancement', (tester) async {
    final c = await pump(tester, const Scaffold(body: LibraryScreen()));
    expect(find.text('Effacer'), findsOneWidget);
    expect(find.text('Terminé'), findsOneWidget);
    expect(find.text('Il reste 56 min'), findsOneWidget);
    expect(find.text('Reprendre à 12:34'), findsOneWidget);
    final y1 = tester.getTopLeft(find.text('$longTitle t-1')).dy;
    final y2 = tester.getTopLeft(find.text('$longTitle t-2')).dy;
    expect(y1, lessThan(y2));
    expect(tester.takeException(), isNull);

    // Glisser pour retirer
    await tester.drag(find.text('$longTitle t-1'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(c.read(playbackHistoryProvider).map((x) => x.id), isNot(contains('t-1')));

    // Effacer tout, après confirmation
    await tester.tap(find.text('Effacer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Confirmation (dialogue iOS) : le bouton destructif « Effacer »
    await tester.tap(find.descendant(of: find.byType(CupertinoAlertDialog), matching: find.text('Effacer')));
    await tester.pumpAndSettle();
    expect(c.read(playbackHistoryProvider), isEmpty);
    await expectNoOverflow(tester);
  });

  testWidgets('Accueil : « Reprendre la lecture » (enseignements commencés seulement)', (tester) async {
    await pump(tester, Scaffold(body: ListView(children: const [ResumeShelf()])));
    expect(find.text('Reprendre la lecture'), findsOneWidget);
    expect(find.text('$longTitle t-1'), findsOneWidget);
    expect(find.text('$longTitle t-3'), findsOneWidget);
    // Terminé ou jamais commencé : absent
    expect(find.text('$longTitle t-2'), findsNothing);
    expect(find.text('$longTitle t-5'), findsNothing);
    await expectNoOverflow(tester);
  });
}
