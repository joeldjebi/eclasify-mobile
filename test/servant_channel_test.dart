import 'dart:async';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/impact.dart' show TestimonyFormat;
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/reference.dart' show referenceRepositoryProvider;
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/servants/servant_channel_models.dart';
import 'package:eclesify/core/servants/servant_media_picker.dart';
import 'package:eclesify/core/servants/servant_models.dart';
import 'package:eclesify/core/servants/servant_repository.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/testimony/recording.dart';
import 'package:eclesify/features/home/home_screen.dart' show followedFeedProvider;
import 'package:eclesify/features/library/library_screen.dart';
import 'package:eclesify/features/common/teaching_actions.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/servants/servant_page_screen.dart';
import 'package:eclesify/features/servants/servant_publish_screen.dart';
import 'package:eclesify/features/servants/servant_series_screen.dart';
import 'package:eclesify/features/servants/servant_shelf_screen.dart';
import 'package:eclesify/features/servants/servant_space_screen.dart';
import 'package:eclesify/features/servants/servant_widgets.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/page.dart' show FixedHeaderPage;
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/widgets.dart' show PrimaryButton;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_reference.dart';
import 'fake_servants.dart';

// La chaîne du serviteur (phase 2) : Mon espace, publier, page publique, cartes et signalement.
// L'API, le sélecteur de fichier et l'enregistreur sont simulés : aucun réseau, aucun micro.

final _awa = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');

class _Env {
  _Env(this.container, this.router);
  final ProviderContainer container;
  final GoRouter router;
  String get location => router.routerDelegate.currentConfiguration.last.matchedLocation;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 600));
}

Future<_Env> _pump(
  WidgetTester tester,
  FakeServantRepository repo, {
  String location = '/space',
  FakeMediaPicker? picker,
  FakeCatalogRepository? catalog,
  Widget? home,
  Map<String, Object> prefsValues = const {},
  VoiceRecorderFactory? voice,
}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  AppLanguage.debugReset('fr');
  addTearDown(AppLanguage.debugReset);
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(_awa),
    servantRepositoryProvider.overrideWithValue(repo),
    catalogProvider.overrideWithValue(catalog ?? FakeCatalogRepository()),
    referenceRepositoryProvider.overrideWithValue(FakeReferenceRepository()),
    servantMediaPickerProvider.overrideWithValue(picker ?? FakeMediaPicker()),
    if (voice != null) voiceRecorderFactoryProvider.overrideWithValue(voice),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(initialLocation: home == null ? '/home' : '/', navigatorKey: rootNavigatorKey, routes: [
    GoRoute(path: '/', builder: (_, _) => Scaffold(body: home ?? const Text('ACCUEIL'))),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(shell: shell),
      branches: [
        for (final tab in ['home', 'explore', 'trends', 'library'])
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/$tab',
              builder: (_, _) => tab == 'library' ? const LibraryScreen() : Center(child: Text('page $tab')),
              routes: tab == 'explore' ? [GoRoute(path: 'series/:id', builder: (_, s) => Text('SERIE ${s.pathParameters['id']}'))] : const [],
            ),
          ]),
        StatefulShellBranch(routes: [GoRoute(path: '/space', builder: (_, _) => const ServantSpaceScreen())]),
      ],
    ),
    GoRoute(path: '/servants/:slug', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantPageScreen(slug: s.pathParameters['slug']!)),
    GoRoute(path: '/servant-publish', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantPublishScreen(editId: s.uri.queryParameters['edit'])),
    GoRoute(
      path: '/servant-shelf/:id',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => ServantShelfScreen(seriesId: s.pathParameters['id']!),
      routes: [GoRoute(path: 'edit', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantSeriesEditScreen(seriesId: s.pathParameters['id']!))],
    ),
    GoRoute(
        path: '/servant-series',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ServantSeriesScreen(seriesId: s.uri.queryParameters['series'], type: s.uri.queryParameters['type'] ?? 'SERIES')),
    GoRoute(path: '/servant-edit', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const Scaffold(body: Text('EDIT PROFIL'))),
    GoRoute(path: '/login', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const Scaffold(body: Text('CONNEXION'))),
  ]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.light),
      debugShowCheckedModeBanner: false,
      routerConfig: router,
    ),
  ));
  await tester.pump();
  if (home == null) {
    router.go('/space');
    await _settle(tester);
    // Les écrans ouverts depuis Mon espace sont poussés, comme dans l'app (retour possible)
    if (location != '/space') unawaited(router.push(location));
  }
  await _settle(tester);
  return _Env(container, router);
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.tap(f);
  await _settle(tester);
}

Finder _key(String k) => find.byKey(ValueKey(k));

PickedMedia _picked(String name, {int size = 5 * 1024 * 1024, int? duration, String type = 'audio/mpeg'}) => PickedMedia(path: '/tmp/$name', name: name, sizeBytes: size, contentType: type, durationSec: duration);

