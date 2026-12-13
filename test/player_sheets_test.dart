import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/player/playback_options.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/player/playback_sheets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _teaching = Teaching(
  id: 't1',
  title: 'La grâce qui relève : comment se tenir debout quand tout semble s’effondrer autour de nous',
  bibleReferences: const [],
  preacher: Person(id: 'p', firstName: 'Jean-Baptiste', lastName: 'Kouassi Yao'),
  branchId: 'b',
  branchName: 'Assemblée de Cocody Angré',
  org: OrgSummary(id: 'o', name: 'Ministère International de la Grâce Abondante', slug: 'grace'),
);

/// Ouvre une feuille d'options sur un écran d'iPhone, au plus grand texte accepté par l'app (1,6×).
Future<WidgetRef> _pumpHost(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  late WidgetRef captured;
  await tester.pumpWidget(ProviderScope(
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
        child: child!,
      ),
      home: Consumer(builder: (_, ref, _) {
        captured = ref;
        return const Scaffold(body: SizedBox.expand());
      }),
    ),
  ));
  return captured;
}

BuildContext _ctx(WidgetTester tester) => tester.element(find.byType(Scaffold));

void main() {
  testWidgets('feuille de vitesse : − / + et raccourcis, sans débordement à 1,6×', (tester) async {
    final ref = await _pumpHost(tester);
    showSpeedSheet(_ctx(tester));
    await tester.pumpAndSettle();
    expect(find.text('Vitesse de lecture'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.hare));
    await tester.pumpAndSettle();
    expect(ref.read(playbackOptionsProvider).speed, 1.1);
    await tester.tap(find.text('1,5×'));
    await tester.pumpAndSettle();
    expect(ref.read(playbackOptionsProvider).speed, 1.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('feuille des sauts : 30 s en avant', (tester) async {
    final ref = await _pumpHost(tester);
    showSkipSheet(_ctx(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 s').last);
    await tester.pumpAndSettle();
    expect(ref.read(playbackOptionsProvider).skipForward, 30);
    expect(ref.read(playbackOptionsProvider).skipBack, 15);
    expect(tester.takeException(), isNull);
  });

  testWidgets('file d’attente sans série : interrupteurs seulement', (tester) async {
    final ref = await _pumpHost(tester);
    showQueueSheet(_ctx(tester), _teaching, onPick: (_) {});
    await tester.pumpAndSettle();
    expect(find.textContaining('ne fait pas partie d’une série'), findsOneWidget);
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    expect(ref.read(playbackOptionsProvider).repeatOne, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('feuille « Plus d’options » complète à 1,6×', (tester) async {
    final ref = await _pumpHost(tester);
    showPlayerOptions(
      _ctx(tester),
      ref,
      teaching: _teaching,
      isVideo: false,
      onOpenOrg: () {},
      onOpenSeries: () {},
      onStop: () {},
      onPick: (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (final label in ['Vitesse de lecture', 'Durée des sauts', 'Minuteur de sommeil', 'Répéter l’épisode', 'Télécharger', 'Partager', 'Arrêter la lecture']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text('Répéter l’épisode'));
    await tester.pump();
    expect(ref.read(playbackOptionsProvider).repeatOne, isTrue);
    expect(tester.takeException(), isNull);
    // Ferme la feuille (le décompte du minuteur s'arrête avec elle)
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
  });

  testWidgets('qualité vidéo : seule 480p est proposée', (tester) async {
    await _pumpHost(tester);
    showQualitySheet(_ctx(tester));
    await tester.pumpAndSettle();
    expect(find.text('480p'), findsOneWidget);
    expect(find.text('720p'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
