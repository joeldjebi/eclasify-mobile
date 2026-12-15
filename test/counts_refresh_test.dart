import 'dart:async';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/features/player/playback_sheets.dart';
import 'package:eclesify/ui/logo_refresh.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// « Tirer pour actualiser » avec le logo, pastilles de durée lisibles en clair, pilules
// d'action « icône + nombre ».

Widget _app(Widget child, {Brightness brightness = Brightness.light, bool reduceMotion = false}) => MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: Scaffold(body: child),
        ),
      ),
    );

Widget _list(Future<void> Function() onRefresh) => CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        LogoSliverRefreshControl(onRefresh: onRefresh),
        SliverList.list(children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('Ligne $i'))]),
      ],
    );

void main() {
  group('LogoSliverRefreshControl', () {
    late List<String> haptics;

    setUp(() {
      haptics = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments as String);
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('tirer au-delà du seuil : haptique, logo animé, puis fin de l’actualisation', (tester) async {
      var calls = 0;
      final done = Completer<void>();
      await tester.pumpWidget(_app(_list(() {
        calls++;
        return done.future;
      })));

      // Tirer un peu : le logo apparaît sans déclencher
      final gesture = await tester.startGesture(tester.getCenter(find.text('Ligne 0')));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(find.byKey(const ValueKey('logo-refresh')), findsOneWidget);
      final partial = tester.widget<CustomPaint>(find.byKey(const ValueKey('logo-refresh'))).painter! as EclesifySymbolPainter;
      expect(partial.reveal, inExclusiveRange(0, 1));
      expect(partial.phase, isNull);
      expect(calls, 0);
      expect(haptics, isEmpty);

      // Au-delà du seuil : retour haptique, puis actualisation au relâché
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump();
      expect(haptics, isNotEmpty);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls, 1);
      final spinning = tester.widget<CustomPaint>(find.byKey(const ValueKey('logo-refresh'))).painter! as EclesifySymbolPainter;
      expect(spinning.reveal, 1);
      expect(spinning.phase, isNotNull, reason: 'les ondes se soulèvent pendant l’actualisation');
      expect(find.bySemanticsLabel('Actualisation en cours'), findsOneWidget);

      // Fin : le logo s'efface et la liste reprend sa place
      done.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('logo-refresh')), findsNothing);
      expect(tester.getTopLeft(find.text('Ligne 0')).dy, 0);
      expect(calls, 1);
    });

    testWidgets('tirer sous le seuil puis relâcher : rien ne se déclenche', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_app(_list(() async => calls++)));
      await tester.drag(find.text('Ligne 0'), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(haptics, isEmpty);
      expect(find.byKey(const ValueKey('logo-refresh')), findsNothing);
    });

    testWidgets('« Réduire les animations » : logo immobile pendant l’actualisation', (tester) async {
      final done = Completer<void>();
      await tester.pumpWidget(_app(_list(() => done.future), reduceMotion: true, brightness: Brightness.dark));
      await tester.drag(find.text('Ligne 0'), const Offset(0, 220));
      // Aucune animation en boucle : l'écran se stabilise malgré l'actualisation en cours
      await tester.pumpAndSettle();
      final painter = tester.widget<CustomPaint>(find.byKey(const ValueKey('logo-refresh'))).painter! as EclesifySymbolPainter;
      expect(painter.phase, isNull);
      expect(painter.color, const Color(0xFFFFFFFF), reason: 'symbole blanc en sombre');
      done.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('logo-refresh')), findsNothing);
    });

    testWidgets('sous la barre d’état (SliverTopInset, accueil et pages chaîne) : le tirer déclenche', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_app(CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          const SliverTopInset(59),
          LogoSliverRefreshControl(onRefresh: () async => calls++),
          SliverList.list(children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('Ligne $i'))]),
        ],
      )));
      final gesture = await tester.startGesture(tester.getCenter(find.text('Ligne 0')));
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      // Le logo apparaît sous l'espace réservé à la barre d'état
      expect(tester.getRect(find.byKey(const ValueKey('logo-refresh'))).top, greaterThanOrEqualTo(59));
      await gesture.moveBy(const Offset(0, 200));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(tester.getTopLeft(find.text('Ligne 0')).dy, 59);
    });

    test('les ondes se soulèvent l’une après l’autre', () {
      final p = EclesifySymbolPainter(color: const Color(0xFF000000), phase: 0.2);
      expect(p.partLift(0), greaterThan(p.partLift(1)));
      expect(p.partLift(1), greaterThan(p.partLift(2)));
      final reveal = EclesifySymbolPainter(color: const Color(0xFF000000), reveal: 0.4);
      expect(reveal.partReveal(0), greaterThan(reveal.partReveal(2)));
    });
  });

  group('pastilles sur image', () {
    for (final brightness in Brightness.values) {
      testWidgets('durée toujours blanche sur fond sombre (${brightness.name})', (tester) async {
        await tester.pumpWidget(_app(
          const Column(children: [
            DurationBadge(seconds: 90, isVideo: true, showKind: false),
            DurationBadge(seconds: 2580, isVideo: false),
            MediaBadge(child: Text('Sans couleur')),
          ]),
          brightness: brightness,
        ));
        for (final label in ['1:30', '43:00', 'Sans couleur']) {
          final style = tester.renderObject<RenderParagraph>(find.text(label)).text.style!;
          expect(style.color, AppColors.onMedia, reason: label);
        }
        final box = tester.widget<Container>(find.descendant(of: find.byType(MediaBadge), matching: find.byType(Container)).first);
        expect((box.decoration! as ShapeDecoration).color, AppColors.mediaScrim);
      });
    }
  });

  group('pilules d’action : icône + nombre', () {
    testWidgets('nombre compact, masqué à 0, nom accessible complet', (tester) async {
      await tester.pumpWidget(_app(Row(children: [
        PlayerActionPill(
          key: const ValueKey('a'),
          icon: CupertinoIcons.square_arrow_up,
          count: 1234,
          semanticLabel: actionCountLabel('Partager', 1234, 'partage', 'partages'),
          onPressed: () {},
        ),
        PlayerActionPill(
          key: const ValueKey('b'),
          icon: CupertinoIcons.arrow_down_circle,
          count: 0,
          semanticLabel: actionCountLabel('Télécharger', 0, 'téléchargement', 'téléchargements'),
          onPressed: () {},
        ),
      ])));
      expect(find.descendant(of: find.byKey(const ValueKey('a')), matching: find.text('1,2 k')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('b')), matching: find.byType(Text)), findsNothing);
      expect(find.bySemanticsLabel('Partager, 1 234 partages'), findsOneWidget);
      expect(find.bySemanticsLabel('Télécharger'), findsOneWidget);
      expect(find.text('Partager'), findsNothing);
    });

    test('libellés accessibles accordés', () {
      expect(actionCountLabel('Partager', null, 'partage', 'partages'), 'Partager');
      expect(actionCountLabel('Partager', 1, 'partage', 'partages'), 'Partager, 1 partage');
      expect(actionCountLabel('Partager', 12, 'partage', 'partages'), 'Partager, 12 partages');
      expect(formatCount(1200), '1,2 k');
    });

    test('shareCount, downloadCount et partages ouverts du classement lus depuis l’API', () {
      final base = {
        'id': 't1',
        'title': 'Titre',
        'preacher': {'id': 'p1', 'name': 'Jean'},
        'branch': {
          'id': 'b1',
          'name': 'Principale',
          'organization': {'id': 'o1', 'name': 'Église', 'slug': 'eglise'},
        },
      };
      final t = Teaching.fromJson({...base, 'shareCount': 12, 'downloadCount': 3, 'metrics': {'openedShares': 2}});
      expect(t.shareCount, 12);
      expect(t.downloadCount, 3);
      expect(t.periodOpenedShares, 2);
      final ranked = t.ranked(1);
      expect((ranked.shareCount, ranked.downloadCount, ranked.periodOpenedShares), (12, 3, 2));
      // Ancienne API : partages ouverts seulement
      expect(Teaching.fromJson({...base, 'metrics': {'openedShares': 5}}).shareCount, 5);
    });
  });
}