void main() {
  group('modèles', () {
    test('GET /me/servant/channel : limites, statistiques, motif', () {
      final ch = ServantChannel.fromJson({
        'canPublish': false,
        'reason': 'SUSPENDED',
        'reasonMessage': 'Votre profil de serviteur est suspendu : vous ne pouvez pas publier.',
        'limits': {
          'audioMaxSec': 5400,
          'videoMaxSec': 1800,
          'maxBytes': {'audio': 314572800, 'video': 1073741824, 'image': 5242880},
        },
        'stats': {'followers': 12, 'listens': 340, 'teachings': 8, 'series': 2, 'podcasts': 1},
      });
      expect(ch.canPublish, isFalse);
      expect(ch.reason, 'SUSPENDED');
      expect(ch.limits.videoMaxMinutes, 30);
      expect(ch.limits.audioMaxMinutes, 90);
      expect(ch.limits.maxBytes(ServantMediaKind.video), 1073741824);
      expect(ch.stats.listens, 340);
      expect(ch.stats.podcasts, 1);
      // Réponse vide : valeurs par défaut du contrat, jamais de plantage
      expect(ServantChannel.fromJson(const {}).limits.audioMaxSec, 5400);
    });

    test('message : états, motif du masquage, actions permises', () {
      final draft = teachingOf('a', status: 'DRAFT', visibility: 'DRAFT');
      expect(draft.canPublish, isTrue);
      expect(draft.canDelete, isTrue);
      expect(draft.canArchive, isFalse);
      final online = teachingOf('b', status: 'PUBLISHED', visibility: 'VISIBLE', series: {'id': 's1', 'title': 'Foi', 'type': 'PODCAST'});
      expect(online.canArchive, isTrue);
      expect(online.canDelete, isFalse);
      expect(online.series!.isPodcast, isTrue);
      expect(online.listens, 40);
      expect(online.themes, ['Foi']);
      final hidden = teachingOf('c', status: 'PUBLISHED', visibility: 'HIDDEN_BY_ADMIN', hidden: true, hiddenReason: 'Contenu inapproprié');
      expect(hidden.visibility, ServantVisibility.hiddenByAdmin);
      expect(hidden.adminHiddenReason, 'Contenu inapproprié');
      final archived = teachingOf('d', status: 'ARCHIVED', visibility: 'ARCHIVED');
      expect(archived.canPublish, isTrue, reason: 'un archivé se republie');
      expect(teachingOf('e', kind: 'VIDEO').isVideo, isTrue);
    });

    test('création : série existante ou créée à la volée, jamais les deux', () {
      const base = ServantTeachingInput(title: '  Mon message ', mediaId: 'm-1', publish: true, themeIds: ['t1']);
      final plain = base.toJson();
      expect(plain['title'], 'Mon message');
      expect(plain['publish'], true);
      expect(plain.containsKey('seriesId'), isFalse);
      expect(plain.containsKey('newSeries'), isFalse);
      expect(plain.containsKey('coverId'), isFalse);
      final existing = const ServantTeachingInput(title: 'ab', mediaId: 'm', publish: false, seriesId: 's-1', coverId: 'c-1').toJson();
      expect(existing['seriesId'], 's-1');
      expect(existing['coverId'], 'c-1');
      final fresh = const ServantTeachingInput(title: 'ab', mediaId: 'm', publish: false, seriesId: 's-1', newSeries: NewServantSeries(type: 'PODCAST', title: ' Mon podcast ', language: 'fr')).toJson();
      expect(fresh.containsKey('seriesId'), isFalse, reason: 'seriesId et newSeries s’excluent');
      expect(fresh['newSeries'], {'type': 'PODCAST', 'title': 'Mon podcast', 'language': 'fr'});
    });

    test('champ servant des enseignements, séries et page publique', () {
      final ref = ServantRef.from({
        'id': 'sv-1',
        'slug': 'prophete-jean-k',
        'displayName': 'Prophète Jean K.',
        'photoUrl': 'https://x/p.jpg',
        'type': {'id': 't', 'slug': 'prophete', 'name': 'Prophète'},
        'verified': true,
      })!;
      expect(ref.pageKey, 'prophete-jean-k');
      expect(ref.typeName, 'Prophète');
      expect(ServantRef.from(null), isNull, reason: 'une église : servant = null');
      expect(ServantRef.from({'id': ''}), isNull);
      final page = PublicServant.fromJson({
        'id': 'sv-1',
        'slug': 's',
        'displayName': 'Jean',
        'type': {'id': 't', 'slug': 'prophete', 'name': 'Prophète'},
        'series': [
          {'id': 'sr-1', 'title': 'La foi', 'type': 'SERIES', 'episodeCount': 4, 'coverUrl': null}
        ],
        'podcasts': [
          {'id': 'sr-2', 'title': 'Matin', 'type': 'PODCAST', 'episodeCount': 1}
        ],
        'stats': {'followers': 3, 'teachings': 5},
      });
      expect(page.series.single.episodeCount, 4);
      expect(page.podcasts.single.isPodcast, isTrue);
      expect(page.teachingCount, 5);
      expect(page.toRef().displayName, 'Jean');
    });

    test('contrôle local du fichier : taille, lisibilité, durée (30 min de vidéo, 90 min d’audio)', () {
      const limits = ServantLimits();
      ServantFileProblem? check(ServantMediaKind k, {int size = 1000, int? sec}) => checkServantFile(kind: k, sizeBytes: size, durationSec: sec, limits: limits);
      expect(check(ServantMediaKind.video, sec: 1800), isNull);
      expect(check(ServantMediaKind.video, sec: 1805), isNull, reason: '5 s de tolérance, comme l’API');
      expect(check(ServantMediaKind.video, sec: 1806), ServantFileProblem.tooLong);
      expect(check(ServantMediaKind.audio, sec: 5400), isNull);
      expect(check(ServantMediaKind.audio, sec: 5500), ServantFileProblem.tooLong);
      expect(check(ServantMediaKind.audio, sec: null), ServantFileProblem.unreadable);
      expect(check(ServantMediaKind.audio, sec: 0), ServantFileProblem.unreadable);
      expect(check(ServantMediaKind.audio, size: 314572801, sec: 60), ServantFileProblem.tooHeavy);
      expect(check(ServantMediaKind.image, size: 5242881), ServantFileProblem.tooHeavy);
      expect(check(ServantMediaKind.image, size: 1000), isNull, reason: 'une image n’a pas de durée');
      // Limites réglées par pays : lues dans la réponse
      expect(checkServantFile(kind: ServantMediaKind.video, sizeBytes: 10, durationSec: 1000, limits: const ServantLimits(videoMaxSec: 600)), ServantFileProblem.tooLong);
    });

    test('types MIME envoyés à l’API', () {
      expect(servantContentType('/a/b.mp3', ServantMediaKind.audio), 'audio/mpeg');
      expect(servantContentType('/a/b.m4a', ServantMediaKind.audio), 'audio/mp4');
      expect(servantContentType('/a/b.mov', ServantMediaKind.video), 'video/quicktime');
      expect(servantContentType('/a/b.mp4', ServantMediaKind.video), 'video/mp4');
      expect(servantContentType('/a/b.png', ServantMediaKind.image), 'image/png');
    });

    test('Teaching.fromJson : servant renseigné pour une chaîne, null pour une église', () {
      Map<String, dynamic> json(Object? servant) => {
            'id': 't1',
            'title': 'Message',
            'preacher': {'id': 'p', 'name': 'Prophète Jean K.'},
            'servant': servant,
            'branch': {
              'id': 'b',
              'name': 'Principale',
              'organization': {'id': 'o', 'name': 'Prophète Jean K.', 'slug': 'servant-sv-1', 'kind': 'SERVANT_CHANNEL'},
            },
          };
      final t = Teaching.fromJson(json({'id': 'sv-1', 'slug': 'jean', 'displayName': 'Prophète Jean K.', 'type': {'name': 'Prophète'}, 'verified': true}));
      expect(t.servant!.slug, 'jean');
      expect(Teaching.fromJson(json(null)).servant, isNull);
    });
  });

  group('client API (routes du contrat)', () {
    test('chaque appel vise la bonne route avec le bon corps', () async {
      final api = _RecordingApi();
      final repo = ServantRepository(api);
      await repo.channel();
      await repo.media('m-1');
      await repo.teachings(status: 'DRAFT');
      await repo.createTeaching(const ServantTeachingInput(title: 'Titre', mediaId: 'm-1', publish: false));
      await repo.updateTeaching('t-1', title: 'Nouveau', clearSeries: true, clearCover: true);
      await repo.updateTeaching('t-1', seriesId: 's-1', coverId: 'c-1');
      await repo.publishTeaching('t-1');
      await repo.archiveTeaching('t-1');
      await repo.deleteTeaching('t-1');
      await repo.mySeries(type: 'PODCAST');
      await repo.createSeries(type: 'PODCAST', title: ' Matin ');
      await repo.updateSeries('s-1', title: 'Soir');
      await repo.deleteSeries('s-1');
      await repo.uploadMedia(ServantMediaKind.video, '/tmp/v.mp4', contentType: 'video/mp4');
      await repo.themes();
      expect(api.calls, [
        'GET /me/servant/channel',
        'GET /me/servant/media/m-1',
        'GET /me/servant/teachings {status: DRAFT, page: 1, limit: 50}',
        'POST /me/servant/teachings {title: Titre, description: , language: fr, themeIds: [], mediaId: m-1, publish: false, commentsEnabled: true}',
        'PATCH /me/servant/teachings/t-1 {title: Nouveau, coverId: null, seriesId: null}',
        'PATCH /me/servant/teachings/t-1 {coverId: c-1, seriesId: s-1}',
        'POST /me/servant/teachings/t-1/publish',
        'POST /me/servant/teachings/t-1/archive',
        'DELETE /me/servant/teachings/t-1',
        'GET /me/servant/series {type: PODCAST}',
        'POST /me/servant/series {type: PODCAST, title: Matin}',
        'PATCH /me/servant/series/s-1 {title: Soir}',
        'DELETE /me/servant/series/s-1',
        'UPLOAD /me/servant/media /tmp/v.mp4 {kind: VIDEO}',
        'GET /catalog/themes',
      ]);
    });

    test('serviteurs suivis : liste du compte, et elle remplace la copie du téléphone', () async {
      final api = _RecordingApi();
      final list = await ServantRepository(api).following();
      expect(api.calls, ['GET /me/servants/following {page: 1, limit: 100}']);
      expect(list.single, isA<ServantRef>());
      expect(list.single.slug, 'prophete-jean-k');
      expect(list.single.typeName, 'Prophète');

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      const local = ServantRef(id: 'sv-old', slug: 'ancien', displayName: 'Ancien');
      c.read(followedServantsProvider.notifier).set(local, true);
      c.read(followedServantsProvider.notifier).replaceAll(list);
      expect(c.read(followedServantsProvider).map((s) => s.id), ['sv-1']);
      final again = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(again.dispose);
      expect(again.read(followedServantsProvider).single.displayName, 'Prophète Jean K.');
    });

    test('catalogue : servantId et signalement', () async {
      final api = _RecordingApi();
      final catalog = CatalogRepository(api);
      await catalog.teachings(servantId: 'sv-1');
      await catalog.reportTeaching('t-9', '  Propos choquants ');
      expect(api.calls, [
        'GET /catalog/teachings {servantId: sv-1, limit: 20}',
        'POST /catalog/teachings/t-9/report {reason: Propos choquants}',
      ]);
    });
  });

  group('Mon espace', () {
    ServantChannel channel({bool can = true, String? msg, String? reason}) =>
        ServantChannel(canPublish: can, reason: reason, reasonMessage: msg, stats: const ServantChannelStats(followers: 12, listens: 340, teachings: 8, series: 2, podcasts: 1));

    testWidgets('profil validé : en-tête, cinq statistiques, gros bouton Publier, liste avec états lisibles', (tester) async {
      final repo = FakeServantRepository(
        me: profile(),
        channelData: channel(),
        myTeachings: [
          teachingOf('d', title: 'Brouillon A'),
          teachingOf('p', title: 'En traitement B', status: 'PUBLISHED', visibility: 'PROCESSING', mediaStatus: 'PROCESSING'),
          teachingOf('v', title: 'En ligne C', status: 'PUBLISHED', visibility: 'VISIBLE', kind: 'VIDEO'),
          teachingOf('f', title: 'Échec D', status: 'PUBLISHED', visibility: 'FAILED', mediaStatus: 'FAILED', mediaError: 'Durée maximale dépassée'),
          teachingOf('a', title: 'Archivé E', status: 'ARCHIVED', visibility: 'ARCHIVED'),
          teachingOf('h', title: 'Masqué F', status: 'PUBLISHED', visibility: 'HIDDEN_BY_ADMIN', hidden: true, hiddenReason: 'Contenu inapproprié'),
        ],
      );
      await _pump(tester, repo);
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      expect(find.text('Vérifié'), findsWidgets);
      for (final (k, v) in [('followers', '12'), ('listens', '340'), ('teachings', '8'), ('series', '2'), ('podcasts', '1')]) {
        expect(find.descendant(of: _key('servant-stat-$k'), matching: find.text(v)), findsOneWidget, reason: k);
      }
      expect(_key('servant-publish'), findsOneWidget);
      expect(find.text('Publier'), findsOneWidget);
      expect(_key('servant-readonly'), findsNothing);
      expect(find.text('Messages'), findsWidgets);
      expect(find.text('Séries'), findsWidgets);
      expect(find.text('Podcasts'), findsWidgets);
      expect(tester.widget<Text>(_key('servant-state-d')).data, 'Brouillon');
      expect(find.text('En traitement'), findsOneWidget);
      expect(find.text('En ligne'), findsOneWidget);
      expect(find.text('Échec'), findsOneWidget);
      expect(find.text('Motif : Durée maximale dépassée'), findsOneWidget);
      expect(find.text('Archivé'), findsOneWidget);
      expect(find.text('Masqué par Eclesify'), findsOneWidget);
      expect(find.text('Motif : Contenu inapproprié'), findsOneWidget);
      expect(find.textContaining('Audio · 20 min'), findsWidgets);
      expect(find.textContaining('Vidéo'), findsWidgets);
      await _done(tester);
    });

    testWidgets('Publier en un geste : trois tuiles, message seul, série ou podcast', (tester) async {
      final env = await _pump(tester, FakeServantRepository(me: profile(), channelData: channel()));
      expect(find.text('Aucun message pour le moment'), findsOneWidget);
      expect(find.text('Un seul fichier'), findsOneWidget);
      expect(find.text('Plusieurs épisodes'), findsNWidgets(2));
      await _tap(tester, _key('publish-choose-message'));
      expect(env.location, '/servant-publish');
      env.router.pop();
      await _settle(tester);
      await _tap(tester, _key('publish-choose-series'));
      expect(env.location, '/servant-series');
      expect(find.text('Nouvelle série'), findsOneWidget);
      env.router.pop();
      await _settle(tester);
      await _tap(tester, _key('publish-choose-podcast'));
      expect(env.location, '/servant-series');
      expect(find.text('Nouveau podcast'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('série en cours : carte « Reprendre » et brouillons dans la liste', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), mySeriesList: [
        const ServantSeries(id: 'sr-1', title: 'La foi', type: 'SERIES', teachingCount: 5, publishedCount: 2),
        const ServantSeries(id: 'sr-2', title: 'Finie', type: 'SERIES', teachingCount: 2, publishedCount: 2),
      ]);
      final env = await _pump(tester, repo);
      expect(_key('servant-resume-sr-1'), findsOneWidget);
      expect(_key('servant-resume-sr-2'), findsNothing);
      expect(find.text('« La foi » : 3 épisodes en brouillon'), findsOneWidget);
      await _tap(tester, find.descendant(of: _key('servant-space-tabs'), matching: find.text('Séries')));
      expect(find.text('5 messages · 3 brouillons'), findsOneWidget);
      await _tap(tester, _key('servant-resume-sr-1'));
      expect(env.location, '/servant-series');
      await _done(tester);
    });

    testWidgets('suspendu : lecture seule, bandeau avec le motif, pas de Publier, messages visibles sans actions', (tester) async {
      final repo = FakeServantRepository(
        me: profile(status: 'SUSPENDED', note: 'Signalements répétés', suspensionReason: 'ADMIN'),
        channelData: channel(can: false, reason: 'SUSPENDED', msg: 'Votre profil de serviteur est suspendu : vous ne pouvez pas publier.'),
        myTeachings: [teachingOf('v', title: 'En ligne C', status: 'PUBLISHED', visibility: 'SUSPENDED')],
      );
      await _pump(tester, repo);
      expect(_key('servant-suspended'), findsOneWidget);
      expect(_key('servant-publish'), findsNothing);
      expect(find.text('En ligne C'), findsOneWidget);
      expect(find.text('Masqué (profil non validé)'), findsOneWidget);
      await _tap(tester, find.text('En ligne C'));
      expect(find.text('Modifier'), findsNothing, reason: 'lecture seule : aucune action');
      expect(_key('servant-new-series'), findsNothing);
      await _done(tester);
    });

    testWidgets('en revérification : bandeau avec le motif de l’API, aucun bouton Publier', (tester) async {
      final repo = FakeServantRepository(
        me: profile(),
        channelData: channel(can: false, reason: 'PENDING', msg: 'Votre profil de serviteur est en cours de vérification : vous pourrez publier dès sa validation.'),
      );
      await _pump(tester, repo);
      expect(_key('servant-readonly'), findsOneWidget);
      expect(find.textContaining('en cours de vérification'), findsOneWidget);
      expect(_key('servant-publish'), findsNothing);
      await _done(tester);
    });

    testWidgets('actions : publier un brouillon, archiver un message en ligne, supprimer un brouillon (confirmation)', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), myTeachings: [
        teachingOf('d', title: 'Brouillon A'),
        teachingOf('v', title: 'En ligne C', status: 'PUBLISHED', visibility: 'VISIBLE'),
      ]);
      await _pump(tester, repo);
      await _tap(tester, find.text('Brouillon A'));
      expect(_key('act-edit'), findsOneWidget);
      expect(_key('act-publish'), findsOneWidget);
      expect(_key('act-archive'), findsNothing);
      await _tap(tester, _key('act-publish'));
      expect(repo.published, ['d']);
      expect(find.text('Message publié.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      await _tap(tester, find.text('En ligne C'));
      expect(_key('act-delete'), findsNothing, reason: 'seuls les brouillons se suppriment');
      expect(_key('act-publish'), findsNothing);
      await _tap(tester, _key('act-archive'));
      expect(repo.archived, ['v']);
      await tester.pump(const Duration(seconds: 5));

      await _tap(tester, find.text('Brouillon A'));
      await _tap(tester, _key('act-delete'));
      expect(find.text('Supprimer ce brouillon ?'), findsOneWidget);
      expect(repo.deleted, isEmpty);
      await _tap(tester, _key('servant-confirm'));
      expect(repo.deleted, ['d']);
      await _done(tester);
    });

    testWidgets('modifier ouvre le formulaire du message', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), myTeachings: [teachingOf('d', title: 'Brouillon A')]);
      final env = await _pump(tester, repo);
      await _tap(tester, find.text('Brouillon A'));
      await _tap(tester, _key('act-edit'));
      expect(env.location, '/servant-publish');
      expect(find.text('Modifier le message'), findsOneWidget);
      expect(find.text('Brouillon A'), findsOneWidget, reason: 'champs préremplis');
      await _done(tester);
    });

    testWidgets('séries et podcasts : listes par onglet, une série s’ouvre sur sa page, nouvelle série par le parcours', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), mySeriesList: [
        const ServantSeries(id: 'sr-1', title: 'La foi', type: 'SERIES', teachingCount: 3, publishedCount: 3),
        const ServantSeries(id: 'sr-3', title: 'Matin', type: 'PODCAST', teachingCount: 1, publishedCount: 1),
      ]);
      final env = await _pump(tester, repo);
      await _tap(tester, find.descendant(of: _key('servant-space-tabs'), matching: find.text('Séries')));
      expect(find.text('La foi'), findsOneWidget);
      expect(find.text('Matin'), findsNothing, reason: 'les podcasts ont leur onglet');
      expect(find.text('3 messages'), findsOneWidget);
      await _tap(tester, find.text('La foi'));
      expect(env.location, '/servant-shelf/sr-1');
      env.router.pop();
      await _settle(tester);

      await _tap(tester, _key('servant-new-series'));
      expect(_key('sbatch-title'), findsOneWidget);
      env.router.pop();
      await _settle(tester);
      await _tap(tester, find.descendant(of: _key('servant-space-tabs'), matching: find.text('Podcasts')));
      await _tap(tester, find.text('Matin'));
      expect(env.location, '/servant-shelf/sr-3');
      expect(repo.createdSeries, isEmpty);
      await _done(tester);
    });

    testWidgets('beaucoup de messages : la carte, les chiffres et les onglets restent fixes, seule la liste défile', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), myTeachings: [
        for (var i = 0; i < 30; i++) teachingOf('m$i', title: 'Message $i', status: 'PUBLISHED', visibility: 'VISIBLE'),
      ]);
      await _pump(tester, repo);
      final card = tester.getRect(_key('servant-space-card'));
      final tabs = tester.getRect(_key('servant-space-tabs'));
      final firstRow = tester.getRect(find.text('Message 0'));
      await tester.drag(find.text('Message 2'), const Offset(0, -500));
      await _settle(tester);
      expect(tester.getRect(_key('servant-space-card')), card, reason: 'la carte ne bouge pas');
      expect(tester.getRect(_key('servant-space-tabs')), tabs, reason: 'les onglets ne bougent pas');
      expect(find.descendant(of: find.byKey(FixedHeaderPage.headerKey), matching: _key('servant-space-card')), findsOneWidget);
      final moved = find.text('Message 0').evaluate().isEmpty || tester.getRect(find.text('Message 0')).top < firstRow.top;
      expect(moved, isTrue, reason: 'la liste a défilé sous l’en-tête');
      // Changer d'onglet garde l'en-tête en place
      await _tap(tester, find.descendant(of: _key('servant-space-tabs'), matching: find.text('Séries')));
      expect(tester.getRect(_key('servant-space-card')), card);
      await _done(tester);
    });

    testWidgets('page publique et profil dans l’en-tête, au-dessus de la liste', (tester) async {
      await _pump(tester, FakeServantRepository(me: profile(), channelData: channel(), myTeachings: [teachingOf('d', title: 'Brouillon A')]));
      final page = tester.getRect(_key('servant-view-page'));
      expect(page.bottom, lessThan(tester.getRect(_key('servant-publish')).top));
      expect(tester.getRect(_key('servant-edit-profile')).top, page.top);
      await _done(tester);
    });

    testWidgets('le lien vers la page publique reste là', (tester) async {
      final env = await _pump(tester, FakeServantRepository(me: profile(), channelData: channel()));
      await _tap(tester, _key('servant-view-page'));
      expect(env.location, '/servants/prophete-jean-k');
      await _done(tester);
    });
  });

  group('Publier', () {
    final threeThemes = [
      ThemeInfo(id: 'th-1', slug: 'foi', name: 'Foi'),
      ThemeInfo(id: 'th-2', slug: 'priere', name: 'Prière'),
      ThemeInfo(id: 'th-3', slug: 'famille', name: 'Famille'),
      ThemeInfo(id: 'th-4', slug: 'guerison', name: 'Guérison'),
    ];

    FakeServantRepository repoWith({ServantChannel? channel, List<ServantSeries>? series}) => FakeServantRepository(
          me: profile(),
          channelData: channel ?? const ServantChannel(canPublish: true),
          themeList: threeThemes,
          mySeriesList: series,
        );

    testWidgets('vidéo de plus de 30 minutes : refusée avant tout envoi, message clair', (tester) async {
      final repo = repoWith();
      final picker = FakeMediaPicker(files: {ServantMediaKind.video: _picked('culte.mp4', size: 200 * 1024 * 1024, duration: 1900, type: 'video/mp4')});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-video'));
      expect(find.text('Votre vidéo dépasse 30 minutes.'), findsOneWidget);
      expect(repo.uploads, isEmpty, reason: 'rien ne part');
      expect(_key('publish-file'), findsNothing);
      await _done(tester);
    });

    testWidgets('audio de plus de 90 minutes et fichier trop lourd : refusés avec leur message', (tester) async {
      final repo = repoWith();
      final picker = FakeMediaPicker(files: {ServantMediaKind.audio: _picked('long.mp3', duration: 6000)});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      expect(find.text('Votre audio dépasse 90 minutes.'), findsOneWidget);
      picker.files[ServantMediaKind.audio] = _picked('gros.mp3', size: 400 * 1024 * 1024, duration: 60);
      await _tap(tester, _key('publish-pick-audio'));
      expect(find.textContaining('trop lourd'), findsOneWidget);
      picker.files[ServantMediaKind.audio] = _picked('abime.mp3');
      await _tap(tester, _key('publish-pick-audio'));
      expect(find.textContaining('illisible'), findsOneWidget);
      expect(repo.uploads, isEmpty);
      await _done(tester);
    });

    testWidgets('limites lues dans la réponse (vidéo à 10 min pour ce pays)', (tester) async {
      final repo = repoWith(channel: const ServantChannel(canPublish: true, limits: ServantLimits(videoMaxSec: 600)));
      final picker = FakeMediaPicker(files: {ServantMediaKind.video: _picked('v.mp4', duration: 700, type: 'video/mp4')});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      expect(find.text('10 min maximum'), findsOneWidget);
      await _tap(tester, _key('publish-pick-video'));
      expect(find.text('Votre vidéo dépasse 10 minutes.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('parcours complet : envoi, traitement puis prêt, formulaire, publication avec série créée', (tester) async {
      final repo = repoWith();
      repo.mediaReplies = [
        const ServantMedia(id: 'm-1', kind: ServantMediaKind.audio, status: ServantMediaStatus.processing),
        const ServantMedia(id: 'm-1', kind: ServantMediaKind.audio, status: ServantMediaStatus.processing),
        const ServantMedia(id: 'm-1', kind: ServantMediaKind.audio, status: ServantMediaStatus.ready, durationSec: 1203),
      ];
      final picker = FakeMediaPicker(files: {ServantMediaKind.audio: _picked('culte.mp3', duration: 1203)});
      final env = await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      expect(repo.uploads, [(ServantMediaKind.audio, '/tmp/culte.mp3')]);
      expect(find.text('culte.mp3'), findsOneWidget);
      expect(find.textContaining('Conversion en cours'), findsOneWidget);
      expect(_key('publish-processing-note'), findsOneWidget, reason: 'on explique que le message apparaîtra après la conversion');
      expect(find.textContaining('dès la fin de la conversion'), findsWidgets);

      // Le suivi interroge GET /me/servant/media/:id toutes les 3 s jusqu'à READY
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(repo.mediaPolls, greaterThanOrEqualTo(2));
      expect(find.text('Fichier prêt.'), findsOneWidget);
      expect(_key('publish-processing-note'), findsNothing);

      // Titre trop court : rien n'est créé
      await tester.enterText(_key('publish-title'), 'a');
      await _tap(tester, _key('publish-now'));
      expect(find.textContaining('titre d’au moins 2'), findsOneWidget);
      expect(repo.created, isEmpty);

      await tester.enterText(_key('publish-title'), 'Le chemin de la foi');
      await tester.enterText(_key('publish-description'), 'Un message pour tous.');
      await _tap(tester, _key('publish-language'));
      await _tap(tester, find.text('English'));
      // Thèmes : trois au maximum
      for (final s in ['foi', 'priere', 'famille', 'guerison']) {
        await _tap(tester, _key('publish-theme-$s'));
      }
      await _tap(tester, find.text('Nouvelle'));
      await _tap(tester, find.descendant(of: _key('publish-new-type'), matching: find.text('Podcast')));
      await tester.enterText(_key('publish-new-series-title'), 'Mon podcast');
      await _tap(tester, _key('publish-now'));

      expect(repo.created, hasLength(1));
      final input = repo.created.single;
      expect(input.title, 'Le chemin de la foi');
      expect(input.description, 'Un message pour tous.');
      expect(input.language, 'en');
      expect(input.mediaId, 'm-1');
      expect(input.publish, isTrue);
      expect(input.themeIds, ['th-1', 'th-2', 'th-3'], reason: 'trois thèmes au maximum');
      expect(input.seriesId, isNull);
      expect(input.newSeries!.type, 'PODCAST');
      expect(input.newSeries!.title, 'Mon podcast');
      expect(env.location, '/space', reason: 'retour à Mon espace');
      expect(find.text('Message publié.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('publier pendant le traitement : permis, avec le message explicatif', (tester) async {
      final repo = repoWith();
      repo.mediaReplies = [const ServantMedia(id: 'm-1', status: ServantMediaStatus.processing)];
      final picker = FakeMediaPicker(files: {ServantMediaKind.audio: _picked('culte.mp3', duration: 600)});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      await tester.enterText(_key('publish-title'), 'Message du matin');
      await _tap(tester, _key('publish-now'));
      expect(repo.created.single.publish, isTrue);
      expect(find.text('Message publié. Il apparaîtra dès la fin de la conversion.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _done(tester);
    });

    testWidgets('brouillon, série existante, pochette envoyée comme image', (tester) async {
      final repo = repoWith(series: [const ServantSeries(id: 'sr-1', title: 'La foi', type: 'SERIES', teachingCount: 2)]);
      final picker = FakeMediaPicker(files: {
        ServantMediaKind.audio: _picked('culte.mp3', duration: 600),
        ServantMediaKind.image: _picked('pochette.jpg', size: 100 * 1024, type: 'image/jpeg'),
      });
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      await _tap(tester, _key('publish-pick-cover'));
      expect(repo.uploads.last.$1, ServantMediaKind.image);
      expect(find.text('pochette.jpg'), findsOneWidget);
      await tester.enterText(_key('publish-title'), 'Mon brouillon');
      await tester.tap(find.text('Existante'));
      await _settle(tester);
      await _tap(tester, _key('publish-series-sr-1'));
      await _tap(tester, _key('publish-draft'));
      final input = repo.created.single;
      expect(input.publish, isFalse);
      expect(input.seriesId, 'sr-1');
      expect(input.coverId, 'img-1');
      expect(input.newSeries, isNull);
      expect(find.text('Brouillon enregistré.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _done(tester);
    });

    testWidgets('fichier choisi : thèmes en pastilles à leur taille, Publier et Brouillon fixés en bas', (tester) async {
      final repo = repoWith();
      final picker = FakeMediaPicker(files: {ServantMediaKind.audio: _picked('culte.mp3', duration: 600)});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      final foi = tester.getRect(_key('publish-theme-foi'));
      final priere = tester.getRect(_key('publish-theme-priere'));
      expect(foi.width, lessThan(200), reason: 'une pastille ne prend pas toute la largeur');
      expect(priere.top, foi.top, reason: 'les thèmes sont côte à côte');
      // La barre d'actions reste en bas de l'écran, sans défiler
      expect(tester.getRect(_key('publish-now')).bottom, greaterThan(700));
      expect(tester.getRect(_key('publish-draft')).center.dy, closeTo(tester.getRect(_key('publish-now')).center.dy, 0.5));
      await _done(tester);
    });

    testWidgets('pochette trop lourde : refusée localement', (tester) async {
      final repo = repoWith();
      final picker = FakeMediaPicker(files: {
        ServantMediaKind.audio: _picked('culte.mp3', duration: 600),
        ServantMediaKind.image: _picked('grosse.png', size: 8 * 1024 * 1024, type: 'image/png'),
      });
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-audio'));
      await _tap(tester, _key('publish-pick-cover'));
      expect(_key('publish-cover-error'), findsOneWidget);
      expect(repo.uploads.map((u) => u.$1), [ServantMediaKind.audio], reason: 'la pochette ne part pas');
      await _done(tester);
    });

    testWidgets('sans fichier : seul le choix du fichier ; fichier en échec : message de l’API, on peut changer', (tester) async {
      final repo = repoWith();
      repo.mediaReplies = [const ServantMedia(id: 'm-1', status: ServantMediaStatus.failed, error: 'Fichier illisible ou corrompu.')];
      final picker = FakeMediaPicker(files: {ServantMediaKind.audio: _picked('casse.mp3', duration: 600)});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      // Sans fichier, seul le choix du fichier est proposé : ni formulaire ni bouton Publier
      expect(_key('publish-now'), findsNothing);
      expect(_key('publish-title'), findsNothing);
      await _tap(tester, _key('publish-pick-audio'));
      expect(find.text('Fichier illisible ou corrompu.'), findsOneWidget);
      expect(tester.widget<PrimaryButton>(_key('publish-now')).onPressed, isNull);
      await _tap(tester, _key('publish-change-file'));
      expect(_key('publish-pick-audio'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('envoi refusé par l’API : message affiché, rien n’est créé', (tester) async {
      final repo = repoWith()..uploadError = ApiException('Votre vidéo dépasse 30 minutes.', 400);
      final picker = FakeMediaPicker(files: {ServantMediaKind.video: _picked('v.mp4', duration: 900, type: 'video/mp4')});
      await _pump(tester, repo, location: '/servant-publish', picker: picker);
      await _tap(tester, _key('publish-pick-video'));
      expect(find.text('Votre vidéo dépasse 30 minutes.'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _done(tester);
    });

    testWidgets('enregistrer un audio : durée connue, envoyé comme un fichier', (tester) async {
      final repo = repoWith();
      final voice = _FakeVoice(const RecordedMedia(format: TestimonyFormat.voice, path: '/tmp/rec.m4a', durationSec: 42, mime: 'audio/mp4', sizeBytes: 300000));
      await _pump(tester, repo, location: '/servant-publish', voice: voice.call);
      await _tap(tester, _key('publish-record-audio'));
      await _tap(tester, _key('record-start'));
      await tester.pump(const Duration(seconds: 2));
      await _tap(tester, _key('record-stop'));
      expect(repo.uploads, [(ServantMediaKind.audio, '/tmp/rec.m4a')]);
      expect(find.text('Fichier prêt.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('micro refusé : explication, rien n’est envoyé', (tester) async {
      final repo = repoWith();
      final voice = _FakeVoice(null, granted: false);
      await _pump(tester, repo, location: '/servant-publish', voice: voice.call);
      await _tap(tester, _key('publish-record-audio'));
      await _tap(tester, _key('record-start'));
      expect(find.textContaining('accès au micro'), findsOneWidget);
      expect(repo.uploads, isEmpty);
      await _done(tester);
    });

    testWidgets('non autorisé à publier : le motif de l’API, pas de formulaire', (tester) async {
      final repo = repoWith(channel: const ServantChannel(canPublish: false, reason: 'SUSPENDED', reasonMessage: 'Votre profil de serviteur est suspendu : vous ne pouvez pas publier.'));
      await _pump(tester, repo, location: '/servant-publish');
      expect(_key('servant-publish-blocked'), findsOneWidget);
      expect(find.textContaining('suspendu'), findsOneWidget);
      expect(_key('publish-pick-audio'), findsNothing);
      await _done(tester);
    });

    testWidgets('modifier un message : champs préremplis, seuls les champs changés partent', (tester) async {
      final repo = FakeServantRepository(
        me: profile(),
        channelData: const ServantChannel(canPublish: true),
        themeList: threeThemes,
        myTeachings: [teachingOf('d', title: 'Brouillon A', series: {'id': 'sr-1', 'title': 'La foi', 'type': 'SERIES'})],
        mySeriesList: [const ServantSeries(id: 'sr-1', title: 'La foi', teachingCount: 1)],
      );
      await _pump(tester, repo, location: '/servant-publish?edit=d');
      expect(find.text('Modifier le message'), findsOneWidget);
      expect(_key('publish-pick-audio'), findsNothing, reason: 'le fichier ne se change pas en modification');
      expect(find.text('Brouillon A'), findsOneWidget);
      await tester.enterText(_key('publish-title'), 'Titre corrigé');
      await _tap(tester, _key('publish-save'));
      expect(repo.patches, hasLength(1));
      final patch = repo.patches.single;
      expect(patch['id'], 'd');
      expect(patch['title'], 'Titre corrigé');
      expect(patch['themeIds'], isNull, reason: 'thèmes non touchés : ils restent');
      expect(patch['seriesId'], 'sr-1');
      expect(patch['clearSeries'], isFalse);
      await tester.pump(const Duration(seconds: 5));
      await _done(tester);
    });
  });

  group('Page d’une série', () {
    ServantChannel channel({bool can = true, String? msg, String? reason}) => ServantChannel(canPublish: can, reason: reason, reasonMessage: msg);
    final ref = {'id': 'sr-1', 'title': 'La foi', 'type': 'SERIES'};
    FakeServantRepository repoWith({List<ServantTeaching>? episodes, ServantSeries? series, bool can = true}) {
      final r = FakeServantRepository(
        me: profile(),
        channelData: channel(can: can, reason: can ? null : 'SUSPENDED', msg: can ? null : 'Suspendu'),
        mySeriesList: [series ?? const ServantSeries(id: 'sr-1', title: 'La foi', description: 'Trois messages sur la foi', type: 'SERIES', teachingCount: 3, publishedCount: 2)],
      );
      r.episodesBySeries['sr-1'] = episodes ??
          [
            ServantTeaching.fromJson({...teachingJson('e1', title: 'Croire', status: 'PUBLISHED', visibility: 'VISIBLE', series: ref), 'episodeNumber': 1}),
            ServantTeaching.fromJson({...teachingJson('e2', title: 'Agir', status: 'PUBLISHED', visibility: 'VISIBLE', series: ref), 'episodeNumber': 2}),
            ServantTeaching.fromJson({...teachingJson('e3', title: 'Persévérer', series: ref), 'episodeNumber': 3}),
          ];
      return r;
    }

    testWidgets('carte, épisodes dans l’ordre avec leur état, menu de chaque épisode', (tester) async {
      final repo = repoWith();
      final env = await _pump(tester, repo, location: '/servant-shelf/sr-1');
      expect(find.text('La foi'), findsWidgets);
      expect(find.text('3 épisodes · 2 en ligne · 1 brouillon'), findsOneWidget);
      expect(find.text('Trois messages sur la foi'), findsOneWidget);
      final y1 = tester.getTopLeft(find.text('Croire')).dy;
      final y3 = tester.getTopLeft(find.text('Persévérer')).dy;
      expect(y1, lessThan(y3));
      expect(find.textContaining('Épisode 3'), findsOneWidget);
      expect(_key('shelf-delete'), findsNothing, reason: 'une série non vide ne se supprime pas');

      // Menu d'un épisode en brouillon : publier
      await _tap(tester, find.text('Persévérer'));
      expect(_key('act-edit'), findsOneWidget);
      await _tap(tester, _key('act-publish'));
      expect(repo.published, ['e3']);
      await tester.pump(const Duration(seconds: 5));
      // Menu d'un épisode en ligne : modifier
      await _tap(tester, find.text('Croire'));
      expect(_key('act-archive'), findsOneWidget);
      await _tap(tester, _key('act-edit'));
      expect(env.location, '/servant-publish');
      await _done(tester);
    });

    testWidgets('brouillons : « Publier » d’un coup', (tester) async {
      final repo = repoWith();
      await _pump(tester, repo, location: '/servant-shelf/sr-1');
      expect(find.text('1 épisode attend en brouillon.'), findsOneWidget);
      await _tap(tester, _key('shelf-publish-drafts'));
      expect(repo.seriesPublishes.single.$1, 'sr-1');
      expect(repo.seriesPublishes.single.$2, isNull, reason: 'tous les brouillons de la série');
      await _done(tester);
    });

    testWidgets('changer l’ordre : glisser puis enregistrer (tous les épisodes)', (tester) async {
      final repo = repoWith();
      await _pump(tester, repo, location: '/servant-shelf/sr-1');
      await _tap(tester, _key('shelf-reorder'));
      expect(find.text('Maintenez ≡ et glissez les épisodes, puis enregistrez.'), findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(_key('order-handle-0')));
      await tester.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 16));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _settle(tester);
      await _tap(tester, _key('order-save'));
      expect(repo.reorders.single.$1, 'sr-1');
      expect(repo.reorders.single.$2.toSet(), {'e1', 'e2', 'e3'});
      expect(repo.reorders.single.$2.first, 'e2', reason: 'le 1er épisode a été glissé plus bas');
      expect(find.text('Ordre enregistré.'), findsOneWidget);
      expect(_key('order-save'), findsNothing);
      await _done(tester);
    });

    testWidgets('modifier la série : champs préremplis, enregistrés', (tester) async {
      final repo = repoWith();
      await _pump(tester, repo, location: '/servant-shelf/sr-1');
      await _tap(tester, _key('shelf-edit'));
      expect(find.text('Modifier la série'), findsOneWidget);
      expect((tester.widget<CupertinoTextField>(_key('series-edit-title'))).controller!.text, 'La foi');
      await tester.enterText(_key('series-edit-title'), 'La foi vivante');
      await tester.enterText(_key('series-edit-description'), 'Nouvelle description');
      await _tap(tester, _key('series-edit-save'));
      expect(repo.updatedSeries.single, {'id': 'sr-1', 'title': 'La foi vivante', 'description': 'Nouvelle description', 'language': 'fr', 'coverId': null});
      expect(find.text('Modifications enregistrées.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('série vide : supprimable (confirmation), retour à Mon espace', (tester) async {
      final repo = repoWith(episodes: const [], series: const ServantSeries(id: 'sr-1', title: 'Vide', type: 'PODCAST'));
      final env = await _pump(tester, repo, location: '/servant-shelf/sr-1');
      expect(find.text('Aucun épisode pour le moment'), findsOneWidget);
      expect(_key('shelf-reorder'), findsNothing);
      await _tap(tester, _key('shelf-delete'));
      await _tap(tester, _key('servant-confirm'));
      expect(repo.deletedSeries, ['sr-1']);
      expect(env.location, '/space');
      await _done(tester);
    });

    testWidgets('lecture seule : épisodes visibles, aucune action', (tester) async {
      await _pump(tester, repoWith(can: false), location: '/servant-shelf/sr-1');
      expect(find.text('Croire'), findsOneWidget);
      expect(_key('shelf-add'), findsNothing);
      expect(_key('shelf-edit'), findsNothing);
      expect(_key('shelf-publish-drafts'), findsNothing);
      await _tap(tester, find.text('Croire'));
      expect(_key('act-edit'), findsNothing);
      await _done(tester);
    });
  });

  group('Série ou podcast', () {
    /// Fait défiler l'étape des épisodes jusqu'à [f] (les cartes hors de l'écran ne sont pas construites).
    Future<void> reveal(WidgetTester tester, Finder f) async {
      final list = find.descendant(of: find.byKey(const PageStorageKey<Object>('sbatch-episodes')), matching: find.byType(Scrollable)).first;
      final state = tester.state<ScrollableState>(list);
      state.position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(f, 250, scrollable: list);
      await tester.pump(const Duration(milliseconds: 300));
    }

    ServantChannel channel() => const ServantChannel(canPublish: true, limits: ServantLimits(videoMaxSec: 1800));
    final theme = ThemeInfo(id: 'th-1', name: 'Foi', slug: 'foi');

    testWidgets('parcours complet : la série une fois, plusieurs fichiers, un titre et une description chacun, tout publier', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel(), themeList: [theme]);
      final picker = FakeMediaPicker(many: {
        ServantMediaKind.audio: [_picked('02-le-pardon.mp3', duration: 1500), _picked('01_la-foi.mp3', duration: 1200), _picked('03.mp3', duration: 900)],
      });
      final env = await _pump(tester, repo, location: '/servant-series?type=SERIES', picker: picker);
      expect(find.text('Étape 1 sur 3 · La série'), findsOneWidget);

      // Étape 1 : nom obligatoire
      await _tap(tester, _key('sbatch-next'));
      expect(find.text('Donnez un titre d’au moins 2 caractères.'), findsOneWidget);
      expect(repo.createdSeries, isEmpty);
      await tester.enterText(_key('sbatch-title'), 'La foi qui agit');
      await tester.enterText(_key('sbatch-description'), 'Une série en trois parties');
      await _tap(tester, _key('sbatch-theme-foi'));
      await _tap(tester, _key('sbatch-next'));
      expect(repo.createdSeriesInputs.single, {'type': 'SERIES', 'title': 'La foi qui agit', 'description': 'Une série en trois parties', 'language': 'fr', 'coverId': null});
      expect(find.text('Étape 2 sur 3 · Les épisodes'), findsOneWidget);

      // Étape 2 : plusieurs fichiers d'un coup, rangés par numéro, titres tirés des noms
      await _tap(tester, _key('sbatch-add-audio'));
      await _settle(tester);
      expect(picker.picks, [ServantMediaKind.audio]);
      expect(find.textContaining('Épisode 1', findRichText: true), findsOneWidget);
      String textOf(String k) => (tester.widget<CupertinoTextField>(_key(k))).controller!.text;
      expect(textOf('sbatch-ep-title-0'), 'La foi');
      expect(textOf('sbatch-ep-title-1'), 'Le pardon');
      await reveal(tester, _key('sbatch-ep-title-2'));
      expect(find.textContaining('Épisode 3', findRichText: true), findsOneWidget);
      expect(textOf('sbatch-ep-title-2'), '');
      expect(_key('sbatch-todo-2'), findsOneWidget, reason: 'sans titre : à compléter');
      // Chaque fichier arrivé devient un brouillon de la série, avec les réglages de la série
      expect(repo.created, hasLength(3));
      expect(repo.created.every((c) => c.seriesId == 'sr-new' && !c.publish && c.themeIds.contains('th-1')), isTrue);
      expect(repo.created.map((c) => c.title).toSet(), {'La foi', 'Le pardon', 'Épisode 3'});
      expect(find.text('Envoyé et enregistré en brouillon.'), findsWidgets);

      // Description saisie : enregistrée peu après
      await reveal(tester, _key('sbatch-ep-desc-0'));
      await tester.enterText(_key('sbatch-ep-desc-0'), 'Croire et agir');
      await tester.pump(const Duration(milliseconds: 1500));
      await _settle(tester);
      expect(repo.patches.any((p) => p['description'] == 'Croire et agir' && p['title'] == null), isTrue);

      // Étape 3 : un titre manque, publication bloquée avec la raison
      await _tap(tester, _key('sbatch-next'));
      expect(find.text('Étape 3 sur 3 · Vérifier et publier'), findsOneWidget);
      expect(find.text('Épisode 3 : ajoutez un titre.'), findsOneWidget);
      expect(tester.widget<PrimaryButton>(_key('sbatch-publish')).onPressed, isNull);
      await _tap(tester, _key('sbatch-review-2'));
      await reveal(tester, _key('sbatch-ep-title-2'));
      await tester.enterText(_key('sbatch-ep-title-2'), 'Persévérer');
      await _tap(tester, _key('sbatch-next'));
      expect(find.text('Publier les 3 épisodes'), findsOneWidget);
      expect(find.textContaining('3 nouveaux épisodes · '), findsOneWidget);
      await _tap(tester, _key('sbatch-publish'));
      expect(repo.patches.any((p) => p['title'] == 'Persévérer'), isTrue, reason: 'titre enregistré avant de publier');
      final order = repo.reorders.single;
      expect(order.$1, 'sr-new');
      expect(order.$2.toSet(), {'new', 'new-2', 'new-3'});
      expect(repo.seriesPublishes.single.$2, order.$2, reason: 'les épisodes de ce parcours, dans l’ordre choisi');
      expect(find.text('3 épisodes publiés.'), findsOneWidget);
      expect(env.location, '/space');
      await _done(tester);
    });

    testWidgets('un fichier trop long est refusé seul ; on le retire et on publie les autres', (tester) async {
      final repo = FakeServantRepository(me: profile(), channelData: channel());
      final picker = FakeMediaPicker(many: {
        ServantMediaKind.video: [_picked('a-bon.mp4', duration: 600, type: 'video/mp4'), _picked('b-long.mp4', duration: 2400, type: 'video/mp4')],
      });
      await _pump(tester, repo, location: '/servant-series?type=PODCAST', picker: picker);
      await tester.enterText(_key('sbatch-title'), 'Matin');
      await _tap(tester, _key('sbatch-next'));
      expect(repo.createdSeries.single, ('PODCAST', 'Matin'));
      await _tap(tester, _key('sbatch-add-video'));
      await _settle(tester);
      expect(repo.created, hasLength(1), reason: 'rien ne part pour le fichier refusé');
      expect(find.textContaining('30 min'), findsWidgets);
      await _tap(tester, _key('sbatch-next'));
      expect(find.text('Épisode 2 : le fichier n’a pas pu être envoyé ou lu. Réessayez ou retirez-le.'), findsOneWidget);
      await _tap(tester, _key('sbatch-review-1'));
      await reveal(tester, _key('sbatch-remove-1'));
      await _tap(tester, _key('sbatch-remove-1'));
      expect(find.text('Retirer cet épisode ?'), findsOneWidget);
      await _tap(tester, _key('sbatch-remove-confirm'));
      expect(repo.deleted, isEmpty, reason: 'pas de brouillon côté serveur pour un fichier refusé');
      await _tap(tester, _key('sbatch-next'));
      expect(find.text('Publier l’épisode'), findsOneWidget);
      await _tap(tester, _key('sbatch-publish'));
      expect(repo.seriesPublishes.single.$1, 'sr-new');
      expect(repo.seriesPublishes.single.$2, ['new']);
      await _done(tester);
    });

    testWidgets('reprendre une série : épisodes en ligne gardés, brouillons repris, nouveaux à la suite', (tester) async {
      final ref = {'id': 'sr-1', 'title': 'La foi', 'type': 'SERIES'};
      final repo = FakeServantRepository(me: profile(), channelData: channel(), mySeriesList: [
        const ServantSeries(id: 'sr-1', title: 'La foi', type: 'SERIES', teachingCount: 2, publishedCount: 1),
      ]);
      repo.episodesBySeries['sr-1'] = [
        teachingOf('p1', title: 'Déjà en ligne', status: 'PUBLISHED', visibility: 'VISIBLE', series: ref),
        teachingOf('d1', title: 'Le pardon', series: ref),
      ];
      final picker = FakeMediaPicker(many: {ServantMediaKind.audio: [_picked('la-grace.mp3', duration: 300)]});
      await _pump(tester, repo, location: '/servant-series?series=sr-1', picker: picker);
      expect(find.text('Ajouter des épisodes'), findsWidgets);
      expect(find.text('Étape 2 sur 3 · Les épisodes'), findsOneWidget);
      expect(find.text('1 épisode déjà en ligne : les nouveaux viennent à la suite.'), findsOneWidget);
      expect(find.textContaining('Épisode 2', findRichText: true), findsOneWidget);
      expect(_key('sbatch-back'), findsNothing, reason: 'on arrive directement aux épisodes');
      await reveal(tester, _key('sbatch-add-audio'));
      await _tap(tester, _key('sbatch-add-audio'));
      await _settle(tester);
      await reveal(tester, find.textContaining('Épisode 3', findRichText: true));
      expect(find.textContaining('Épisode 3', findRichText: true), findsOneWidget);
      expect(repo.created.single.seriesId, 'sr-1');
      await _tap(tester, _key('sbatch-next'));
      await _tap(tester, _key('sbatch-draft'));
      expect(repo.reorders.single.$1, 'sr-1');
      expect(repo.reorders.single.$2, ['p1', 'd1', 'new']);
      expect(repo.seriesPublishes, isEmpty);
      expect(find.text('Brouillon enregistré. Reprenez-le quand vous voulez depuis Mon espace.'), findsOneWidget);
      await _done(tester);
    });
  });

  group('côté fidèle', () {
    PublicServant jean({bool isMine = false}) => PublicServant(
          id: 'sv-9',
          slug: 'prophete-jean-k',
          displayName: 'Prophète Jean K.',
          type: prophete,
          followers: 5,
          isMine: isMine,
          series: const [ServantShelf(id: 'sr-1', title: 'La foi', episodeCount: 4)],
          podcasts: const [ServantShelf(id: 'sr-2', title: 'Matin de grâce', type: 'PODCAST', episodeCount: 1)],
        );

    testWidgets('page publique : séries, podcasts et messages (?servantId=), la série s’ouvre', (tester) async {
      final repo = FakeServantRepository(pages: {'prophete-jean-k': jean()});
      final catalog = FakeCatalogRepository(byServant: {
        'sv-9': [servantTeaching('t-1', title: 'La foi qui déplace les montagnes')]
      });
      final env = await _pump(tester, repo, location: '/', home: const SizedBox.shrink(), catalog: catalog);
      unawaited(env.router.push('/servants/prophete-jean-k'));
      await _settle(tester);
      expect(find.text('SES SÉRIES'), findsOneWidget);
      expect(find.text('La foi'), findsOneWidget);
      expect(find.text('4 messages'), findsOneWidget);
      expect(find.text('SES PODCASTS'), findsOneWidget);
      expect(find.text('1 message'), findsOneWidget);
      expect(find.text('Ses messages'), findsOneWidget);
      expect(find.text('La foi qui déplace les montagnes'), findsOneWidget);
      expect(catalog.servantCalls, contains('sv-9'));
      // Une carte de serviteur montre son type, jamais une église
      expect(find.text('Prophète'), findsWidgets);
      await _tap(tester, _key('servant-shelf-sr-1'));
      expect(env.location, '/explore/series/sr-1');
      await _done(tester);
    });

    testWidgets('page publique sans message : phrase claire', (tester) async {
      final repo = FakeServantRepository(pages: {'prophete-jean-k': jean()});
      final env = await _pump(tester, repo, location: '/', home: const SizedBox.shrink());
      unawaited(env.router.push('/servants/prophete-jean-k'));
      await _settle(tester);
      expect(find.text('Aucun message pour le moment.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('suivre un serviteur : retenu pour « Abonnements » de la bibliothèque', (tester) async {
      final repo = FakeServantRepository(pages: {'prophete-jean-k': jean()});
      final env = await _pump(tester, repo, location: '/', home: const SizedBox.shrink());
      unawaited(env.router.push('/servants/prophete-jean-k'));
      await _settle(tester);
      await _tap(tester, _key('servant-follow'));
      expect(repo.follows, ['sv-9']);
      expect(env.container.read(followedServantsProvider).single.displayName, 'Prophète Jean K.');
      env.router.go('/library');
      await _settle(tester);
      await _tap(tester, find.text('Abonnements'));
      expect(_key('library-servants'), findsOneWidget);
      expect(find.text('SERVITEURS DE DIEU'), findsOneWidget);
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      await _tap(tester, _key('library-servant-sv-9'));
      expect(env.location, '/servants/prophete-jean-k', reason: 'ouvre la page serviteur, pas une église');
      await _done(tester);
    });

    test('fil « Abonnements » de l’accueil : les messages des serviteurs suivis y figurent, du plus récent au plus ancien', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final older = servantTeaching('old', title: 'Ancien');
      final newer = Teaching(
        id: 'new',
        title: 'Récent',
        bibleReferences: const [],
        publishedAt: DateTime(2026, 12, 15),
        preacher: older.preacher,
        servant: older.servant,
        branchId: 'b',
        branchName: 'B',
        org: older.org,
      );
      final catalog = FakeCatalogRepository(byServant: {
        'sv-9': [older, newer]
      });
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), catalogProvider.overrideWithValue(catalog)]);
      addTearDown(c.dispose);
      c.read(followedServantsProvider.notifier).set(older.servant!, true);
      final feed = await c.read(followedFeedProvider.future);
      expect(feed.map((t) => t.id), ['new', 'old']);
      expect(catalog.servantCalls, ['sv-9']);
      // L'abonnement est gardé sur le téléphone
      final again = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(again.dispose);
      expect(again.read(followedServantsProvider).single.slug, 'prophete-jean-k');
      again.read(followedServantsProvider.notifier).set(older.servant!, false);
      expect(again.read(followedServantsProvider), isEmpty);
    });

    testWidgets('carte de message de serviteur : nom, type vérifié, jamais « église »', (tester) async {
      final t = servantTeaching('t-1');
      await _pump(tester, FakeServantRepository(), location: '/', home: Consumer(builder: (_, ref, _) => PreacherChurchLine(teaching: t)));
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      expect(find.text('Prophète'), findsOneWidget);
      expect(find.byType(ChurchTag), findsNothing);
      expect(find.byType(ServantTag), findsOneWidget);
      await _done(tester);
    });

    testWidgets('menu du message : page du serviteur et signalement (pas pasteur ni église)', (tester) async {
      final t = servantTeaching('t-1');
      final catalog = FakeCatalogRepository();
      final env = await _pump(tester, FakeServantRepository(pages: {'prophete-jean-k': jean()}), location: '/', catalog: catalog, home: Consumer(builder: (ctx, ref, _) => CupertinoButton(key: const ValueKey('open-menu'), onPressed: () => showTeachingActions(ctx, ref, t), child: const Text('MENU'))));
      await _tap(tester, _key('open-menu'));
      expect(find.text('Voir la page de Prophète Jean K.'), findsOneWidget);
      expect(find.text('Signaler ce message'), findsOneWidget);
      expect(find.text('Voir le pasteur'), findsNothing);
      expect(find.textContaining('église'), findsNothing);
      await _tap(tester, find.text('Signaler ce message'));
      // Motif trop court refusé, puis envoyé
      await tester.enterText(_key('report-reason'), 'a');
      await _tap(tester, find.text('Envoyer'));
      expect(catalog.reported, isEmpty);
      await tester.enterText(_key('report-reason'), 'Propos qui divisent');
      await _tap(tester, find.text('Envoyer'));
      expect(catalog.reported, [('t-1', 'Propos qui divisent')]);
      await _done(tester);
      expect(env.location, '/');
    });

    testWidgets('signalement déjà fait (409) : message dédié', (tester) async {
      final t = servantTeaching('t-1');
      final catalog = FakeCatalogRepository(reportError: ApiException('Déjà signalé', 409));
      await _pump(tester, FakeServantRepository(), location: '/', catalog: catalog, home: Consumer(builder: (ctx, ref, _) => CupertinoButton(key: const ValueKey('report'), onPressed: () => reportServantTeaching(ctx, ref, t), child: const Text('R'))));
      await _tap(tester, _key('report'));
      await tester.enterText(_key('report-reason'), 'Propos qui divisent');
      await _tap(tester, find.text('Envoyer'));
      expect(find.text('Vous avez déjà signalé ce message.'), findsOneWidget);
      await _done(tester);
    });
  });
}

/// Enregistreur de voix factice : rend l'enregistrement prévu à l'arrêt.
class _FakeVoice implements VoiceRecorder {
  _FakeVoice(this.result, {this.granted = true});
  final RecordedMedia? result;
  final bool granted;
  VoiceRecorder call() => this;

  @override
  Stream<double> get level => const Stream.empty();
  @override
  Future<bool> start() async => granted;
  @override
  Future<RecordedMedia?> stop() async => result;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async {}
}

/// Client API qui note chaque appel (route, corps) et répond le minimum utile.
class _RecordingApi extends ApiClient {
  _RecordingApi() : super(TokenStore());
  final calls = <String>[];

  String _fmt(Map<String, dynamic>? q) => q == null ? '' : ' ${{...q}..removeWhere((_, v) => v == null)}';

  @override
  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    calls.add('GET $path${_fmt(query)}');
    return _reply<T>(path, get: true);
  }

  @override
  Future<T> post<T>(String path, [Object? body]) async {
    calls.add('POST $path${body == null ? '' : ' $body'}');
    return _reply<T>(path);
  }

  @override
  Future<T> patch<T>(String path, [Object? body]) async {
    calls.add('PATCH $path${body == null ? '' : ' $body'}');
    return _reply<T>(path);
  }

  @override
  Future<T> delete<T>(String path, [Object? body]) async {
    calls.add('DELETE $path');
    return null as T;
  }

  @override
  Future<T> upload<T>(String path, String filePath, {required String contentType, Map<String, String>? fields, String fileField = 'file', void Function(double progress)? onProgress}) async {
    calls.add('UPLOAD $path $filePath $fields');
    return {'id': 'm-1', 'kind': fields?['kind'], 'status': 'PROCESSING'} as T;
  }

  T _reply<T>(String path, {bool get = false}) {
    final Object body = !get ? {'id': 'x', 'title': 'x'} : switch (path) {
      '/me/servant/channel' => {'canPublish': true},
      '/me/servants/following' => {
          'items': [
            {'id': 'sv-1', 'slug': 'prophete-jean-k', 'displayName': 'Prophète Jean K.', 'type': {'name': 'Prophète'}, 'verified': true, 'followers': 3, 'followedAt': '2026-12-20T10:00:00Z'},
          ],
          'total': 1,
        },
      '/me/servant/series' || '/catalog/themes' => <Object>[],
      '/me/servant/teachings' => {'items': <Object>[], 'total': 0},
      _ when path.startsWith('/me/servant/media') => {'id': 'm-1', 'kind': 'AUDIO', 'status': 'READY'},
      _ when path.startsWith('/catalog/teachings') && !path.endsWith('/report') => {'items': <Object>[], 'total': 0},
      _ => {'id': 'x', 'title': 'x'},
    };
    return body as T;
  }
}
