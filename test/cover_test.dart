import 'package:eclesify/core/i18n/i18n.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pochettes : champs renvoyés par l'API (carrée, 16:9, origine) et affichage 16:9 des vidéos.
void main() {
  Map<String, dynamic> teachingJson({Object? coverUrl, Object? coverWideUrl, Object? coverSource}) => {
        'id': 't-1',
        'title': 'La foi',
        'bibleReferences': <String>[],
        'preacher': {'id': 'p-1', 'firstName': 'Paul', 'lastName': 'K'},
        'branch': {
          'id': 'b-1',
          'name': 'Siège',
          'organization': {'id': 'o-1', 'name': 'Église Béthel', 'slug': 'bethel'},
        },
        'mediaKind': 'VIDEO',
        'coverUrl': coverUrl,
        'coverWideUrl': coverWideUrl,
        'coverSource': coverSource,
      };

  group('Modèles', () {
    test('lit la pochette carrée, la 16:9 et leur origine', () {
      final t = Teaching.fromJson(teachingJson(
        coverUrl: 'https://api/files/sq?expires=1&signature=a',
        coverWideUrl: 'https://api/files/wide?expires=1&signature=b',
        coverSource: 'video',
      ));
      expect(t.coverUrl, contains('/sq'));
      expect(t.coverWideUrl, contains('/wide'));
      expect(t.coverSource, CoverSource.video);
    });

    test('sans pochette ou origine inconnue : null (couverture générée)', () {
      final none = Teaching.fromJson(teachingJson());
      expect(none.coverUrl, isNull);
      expect(none.coverWideUrl, isNull);
      expect(none.coverSource, isNull);
      expect(CoverSource.parse('autre'), isNull);
      expect(CoverSource.parse('logo'), CoverSource.logo);
    });

    test('séries : pochette dans la fiche du ministère et dans le détail', () {
      final s = SeriesSummary.fromJson({
        'id': 's-1',
        'title': 'Série',
        'type': 'SERIES',
        'coverUrl': 'https://api/files/logo',
        'coverWideUrl': null,
        'coverSource': 'logo',
      });
      expect(s.coverSource, CoverSource.logo);
      expect(s.coverWideUrl, isNull);
      final d = SeriesDetail.fromJson({
        'id': 's-1',
        'title': 'Série',
        'type': 'SERIES',
        'coverUrl': 'https://api/files/sq',
        'coverWideUrl': 'https://api/files/wide',
        'coverSource': 'series',
        'branch': {
          'organization': {'id': 'o-1', 'name': 'Église Béthel', 'slug': 'bethel'},
        },
        'teachings': [teachingJson(coverSource: 'series')],
      });
      expect(d.coverSource, CoverSource.series);
      expect(d.coverWideUrl, contains('wide'));
      expect(d.teachings.single.coverSource, CoverSource.series);
    });
  });

  group('WideCover', () {
    Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) async {
      tester.view.physicalSize = const Size(375 * 3, 812 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: ThemeData.dark(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: c!,
        ),
        home: Scaffold(body: Center(child: child)),
      ));
    }

    testWidgets('format 16:9 et couverture générée sans image', (tester) async {
      await pump(tester, const WideCover(seed: 't-1', label: 'La foi', width: 160));
      expect(tester.getSize(find.byType(WideCover)), const Size(160, 90));
      expect(find.text('La foi'), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
    });

    testWidgets('image 16:9 en priorité, avec clé de cache stable', (tester) async {
      await pump(
        tester,
        const WideCover(
          seed: 't-1',
          imageUrl: 'https://api/files/wide?expires=1&signature=x',
          squareUrl: 'https://api/files/sq?expires=1&signature=y',
          width: 160,
        ),
      );
      final image = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
      expect(image.imageUrl, contains('/wide'));
      expect(image.cacheKey, 'https://api/files/wide');
    });

    testWidgets('sans image 16:9 : image carrée (logo) au centre d’un fond coloré', (tester) async {
      await pump(tester, const WideCover(seed: 't-1', squareUrl: 'https://api/files/logo?expires=1', width: 160));
      final image = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
      expect(image.cacheKey, 'https://api/files/logo');
      // Carré de 70 % de la hauteur (90 × 0,7 = 63)
      final size = tester.getSize(find.byType(CachedNetworkImage));
      expect(size.width, closeTo(63, 0.01));
      expect(size.height, closeTo(63, 0.01));
    });

    testWidgets('titre très long à 160 % de taille de texte : sans débordement', (tester) async {
      await pump(
        tester,
        const WideCover(
          seed: 't-1',
          label: 'Un titre de prédication particulièrement long pour tenir dans la vignette',
          width: 112,
        ),
        scale: 1.6,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WideCover)), const Size(112, 63));
    });
  });
}
