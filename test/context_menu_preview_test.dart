import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Appui long sur une carte : l'aperçu soulevé garde le style de l'app (pas le texte rouge
// souligné de jaune que Flutter applique hors d'un Material).

final _t = Teaching(
  id: 't-1',
  title: 'La dernière semaine',
  bibleReferences: const [],
  publishedAt: DateTime(2026, 12, 1),
  preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: OrgSummary(id: 'org-1', name: 'Assemblée Source de Vie', slug: 'source'),
  durationSec: 90,
  mediaKind: 'VIDEO',
);

void main() {
  for (final b in Brightness.values) {
    testWidgets('appui long : aperçu sans style de secours (${b.name})', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [prefsProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildTheme(b),
            home: Scaffold(
              body: Center(child: TeachingCard(teaching: _t)),
            ),
          ),
        ),
      );
      // Comme les tests de Flutter : appui maintenu jusqu'à l'ouverture, puis relâché
      final g = await tester.startGesture(
        tester.getCenter(find.byType(TeachingCard)),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoContextMenuAction), findsWidgets);
      // Chaque titre affiché (carte d'origine et aperçu soulevé) : style de l'app, sans soulignement
      final titles = find.text('La dernière semaine', skipOffstage: false);
      expect(titles, findsWidgets);
      for (final e in titles.evaluate()) {
        final style = DefaultTextStyle.of(
          e,
        ).style.merge((e.widget as Text).style);
        expect(
          style.decoration,
          anyOf(isNull, TextDecoration.none),
          reason: 'titre souligné : style de secours',
        );
        expect(
          style.color,
          isNot(const Color(0xd0ff0000)),
          reason: 'titre rouge : style de secours',
        );
      }
      // Pas de dépassement pendant l'animation (bandes jaunes et noires en debug)
      expect(tester.takeException(), isNull);
    });
  }
}
