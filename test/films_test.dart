import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/features/common/film_widgets.dart';
import 'package:eclesify/l10n/generated/app_localizations.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _teachingJson(String id, {String? genre, String? ageRating, String? posterUrl}) => {
      'id': id,
      'title': 'Titre $id',
      'preacher': {'id': 'p1', 'firstName': 'Jean'},
      'branch': {
        'id': 'b1',
        'name': 'Siège',
        'organization': {'id': 'o1', 'name': 'Mission Évangélique', 'slug': 'mission', 'acronym': 'ME'},
      },
      'genre': ?genre,
      'ageRating': ?ageRating,
      'posterUrl': ?posterUrl,
    };

SeriesSummary _drama(String id) => SeriesSummary(id: id, title: 'Drama $id', type: 'DRAMA');

void main() {
  test('Teaching : genre, âge et affiche lus ; MESSAGE par défaut (API plus ancienne)', () {
    final film = Teaching.fromJson(_teachingJson('f1', genre: 'FILM', ageRating: 'AGE_12', posterUrl: 'https://x/p.jpg'));
    expect(film.isFilm, isTrue);
    expect(film.genre, 'FILM');
    expect(film.ageRating, 'AGE_12');
    expect(film.posterUrl, 'https://x/p.jpg');
    // Le rang d'un classement garde ces champs
    expect(film.ranked(1).posterUrl, 'https://x/p.jpg');

    final old = Teaching.fromJson(_teachingJson('m1'));
    expect(old.isFilm, isFalse);
    expect(old.genre, 'MESSAGE');
  });

  test('SeriesSummary : drama de GET /catalog/series (épisodes, ministère, affiche)', () {
    final s = SeriesSummary.fromJson({
      'id': 's1',
      'title': 'La famille Kouassi',
      'type': 'DRAMA',
      'ageRating': 'AGE_16',
      'posterUrl': 'https://x/s.jpg',
      'episodeCount': 4,
      'branch': {
        'id': 'b1',
        'name': 'Siège',
        'organization': {'id': 'o1', 'name': 'Mission Évangélique', 'acronym': null},
      },
    });
    expect(s.isDrama, isTrue);
    expect(s.episodeCount, 4);
    expect(s.orgName, 'Mission Évangélique');
    expect(s.ageRating, 'AGE_16');
    expect(s.posterUrl, 'https://x/s.jpg');
  });

  test('mixFilms : un drama, un film, un documentaire à tour de rôle, sans doublon', () {
    final f1 = Teaching.fromJson(_teachingJson('f1', genre: 'FILM'));
    final f2 = Teaching.fromJson(_teachingJson('f2', genre: 'FILM'));
    final d1 = Teaching.fromJson(_teachingJson('d1', genre: 'DOCUMENTARY'));
    final items = mixFilms([f1, f2], [d1, f1], [_drama('s1')]);
    expect([for (final i in items) i.teaching?.id ?? i.drama!.id], ['s1', 'f1', 'd1', 'f2']);
  });

  testWidgets('AgeBadge : « 12+ », rien pour un contenu tout public', (tester) async {
    Widget app(String? rating) => CupertinoApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Center(child: AgeBadge(rating: rating)),
        );
    await tester.pumpWidget(app('AGE_12'));
    expect(find.text('12+'), findsOneWidget);
    expect(find.bySemanticsLabel('Déconseillé aux moins de 12 ans'), findsOneWidget);
    await tester.pumpWidget(app('ALL'));
    expect(find.byKey(const ValueKey('film-age-badge')), findsNothing);
  });

  for (final scale in [1.0, 2.0])
    testWidgets('PosterGrid : affiches 2:3 sans débordement (texte × $scale)', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final items = [
        for (final i in [1, 2, 3, 4])
          (
            teaching: Teaching.fromJson(_teachingJson('f$i', genre: i.isEven ? 'DOCUMENTARY' : 'FILM', ageRating: 'AGE_16')),
            drama: null,
          ),
        (teaching: null, drama: SeriesSummary(id: 's1', title: 'Un titre de drama assez long pour deux lignes', type: 'DRAMA', episodeCount: 3)),
      ];
      await tester.pumpWidget(ProviderScope(
        child: CupertinoApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: MediaQuery(
            data: MediaQueryData(size: const Size(390, 844), textScaler: TextScaler.linear(scale)),
            child: CupertinoPageScaffold(child: SingleChildScrollView(child: PosterGrid(items: items))),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('Documentaire · ME'), findsNWidgets(2));
      expect(find.text('Drama · 3 épisodes'), findsOneWidget);
      // 3 affiches par ligne, au format 2:3
      final poster = tester.getSize(find.byType(PosterImage).first);
      expect(poster.height / poster.width, closeTo(1.5, 0.01));
      expect(poster.width, greaterThan(100));
    });
}
