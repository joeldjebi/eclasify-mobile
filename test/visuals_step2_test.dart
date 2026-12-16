import 'dart:math' as math;

import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Étape 2 de l'audit design : badge de durée sans chevauchement, ombres allégées, contraste du rail.
double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  const seriesTitle = 'Les fondements de la foi chrétienne';
  final org = OrgSummary(id: 'org-1', name: 'Église Béthel', slug: 'bethel');
  Teaching teaching({String kind = 'AUDIO'}) => Teaching(
    id: 't-1',
    title: 'La grâce',
    bibleReferences: const [],
    publishedAt: DateTime(2026, 11, 28),
    preacher: Person(id: 'p-1', firstName: 'Paul', lastName: 'K'),
    series: SeriesSummary(id: 's-1', title: seriesTitle, type: 'SERIES'),
    branchId: 'b-1',
    branchName: 'Siège',
    org: org,
    durationSec: 2580,
    mediaKind: kind,
  );

  Future<void> pumpThumb(
    WidgetTester tester,
    double width, {
    required bool wide,
    Brightness b = Brightness.light,
  }) async {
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
            body: Center(
              child: TeachingThumb(
                teaching: teaching(),
                width: width,
                wide: wide,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('badge de durée et titre de la pochette générée', () {
    for (final b in Brightness.values) {
      for (final wide in [false, true]) {
        testWidgets(
          'vignette de 100 pt (${wide ? '16:9' : 'carrée'}, ${b.name}) : pas de titre, donc aucun chevauchement',
          (tester) async {
            await pumpThumb(tester, 100, wide: wide, b: b);
            expect(find.byType(DurationBadge), findsOneWidget);
            expect(find.text(seriesTitle), findsNothing);
          },
        );

        testWidgets(
          'carte de 140 pt (${wide ? '16:9' : 'carrée'}, ${b.name}) : le titre est au-dessus du badge',
          (tester) async {
            await pumpThumb(tester, 140, wide: wide, b: b);
            final badge = tester.getRect(find.byType(DurationBadge));
            final title = tester.getRect(find.text(seriesTitle));
            expect(
              badge.overlaps(title),
              isFalse,
              reason: 'badge $badge, titre $title',
            );
            // Le badge reste dans la pochette
            expect(
              tester
                  .getRect(find.byType(TeachingThumb))
                  .contains(badge.bottomRight),
              isTrue,
            );
          },
        );
      }
    }
  });

  group('ombres', () {
    test('AppShadow.soft : aucune en sombre, légère en clair', () {
      expect(AppShadow.soft(AppPalette.dark), isEmpty);
      final light = AppShadow.soft(AppPalette.light);
      expect(light, hasLength(1));
      expect(light.single.blurRadius, lessThanOrEqualTo(16));
      expect(light.single.color.a, lessThan(0.2));
    });

    test(
      'AppShadow.raised : flou ≤ 16 et plus discrète en sombre qu’avant',
      () {
        for (final p in [AppPalette.light, AppPalette.dark]) {
          expect(AppShadow.raised(p).single.blurRadius, lessThanOrEqualTo(16));
        }
        expect(AppShadow.raised(AppPalette.dark).single.color.a, lessThan(0.5));
      },
    );
  });

  group('contraste en sombre', () {
    const d = AppPalette.dark;
    test('rail et piste : au moins 3:1 sur le fond et sur la surface', () {
      expect(_contrast(d.track, d.background), greaterThanOrEqualTo(3));
      expect(
        _contrast(d.track, d.secondaryBackground),
        greaterThanOrEqualTo(3),
      );
      expect(
        _contrast(d.opaqueSeparator, d.background),
        greaterThanOrEqualTo(3),
      );
    });

    test('le texte tertiaire reste à 4,5:1 sur les éléments posés', () {
      expect(
        _contrast(d.tertiaryLabel, d.tertiaryBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrast(d.accent, d.track), greaterThanOrEqualTo(2)); // partie lue distincte du rail
    });

    test(
      'filet plus visible qu’avant (> 1,7:1) sans être criard (< 2,5:1)',
      () {
        final r = _contrast(d.separator, d.background);
        expect(r, greaterThan(1.7));
        expect(r, lessThan(2.5));
      },
    );
  });
}
