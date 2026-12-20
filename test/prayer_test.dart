import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/lives/live_alerts.dart';
import 'package:eclesify/core/lives/live_sync.dart';
import 'package:eclesify/core/prayer/prayer_alerts.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';
import 'package:eclesify/core/prayer/prayer_repository.dart';
import 'package:eclesify/core/prayer/prayer_state.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/prayer/my_prayers_screen.dart';
import 'package:eclesify/features/prayer/prayer_form_screen.dart';
import 'package:eclesify/features/prayer/prayer_wall_screen.dart';
import 'package:eclesify/features/prayer/prayer_widgets.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_lives.dart';
import 'fake_prayer.dart';

// Demandes de prière et mur de prière : l'API est simulée (FakePrayerRepository), aucun appel réseau.
// Captures (polices chargées) : PRAYER_SHOTS=<dossier> flutter test test/prayer_test.dart

final _shotsDir = Platform.environment['PRAYER_SHOTS'];
const _shotKey = ValueKey('prayer-shot');

const _churches = [
  PrayerChurch(id: 'org-1', name: 'Église Source de Vie', slug: 'esv'),
  PrayerChurch(id: 'org-2', name: 'Ministère de la Parole', slug: 'mdp'),
];
const _needs = [
  PrayerNeed(slug: 'deuil', label: 'Deuil'),
  PrayerNeed(slug: 'sante', label: 'Santé'),
  PrayerNeed(slug: 'famille', label: 'Famille'),
];
final _awa = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');
final _now = DateTime.now();

PrayerRequest _req(String id, {PrayerStatus status = PrayerStatus.received, int prayed = 0, PrayerWallLink? wall, String? text}) => PrayerRequest(
      id: id,
      church: _churches.first,
      need: const PrayerNeed(slug: 'sante', label: 'Santé'),
      text: text ?? 'Je confie la guérison de ma mère, hospitalisée depuis une semaine. Que la paix de Dieu nous garde.',
      status: status,
      prayedCount: prayed,
      lastPrayedAt: prayed > 0 ? _now.subtract(const Duration(days: 1)) : null,
      createdAt: _now.subtract(const Duration(days: 3)),
      contactMe: id == 'r1',
      contactChannel: id == 'r1' ? PrayerChannel.whatsapp : null,
      wallPost: wall,
    );

WallPost _post(String id, {String who = 'Marie', int count = 3, bool prayed = false, bool mine = false, WallStatus? status, String? reason}) => WallPost(
      id: id,
      text: 'Priez pour ma famille, nous traversons une période difficile. Que le Seigneur nous soutienne.',
      displayName: who,
      church: _churches.first,
      prayCount: count,
      prayedByMe: prayed,
      mine: mine,
      createdAt: _now.subtract(const Duration(hours: 5)),
      status: status,
      rejectionReason: reason,
    );

List<PrayerRequest> _sampleRequests() => [
      _req('r1', status: PrayerStatus.prayed, prayed: 3, wall: const PrayerWallLink(id: 'p1', text: 'Priez pour ma mère malade.', anonymous: false, status: WallStatus.approved, prayCount: 5)),
      _req('r2'),
      _req('r3', status: PrayerStatus.answered, prayed: 1, text: 'Un emploi pour mon frère.'),
    ];

late GoRouter _router;
final _phones = <String>[];

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required String location,
  required FakePrayerRepository repo,
  Me? me,
  List<OrgSummary> follows = const [],
  double scale = 1,
  Brightness brightness = Brightness.light,
  String lang = 'fr',
  List<Override> extra = const [],
}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  AppLanguage.debugReset(lang);
  addTearDown(AppLanguage.debugReset);
  SharedPreferences.setMockInitialValues({if (lang != 'fr') LanguagePrefNotifier.key: lang});
  final prefs = await SharedPreferences.getInstance();
  _phones.clear();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(me),
    prayerRepositoryProvider.overrideWithValue(repo),
    phoneLauncherProvider.overrideWithValue((p) async {
      _phones.add(p);
      return true;
    }),
    ...extra,
  ]);
  addTearDown(container.dispose);
  if (follows.isNotEmpty) container.read(followsProvider.notifier).setAll(follows);
  _router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('ACCUEIL'))),
    GoRoute(path: '/prayer/new', builder: (_, s) => PrayerFormScreen(initialOrgId: s.uri.queryParameters['org'])),
    GoRoute(path: '/prayers', builder: (_, _) => const MyPrayersScreen(), routes: [
      GoRoute(path: ':id', builder: (_, s) => PrayerDetailScreen(id: s.pathParameters['id']!)),
    ]),
    GoRoute(path: '/prayer-wall', builder: (_, _) => const PrayerWallScreen()),
    GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('CONNEXION'))),
    GoRoute(path: '/explore', builder: (_, _) => const Scaffold(body: Text('EXPLORER'))),
  ]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(brightness),
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      builder: (context, child) => RepaintBoundary(
        key: _shotKey,
        child: MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      ),
    ),
  ));
  await tester.pump();
  unawaited(_router.push(location));
  await _settle(tester);
  return container;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Finder get _textField => find.descendant(of: find.byKey(const ValueKey('prayer-text')), matching: find.byType(CupertinoTextField));
