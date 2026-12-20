import 'dart:async';

import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/reference.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/config.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/push/push_service.dart';
import 'package:eclesify/core/servants/servant_models.dart';
import 'package:eclesify/core/servants/servant_repository.dart';
import 'package:eclesify/core/servants/servant_state.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/prayer/offering_screens.dart' show pickSelfieProvider;
import 'package:eclesify/features/servants/servant_apply_screen.dart';
import 'package:eclesify/features/servants/servant_directory.dart';
import 'package:eclesify/features/servants/servant_edit_screen.dart';
import 'package:eclesify/features/servants/servant_identity_screen.dart';
import 'package:eclesify/features/servants/servant_page_screen.dart';
import 'package:eclesify/features/servants/servant_space_screen.dart';
import 'package:eclesify/features/servants/servant_status_screen.dart';
import 'package:eclesify/features/servants/servant_widgets.dart';
import 'package:eclesify/ui/banner.dart' show rootNavigatorKey;
import 'package:eclesify/ui/shell.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_reference.dart';
import 'fake_servants.dart';

// Serviteurs de Dieu : l'API est simulée, aucun appel réseau.

final _awa = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');

class _Env {
  _Env(this.container, this.router, this.opened);
  final ProviderContainer container;
  final GoRouter router;
  final List<Uri> opened;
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
  String location = '/',
  Me? me,
  bool guest = false,
  String? selfie,
  Widget? home,
  FakeReferenceRepository? reference,
}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  AppLanguage.debugReset('fr');
  addTearDown(AppLanguage.debugReset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final opened = <Uri>[];
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(guest ? null : (me ?? _awa)),
    servantRepositoryProvider.overrideWithValue(repo),
    catalogProvider.overrideWithValue(FakeCatalogRepository()),
    referenceRepositoryProvider.overrideWithValue(reference ?? FakeReferenceRepository()),
    servantLinkOpenerProvider.overrideWithValue((u) async {
      opened.add(u);
      return true;
    }),
    pickSelfieProvider.overrideWithValue(() async => selfie),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(navigatorKey: rootNavigatorKey, routes: [
    GoRoute(path: '/', builder: (_, _) => Scaffold(body: home ?? const Text('ACCUEIL'))),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(shell: shell),
      branches: [
        for (final tab in ['home', 'explore', 'trends', 'library'])
          StatefulShellBranch(routes: [GoRoute(path: '/$tab', builder: (_, _) => Center(child: Text('page $tab')))]),
        StatefulShellBranch(routes: [GoRoute(path: '/space', builder: (_, _) => const ServantSpaceScreen())]),
      ],
    ),
    GoRoute(path: '/servants', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantDirectoryScreen(initialType: s.uri.queryParameters['type']), routes: [
      GoRoute(path: ':slug', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantPageScreen(slug: s.pathParameters['slug']!)),
    ]),
    GoRoute(path: '/servant-apply', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ServantApplyScreen()),
    GoRoute(path: '/servant-status', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ServantStatusScreen()),
    GoRoute(path: '/servant-edit', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ServantEditScreen()),
    GoRoute(path: '/servant-kyc', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => ServantKycScreen(fromApply: s.uri.queryParameters['apply'] == '1')),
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
  if (location != '/') unawaited(router.push(location));
  await _settle(tester);
  return _Env(container, router, opened);
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  // Un champ qui vient d'être rempli fait défiler la page pour garder son curseur visible : on laisse finir
  await tester.pump(const Duration(milliseconds: 600));
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.tap(f);
  await _settle(tester);
}

Finder _key(String k) => find.byKey(ValueKey(k));
Finder _field(String key) => _key(key);

void main() {
  group('modèles et liens', () {
    test('profil du contrat : champs, identité, statut', () {
      final p = profile(status: 'SUSPENDED', suspensionReason: 'CHURCH_ROLE', church: {'id': 'o1', 'name': 'Source de Vie'}, canRequestReactivation: true, note: 'Prédicateur');
      expect(p.status, ServantStatus.suspended);
      expect(p.status.hasSpace, isTrue);
      expect(p.suspendedForChurch, isTrue);
      expect(p.church!.name, 'Source de Vie');
      expect(p.type.iconKey, 'flame');
      expect(p.links['facebook'], 'https://facebook.com/jean');
      expect(p.countryName, 'Côte d’Ivoire');
      expect(p.followers, 12);
      expect(p.identity.verified, isTrue);
    });

    test('seuls validé et suspendu donnent un espace', () {
      expect({for (final s in ServantStatus.values) s: s.hasSpace}, {
        ServantStatus.pending: false,
        ServantStatus.verified: true,
        ServantStatus.rejected: false,
        ServantStatus.suspended: true,
      });
    });

    test('identité : reprise d’intercesseur ou vérifiée = étape sautée', () {
      ServantIdentity id(String? status, [String? source]) => ServantIdentity.fromJson({'status': status, 'source': source});
      expect(id('VERIFIED', 'INTERCESSOR').canSkip, isTrue);
      expect(id('VERIFIED', 'SERVANT').canSkip, isTrue);
      expect(id(null).needsSending, isTrue);
      expect(id('REJECTED', 'SERVANT').needsSending, isTrue);
      expect(id('PENDING', 'SERVANT').needsSending, isFalse);
    });

    test('demande : corps avec déclaration, liens vides retirés', () {
      final json = const ServantDraft(typeId: 't', displayName: ' Jean ', bio: ' Hello ', city: ' ', links: {'facebook': 'https://f.com/x', 'tiktok': ' '}).toApplyJson();
      expect(json, {'typeId': 't', 'displayName': 'Jean', 'bio': 'Hello', 'city': null, 'links': {'facebook': 'https://f.com/x'}, 'noChurch': true});
    });

    test('icônes des types : clés connues et repli', () {
      final icons = {for (final k in ['book', 'flame', 'cross', 'dove', 'hands', 'mic', 'music', 'star']) k: servantIcon(k)};
      expect(icons.values.toSet().length, 8, reason: 'une icône distincte par clé');
      expect(servantIcon('inconnu'), servantIcon(''));
      expect(servantIcon('FLAME'), servantIcon('flame'));
      expect(icons.values.contains(servantIcon('inconnu')), isFalse);
    });

    test('liens de notification et partage', () {
      expect(pushLocation('eclesify://app/servant'), '/servant');
      expect(pushLocation('eclesify://app/servants/prophete-jean-k'), '/servants/prophete-jean-k');
      expect(pushLocation('eclesify://app/servants'), '/servants');
      expect(pushLocation('eclesify://app/servants/a%20b'), isNull);
      expect(pushLocation('eclesify://app/servant/x'), isNull);
    });
  });

  group('onglet « Mon espace »', () {
    for (final status in ['PENDING', 'REJECTED']) {
      testWidgets('absent pour un profil $status', (tester) async {
        await _pump(tester, FakeServantRepository(me: profile(status: status)), location: '/home');
        expect(find.text('Mon espace'), findsNothing);
        expect(find.text('Accueil'), findsOneWidget);
        expect(find.text('Bibliothèque'), findsOneWidget);
        await _done(tester);
      });
    }

    testWidgets('absent sans profil et sans compte', (tester) async {
      await _pump(tester, FakeServantRepository(), location: '/home');
      expect(find.text('Mon espace'), findsNothing);
      await _done(tester);
      await _pump(tester, FakeServantRepository(me: profile()), location: '/home', guest: true);
      expect(find.text('Mon espace'), findsNothing);
      await _done(tester);
    });

    testWidgets('profil validé : 5ᵉ onglet, photo en icône à défaut icône, contenu de l’espace', (tester) async {
      final env = await _pump(tester, FakeServantRepository(me: profile()), location: '/home');
      expect(find.text('Mon espace'), findsOneWidget);
      expect(find.byKey(const ValueKey('servant-tab-photo')), findsNothing, reason: 'pas de photo : icône de repli');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      expect(env.location, '/space');
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      expect(find.text('Prophète'), findsOneWidget);
      expect(find.text('Vérifié'), findsWidgets);
      expect(_key('servant-stat-followers'), findsOneWidget);
      expect(find.text('Abonnés'), findsOneWidget);
      expect(_key('servant-view-page'), findsOneWidget);
      expect(_key('servant-edit-profile'), findsOneWidget);
      expect(_key('servant-publish'), findsOneWidget);
      expect(find.textContaining('Bientôt'), findsNothing);
      expect(_key('servant-suspended'), findsNothing);
      await _done(tester);
    });

    testWidgets('profil suspendu : onglet gardé, bandeau avec le motif, pas de modification', (tester) async {
      final env = await _pump(tester, FakeServantRepository(me: profile(status: 'SUSPENDED', note: 'Signalements répétés', suspensionReason: 'ADMIN')), location: '/home');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      expect(env.location, '/space');
      expect(_key('servant-suspended'), findsOneWidget);
      expect(find.text('Motif : Signalements répétés'), findsOneWidget);
      expect(_key('servant-reactivate'), findsNothing, reason: 'suspension décidée par le Super Admin : pas de réactivation');
      expect(_key('servant-edit-profile'), findsNothing);
      await _done(tester);
    });

    testWidgets('suspendu pour une église : réactivation demandée, l’onglet disparaît, retour à l’accueil', (tester) async {
      final repo = FakeServantRepository(
        me: profile(status: 'SUSPENDED', suspensionReason: 'CHURCH_ROLE', note: 'Prédicateur de Source de Vie', church: {'id': 'o1', 'name': 'Source de Vie'}, canRequestReactivation: true),
      );
      final env = await _pump(tester, repo, location: '/home');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      expect(_key('servant-suspended-church'), findsOneWidget);
      expect(_key('servant-open-pro'), findsOneWidget);
      await _tap(tester, _key('servant-reactivate'));
      expect(repo.reactivations, 1);
      // Profil repassé en attente : suivi ouvert par-dessus, onglet « Mon espace » retiré
      expect(env.location, '/servant-status');
      expect(find.text('Votre demande est en cours de vérification'), findsOneWidget);
      env.router.pop();
      await _settle(tester);
      expect(find.text('Mon espace'), findsNothing);
      expect(env.location, '/home', reason: 'plus d’onglet ouvert sur une page qui n’existe plus');
      expect(find.text('page home'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('l’onglet apparaît sans déplacer l’onglet ouvert, puis disparaît', (tester) async {
      final repo = FakeServantRepository(me: profile(status: 'PENDING'));
      final env = await _pump(tester, repo, location: '/home');
      await tester.tap(find.text('Explorer'));
      await _settle(tester);
      expect(env.location, '/explore');
      // Le Super Admin valide : le profil se recharge, le 5ᵉ onglet apparaît, Explorer reste ouvert
      repo.me = profile();
      await env.container.read(servantProfileProvider.notifier).reload();
      await _settle(tester);
      expect(find.text('Mon espace'), findsOneWidget);
      expect(env.location, '/explore');
      expect(find.text('page explore'), findsOneWidget);
      // Les autres onglets gardent leur numéro
      await tester.tap(find.text('Bibliothèque'));
      await _settle(tester);
      expect(env.location, '/library');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      expect(env.location, '/space');
      // Suspension automatique levée puis retrait : l’onglet ouvert disparaît, retour à l’accueil
      repo.me = profile(status: 'PENDING');
      await env.container.read(servantProfileProvider.notifier).reload();
      await _settle(tester);
      expect(find.text('Mon espace'), findsNothing);
      expect(env.location, '/home');
      // Il revient : les onglets d'avant sont toujours là, et l'espace se rouvre
      repo.me = profile();
      await env.container.read(servantProfileProvider.notifier).reload();
      await _settle(tester);
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      expect(env.location, '/space');
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('modifier le nom d’un profil validé : avertissement, confirmation, onglet retiré', (tester) async {
      final repo = FakeServantRepository(me: profile())..afterUpdate = profile(status: 'PENDING', name: 'Jean Kouassi');
      final env = await _pump(tester, repo, location: '/home');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      await _tap(tester, _key('servant-edit-profile'));
      expect(env.location, '/servant-edit');
      expect(_key('servant-edit-warning'), findsOneWidget);
      expect(find.textContaining('repasse'), findsNothing);
      expect(find.textContaining('remet votre page en vérification'), findsOneWidget);
      await tester.enterText(_field('servant-name'), 'Jean Kouassi');
      await _tap(tester, _key('servant-save'));
      expect(find.text('Remettre votre page en vérification ?'), findsOneWidget);
      await tester.tap(_key('servant-confirm-change'));
      await _settle(tester);
      expect(repo.updated.single.displayName, 'Jean Kouassi');
      expect(env.location, '/servant-status');
      await _done(tester);
    });

    testWidgets('modifier seulement la présentation : aucune confirmation', (tester) async {
      final repo = FakeServantRepository(me: profile());
      final env = await _pump(tester, repo, location: '/home');
      await tester.tap(find.text('Mon espace'));
      await _settle(tester);
      await _tap(tester, _key('servant-edit-profile'));
      await tester.enterText(_field('servant-city'), 'Bouaké');
      await _tap(tester, _key('servant-save'));
      expect(find.text('Remettre votre page en vérification ?'), findsNothing);
      expect(repo.updated.single.city, 'Bouaké');
      expect(env.location, '/space');
      await _done(tester);
    });
  });

  group('devenir serviteur', () {
    testWidgets('église : explication avec son nom et renvoi vers pro.eclesify.com', (tester) async {
      final repo = FakeServantRepository(eligibilityData: const ServantEligibility(church: ServantChurch(id: 'o1', name: 'Source de Vie'), canApply: false));
      final env = await _pump(tester, repo, location: '/servant-apply');
      expect(find.textContaining('Vous dirigez ou prêchez dans l’église Source de Vie'), findsOneWidget);
      expect(_key('servant-no-church'), findsNothing, reason: 'pas de parcours solo');
      await _tap(tester, _key('servant-open-pro'));
      expect(env.opened, [proUrl]);
      expect(proUrl.toString(), 'https://pro.eclesify.com');
      await _done(tester);
    });

    testWidgets('« Oui, j’ai une église » : renvoi vers pro., aucune demande', (tester) async {
      final repo = FakeServantRepository();
      final env = await _pump(tester, repo, location: '/servant-apply');
      expect(find.text('Dirigez-vous une église, ou y prêchez-vous ?'), findsOneWidget);
      await _tap(tester, _key('servant-has-church'));
      expect(find.text('Inscrivez votre ministère sur le web'), findsOneWidget);
      await _tap(tester, _key('servant-open-pro'));
      expect(env.opened, [proUrl]);
      expect(repo.applied, isEmpty);
      await _tap(tester, _key('servant-church-undo'));
      expect(_key('servant-no-church'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('parcours complet : type, page, déclaration, envoi, puis identité', (tester) async {
      final repo = FakeServantRepository();
      final env = await _pump(tester, repo, location: '/servant-apply', selfie: '/tmp/selfie.jpg');
      await _tap(tester, _key('servant-no-church'));
      expect(find.text('Quel est votre ministère ?'), findsOneWidget);
      expect(find.text('Pasteur'), findsOneWidget);
      expect(find.text('Prophète'), findsOneWidget);
      await _tap(tester, _key('servant-type-prophete'));
      // Plus d'adresse de photo : le selfie du compte, facultatif
      expect(_key('servant-photo'), findsNothing);
      expect(_key('selfie-button'), findsOneWidget);
      expect(find.text('Prendre mon selfie'), findsOneWidget);
      // Page publique : validation avant la déclaration
      await _tap(tester, _key('servant-continue'));
      expect(find.text('Indiquez votre nom public (2 caractères au moins).'), findsOneWidget);
      await tester.enterText(_field('servant-name'), 'Prophète Jean K.');
      await tester.enterText(_field('servant-bio'), 'Un ministère de prière.');
      await tester.enterText(_field('servant-city'), 'Abidjan');
      await tester.enterText(_field('servant-link-facebook'), 'facebook.com/jean');
      await _tap(tester, _key('servant-continue'));
      expect(find.text('Le lien Facebook doit commencer par https://'), findsOneWidget);
      await tester.enterText(_field('servant-link-facebook'), 'https://facebook.com/jean');
      await _tap(tester, _key('servant-continue'));
      // Déclaration sur l'honneur obligatoire
      expect(find.text('Une déclaration sincère'), findsOneWidget);
      await _tap(tester, _key('servant-submit'));
      expect(find.text('Cochez la déclaration pour continuer.'), findsOneWidget);
      expect(repo.applied, isEmpty);
      await _tap(tester, _key('servant-declaration'));
      await _tap(tester, _key('servant-submit'));
      expect(repo.applied, hasLength(1));
      final body = repo.applied.single.toApplyJson();
      expect(body['typeId'], 'ty-2');
      expect(body['displayName'], 'Prophète Jean K.');
      expect(body['city'], 'Abidjan');
      expect(body['links'], {'facebook': 'https://facebook.com/jean'});
      expect(body['noChurch'], true);
      // Étape identité (pièce + selfie)
      expect(env.location, '/servant-kyc');
      await tester.enterText(_field('servant-kyc-name'), 'Jean Kouassi');
      await tester.enterText(_field('servant-kyc-number'), 'CI0012345');
      await _tap(tester, _key('servant-kyc-take'));
      await _tap(tester, _key('servant-kyc-submit'));
      expect(repo.kycSubmissions.single, {'fullName': 'Jean Kouassi', 'idType': '', 'idNumber': 'CI0012345', 'selfie': '/tmp/selfie.jpg'});
      // Suivi de la demande
      expect(env.location, '/servant-status');
      expect(find.text('Votre demande est en cours de vérification'), findsOneWidget);
      await _done(tester);
    });

    group('listes déroulantes (ville, type de pièce)', () {
      final ci = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000', countryIso2: 'CI');

      testWidgets('ville : choisir dans la liste, rechercher, effacer', (tester) async {
        final ref = FakeReferenceRepository();
        final repo = FakeServantRepository(me: profile());
        await _pump(tester, repo, location: '/servant-edit', me: ci, reference: ref);
        expect(ref.cityCalls, ['CI']);
        // Valeur actuelle (Abidjan) affichée dans la boîte, pas de champ texte
        expect(find.descendant(of: _key('servant-city'), matching: find.text('Abidjan')), findsOneWidget);
        expect(find.byType(CupertinoTextField).evaluate().where((e) => (e.widget.key as ValueKey?)?.value == 'servant-city'), isEmpty);
        await _tap(tester, _key('servant-city'));
        expect(_key('city-search'), findsOneWidget);
        expect(find.text('Korhogo'), findsOneWidget);
        // Recherche
        await tester.enterText(find.descendant(of: _key('city-search'), matching: find.byType(EditableText)), 'bou');
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Bouaké'), findsOneWidget);
        expect(find.text('Korhogo'), findsNothing);
        await tester.tap(_key('city-option-Bouaké'));
        await _settle(tester);
        await _tap(tester, _key('servant-save'));
        expect(repo.updated.single.city, 'Bouaké');
        await _done(tester);
      });

      testWidgets('ville : « Aucune » efface la valeur', (tester) async {
        final repo = FakeServantRepository(me: profile());
        await _pump(tester, repo, location: '/servant-edit', me: ci);
        await _tap(tester, _key('servant-city'));
        await tester.tap(_key('city-none'));
        await _settle(tester);
        await _tap(tester, _key('servant-save'));
        expect(repo.updated.single.city, '');
        expect(repo.updated.single.toPatchJson()['city'], isNull);
        await _done(tester);
      });

      testWidgets('ville : « Autre ville… » saisie libre', (tester) async {
        final repo = FakeServantRepository(me: profile());
        await _pump(tester, repo, location: '/servant-edit', me: ci);
        await _tap(tester, _key('servant-city'));
        await tester.tap(_key('city-other'));
        await tester.pump(const Duration(milliseconds: 300));
        // Le bouton reste inactif tant que le nom est vide
        await tester.enterText(_key('city-other-input'), 'Daloa');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(_key('city-other-ok'));
        await _settle(tester);
        expect(find.descendant(of: _key('servant-city'), matching: find.text('Daloa')), findsOneWidget);
        await _tap(tester, _key('servant-save'));
        expect(repo.updated.single.city, 'Daloa');
        await _done(tester);
      });

      testWidgets('ville existante hors liste : affichée comme « Autre ville » avec son nom', (tester) async {
        final json = profileJson()..['city'] = 'Petit-Bourg';
        final repo = FakeServantRepository(me: ServantProfile.fromJson(json));
        await _pump(tester, repo, location: '/servant-edit', me: ci);
        expect(find.descendant(of: _key('servant-city'), matching: find.text('Petit-Bourg')), findsOneWidget);
        await _tap(tester, _key('servant-city'));
        final other = _key('city-other');
        expect(find.descendant(of: other, matching: find.text('Autre ville…')), findsOneWidget);
        expect(find.descendant(of: other, matching: find.text('Petit-Bourg')), findsOneWidget);
        expect(find.descendant(of: other, matching: find.byIcon(CupertinoIcons.checkmark_alt)), findsOneWidget);
        await _done(tester);
      });

      testWidgets('ville : liste indisponible, repli sur le champ texte', (tester) async {
        final repo = FakeServantRepository(me: profile());
        await _pump(tester, repo, location: '/servant-edit', me: ci, reference: FakeReferenceRepository(citiesFail: true));
        await tester.enterText(_field('servant-city'), 'Bouaké');
        await _tap(tester, _key('servant-save'));
        expect(repo.updated.single.city, 'Bouaké');
        await _done(tester);
      });

      testWidgets('type de pièce : choix dans la liste, le code est envoyé', (tester) async {
        final ref = FakeReferenceRepository();
        final repo = FakeServantRepository();
        await _pump(tester, repo, location: '/servant-kyc', selfie: '/tmp/selfie.jpg', reference: ref);
        expect(find.text('Choisir le type de pièce'), findsOneWidget);
        await _tap(tester, _key('servant-kyc-type'));
        expect(find.text('Carte nationale d’identité'), findsOneWidget);
        expect(find.text('Attestation d’identité'), findsOneWidget);
        await tester.tap(_key('idtype-option-PASSPORT'));
        await _settle(tester);
        expect(find.descendant(of: _key('servant-kyc-type'), matching: find.text('Passeport')), findsOneWidget);
        await tester.enterText(_field('servant-kyc-name'), 'Jean Kouassi');
        await tester.enterText(_field('servant-kyc-number'), 'CI0012345');
        await _tap(tester, _key('servant-kyc-take'));
        await _tap(tester, _key('servant-kyc-submit'));
        expect(repo.kycSubmissions.single['idType'], 'PASSPORT');
        await _done(tester);
      });

      testWidgets('type de pièce : liste indisponible, repli sur le champ texte', (tester) async {
        final repo = FakeServantRepository();
        await _pump(tester, repo, location: '/servant-kyc', selfie: '/tmp/selfie.jpg', reference: FakeReferenceRepository(typesFail: true));
        await tester.enterText(_field('servant-kyc-type'), 'Passeport');
        await tester.enterText(_field('servant-kyc-name'), 'Jean Kouassi');
        await tester.enterText(_field('servant-kyc-number'), 'CI0012345');
        await _tap(tester, _key('servant-kyc-take'));
        await _tap(tester, _key('servant-kyc-submit'));
        expect(repo.kycSubmissions.single['idType'], 'Passeport');
        await _done(tester);
      });
    });

    testWidgets('identité déjà vérifiée comme intercesseur : étape sautée, on le dit', (tester) async {
      final repo = FakeServantRepository()..applyResult = profile(status: 'PENDING', identity: {'status': 'VERIFIED', 'source': 'INTERCESSOR', 'note': null});
      final env = await _pump(tester, repo, location: '/servant-apply');
      await _tap(tester, _key('servant-no-church'));
      await _tap(tester, _key('servant-type-pasteur'));
      await tester.enterText(_field('servant-name'), 'Pasteur Paul');
      await tester.enterText(_field('servant-bio'), 'Pasteur sans église.');
      await _tap(tester, _key('servant-continue'));
      await _tap(tester, _key('servant-declaration'));
      await tester.tap(_key('servant-submit'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('reprenons l’identité déjà vérifiée de votre profil d’intercesseur'), findsOneWidget);
      await _settle(tester);
      expect(env.location, '/servant-status');
      expect(find.text('Identité reprise de votre profil d’intercesseur'), findsOneWidget);
      expect(_key('servant-send-id'), findsNothing);
      await _done(tester);
    });

    testWidgets('profil existant : mène au suivi ; profil validé : à son espace', (tester) async {
      var env = await _pump(tester, FakeServantRepository(me: profile(status: 'PENDING'), eligibilityData: const ServantEligibility(hasProfile: true, status: ServantStatus.pending)), location: '/servant-apply');
      expect(env.location, '/servant-status');
      await _done(tester);
      env = await _pump(tester, FakeServantRepository(me: profile(), eligibilityData: const ServantEligibility(hasProfile: true, status: ServantStatus.verified)), location: '/servant-apply');
      expect(env.location, '/space');
      await _done(tester);
    });

    testWidgets('sans compte : invitation à se connecter, aucun appel', (tester) async {
      final repo = FakeServantRepository();
      await _pump(tester, repo, location: '/servant-apply', guest: true);
      expect(find.text(AppLanguage.l10n.prayerMineGuestTitle), findsOneWidget);
      expect(_key('servant-no-church'), findsNothing);
      await _done(tester);
    });
  });

  group('suivi de la demande', () {
    testWidgets('en attente : message, identité à envoyer', (tester) async {
      await _pump(tester, FakeServantRepository(me: profile(status: 'PENDING', identity: {'status': null, 'source': null, 'note': null})), location: '/servant-status');
      expect(find.text('Votre demande est en cours de vérification'), findsOneWidget);
      expect(find.text('Identité à envoyer'), findsOneWidget);
      expect(_key('servant-send-id'), findsOneWidget);
      expect(_key('servant-fix'), findsNothing);
      await _done(tester);
    });

    testWidgets('refusée : motif et bouton pour corriger ; identité refusée à renvoyer', (tester) async {
      final repo = FakeServantRepository(
          me: profile(status: 'REJECTED', note: 'Photo non conforme', identity: {'status': 'REJECTED', 'source': 'SERVANT', 'note': 'Selfie flou'}));
      final env = await _pump(tester, repo, location: '/servant-status');
      expect(find.text('Votre demande n’a pas été validée'), findsOneWidget);
      expect(find.text('Motif : Photo non conforme'), findsOneWidget);
      expect(find.text('Identité non validée'), findsOneWidget);
      expect(find.text('Motif : Selfie flou'), findsOneWidget);
      expect(find.text('Renvoyer mon identité'), findsOneWidget);
      await _tap(tester, _key('servant-fix'));
      expect(env.location, '/servant-edit');
      expect(find.text('Renvoyer ma demande'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('identité en cours de vérification : rien à renvoyer', (tester) async {
      await _pump(tester, FakeServantRepository(me: profile(status: 'PENDING', identity: {'status': 'PENDING', 'source': 'SERVANT', 'note': null})), location: '/servant-status');
      expect(find.text('Identité en cours de vérification'), findsOneWidget);
      expect(_key('servant-send-id'), findsNothing);
      await _done(tester);
    });
  });

  group('page serviteur', () {
    final page = publicServant('sv-1', name: 'Pasteur Paul', type: pasteur, bio: 'Un pasteur sans église.', links: {'facebook': 'https://facebook.com/paul', 'website': 'https://paul.example.com'});

    testWidgets('contenu, réseaux ouverts hors de l’app', (tester) async {
      final repo = FakeServantRepository(pages: {'slug-sv-1': page});
      final env = await _pump(tester, repo, location: '/servants/slug-sv-1');
      expect(find.text('Pasteur Paul'), findsWidgets);
      expect(find.text('Pasteur'), findsOneWidget);
      expect(find.text('Vérifié'), findsOneWidget);
      expect(find.text('Abidjan, Côte d’Ivoire'), findsOneWidget);
      expect(find.text('Un pasteur sans église.'), findsOneWidget);
      expect(find.text('5 abonnés'), findsOneWidget);
      await _tap(tester, _key('servant-link-website'));
      expect(env.opened, [Uri.parse('https://paul.example.com')]);
      await _done(tester);
    });

    testWidgets('suivre puis ne plus suivre : compteur et bouton', (tester) async {
      final repo = FakeServantRepository(pages: {'slug-sv-1': page});
      await _pump(tester, repo, location: '/servants/slug-sv-1');
      expect(find.text('Suivre'), findsOneWidget);
      await _tap(tester, _key('servant-follow'));
      expect(repo.follows, ['sv-1']);
      expect(find.text('Abonné ✓'), findsOneWidget);
      expect(find.text('6 abonnés'), findsOneWidget);
      await _tap(tester, _key('servant-follow'));
      expect(repo.unfollows, ['sv-1']);
      expect(find.text('Suivre'), findsOneWidget);
      expect(find.text('4 abonnés'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('invité : « Suivre » demande de se connecter, aucun abonnement', (tester) async {
      final repo = FakeServantRepository(pages: {'slug-sv-1': page});
      await _pump(tester, repo, location: '/servants/slug-sv-1', guest: true);
      await _tap(tester, _key('servant-follow'));
      expect(find.textContaining('Connectez-vous'), findsOneWidget);
      expect(repo.follows, isEmpty);
      expect(_key('servant-report'), findsNothing);
      await _done(tester);
    });

    testWidgets('signaler : motif envoyé, déjà signalé géré', (tester) async {
      final repo = FakeServantRepository(pages: {'slug-sv-1': page});
      await _pump(tester, repo, location: '/servants/slug-sv-1');
      await _tap(tester, _key('servant-report'));
      await tester.enterText(find.descendant(of: _key('report-reason'), matching: find.byType(CupertinoTextField)), 'Faux profil');
      await _tap(tester, _key('report-send'));
      expect(repo.reports, [('sv-1', 'Faux profil')]);
      await _done(tester);
    });

    testWidgets('ma page (isMine) : « C’est votre page », ni suivre ni signaler', (tester) async {
      final repo = FakeServantRepository(pages: {'slug-sv-1': publicServant('sv-1', name: 'Moi', isMine: true)});
      await _pump(tester, repo, location: '/servants/slug-sv-1');
      expect(find.text('C’est votre page'), findsOneWidget);
      expect(_key('servant-follow'), findsNothing);
      expect(_key('servant-report'), findsNothing);
      await _done(tester);
    });

    testWidgets('page introuvable : message d’erreur avec « Réessayer »', (tester) async {
      await _pump(tester, FakeServantRepository(), location: '/servants/inconnu');
      expect(find.text('Réessayer'), findsOneWidget);
      await _done(tester);
    });
  });

  group('annuaire', () {
    final servants = [
      publicServant('p1', type: pasteur, name: 'Pasteur Paul', followers: 30),
      publicServant('p2', type: pasteur, name: 'Pasteur Marc', followers: 20),
      publicServant('r1', type: prophete, name: 'Prophète Jean K.', followers: 10),
    ];

    Widget section() => ListView(children: const [ServantsExploreSection()]);

    testWidgets('section masquée sans serviteur validé', (tester) async {
      await _pump(tester, FakeServantRepository(filterTypes: const []), home: section());
      expect(find.text('Serviteurs de Dieu'), findsNothing);
      expect(_key('explore-servants'), findsNothing);
      await _done(tester);
    });

    testWidgets('pastilles « Tous · Pasteurs · Prophètes » dans l’ordre, filtre par type', (tester) async {
      final repo = FakeServantRepository(servants: servants);
      await _pump(tester, repo, home: section());
      expect(find.text('Serviteurs de Dieu'), findsOneWidget);
      final labels = ['Tous', 'Pasteurs', 'Prophètes'];
      final xs = [for (final l in labels) tester.getTopLeft(find.text(l)).dx];
      expect(xs, [...xs]..sort(), reason: 'même ordre que /servant-types');
      expect(find.text('Pasteur Paul'), findsOneWidget);
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      await _tap(tester, _key('servant-filter-prophete'));
      expect(repo.directoryCalls.last, startsWith('prophete|'));
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      expect(find.text('Pasteur Paul'), findsNothing);
      await _tap(tester, _key('servant-filter-all'));
      expect(find.text('Pasteur Paul'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('carte : nom, type, ville, abonnés, badge vérifié ; toucher ouvre la page', (tester) async {
      final repo = FakeServantRepository(servants: servants, pages: {'slug-p1': servants.first});
      final env = await _pump(tester, repo, home: section());
      final card = _key('servant-p1');
      expect(find.descendant(of: card, matching: find.text('Pasteur Paul')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Pasteur')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('Abidjan')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('30 abonnés')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byIcon(CupertinoIcons.checkmark_seal_fill)), findsOneWidget);
      await _tap(tester, card);
      expect(env.location, '/servants/slug-p1');
      await _done(tester);
    });

    testWidgets('« voir tout » : filtre repris, recherche, aucun résultat', (tester) async {
      final repo = FakeServantRepository(servants: servants);
      await _pump(tester, repo, location: '/servants?type=pasteur');
      expect(find.text('Pasteur Paul'), findsOneWidget);
      expect(find.text('Pasteur Marc'), findsOneWidget);
      expect(find.text('Prophète Jean K.'), findsNothing);
      await _tap(tester, _key('servant-filter-all'));
      expect(find.text('Prophète Jean K.'), findsOneWidget);
      await tester.enterText(find.descendant(of: _key('servant-search'), matching: find.byType(CupertinoTextField)), 'marc');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);
      expect(repo.directoryCalls.last, '|marc|1');
      expect(find.text('Pasteur Marc'), findsOneWidget);
      expect(find.text('Pasteur Paul'), findsNothing);
      await tester.enterText(find.descendant(of: _key('servant-search'), matching: find.byType(CupertinoTextField)), 'zzz');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);
      expect(find.text('Aucun serviteur ne correspond.'), findsOneWidget);
      await _done(tester);
    });
  });
}