Finder get _wallField => find.descendant(of: find.byKey(const ValueKey('prayer-wall-text')), matching: find.byType(CupertinoTextField));

/// Saisie, puis laisse finir le défilement qui suit le curseur (il déplacerait la page sous le doigt).
Future<void> _enter(WidgetTester tester, Finder f, String text) async {
  await tester.enterText(f, text);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.ensureVisible(f);
  // Laisse finir les défilements animés (le champ de texte suit le curseur) : ils bloquent les touches
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 300));
}

PrayerDraft _lastDraft(FakePrayerRepository r) => r.submitted.last;

// ── Captures avec de vraies polices ──

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/Applications/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
  for (final family in ['Roboto', 'CupertinoSystemText', 'CupertinoSystemDisplay', '.SF Pro Text', '.SF Pro Display', '.SF UI Text', '.SF UI Display']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'Bold', 'Light', 'Black', 'Italic']) {
      final f = '$dir/Roboto-$w.ttf';
      if (File(f).existsSync()) loader.addFont(read(f));
    }
    await loader.load();
  }
  await (FontLoader('MaterialIcons')..addFont(read('$dir/MaterialIcons-Regular.otf'))).load();
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final pkg = (config['packages'] as List).cast<Map<String, dynamic>>().where((p) => p['name'] == 'cupertino_icons').firstOrNull;
  if (pkg != null) {
    final root = Uri.parse(pkg['rootUri'] as String);
    final base = root.isAbsolute ? root : Directory('.dart_tool').absolute.uri.resolveUri(root);
    final ttf = File('${base.toFilePath().replaceFirst(RegExp(r'/$'), '')}/assets/CupertinoIcons.ttf');
    if (ttf.existsSync()) await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(read(ttf.path))).load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  final dir = _shotsDir;
  if (dir == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en_US');
    if (_shotsDir != null) await _loadFonts();
  });

  group('formulaire', () {
    testWidgets('phrase de confiance avec cadenas, compteurs, 500 caractères au plus', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      expect(find.byKey(const ValueKey('prayer-trust')), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.lock_fill), findsWidgets);
      expect(find.textContaining('Votre demande n’est vue que par le pasteur et les administrateurs'), findsOneWidget);
      expect(find.text('0 / 500'), findsOneWidget);
      await _enter(tester, _textField, 'Que Dieu me guide');
      await tester.pump();
      expect(find.text('17 / 500'), findsOneWidget);
      await _enter(tester, _textField, 'a' * 600);
      await tester.pump();
      expect(find.text('500 / 500'), findsOneWidget);
      // « L'équipe de prière aussi » change la phrase de confiance
      await _tapVisible(tester, find.text('L’équipe de prière aussi'));
      expect(find.textContaining('l’équipe de prière de l’église.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('anonyme et recontact sont incompatibles : l’interface l’empêche', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Priez pour moi');
      await _tapVisible(tester, find.byKey(const ValueKey('switch-contact')));
      expect(find.text('Par appel'), findsOneWidget, reason: 'choix appel / WhatsApp');
      expect(find.text('Par WhatsApp'), findsOneWidget);
      await _tapVisible(tester, find.text('Par WhatsApp'));
      // Rester anonyme coupe le recontact et le rend indisponible
      await _tapVisible(tester, find.byKey(const ValueKey('switch-anonymous')));
      expect(find.text('Par appel'), findsNothing);
      expect(find.text('Indisponible en mode anonyme.'), findsOneWidget);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).value, isFalse);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).onChanged, isNull);
      await _tapVisible(tester, find.byKey(const ValueKey('switch-contact')));
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).value, isFalse);
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final d = _lastDraft(repo);
      expect(d.anonymous, isTrue);
      expect(d.toJson()['contactMe'], isFalse);
      expect(d.toJson().containsKey('contactChannel'), isFalse);
      await _done(tester);
    });

    testWidgets('envoi : champs du contrat, confirmation chaleureuse', (tester) async {
      final repo = FakePrayerRepository(
        churchList: _churches,
        needList: _needs,
        result: const PrayerSubmitResult(id: 'req-1', wallPostId: 'wp-1'),
      );
      final c = await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      // Choix de l'église, du sujet, du recontact par WhatsApp
      await _tapVisible(tester, find.text('Ministère de la Parole'));
      await _tapVisible(tester, find.text('Santé'));
      await _enter(tester, _textField, 'Je confie la guérison de ma mère.');
      await _tapVisible(tester, find.byKey(const ValueKey('switch-contact')));
      await _tapVisible(tester, find.text('Par WhatsApp'));
      await _tapVisible(tester, find.text('L’équipe de prière aussi'));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await tester.pump(const Duration(milliseconds: 100));
      await _settle(tester);
      final j = _lastDraft(repo).toJson();
      expect(j['organizationId'], 'org-2');
      expect(j['needSlug'], 'sante');
      expect(j['text'], 'Je confie la guérison de ma mère.');
      expect(j['visibility'], 'PRAYER_TEAM');
      expect(j['anonymous'], isFalse);
      expect(j['contactMe'], isTrue);
      expect(j['contactChannel'], 'WHATSAPP');
      expect(j['shareOnWall'], isFalse);
      expect(find.byKey(const ValueKey('prayer-sent')), findsOneWidget);
      expect(find.text('Votre demande a été envoyée'), findsOneWidget);
      expect(find.textContaining('Ministère de la Parole l’a reçue'), findsOneWidget);
      expect(find.byKey(const ValueKey('sent-wall-pending')), findsOneWidget);
      // Le texte saisi n'est plus affiché ni gardé
      expect(find.textContaining('guérison'), findsNothing);
      expect(find.byKey(const ValueKey('distress-help')), findsNothing);
      c.dispose();
      await _done(tester);
    });

    testWidgets('mur : version publique pré-remplie (280 max) puis modifiable, envoyée avec la demande', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      final long = 'b' * 300;
      await _enter(tester, _textField, long);
      await _tapVisible(tester, find.byKey(const ValueKey('switch-wall')));
      expect(_wallField, findsOneWidget);
      final wall = tester.widget<CupertinoTextField>(_wallField).controller!.text;
      expect(wall.length, lessThanOrEqualTo(prayerWallMax));
      expect(wall, startsWith('bbbb'));
      expect(find.text('280 / 280'), findsOneWidget);
      // Tant qu'elle n'est pas modifiée, elle suit le texte ; après modification, elle est gardée
      await _enter(tester, _textField, 'Un texte court');
      await tester.pump();
      expect(tester.widget<CupertinoTextField>(_wallField).controller!.text, 'Un texte court');
      await _enter(tester, _wallField, 'Version publique éditée');
      await tester.pump();
      await _enter(tester, _textField, 'Un autre texte');
      await tester.pump();
      expect(tester.widget<CupertinoTextField>(_wallField).controller!.text, 'Version publique éditée');
      expect(find.text('23 / 280'), findsOneWidget);
      await _enter(tester, _wallField, 'c' * 400);
      await tester.pump();
      expect(find.text('280 / 280'), findsOneWidget);
      await _enter(tester, _wallField, 'Version publique éditée');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final j = _lastDraft(repo).toJson();
      expect(j['shareOnWall'], isTrue);
      expect(j['wallText'], 'Version publique éditée');
      expect(j['wallAnonymous'], isFalse);
      await _done(tester);
    });

    testWidgets('texte vide ou version publique vide : rien n’est envoyé ; limite de 3 par jour', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await tester.pump();
      expect(find.text('Écrivez votre demande de prière (3 caractères au moins).'), findsOneWidget);
      expect(repo.submitted, isEmpty);
      await _enter(tester, _textField, 'Merci Seigneur');
      await _tapVisible(tester, find.byKey(const ValueKey('switch-wall')));
      await _enter(tester, _wallField, '');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await tester.pump();
      expect(find.text('Ajoutez la version publique de votre demande.'), findsOneWidget);
      expect(repo.submitted, isEmpty);
      // 429 : message clair, le texte reste
      repo.submitError = ApiException('Trop de demandes', 429);
      await _enter(tester, _wallField, 'Merci');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(find.textContaining('déjà envoyé 3 demandes aujourd’hui'), findsOneWidget);
      expect(find.byKey(const ValueKey('prayer-sent')), findsNothing);
      await _done(tester);
    });

    testWidgets('invité : invité à se connecter, pas de formulaire', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', repo: repo);
      expect(find.text('Connectez-vous pour envoyer une demande'), findsOneWidget);
      expect(find.byKey(const ValueKey('prayer-submit')), findsNothing);
      await tester.tap(find.text('Se connecter'));
      await _settle(tester);
      expect(find.text('CONNEXION'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('aucune église suivie : on propose d’en trouver une', (tester) async {
      final repo = FakePrayerRepository();
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      expect(find.byKey(const ValueKey('no-church-note')), findsOneWidget);
      expect(find.textContaining('votre demande sera adressée aux intercesseurs'), findsOneWidget);
      await tester.tap(find.text('Trouver une église'));
      await _settle(tester);
      expect(find.text('EXPLORER'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('église présélectionnée depuis sa page', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new?org=org-2', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Priez');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(_lastDraft(repo).organizationId, 'org-2');
      await _done(tester);
    });
  });

  group('message de détresse', () {
    testWidgets('avec numéros : touchables pour appeler', (tester) async {
      final repo = FakePrayerRepository(
        churchList: _churches,
        result: const PrayerSubmitResult(
          id: 'r',
          distress: true,
          helpLines: [HelpLine(label: 'Écoute SOS', phone: '+225 01 02 03 04'), HelpLine(label: 'Urgences', phone: '111')],
        ),
      );
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Je n’en peux plus');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(find.text('Vous n’êtes pas seul(e)'), findsOneWidget);
      expect(find.byKey(const ValueKey('distress-none')), findsNothing);
      await tester.tap(find.text('Appeler Écoute SOS : +225 01 02 03 04'));
      await tester.pump();
      expect(_phones, ['+225 01 02 03 04']);
      expect(find.text('Appeler Urgences : 111'), findsOneWidget);
      await _shot(tester, '03_detresse_avec_numeros');
      await _done(tester);
    });

    testWidgets('sans numéro : conseil d’appeler les urgences locales ou une personne de confiance, aucun numéro inventé', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, result: const PrayerSubmitResult(id: 'r', distress: true));
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Je veux disparaître');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('distress-none')), findsOneWidget);
      expect(find.textContaining('urgences de votre pays ou une personne de confiance'), findsOneWidget);
      final card = find.byKey(const ValueKey('distress-help'));
      final texts = tester.widgetList<Text>(find.descendant(of: card, matching: find.byType(Text))).map((t) => t.data ?? '').join(' ');
      expect(RegExp(r'\d').hasMatch(texts), isFalse, reason: 'aucun numéro dans le message : $texts');
      expect(find.byIcon(CupertinoIcons.phone_fill), findsNothing);
      await _shot(tester, '04_detresse_sans_numero');
      await _done(tester);
    });

    test('contrat : lignes sans numéro écartées', () {
      final r = PrayerSubmitResult.fromJson({
        'id': 'x',
        'distress': true,
        'helpLines': [
          {'label': 'A', 'phone': ' '},
          {'label': 'B', 'phone': '116'},
        ],
      });
      expect(r.helpLines.map((l) => l.phone), ['116']);
    });
  });

  group('mes demandes', () {
    testWidgets('liste : statut, église, date, nombre de prières ; texte seulement ici', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: _sampleRequests());
      await _pump(tester, location: '/prayers', repo: repo, me: _awa);
      expect(find.text('Mes demandes de prière'), findsOneWidget);
      expect(find.text('L’église a prié'), findsOneWidget);
      expect(find.text('Exaucée'), findsOneWidget);
      expect(find.text('Reçue'), findsOneWidget);
      expect(find.textContaining('Portée en prière 3 fois'), findsOneWidget);
      expect(find.textContaining('Pas encore portée en prière'), findsOneWidget);
      expect(find.textContaining('Église Source de Vie'), findsWidgets);
      expect(find.textContaining('Mur de prière : publiée'), findsOneWidget);
      await _shot(tester, '05_mes_demandes');
      await _done(tester);
    });

    testWidgets('états vide, erreur avec « Réessayer », invité', (tester) async {
      final repo = FakePrayerRepository(mineError: ApiException('Pas de connexion'));
      await _pump(tester, location: '/prayers', repo: repo, me: _awa);
      expect(find.text('Réessayer'), findsOneWidget);
      repo.mineError = null;
      await tester.tap(find.text('Réessayer'));
      await _settle(tester);
      expect(find.text('Aucune demande pour le moment'), findsOneWidget);
      await _done(tester);
      final guest = FakePrayerRepository();
      await _pump(tester, location: '/prayers', repo: guest);
      expect(find.text('Connectez-vous pour retrouver vos demandes'), findsOneWidget);
      expect(guest.mineCalls, 0);
      await _done(tester);
    });

    testWidgets('détail : « Marquer comme exaucée »', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: _sampleRequests());
      await _pump(tester, location: '/prayers/r2', repo: repo, me: _awa);
      expect(find.byKey(const ValueKey('prayer-detail-text')), findsOneWidget);
      expect(find.textContaining('guérison de ma mère'), findsOneWidget);
      await _shot(tester, '06_detail_demande');
      await tester.tap(find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      // Champ vide : « Envoyer mon témoignage » ne marque rien en silence
      await _tapVisible(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.answeredIds, isEmpty);
      expect(find.byKey(const ValueKey('answer-error')), findsOneWidget);
      // Sans témoignage : choix explicite
      await _tapVisible(tester, find.byKey(const ValueKey('answer-skip')));
      await _settle(tester);
      expect(repo.answeredIds, ['r2']);
      expect(repo.answeredTestimonies, [null]);
      expect(find.text('Exaucée'), findsOneWidget);
      expect(find.byKey(const ValueKey('mark-answered')), findsNothing);
      expect(find.textContaining('Quelle joie'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('détail : « Clore »', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: _sampleRequests());
      await _pump(tester, location: '/prayers/r2', repo: repo, me: _awa);
      await tester.tap(find.byKey(const ValueKey('close-request')));
      await _settle(tester);
      expect(repo.closedIds, ['r2']);
      expect(find.text('Close'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('suppression : confirmation, annulation possible, puis définitive', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: _sampleRequests());
      await _pump(tester, location: '/prayers', repo: repo, me: _awa);
      await tester.tap(find.byKey(const ValueKey('prayer-r2')));
      await _settle(tester);
      await _tapVisible(tester, find.byKey(const ValueKey('delete-request')));
      expect(find.textContaining('Supprimer définitivement cette demande'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await _settle(tester);
      expect(repo.deletedIds, isEmpty);
      await _tapVisible(tester, find.byKey(const ValueKey('delete-request')));
      await tester.tap(find.text('Oui, supprimer'));
      await _settle(tester);
      expect(repo.deletedIds, ['r2']);
      // Retour à la liste, sans la demande supprimée
      expect(find.byKey(const ValueKey('prayer-r2')), findsNothing);
      expect(find.byKey(const ValueKey('prayer-r1')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('retirer la publication du mur depuis le détail', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: _sampleRequests());
      await _pump(tester, location: '/prayers/r1', repo: repo, me: _awa);
      expect(find.byKey(const ValueKey('prayer-detail-wall')), findsOneWidget);
      await _tapVisible(tester, find.byKey(const ValueKey('remove-wall-post')));
      await tester.tap(find.text('Retirer').last);
      await _settle(tester);
      expect(repo.removedPosts, ['p1']);
      expect(find.byKey(const ValueKey('prayer-detail-wall')), findsNothing);
      await _done(tester);
    });
  });

  group('mur de prière', () {
    testWidgets('« Je prie » : le compteur monte tout de suite, rejouer ne change rien', (tester) async {
      final repo = FakePrayerRepository(wallPages: [[_post('a', count: 3), _post('b', count: 0)]]);
      repo.prayGate = Completer<int>();
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa);
      expect(find.text('3 personnes prient'), findsOneWidget);
      expect(find.text('Soyez le premier à prier'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pray-a')));
      await tester.pump();
      // Affichage immédiat, avant la réponse de l'API
      expect(find.text('4 personnes prient'), findsOneWidget);
      expect(repo.prayedIds, ['a']);
      repo.prayGate!.complete(9);
      await _settle(tester);
      expect(find.text('9 personnes prient'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pray-a')));
      await _settle(tester);
      expect(repo.prayedIds, ['a'], reason: 'une seule fois par fidèle');
      await _done(tester);
    });

    testWidgets('« Je prie » en échec : le compteur revient en arrière', (tester) async {
      final repo = FakePrayerRepository(wallPages: [[_post('a', count: 3)]])..prayError = ApiException('Pas de connexion');
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa);
      await tester.tap(find.byKey(const ValueKey('pray-a')));
      await _settle(tester);
      expect(find.text('3 personnes prient'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('signalement avec confirmation', (tester) async {
      final repo = FakePrayerRepository(wallPages: [[_post('a')]]);
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa);
      await tester.tap(find.byKey(const ValueKey('more-a')));
      await _settle(tester);
      await tester.tap(find.text('Signaler'));
      await _settle(tester);
      expect(find.text('Signaler cette publication ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await _settle(tester);
      expect(repo.reportedIds, isEmpty);
      await tester.tap(find.byKey(const ValueKey('more-a')));
      await _settle(tester);
      await tester.tap(find.text('Signaler'));
      await _settle(tester);
      await tester.tap(find.text('Signaler').last);
      await _settle(tester);
      expect(repo.reportedIds, ['a']);
      expect(find.text('Merci, votre signalement a bien été reçu.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('invité : lit le mur, mais doit se connecter pour prier', (tester) async {
      final repo = FakePrayerRepository(wallPages: [[_post('a', count: 3)]]);
      await _pump(tester, location: '/prayer-wall', repo: repo);
      expect(find.byKey(const ValueKey('wall-a')), findsOneWidget);
      expect(find.text('Intercesseurs'), findsOneWidget);
      expect(find.text('Mon église'), findsNothing, reason: 'ni « Mon église » ni « Mes publications » sans compte');
      expect(find.text('Mes publications'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pray-a')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Connectez-vous pour prier avec eux'), findsOneWidget);
      expect(repo.prayedIds, isEmpty);
      expect(find.text('3 personnes prient'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('mes publications repérées et retirables, sans « Je prie » sur la sienne', (tester) async {
      final repo = FakePrayerRepository(wallPages: [
        [_post('a', mine: true, count: 2), _post('b')],
      ]);
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa);
      expect(find.byKey(const ValueKey('own-a')), findsOneWidget);
      expect(find.text('Votre publication'), findsOneWidget);
      expect(find.byKey(const ValueKey('pray-a')), findsNothing);
      expect(find.byKey(const ValueKey('pray-b')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('remove-a')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Retirer').last);
      await _settle(tester);
      expect(repo.removedPosts, ['a']);
      expect(find.byKey(const ValueKey('wall-a')), findsNothing);
      await _done(tester);
    });

    testWidgets('filtres « Mon église » et « Mes publications » ; mur paginé', (tester) async {
      final repo = FakePrayerRepository(
        wallPages: [
          [for (var i = 0; i < 6; i++) _post('p$i')],
          [_post('last')],
        ],
        myPostList: [_post('m1', mine: true, status: WallStatus.pending), _post('m2', mine: true, status: WallStatus.rejected, reason: 'Trop de détails')],
      );
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa, follows: [OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'esv')]);
      expect(repo.wallOrgIds.every((o) => o == null), isTrue);
      // Fin de liste : la page suivante se charge
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -2500));
      await _settle(tester);
      expect(find.byKey(const ValueKey('wall-last'), skipOffstage: false), findsOneWidget);
      await tester.tap(find.text('Mon église'));
      await _settle(tester);
      expect(repo.wallOrgIds.last, 'org-1');
      await _tapVisible(tester, find.text('Mes publications'));
      await _settle(tester);
      expect(find.text('Votre publication · en attente de validation'), findsOneWidget);
      expect(find.textContaining('Motif : Trop de détails'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('états vide et erreur avec « Réessayer »', (tester) async {
      final repo = FakePrayerRepository(wallError: ApiException('Pas de connexion'));
      await _pump(tester, location: '/prayer-wall', repo: repo);
      expect(find.text('Le mur n’a pas pu se charger. Réessayez dans un instant.'), findsOneWidget);
      repo.wallError = null;
      await tester.tap(find.text('Réessayer'));
      await _settle(tester);
      expect(find.text('Le mur est calme pour le moment'), findsOneWidget);
      await _done(tester);
    });
  });

  group('temps réel et notifications', () {
    Future<({ProviderContainer c, FakeNotifications n, FakeSockets sockets, List<(String, String)> inApp})> realtime({
      bool foreground = false,
      Map<String, bool>? settings,
      FakePrayerRepository? repo,
    }) async {
      AppLanguage.debugReset('fr');
      addTearDown(AppLanguage.debugReset);
      SharedPreferences.setMockInitialValues({if (settings != null) 'eclesify.settings': jsonEncode(settings)});
      final prefs = await SharedPreferences.getInstance();
      final n = FakeNotifications();
      final sockets = FakeSockets();
      final inApp = <(String, String)>[];
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        meProvider.overrideWithValue(_awa),
        prayerRepositoryProvider.overrideWithValue(repo ?? FakePrayerRepository()),
        liveNotificationsBackendProvider.overrideWithValue(n),
        appInForegroundProvider.overrideWithValue(() => foreground),
        prayerInAppNoticeProvider.overrideWithValue((t, l) => inApp.add((t, l))),
        realtimeConnectorProvider.overrideWithValue(sockets.call),
        realtimeTokenProvider.overrideWithValue(() async => 'jeton'),
      ]);
      addTearDown(c.dispose);
      c.read(liveSyncProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return (c: c, n: n, sockets: sockets, inApp: inApp);
    }

    test('notification neutre : « <Église> a prié pour vous 🙏 », sans aucun contenu de prière', () async {
      final r = await realtime();
      // Même si un texte arrivait par erreur dans la charge, il n'est jamais repris
      r.sockets.last.emit('prayer.request.prayed', {
        'requestId': 'req-1',
        'organizationId': 'org-1',
        'organizationName': 'Église Source de Vie',
        'text': 'SECRET guérison de ma mère',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(r.n.shown, hasLength(1));
      final shown = r.n.shown.single;
      expect(shown.title, 'Église Source de Vie a prié pour vous 🙏');
      expect(shown.body, 'Touchez pour voir votre demande.');
      expect(shown.payload, '/prayers/req-1');
      expect('${shown.title} ${shown.body} ${shown.payload}'.toLowerCase(), isNot(contains('secret')));
      expect('${shown.title} ${shown.body}', isNot(contains('guérison')));
      expect(r.inApp, isEmpty);
    });

    test('anglais', () async {
      final r = await realtime();
      AppLanguage.debugReset('en');
      r.sockets.last.emit('prayer.request.prayed', {'requestId': 'req-1', 'organizationName': 'Source of Life'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(r.n.shown.single.title, 'Source of Life prayed for you 🙏');
      expect(r.n.shown.single.body, 'Tap to see your request.');
    });

    test('au premier plan : bannière dans l’app ; réglage coupé : rien ; charge invalide : rien', () async {
      final fg = await realtime(foreground: true);
      fg.sockets.last.emit('prayer.request.prayed', {'requestId': 'req-2', 'organizationName': 'Source de Vie'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fg.n.shown, isEmpty);
      expect(fg.inApp.single, ('Source de Vie a prié pour vous 🙏', '/prayers/req-2'));

      final off = await realtime(settings: {'notifications': false});
      off.sockets.last.emit('prayer.request.prayed', {'requestId': 'req-3', 'organizationName': 'X'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(off.n.shown, isEmpty);
      expect(off.inApp, isEmpty);

      final bad = await realtime();
      bad.sockets.last.emit('prayer.request.prayed', {'organizationName': 'X'});
      bad.sockets.last.emit('prayer.request.prayed', {'requestId': '../etc', 'organizationName': 'X'});
      bad.sockets.last.emit('prayer.request.prayed', null);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bad.n.shown, isEmpty);
    });

    test('sans nom d’église : message générique', () async {
      final r = await realtime();
      r.sockets.last.emit('prayer.request.prayed', {'requestId': 'req-9'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(r.n.shown.single.title, 'Votre église a prié pour vous 🙏');
    });

    test('« Mes demandes » est rafraîchie quand l’église prie', () async {
      final repo = FakePrayerRepository(mine: [_req('req-1', prayed: 1)]);
      final r = await realtime(repo: repo);
      r.c.read(myPrayersProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(r.c.read(myPrayersProvider).items.single.prayedCount, 1);
      repo.mineList[0] = repo.mineList[0].copyWith(prayedCount: 2, status: PrayerStatus.prayed);
      r.sockets.last.emit('prayer.request.prayed', {'requestId': 'req-1', 'organizationName': 'X'});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(r.c.read(myPrayersProvider).items.single.prayedCount, 2);
    });

    test('prayer.wall.prayed met à jour le compteur affiché (mur et demande)', () async {
      final repo = FakePrayerRepository(
        wallPages: [[_post('p1', mine: true, count: 2)]],
        mine: [_req('r1', wall: const PrayerWallLink(id: 'p1', text: 't', anonymous: false, status: WallStatus.approved, prayCount: 2))],
      );
      final r = await realtime(repo: repo);
      r.c.read(prayerWallProvider);
      r.c.read(myPrayersProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      r.sockets.last.emit('prayer.wall.prayed', {'postId': 'p1', 'prayCount': 7});
      expect(r.c.read(prayerWallProvider).items.single.prayCount, 7);
      expect(r.c.read(myPrayersProvider).items.single.wallPost!.prayCount, 7);
      expect(r.n.shown, isEmpty);
    });

    test('un événement de direct passe toujours', () async {
      final r = await realtime();
      r.sockets.last.emit('live.ended', {'id': 'l1', 'organizationId': 'o'});
      expect(r.n.shown, isEmpty);
    });
  });

  group('FR et EN', () {
    testWidgets('formulaire en anglais', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa, lang: 'en');
      expect(find.text('Request prayer'), findsOneWidget);
      expect(find.textContaining('Your request is only seen by the pastor and the church administrators'), findsOneWidget);
      expect(find.text('Stay anonymous'), findsOneWidget);
      expect(find.text('Also share on the prayer wall'), findsOneWidget);
      expect(find.text('Send my request'), findsOneWidget);
      await _shot(tester, '08_formulaire_en');
      await _done(tester);
    });

    testWidgets('mur en anglais', (tester) async {
      final repo = FakePrayerRepository(wallPages: [[_post('a', count: 1)]]);
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa, lang: 'en');
      expect(find.text('Prayer wall'), findsOneWidget);
      expect(find.text('1 person is praying'), findsOneWidget);
      expect(find.text('I’m praying 🙏'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('mes demandes en anglais', (tester) async {
      final repo = FakePrayerRepository(mine: _sampleRequests());
      await _pump(tester, location: '/prayers', repo: repo, me: _awa, lang: 'en');
      expect(find.text('My prayer requests'), findsOneWidget);
      expect(find.text('Answered'), findsOneWidget);
      expect(find.textContaining('Prayed for 3 times'), findsOneWidget);
      await _done(tester);
    });
  });

  group('grandes tailles de texte et mode sombre : rien ne déborde', () {
    for (final scale in [1.0, AppTextScale.max]) {
      for (final b in Brightness.values) {
        final label = '$scale×, ${b.name}';
        testWidgets('formulaire (complet) $label', (tester) async {
          final repo = FakePrayerRepository(churchList: _churches, needList: _needs);
          await _pump(tester, location: '/prayer/new', repo: repo, me: _awa, scale: scale, brightness: b);
          await _enter(tester, _textField, 'Une demande de prière assez longue pour vérifier la mise en page.');
          await _tapVisible(tester, find.byKey(const ValueKey('switch-contact')));
          await _tapVisible(tester, find.byKey(const ValueKey('switch-wall')));
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('prayer-submit')));
          await _settle(tester);
          expect(tester.takeException(), isNull);
          await _done(tester);
        });

        testWidgets('confirmation + aide $label', (tester) async {
          final repo = FakePrayerRepository(
            churchList: _churches,
            result: const PrayerSubmitResult(id: 'r', wallPostId: 'w', distress: true, helpLines: [HelpLine(label: 'Ligne d’écoute nationale', phone: '+225 27 00 00 00')]),
          );
          await _pump(tester, location: '/prayer/new', repo: repo, me: _awa, scale: scale, brightness: b);
          await _enter(tester, _textField, 'Je suis épuisé');
          await tester.tap(find.byKey(const ValueKey('prayer-submit')));
          await _settle(tester);
          expect(tester.takeException(), isNull);
          await _done(tester);
        });

        testWidgets('mes demandes, détail et mur $label', (tester) async {
          final repo = FakePrayerRepository(
            mine: _sampleRequests(),
            wallPages: [[_post('a', who: 'Marie-Madeleine Kouassi-N’Guessan', count: 12), _post('b', mine: true)]],
          );
          await _pump(tester, location: '/prayers', repo: repo, me: _awa, scale: scale, brightness: b);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('prayer-r1')));
          await _settle(tester);
          expect(tester.takeException(), isNull);
          _router.go('/');
          await _settle(tester);
          unawaited(_router.push('/prayer-wall'));
          await _settle(tester);
          expect(tester.takeException(), isNull);
          await _done(tester);
        });
      }
    }
  });

  group('accessibilité', () {
    testWidgets('libellés VoiceOver clairs : « Je prie », compteur, actions', (tester) async {
      final handle = tester.ensureSemantics();
      final repo = FakePrayerRepository(wallPages: [[_post('a', who: 'Marie', count: 3)]], churchList: _churches);
      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa);
      expect(find.bySemanticsLabel('Je prie pour cette demande'), findsOneWidget);
      expect(find.bySemanticsLabel('Actions pour la publication de Marie'), findsOneWidget);
      expect(find.bySemanticsLabel('Mur de prière'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('pray-a')));
      await _settle(tester);
      expect(find.bySemanticsLabel('Vous priez pour cette demande'), findsOneWidget);
      await _done(tester);
      handle.dispose();
    });

    testWidgets('formulaire : compteur lu avec « sur 500 »', (tester) async {
      final handle = tester.ensureSemantics();
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Amen');
      await tester.pump();
      expect(find.bySemanticsLabel('4 caractères sur 500'), findsOneWidget);
      await _done(tester);
      handle.dispose();
    });
  });

  group('discrétion', () {
    test('aucun texte de prière dans les journaux : la couche API ne journalise que méthode, chemin, statut', () {
      final src = File('lib/core/api/friendly_errors.dart').readAsStringSync();
      expect(src.contains('requestOptions.data'), isFalse);
      for (final f in Directory('lib/core/prayer').listSync().whereType<File>()) {
        expect(f.readAsStringSync().contains('debugPrint'), isFalse, reason: f.path);
        expect(f.readAsStringSync().contains('print('), isFalse, reason: f.path);
      }
      for (final f in Directory('lib/features/prayer').listSync().whereType<File>()) {
        expect(f.readAsStringSync().contains('debugPrint'), isFalse, reason: f.path);
      }
    });
  });

  group('captures', () {
    testWidgets('formulaire, confirmation, mes demandes, mur (clair et sombre)', (tester) async {
      if (_shotsDir == null) return;
      final repo = FakePrayerRepository(
        churchList: _churches,
        needList: _needs,
        mine: _sampleRequests(),
        result: const PrayerSubmitResult(id: 'req-1', wallPostId: 'wp-1'),
        wallPages: [
          [_post('a', count: 12), _post('b', who: 'Anonyme', count: 0), _post('c', mine: true, count: 4), _post('d', who: 'Jean', count: 27, prayed: true)],
        ],
      );
      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa);
      await _enter(tester, _textField, 'Je confie la guérison de ma mère, hospitalisée depuis une semaine. Que la paix de Dieu nous garde.');
      await tester.tap(find.text('Santé'));
      await _settle(tester);
      await _shot(tester, '01_formulaire');
      await _tapVisible(tester, find.byKey(const ValueKey('switch-wall')));
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, '01b_formulaire_bas');
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      await _shot(tester, '02_confirmation');
      await _done(tester);

      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa, follows: [OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'esv')]);
      await _shot(tester, '07_mur');
      await _done(tester);

      await _pump(tester, location: '/prayer-wall', repo: repo, me: _awa, brightness: Brightness.dark, follows: [OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'esv')]);
      await _shot(tester, '09_mur_sombre');
      await _done(tester);

      await _pump(tester, location: '/prayer/new', repo: repo, me: _awa, brightness: Brightness.dark);
      await _enter(tester, _textField, 'Que Dieu me guide dans cette décision importante.');
      await tester.pump();
      await _shot(tester, '10_formulaire_sombre');
      await _done(tester);
    });
  });
}
