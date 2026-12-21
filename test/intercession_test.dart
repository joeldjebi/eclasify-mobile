import 'dart:async';
import 'dart:ui' as ui;

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/api/reference.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/prayer/intercession_models.dart';
import 'package:eclesify/core/prayer/intercession_repository.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';
import 'package:eclesify/core/prayer/prayer_repository.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/prayer/answered_testimonies_screen.dart';
import 'package:eclesify/features/prayer/intercessor_screen.dart';
import 'package:eclesify/features/prayer/my_prayers_screen.dart';
import 'package:eclesify/features/prayer/offering_screens.dart';
import 'package:eclesify/features/prayer/intercession_widgets.dart';
import 'package:eclesify/ui/widgets.dart' show ErrorView;
import 'package:eclesify/features/prayer/prayer_log_screen.dart';
import 'package:eclesify/features/prayer/prayer_form_screen.dart';
import 'package:eclesify/features/prayer/prayer_wall_screen.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/pay_channels.dart';
import 'package:eclesify/core/prayer/offering_models.dart';
import 'package:eclesify/features/prayer/public_intercessor_screen.dart';
import 'package:eclesify/features/home/prayer_section.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:eclesify/core/api/impact.dart' show TestimonyFormat, impactRepositoryProvider;
import 'package:eclesify/core/testimony/recording.dart';

import 'fake_impact.dart';
import 'fake_intercession.dart';
import 'fake_prayer.dart';
import 'fake_reference.dart';

// Intercesseurs : l'API est simulée, aucun appel réseau.

const _churches = [PrayerChurch(id: 'org-1', name: 'Église Source de Vie', slug: 'esv')];
final _awa = Me(id: 'u-1', firstName: 'Awa', phone: '+2250700000000');
final _now = DateTime.now();

IntercessionSubject _subject(String id, {bool full = false, int count = 1, bool answered = false}) => IntercessionSubject(
      id: id,
      text: 'Je confie la guérison de ma mère, hospitalisée depuis une semaine.',
      need: const PrayerNeed(slug: 'sante', label: 'Santé'),
      displayName: 'Marie',
      committedCount: count,
      maxIntercessors: 3,
      full: full,
      answered: answered,
      createdAt: _now.subtract(const Duration(hours: 4)),
    );

IntercessionCommitment _commitment(String id, IntercessionSubject s, {CommitStatus status = CommitStatus.active, bool today = false}) => IntercessionCommitment(
      id: id,
      subject: s,
      mode: CommitMode.daily,
      days: 7,
      times: const ['05:00', '21:00'],
      status: status,
      checkInsCount: 2,
      checkedInToday: today,
    );

const _verified = Intercessor(id: 'ic-me', displayName: 'Sœur Marie', status: IntercessorStatus.verified, stats: IntercessorStats(activeCommitments: 1, checkIns: 4));

PrayerRequest _request() => PrayerRequest(
      id: 'r1',
      church: const PrayerChurch(id: '', name: ''),
      text: 'Priez pour ma famille.',
      toIntercessors: true,
      committedCount: 2,
      maxIntercessors: 3,
      createdAt: _now.subtract(const Duration(days: 1)),
      intercessors: const [
        PrayerIntercessor(
          id: 'i1',
          displayName: 'Paul K.',
          churchName: 'Église Source de Vie',
          mode: CommitMode.daily,
          days: 7,
          times: ['05:00', '21:00'],
          note: 'Je prie avec foi.',
          checkIns: 3,
          attendance: Attendance(planned: 12, due: 12, prayed: 9, missed: 3, rate: 75, days: [
            AttendanceDay(date: '2027-01-10', slots: [PrayerSlot(time: '05:00', state: SlotState.prayed), PrayerSlot(time: '21:00', state: SlotState.missed)]),
            AttendanceDay(date: '2027-01-11', slots: [PrayerSlot(time: '05:00', state: SlotState.upcoming)]),
          ]),
        ),
        PrayerIntercessor(id: 'i2', displayName: 'Ruth A.', mode: CommitMode.once, times: ['20:00'], inactive: true, status: CommitStatus.completed, endReason: 'ANSWERED'),
      ],
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pump(
  WidgetTester tester, {
  required String location,
  FakePrayerRepository? prayer,
  FakeIntercessionRepository? inter,
  List<String> picks = const [],
  String? selfie,
  FakeImpactRepository? impact,
  FakeReferenceRepository? reference,
  Me? me,
}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  AppLanguage.debugReset('fr');
  addTearDown(AppLanguage.debugReset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final queue = [...picks];
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(me ?? _awa),
    referenceRepositoryProvider.overrideWithValue(reference ?? FakeReferenceRepository()),
    prayerRepositoryProvider.overrideWithValue(prayer ?? FakePrayerRepository(churchList: _churches)),
    intercessionRepositoryProvider.overrideWithValue(inter ?? FakeIntercessionRepository()),
    countriesProvider.overrideWith((ref) async => [
          Country(iso2: 'CI', name: 'Côte d’Ivoire', phoneCode: '+225', phoneLength: 10, currencySymbol: 'FCFA', suggestedAmounts: const [500, 1000, 2000, 5000], minAmount: 100, maxAmount: 1000000, paymentMethods: const []),
        ]),
    pickSelfieProvider.overrideWithValue(() async => selfie),
    impactRepositoryProvider.overrideWithValue(impact ?? FakeImpactRepository()),
    voiceRecorderFactoryProvider.overrideWithValue(_FakeVoice.new),
    timePickerProvider.overrideWithValue((context, initial) async => queue.isEmpty ? null : queue.removeAt(0)),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('ACCUEIL'))),
    GoRoute(path: '/prayer/new', builder: (_, _) => const PrayerFormScreen()),
    GoRoute(path: '/prayers', builder: (_, _) => const MyPrayersScreen(), routes: [
      GoRoute(path: ':id', builder: (_, s) => PrayerDetailScreen(id: s.pathParameters['id']!), routes: [GoRoute(path: 'log', builder: (_, s) => PrayerLogScreen(id: s.pathParameters['id']!))]),
    ]),
    GoRoute(path: '/intercession', builder: (_, _) => const IntercessorScreen(), routes: [
      GoRoute(path: 'commitments', builder: (_, _) => const IntercessorScreen(initialTab: IntercessorTab.commitments)),
    ]),
    GoRoute(path: '/prayers/:id/offer/:iid', builder: (_, s) => OfferingScreen(requestId: s.pathParameters['id']!, intercessorId: s.pathParameters['iid']!)),
    GoRoute(path: '/offering-pending/:id', builder: (_, s) => OfferingPendingScreen(id: s.pathParameters['id']!, offering: s.extra is IntercessorOffering ? s.extra as IntercessorOffering : null, pollInterval: const Duration(milliseconds: 500))),
    GoRoute(path: '/offerings', builder: (_, _) => const MyOfferingsScreen()),
    GoRoute(path: '/intercession/wallet', builder: (_, _) => const IntercessorWalletScreen()),
    GoRoute(path: '/intercession/kyc', builder: (_, _) => const KycScreen()),
    GoRoute(path: '/prayer-wall', builder: (_, _) => const PrayerWallScreen()),
    GoRoute(path: '/prayer-testimonies', builder: (_, _) => const AnsweredTestimoniesScreen()),
    // Bloc « Prière » de l'accueil, seul ; /home-block-large : texte à 1,6× en mode sombre
    GoRoute(path: '/home-block', builder: (_, _) => Scaffold(body: ListView(children: const [HomePrayerSection()]))),
    GoRoute(
      path: '/home-block-large',
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
        child: Theme(
          data: buildTheme(Brightness.dark),
          child: Scaffold(body: ListView(children: const [HomePrayerSection()])),
        ),
      ),
    ),
    GoRoute(path: '/intercessors', builder: (_, _) => const IntercessorDirectoryScreen(), routes: [
      GoRoute(path: ':id', builder: (_, s) => PublicIntercessorScreen(id: s.pathParameters['id']!)),
    ]),
    GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('CONNEXION'))),
    GoRoute(path: '/explore', builder: (_, _) => const Scaffold(body: Text('EXPLORER'))),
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
  unawaited(router.push(location));
  await _settle(tester);
}

/// Bascule le bloc « Prière » de l'accueil sur l'onglet « Prières exaucées ».
Future<void> _answeredTab(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('home-prayer-tab-answered')));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 300));
}

Finder get _textField => find.descendant(of: find.byKey(const ValueKey('prayer-text')), matching: find.byType(CupertinoTextField));
/// Micro simulé : trois secondes de note vocale.
class _FakeVoice implements VoiceRecorder {
  @override
  Stream<double> get level => const Stream.empty();
  @override
  Future<bool> start() async => true;
  @override
  Future<RecordedMedia?> stop() async =>
      const RecordedMedia(format: TestimonyFormat.voice, path: '/tmp/temoignage-priere.m4a', durationSec: 3, mime: 'audio/mp4', sizeBytes: 90000);
  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async {}
}

Finder _in(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoTextField));

void main() {
  test('accueil : un témoignage vocal sans texte reste dans les exaucements', () {
    final h = PrayerHighlights.fromJson({
      'testimonies': [
        {
          'id': 'v',
          'text': '',
          'format': 'VOICE',
          'media': {'id': 'm', 'format': 'VOICE', 'status': 'READY', 'durationSec': 8, 'url': 'https://x/y.m4a'},
        },
        {'id': 't', 'text': 'J’ai été exaucé', 'format': 'TEXT'},
        // Ni texte ni média écoutable : rien à afficher
        {'id': 'vide', 'text': '', 'format': 'VOICE', 'media': {'id': 'm2', 'format': 'VOICE', 'status': 'READY', 'url': null}},
      ],
    });
    expect(h.testimonies.map((t) => t.id), ['v', 't']);
  });

  group('formulaire', () {
    testWidgets('intercesseurs seuls : consentement obligatoire, église/mur/recontact indisponibles', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await _tap(tester, find.text('Les intercesseurs'));
      // Plus de choix d'église ni de visibilité ; mur et recontact désactivés
      expect(find.text('Église Source de Vie'), findsNothing);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).onChanged, isNull);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-wall'))).onChanged, isNotNull, reason: 'le mur est possible sans église');
      expect(find.textContaining('J’accepte que des intercesseurs validés par Eclesify lisent le texte complet'), findsOneWidget);
      await tester.enterText(_textField, 'Priez pour moi');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(repo.submitted, isEmpty, reason: 'sans consentement rien n’est envoyé');
      expect(find.textContaining('Cochez la case'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('consent-intercessors')));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final j = repo.submitted.single.toJson();
      expect(j['toIntercessors'], isTrue);
      expect(j['intercessorConsent'], isTrue);
      expect(j.containsKey('organizationId'), isFalse);
      expect(j['contactMe'], isFalse);
      expect(j['shareOnWall'], isFalse);
      expect(find.byKey(const ValueKey('sent-text')), findsOneWidget);
      expect(find.textContaining('transmise aux intercesseurs'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('« Les deux » : église et intercesseurs, consentement exigé', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, result: const PrayerSubmitResult(id: 'r', toIntercessors: true));
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await _tap(tester, find.text('Les deux'));
      expect(find.text('Église Source de Vie'), findsOneWidget);
      await tester.enterText(_textField, 'Priez pour moi');
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, find.byKey(const ValueKey('consent-intercessors')));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final j = repo.submitted.single.toJson();
      expect(j['organizationId'], 'org-1');
      expect(j['toIntercessors'], isTrue);
      expect(j['intercessorConsent'], isTrue);
      expect(find.textContaining('transmise aux intercesseurs'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('église seule : pas de consentement, comme avant', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', prayer: repo);
      expect(find.byKey(const ValueKey('consent-intercessors')), findsNothing);
      await tester.enterText(_textField, 'Priez pour moi');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final j = repo.submitted.single.toJson();
      expect(j['toIntercessors'], isFalse);
      expect(j.containsKey('intercessorConsent'), isFalse);
      await _done(tester);
    });

    testWidgets('erreur de l’API lisible', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, submitError: ApiException('Vous ne pouvez pas publier sur le mur sans église.', 400));
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await tester.enterText(_textField, 'Priez pour moi');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(find.text('Vous ne pouvez pas publier sur le mur sans église.'), findsOneWidget);
      await _done(tester);
    });
  });

  group('mes demandes', () {
    testWidgets('destinataire et « Ils prient pour vous »', (tester) async {
      final prayer = FakePrayerRepository(churchList: _churches, mine: [_request()]);
      await _pump(tester, location: '/prayers/r1', prayer: prayer);
      expect(find.text('Intercesseurs · ${_dateLabelFree()}'), findsOneWidget);
      expect(find.text('Ils prient pour vous'), findsOneWidget);
      expect(find.text('Paul K.'), findsOneWidget);
      expect(find.text('Chaque jour pendant 7 jours à 05:00 et 21:00'), findsOneWidget);
      expect(find.text('Une fois, à 20:00'), findsOneWidget);
      expect(find.text('« Je prie avec foi. »'), findsOneWidget);
      expect(find.text('9 prières sur 12 prévues (75 %) · 3 manquées'), findsOneWidget);
      expect(find.text('2/3 intercesseurs prient pour vous'), findsOneWidget);
      expect(find.text('Pas encore portée en prière'), findsNothing);
      expect(find.byKey(const ValueKey('end-reason-i2')), findsOneWidget);
      expect(find.text('Prière exaucée'), findsOneWidget);
      // Détail jour par jour dépliable
      expect(find.byKey(const ValueKey('attendance-days-i1')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('attendance-toggle-i1')));
      expect(find.byKey(const ValueKey('attendance-days-i1')), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.xmark_circle), findsOneWidget);
      // Inactif : grisé
      final opacity = tester.widget<Opacity>(find.ancestor(of: find.byKey(const ValueKey('intercessor-i2')), matching: find.byType(Opacity)).first);
      expect(opacity.opacity, lessThan(1));
      await _done(tester);
    });

    testWidgets('aucun intercesseur encore', (tester) async {
      final r = PrayerRequest(id: 'r2', church: const PrayerChurch(id: '', name: ''), text: 'Merci de prier.', toIntercessors: true);
      await _pump(tester, location: '/prayers/r2', prayer: FakePrayerRepository(churchList: _churches, mine: [r]));
      expect(find.byKey(const ValueKey('intercessors-empty')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('signaler un intercesseur : raison obligatoire puis envoi', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/prayers/r1', prayer: FakePrayerRepository(churchList: _churches, mine: [_request()]), inter: inter);
      await _tap(tester, find.byKey(const ValueKey('report-i1')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('report-send')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(inter.reports, isEmpty);
      expect(find.byKey(const ValueKey('report-error')), findsOneWidget);
      await tester.enterText(_in('report-reason'), 'Propos déplacés');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('report-send')));
      await _settle(tester);
      expect(inter.reports.single, ('i1', 'Propos déplacés'));
      await _done(tester);
    });
  });

  group('v2 : sanction, suppression, créneaux', () {
    testWidgets('formulaire : textes adaptés au destinataire', (tester) async {
      await _pump(tester, location: '/prayer/new');
      expect(find.textContaining('Une personne de l’église priera pour vous'), findsOneWidget);
      await _tap(tester, find.text('Les intercesseurs'));
      expect(find.textContaining('Des intercesseurs validés par Eclesify prieront pour vous'), findsOneWidget);
      expect(find.textContaining('lue que par des intercesseurs validés par Eclesify, avec votre accord'), findsOneWidget);
      expect(find.textContaining('Votre demande n’est vue que par le pasteur'), findsNothing);
      await _tap(tester, find.text('Les deux'));
      expect(find.textContaining('et, avec votre accord, par des intercesseurs validés par Eclesify'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('sanction en cours : message avec la date, envoi désactivé', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches)..eligibilityBlockedUntil = DateTime.now().add(const Duration(days: 4));
      await _pump(tester, location: '/prayer/new', prayer: repo);
      expect(find.byKey(const ValueKey('prayer-blocked')), findsOneWidget);
      expect(find.textContaining('Vous pourrez envoyer une nouvelle demande le'), findsOneWidget);
      expect(tester.widget<CupertinoButton>(find.descendant(of: find.byKey(const ValueKey('prayer-submit')), matching: find.byType(CupertinoButton))).onPressed, isNull);
      await _done(tester);
    });

    testWidgets('403 PRAYER_BLOCKED à l’envoi : le formulaire se bloque avec la date', (tester) async {
      final repo = FakePrayerRepository(
        churchList: _churches,
        submitError: ApiException('Vous pourrez envoyer une nouvelle demande le 12/01/2027.', 403, {'errorCode': 'PRAYER_BLOCKED', 'blockedUntil': '2027-01-12T00:00:00.000Z'}),
      );
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await tester.enterText(_textField, 'Priez pour moi');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('prayer-blocked')), findsOneWidget);
      expect(find.textContaining('janvier 2027'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('suppression avec intercesseurs : avertissement de l’API puis « Supprimer quand même »', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [_request()])
        ..activeWarning = 'Des intercesseurs prient pour ce sujet. Si vous le supprimez, ils seront prévenus et vous ne pourrez plus envoyer de demande pendant 5 jours.'
        ..deleteBlockedUntil = DateTime(2027, 1, 12);
      await _pump(tester, location: '/prayers/r1', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('delete-request')));
      await _settle(tester);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Oui, supprimer'));
      await _settle(tester);
      expect(find.textContaining('ils seront prévenus et vous ne pourrez plus envoyer de demande pendant 5 jours'), findsOneWidget);
      expect(repo.deleteConfirms, [false]);
      await tester.tap(find.text('Supprimer quand même'));
      await _settle(tester);
      expect(repo.deleteConfirms, [false, true]);
      expect(repo.deletedIds, ['r1']);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('créneaux du jour : un « J’ai prié » par créneau, états prié / manqué / à venir', (tester) async {
      final inter = FakeIntercessionRepository(me: _verified, commitments: [
        IntercessionCommitment(
          id: 'c1',
          subject: _subject('s1'),
          mode: CommitMode.daily,
          days: 7,
          times: const ['05:00', '12:00', '21:00'],
          checkInsCount: 2,
          attendance: const Attendance(planned: 21, due: 4, prayed: 3, missed: 1, rate: 75),
          todaySlots: const [
            PrayerSlot(time: '05:00', state: SlotState.prayed),
            PrayerSlot(time: '12:00', state: SlotState.missed),
            PrayerSlot(time: '18:00', state: SlotState.upcoming, open: true),
            PrayerSlot(time: '21:00', state: SlotState.upcoming),
          ],
        ),
      ]);
      await _pump(tester, location: '/intercession/commitments', inter: inter);
      expect(find.text('3 prières sur 21 prévues (75 %) · 1 manquée'), findsOneWidget);
      expect(find.byKey(const ValueKey('checkin-c1-05:00')), findsNothing);
      expect(find.byKey(const ValueKey('checkin-c1-12:00')), findsNothing);
      expect(find.text('Manqué'), findsOneWidget);
      // Créneau non ouvert : pas de bouton, seulement l'heure d'ouverture
      expect(find.byKey(const ValueKey('checkin-c1-21:00')), findsNothing);
      expect(find.text('À venir · ouvre 30 min avant 21:00'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('checkin-c1-18:00')));
      await _settle(tester);
      expect(inter.checkedIn, ['c1@18:00']);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('sujet retiré par le fidèle, taux d’assiduité du profil', (tester) async {
      final inter = FakeIntercessionRepository(
        me: const Intercessor(id: 'ic', displayName: 'Marie', status: IntercessorStatus.verified, stats: IntercessorStats(activeCommitments: 0, checkIns: 4, attendanceRate: 82)),
        commitments: [
          IntercessionCommitment(id: 'c9', subject: const IntercessionSubject(id: '', text: ''), status: CommitStatus.completed, endReason: 'REQUEST_DELETED', requestRemoved: true),
        ],
      );
      await _pump(tester, location: '/intercession/commitments', inter: inter);
      expect(find.text('Sujet retiré par le fidèle'), findsOneWidget);
      expect(find.text('Demande supprimée par le fidèle'), findsOneWidget);
      await _done(tester);
    });
  });

  group('mur : demandes confiées aux intercesseurs', () {
    WallPost post(String id, {bool church = false, int? count, bool mine = false, WallStatus? status}) => WallPost(
          id: id,
          text: 'Priez pour ma famille.',
          displayName: 'Marie',
          church: church ? _churches.first : const PrayerChurch(id: '', name: ''),
          toIntercessors: true,
          intercessorsCount: count,
          mine: mine,
          status: status,
          createdAt: _now,
        );

    testWidgets('formulaire « intercesseurs » seul : partage sur le mur avec résumé, publié sans lien ni numéro', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await _tap(tester, find.text('Les intercesseurs'));
      expect(find.textContaining('Seul ce résumé est publié. Sans lien ni numéro de téléphone'), findsOneWidget);
      // Le recontact reste indisponible sans église
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).onChanged, isNull);
      await tester.enterText(_textField, 'Priez pour ma famille, nous traversons une épreuve.');
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, find.byKey(const ValueKey('switch-wall')));
      expect(find.byKey(const ValueKey('prayer-wall-text')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('switch-wall-anonymous')));
      await _tap(tester, find.byKey(const ValueKey('consent-intercessors')));
      await _tap(tester, find.byKey(const ValueKey('prayer-submit')));
      await _settle(tester);
      final j = repo.submitted.single.toJson();
      expect(j.containsKey('organizationId'), isFalse);
      expect(j['shareOnWall'], isTrue);
      expect(j['wallAnonymous'], isTrue);
      expect(j['wallText'], startsWith('Priez pour ma famille'));
      expect(j['contactMe'], isFalse);
      await _done(tester);
    });

    testWidgets('formulaire : sous-titre d’anonymat adapté au destinataire', (tester) async {
      await _pump(tester, location: '/prayer/new');
      expect(find.textContaining('L’église verra « Un fidèle »'), findsOneWidget);
      await _tap(tester, find.text('Les intercesseurs'));
      expect(find.text('Les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.'), findsOneWidget);
      expect(find.textContaining('L’église verra'), findsNothing);
      await _tap(tester, find.text('Les deux'));
      expect(find.text('L’église et les intercesseurs verront « Un fidèle », sans votre nom, votre numéro ni votre photo.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('mur : « Confiée aux intercesseurs » (annuaire) et nombre d’intercesseurs', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, wallPages: [
        [post('a', count: 3), post('b', church: true, count: 1), post('c', church: true)],
      ]);
      await _pump(tester, location: '/prayer-wall', prayer: repo);
      expect(find.text('Confiée aux intercesseurs · ${_dateLabelFree(0)}'), findsOneWidget);
      expect(find.textContaining('3 intercesseurs prient'), findsOneWidget);
      expect(find.textContaining('1 intercesseur prie'), findsOneWidget);
      expect(find.byKey(const ValueKey('to-intercessors-b')), findsNothing, reason: 'post d’église : le nom de l’église');
      expect(find.textContaining('Pour Église Source de Vie'), findsNWidgets(2));
      await _tap(tester, find.byKey(const ValueKey('to-intercessors-a')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('directory-search')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('filtre « Intercesseurs » : scope=intercessors, jamais avec une église', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, wallPages: [
        [post('a', count: 2)],
      ]);
      await _pump(tester, location: '/prayer-wall', prayer: repo);
      await _tap(tester, find.text('Intercesseurs'));
      await _settle(tester);
      expect(repo.wallScopes.last, 'intercessors');
      expect(repo.wallOrgIds.last, isNull);
      await _done(tester);
    });

    testWidgets('mes demandes : publication sans église « en attente de validation par Eclesify »', (tester) async {
      final r = PrayerRequest(
        id: 'rw',
        church: const PrayerChurch(id: '', name: ''),
        text: 'Priez pour moi.',
        toIntercessors: true,
        wallPost: const PrayerWallLink(id: 'p', text: 'Priez pour moi.', anonymous: false, status: WallStatus.pending),
      );
      await _pump(tester, location: '/prayers/rw', prayer: FakePrayerRepository(churchList: _churches, mine: [r]));
      expect(find.textContaining('en attente de validation par Eclesify'), findsOneWidget);
      await _done(tester);
    });
  });

  group('programme, historique, notifications', () {
    PrayerRequest withSchedule({bool notify = true, PrayerStatus status = PrayerStatus.received}) {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      return PrayerRequest(
        id: 'r9',
        church: const PrayerChurch(id: '', name: ''),
        text: 'Priez pour moi.',
        toIntercessors: true,
        status: status,
        notifyOnPrayer: notify,
        committedCount: 2,
        maxIntercessors: 3,
        intercessors: [
          PrayerIntercessor(
            id: 'i1', displayName: 'Dje-Bi', mode: CommitMode.daily, days: 7, times: const ['06:00', '21:00'], timezone: 'Pacific/Auckland',
            nextSlotAt: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 6, 0).toUtc(),
          ),
          PrayerIntercessor(id: 'i2', displayName: 'Ruth', mode: CommitMode.once, times: const ['20:00'], inactive: true, status: CommitStatus.completed, nextSlotAt: DateTime.now().add(const Duration(hours: 1)).toUtc()),
        ],
      );
    }

    testWidgets('programme : prochaine prière en heure locale, fuseau seulement s’il diffère', (tester) async {
      await _pump(tester, location: '/prayers/r9', prayer: FakePrayerRepository(churchList: _churches, mine: [withSchedule()]));
      expect(find.text('Prochaine prière : demain à 06:00'), findsOneWidget);
      expect(find.textContaining('heure de Pacific/Auckland'), findsOneWidget);
      // Intercesseur terminé : pas de prochaine prière
      expect(find.byKey(const ValueKey('next-prayer-i2')), findsNothing);
      await _done(tester);
    });

    testWidgets('prochaine prière : aujourd’hui et date', (tester) async {
      late BuildContext ctx;
      await _pump(tester, location: '/prayers/r9', prayer: FakePrayerRepository(churchList: _churches, mine: [withSchedule()]));
      ctx = tester.element(find.byType(PrayerDetailScreen));
      final now = DateTime(2026, 12, 18, 10);
      expect(nextPrayerWhen(ctx, DateTime(2026, 12, 18, 21), now: now), 'aujourd’hui à 21:00');
      expect(nextPrayerWhen(ctx, DateTime(2026, 12, 19, 6), now: now), 'demain à 06:00');
      expect(nextPrayerWhen(ctx, DateTime(2027, 1, 3, 21), now: now), contains('à 21:00'));
      expect(nextPrayerWhen(ctx, DateTime(2027, 1, 3, 21), now: now), startsWith('le 3'));
      await _done(tester);
    });

    testWidgets('interrupteur de notification : optimiste, retour arrière si erreur', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [withSchedule()]);
      await _pump(tester, location: '/prayers/r9', prayer: repo);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-notify'))).value, isTrue);
      await _tap(tester, find.byKey(const ValueKey('switch-notify')));
      await _settle(tester);
      expect(repo.notifyCalls, [false]);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-notify'))).value, isFalse);
      repo.notifyError = ApiException('Impossible pour le moment.', 400);
      await _tap(tester, find.byKey(const ValueKey('switch-notify')));
      await _settle(tester);
      expect(repo.notifyCalls, [false, true]);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-notify'))).value, isFalse, reason: 'retour arrière');
      expect(find.text('Impossible pour le moment.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('interrupteur absent si la demande est exaucée', (tester) async {
      await _pump(tester, location: '/prayers/r9', prayer: FakePrayerRepository(churchList: _churches, mine: [withSchedule(status: PrayerStatus.answered)]));
      expect(find.byKey(const ValueKey('switch-notify')), findsNothing);
      expect(find.byKey(const ValueKey('prayer-log-open')), findsOneWidget);
      await _done(tester);
    });

    PrayerLogEntry entry(String id, PrayerLogType t, {String? slot, String? reason, int hoursAgo = 1}) => PrayerLogEntry(
          id: id,
          type: t,
          at: DateTime(2026, 12, 18, 21, 4).subtract(Duration(hours: hoursAgo)),
          intercessor: const OfferingLogWho(id: 'i1', displayName: 'Dje-Bi'),
          slotTime: slot,
          endReason: reason,
        );

    testWidgets('historique : lignes, pagination par défilement, motif d’arrêt', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [withSchedule()])
        ..logPages = [
          [entry('l1', PrayerLogType.prayed, slot: '21:00', hoursAgo: 0), entry('l2', PrayerLogType.ended, reason: 'ANSWERED')],
          [entry('l3', PrayerLogType.committed, hoursAgo: 48)],
        ];
      await _pump(tester, location: '/prayers/r9/log', prayer: repo);
      expect(find.text('Dje-Bi a prié · 18 déc. à 21:04 (créneau de 21:00)'), findsOneWidget);
      expect(find.textContaining('a arrêté de porter ce sujet'), findsOneWidget);
      expect(find.text('Motif : Prière exaucée'), findsOneWidget);
      // La suite se charge sans action (liste courte : fin atteinte)
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('a commencé à porter ce sujet'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('historique : vide et erreur', (tester) async {
      await _pump(tester, location: '/prayers/r9/log', prayer: FakePrayerRepository(churchList: _churches, mine: [withSchedule()]));
      expect(find.text('Pas encore d’historique'), findsOneWidget);
      await _done(tester);
      final bad = FakePrayerRepository(churchList: _churches, mine: [withSchedule()])..logError = ApiException('Indisponible', 500);
      await _pump(tester, location: '/prayers/r9/log', prayer: bad);
      expect(find.byType(ErrorView), findsOneWidget);
      await _done(tester);
    });

    testWidgets('historique ouvert depuis le détail', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [withSchedule()])..logPages = [[entry('l1', PrayerLogType.committed)]];
      await _pump(tester, location: '/prayers/r9', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('prayer-log-open')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('log-l1')), findsOneWidget);
      await _done(tester);
    });
  });

  group('étape 3 : offrandes, portefeuille, identité, retraits', () {
    PrayerRequest answered({bool testimony = true, bool canOffer = true, int offered = 0}) => PrayerRequest(
          id: 'r8',
          church: _churches.first,
          text: 'Merci.',
          status: PrayerStatus.answered,
          toIntercessors: true,
          testimony: testimony ? const PrayerTestimony(id: 't', text: 'Dieu est fidèle envers nous.') : null,
          intercessors: [
            PrayerIntercessor(id: 'i1', displayName: 'Paul K.', times: const ['05:00'], canOffer: canOffer, offeredTotal: offered),
          ],
        );

    testWidgets('canOffer : bouton « Faire une offrande », déjà donné', (tester) async {
      await _pump(tester, location: '/prayers/r8', prayer: FakePrayerRepository(churchList: _churches, mine: [answered(offered: 1500)]));
      expect(find.byKey(const ValueKey('offer-i1')), findsOneWidget);
      expect(find.byKey(const ValueKey('offered-i1')), findsOneWidget);
      expect(find.textContaining('Déjà donné'), findsOneWidget);
      expect(find.byKey(const ValueKey('offer-need-testimony')), findsNothing);
      await _done(tester);
    });

    testWidgets('exaucée sans témoignage : pas de bouton, invitation à témoigner', (tester) async {
      await _pump(tester, location: '/prayers/r8', prayer: FakePrayerRepository(churchList: _churches, mine: [answered(testimony: false, canOffer: false)]));
      expect(find.byKey(const ValueKey('offer-i1')), findsNothing);
      expect(find.text('Écrivez votre témoignage pour pouvoir faire une offrande.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('offrande : devis avec frais, création client app, attente puis remerciement', (tester) async {
      final inter = FakeIntercessionRepository(
        offeringStatuses: const ['PENDING', 'PENDING', 'PENDING', 'PENDING', 'SUCCEEDED'],
        createdOffering: const IntercessorOffering(
          id: 'of1',
          status: 'PENDING',
          amount: 2000,
          total: 2100,
          validationData: [ValidationItem(method: 'ussd', data: '*144*4#')],
          intercessor: OfferingIntercessor(id: 'i1', displayName: 'Paul K.'),
        ),
      );
      await _pump(tester, location: '/prayers/r8/offer/i1', prayer: FakePrayerRepository(churchList: _churches, mine: [answered()]), inter: inter);
      expect(find.byKey(const ValueKey('offer-note')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('offer-amount-2000')));
      await tester.pump(const Duration(seconds: 1));
      expect(inter.offeringQuotes.last, 'i1|2000|null');
      expect(find.byKey(const ValueKey('offer-quote')), findsOneWidget);
      expect(find.text('100 FCFA'), findsOneWidget);
      expect(find.text('Offrir 2 100 FCFA'), findsOneWidget);
      await tester.enterText(_in('offer-message'), 'Merci pour vos prières');
      await _tap(tester, find.byKey(const ValueKey('offer-anonymous')));
      await _tap(tester, find.byKey(const ValueKey('offer-submit')));
      await _settle(tester);
      final (rid, req) = inter.createdRequests.single;
      expect(rid, 'r8');
      expect(req.toJson(), {'intercessorId': 'i1', 'amount': 2000, 'message': 'Merci pour vos prières', 'anonymous': true, 'client': 'app'});
      expect(find.byKey(const ValueKey('pay-instructions')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Merci pour votre offrande'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('offrande : montant hors limites, pas d’envoi', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/prayers/r8/offer/i1', prayer: FakePrayerRepository(churchList: _churches, mine: [answered()]), inter: inter);
      await tester.enterText(find.byKey(const ValueKey('offer-custom')), '50');
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.widget<CupertinoButton>(find.descendant(of: find.byKey(const ValueKey('offer-submit')), matching: find.byType(CupertinoButton))).onPressed, isNull);
      expect(inter.offeringQuotes.where((q) => q.contains('|50|')), isEmpty);
      await _done(tester);
    });

    testWidgets('portefeuille : montants, identité à vérifier, offrandes, retrait annulable', (tester) async {
      final inter = FakeIntercessionRepository(
        walletData: const IntercessorWallet(
          balance: 5000,
          available: 3000,
          pending: 2000,
          totalReceived: 9000,
          kycStatus: 'REJECTED',
          kycNote: 'Photo floue.',
          withdrawBlock: 'KYC_REJECTED',
          offerings: [WalletOffering(id: 'wo1', amount: 1000, from: 'Marie', message: 'Merci !')],
          withdrawals: [WalletWithdrawal(id: 'w1', status: 'REQUESTED', amount: 2000, operator: 'MTN MoMo', destination: '+225****11')],
        ),
      );
      await _pump(tester, location: '/intercession/wallet', inter: inter);
      expect(find.text('5 000 FCFA'), findsOneWidget);
      expect(find.text('3 000 FCFA'), findsOneWidget);
      expect(find.text('9 000 FCFA'), findsOneWidget);
      expect(find.text('Identité non validée'), findsOneWidget);
      expect(find.text('Motif : Photo floue.'), findsOneWidget);
      expect(find.byKey(const ValueKey('withdraw-open')), findsNothing);
      expect(find.byKey(const ValueKey('withdraw-block')), findsOneWidget);
      expect(find.text('Marie'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('withdraw-cancel-w1')));
      await _settle(tester);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Annuler le retrait'));
      await _settle(tester);
      expect(inter.cancelledWithdrawals, ['w1']);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('identité intercesseur : type de pièce choisi dans la liste, code envoyé', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/intercession/kyc', inter: inter, selfie: '/tmp/selfie-test.jpg');
      await _tap(tester, find.byKey(const ValueKey('kyc-type')));
      await _settle(tester);
      expect(find.text('Permis de conduire'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('idtype-option-DRIVING_LICENSE')));
      await _settle(tester);
      await tester.enterText(find.byKey(const ValueKey('kyc-name')), 'Awa Konan');
      await tester.enterText(find.byKey(const ValueKey('kyc-number')), 'CI0012345');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('kyc-take')));
      await _tap(tester, find.byKey(const ValueKey('kyc-submit')));
      await _settle(tester);
      expect(inter.kycSubmissions.single['idType'], 'DRIVING_LICENSE');
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('exaucement : ville du témoignage choisie dans la liste', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [PrayerRequest(id: 'r5', church: _churches.first, text: 'Un emploi pour mon frère.', createdAt: _now.subtract(const Duration(days: 2)))]);
      await _pump(tester, location: '/prayers/r5', prayer: repo, me: Me(id: 'u-1', firstName: 'Awa', countryIso2: 'CI'));
      await _tap(tester, find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      await tester.enterText(_in('answer-text'), 'Mon frère a trouvé un emploi.');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('answer-city')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('city-option-Yamoussoukro')));
      await _settle(tester);
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.answeredTestimonies.single!.toJson()['city'], 'Yamoussoukro');
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('identité : champs et selfie obligatoires, envoi', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/intercession/kyc', inter: inter, selfie: '/tmp/selfie-test.jpg');
      await _tap(tester, find.byKey(const ValueKey('kyc-submit')));
      expect(find.byKey(const ValueKey('kyc-error')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('kyc-name')), 'Awa Konan');
      await tester.enterText(find.byKey(const ValueKey('kyc-number')), 'CI0012345');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('kyc-submit')));
      expect(find.text('Prenez votre selfie avec la caméra.'), findsOneWidget);
      expect(inter.kycSubmissions, isEmpty);
      await _tap(tester, find.byKey(const ValueKey('kyc-take')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('kyc-preview')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('kyc-submit')));
      await _settle(tester);
      expect(inter.kycSubmissions.single, {'fullName': 'Awa Konan', 'idType': '', 'idNumber': 'CI0012345', 'selfie': '/tmp/selfie-test.jpg'});
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('retrait : minimum, devis des frais, confirmation puis demande', (tester) async {
      final inter = FakeIntercessionRepository(
        walletData: const IntercessorWallet(balance: 8000, available: 8000, minWithdrawal: 1000, kycStatus: 'VERIFIED', canWithdraw: true),
      );
      await _pump(tester, location: '/intercession/wallet', inter: inter);
      expect(find.text('Identité vérifiée'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('withdraw-open')));
      await _settle(tester);
      await tester.enterText(find.byKey(const ValueKey('withdraw-phone')), '+2250700000000');
      await tester.enterText(find.byKey(const ValueKey('withdraw-amount')), '500');
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, find.byKey(const ValueKey('withdraw-continue')));
      await _tap(tester, find.byKey(const ValueKey('withdraw-confirm')));
      await _settle(tester);
      expect(inter.withdrawalRequests, isEmpty);
      expect(find.textContaining('minimum'), findsWidgets);
      await tester.enterText(find.byKey(const ValueKey('withdraw-amount')), '5000');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('withdraw-quote')), findsOneWidget);
      expect(find.text('4 900 FCFA'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('withdraw-confirm')));
      await _settle(tester);
      expect(inter.withdrawalRequests.single, (5000, '+2250700000000', 'Orange Money'));
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('mes offrandes', (tester) async {
      await _pump(tester, location: '/offerings');
      expect(find.byKey(const ValueKey('offering-o1')), findsOneWidget);
      expect(find.text('2 000 FCFA'), findsOneWidget);
      await _done(tester);
    });
  });

  group('étape 2 : témoignage et pages publiques', () {
    PrayerRequest open() => PrayerRequest(id: 'r5', church: _churches.first, text: 'Un emploi pour mon frère.', createdAt: _now.subtract(const Duration(days: 2)));

    testWidgets('clavier ouvert : le bouton d’envoi reste visible au-dessus du clavier', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [open()]);
      await _pump(tester, location: '/prayers/r5', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      // Clavier iOS (336 pt) ouvert pendant la saisie d'un long témoignage
      tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
      await tester.enterText(_in('answer-text'), 'Mon frère a trouvé un emploi. ' * 12);
      await _settle(tester);
      final button = tester.getRect(find.byKey(const ValueKey('answer-confirm')));
      expect(button.bottom, lessThanOrEqualTo(852 - 336));
      expect(button.top, greaterThan(0));
      expect(find.byKey(const ValueKey('answer-confirm')).hitTestable(), findsOneWidget);
      // Feuille ouverte au-dessus du clavier : rien ne déborde
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('answer-confirm')));
      // Le clavier se ferme avec la feuille
      tester.view.resetViewInsets();
      await _settle(tester);
      expect(repo.answeredTestimonies.single!.text, startsWith('Mon frère'));
      await _done(tester);
    });

    testWidgets('témoignage en note vocale : enregistrement, consentement, envoi du fichier puis du témoignage', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [open()]);
      final impact = FakeImpactRepository();
      await _pump(tester, location: '/prayers/r5', prayer: repo, impact: impact);
      await _tap(tester, find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      await _tap(tester, find.text('Note vocale'));
      await _settle(tester);
      // Pas d'anonymat pour la voix : l'interrupteur disparaît, la raison est donnée
      expect(find.byKey(const ValueKey('answer-anonymous')), findsNothing);
      expect(find.byKey(const ValueKey('answer-no-anonymous')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('record-start')));
      await tester.pump(const Duration(seconds: 1));
      await _tap(tester, find.byKey(const ValueKey('record-stop')));
      await _settle(tester);
      // Sans consentement : rien n'est envoyé
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('answer-error')), findsOneWidget);
      expect(impact.uploads, isEmpty);
      await _tap(tester, find.byKey(const ValueKey('answer-media-consent')));
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(impact.uploads.single.format, TestimonyFormat.voice);
      expect(repo.answeredTestimonies.single!.toJson(), {
        'anonymous': false,
        'publicConsent': true,
        'format': 'VOICE',
        'mediaId': 'media-1',
        'consentMedia': true,
      });
      await _done(tester);
    });

    testWidgets('exaucement avec témoignage : validations puis envoi', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [open()]);
      await _pump(tester, location: '/prayers/r5', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      await tester.enterText(_in('answer-text'), 'Trop court');
      await tester.enterText(_in('answer-thanks'), 'Merci à tous !');
      await tester.enterText(find.byKey(const ValueKey('answer-city')), '  Abidjan ');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('answer-anonymous')));
      await tester.enterText(_in('answer-text'), 'Mon frère a trouvé un emploi.');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      final d = repo.answeredTestimonies.single!;
      expect(d.toJson(), {'text': 'Mon frère a trouvé un emploi.', 'anonymous': true, 'publicConsent': true, 'thanksNote': 'Merci à tous !', 'city': 'Abidjan', 'format': 'TEXT'});
      // Détail : témoignage et statut de publication
      expect(find.byKey(const ValueKey('prayer-detail-testimony')), findsOneWidget);
      expect(find.text('En attente de validation'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('exaucement : texte trop court refusé quand il est saisi', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [open()]);
      await _pump(tester, location: '/prayers/r5', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('mark-answered')));
      await _settle(tester);
      await tester.enterText(_in('answer-text'), 'Court');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.answeredIds, isEmpty);
      expect(find.byKey(const ValueKey('answer-error')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('exaucée sans témoignage : « Écrire mon témoignage » (privé)', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches, mine: [PrayerRequest(id: 'r6', church: _churches.first, text: 'Merci.', status: PrayerStatus.answered)]);
      await _pump(tester, location: '/prayers/r6', prayer: repo);
      await _tap(tester, find.byKey(const ValueKey('write-testimony')));
      await _settle(tester);
      await tester.enterText(_in('answer-text'), 'Dieu a été fidèle envers nous.');
      await tester.pump(const Duration(milliseconds: 300));
      // Publication cochée par défaut : le fidèle la décoche pour le garder privé
      await _tap(tester, find.byKey(const ValueKey('answer-consent')));
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.testimonyWrites, ['create']);
      expect(find.text('Privé : vous seul le voyez'), findsOneWidget);
      // Suppression avec confirmation
      await _tap(tester, find.byKey(const ValueKey('testimony-delete')));
      await _settle(tester);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Supprimer'));
      await _settle(tester);
      expect(repo.testimonyWrites, ['create', 'delete']);
      expect(find.byKey(const ValueKey('write-testimony')), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    for (final (label, t, expected) in <(String, PrayerTestimony, String)>[
      ('publié', const PrayerTestimony(id: 't', text: 'Gloire à Dieu pour tout.', publicConsent: true, status: TestimonyStatus.approved), 'Publié'),
      ('refusé', const PrayerTestimony(id: 't', text: 'Gloire à Dieu pour tout.', publicConsent: true, status: TestimonyStatus.rejected, rejectionReason: 'Contenu inapproprié.'), 'Refusé'),
      ('masqué', const PrayerTestimony(id: 't', text: 'Gloire à Dieu pour tout.', publicConsent: true, status: TestimonyStatus.approved, hidden: true), 'Masqué'),
    ]) {
      testWidgets('statut de publication : $label', (tester) async {
        final r = PrayerRequest(id: 'r7', church: _churches.first, text: 'Merci.', status: PrayerStatus.answered, testimony: t);
        await _pump(tester, location: '/prayers/r7', prayer: FakePrayerRepository(churchList: _churches, mine: [r]));
        expect(find.text(expected), findsOneWidget);
        if (t.status == TestimonyStatus.rejected) expect(find.text('Motif : Contenu inapproprié.'), findsOneWidget);
        // Un témoignage publié (approuvé, avec consentement) n'est plus modifiable
        expect(find.byKey(const ValueKey('testimony-edit')), t.locked ? findsNothing : findsOneWidget);
        await _done(tester);
      });
    }

    testWidgets('page publique : profil, stats, témoignages paginés, signaler', (tester) async {
      final inter = FakeIntercessionRepository(
        publicDetail: PublicIntercessorDetail(
          profile: PublicIntercessor(
            id: 'i1',
            displayName: 'Paul Kouassi',
            bio: 'Je prie depuis vingt ans.',
            church: const PrayerChurch(id: 'o', name: 'Église Source de Vie', slug: 'esv'),
            countryName: 'Côte d’Ivoire',
            since: DateTime(2026, 3, 5),
            stats: const PublicStats(requestsCarried: 12, answered: 5, attendanceRate: 88),
          ),
          testimonies: [PublicTestimony(id: 't1', text: 'Dieu a guéri ma mère.', displayName: 'Marie', createdAt: _now)],
          nextCursor: 'c2',
        ),
        moreTestimonies: [PublicTestimony(id: 't2', text: 'Un emploi trouvé.', displayName: 'Anonyme', createdAt: _now)],
      );
      await _pump(tester, location: '/intercessors/i1', inter: inter);
      expect(find.text('Paul Kouassi'), findsWidgets);
      expect(find.text('Je prie depuis vingt ans.'), findsOneWidget);
      expect(find.text('Église : Église Source de Vie'), findsOneWidget);
      expect(find.textContaining('Intercesseur depuis'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('88 %'), findsOneWidget);
      expect(find.byKey(const ValueKey('public-testimony-t1')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('public-more')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('public-testimony-t2')), findsOneWidget);
      expect(find.byKey(const ValueKey('public-more')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('public-report')));
      await _settle(tester);
      await tester.enterText(_in('report-reason'), 'Propos déplacés');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('report-send')));
      await _settle(tester);
      expect(inter.reports.single, ('i1', 'Propos déplacés'));
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('annuaire : liste, recherche, tri, ouverture d’une page', (tester) async {
      PublicIntercessor p(String id, String name) => PublicIntercessor(id: id, displayName: name, stats: const PublicStats(requestsCarried: 3, answered: 1));
      final inter = FakeIntercessionRepository(
        directoryPages: [
          [p('a', 'Anne Kouamé'), p('b', 'Paul Kouassi')],
        ],
        publicDetail: PublicIntercessorDetail(profile: p('a', 'Anne Kouamé')),
      );
      await _pump(tester, location: '/intercessors', inter: inter);
      expect(find.text('Anne Kouamé'), findsOneWidget);
      expect(find.text('3 sujets portés · 1 exaucés'), findsNWidgets(2));
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('directory-search')), matching: find.byType(EditableText)), 'Paul');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await _settle(tester);
      expect(inter.directoryQueries.last, 'Paul|answered|1');
      await tester.tap(find.text('Récents'));
      await _settle(tester);
      expect(inter.directoryQueries.last, 'Paul|recent|1');
      await _tap(tester, find.byKey(const ValueKey('directory-a')));
      await _settle(tester);
      expect(find.text('Pas encore de témoignage publié.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('« Ils prient pour vous » : le nom ouvre la page publique', (tester) async {
      final inter = FakeIntercessionRepository(publicDetail: const PublicIntercessorDetail(profile: PublicIntercessor(id: 'i1', displayName: 'Paul K.')));
      await _pump(tester, location: '/prayers/r1', prayer: FakePrayerRepository(churchList: _churches, mine: [_request()]), inter: inter);
      await _tap(tester, find.byKey(const ValueKey('intercessor-open-i1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('public-stats')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('espace intercesseur : témoignage et remerciement sur un engagement exaucé', (tester) async {
      final subject = IntercessionSubject(
        id: 's9',
        text: 'Guérison de ma mère.',
        displayName: 'Marie',
        answered: true,
        testimony: const SubjectTestimony(text: 'Elle est guérie, gloire à Dieu.', displayName: 'Marie', thanksNote: 'Merci pour vos prières !'),
      );
      final inter = FakeIntercessionRepository(me: _verified, commitments: [_commitment('c3', subject, status: CommitStatus.completed)]);
      await _pump(tester, location: '/intercession/commitments', inter: inter);
      expect(find.byKey(const ValueKey('commit-testimony-c3')), findsOneWidget);
      expect(find.text('Elle est guérie, gloire à Dieu.'), findsOneWidget);
      expect(find.text('Merci pour vos prières !'), findsOneWidget);
      await _done(tester);
    });
  });

  group('accueil : bloc Prière', () {
    final highlights = PrayerHighlights(
      intercessorsTotal: 12,
      faces: const [
        IntercessorFace(id: 'i1', displayName: 'Grâce Bamba'),
        IntercessorFace(id: 'i2', displayName: 'Samuel Kouadio'),
        IntercessorFace(id: 'i3', displayName: 'Joseph Traoré'),
      ],
      testimonies: [
        HighlightTestimony(id: 't1', text: 'Après six mois sans travail, j’ai signé mon contrat lundi. Merci à ceux qui ont prié avec moi.', displayName: 'Un fidèle', intercessorsCount: 3, createdAt: DateTime(2026, 12, 18)),
        const HighlightTestimony(id: 't2', text: 'Ma mère est sortie de l’hôpital. Dieu est fidèle.', displayName: 'Marie', city: 'Bouaké', intercessorsCount: 1),
      ],
    );

    testWidgets('intercesseurs, témoignages d’exaucement, bouton vers le formulaire', (tester) async {
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      expect(find.text('Vous n’êtes pas seul.'), findsOneWidget);
      expect(find.text('12 intercesseurs prient pour les fidèles'), findsOneWidget);
      expect(find.text('Prières exaucées'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-tab-prayer')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-testimony-t1')), findsNothing, reason: 'onglet « Prière » par défaut');
      await _answeredTab(tester);
      expect(find.text('Vous n’êtes pas seul.'), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-testimony-t1')), findsOneWidget);
      // Auteur sur sa ligne (avec avatar), ville et intercesseurs dessous
      expect(find.descendant(of: find.byKey(const ValueKey('home-prayer-testimony-t1')), matching: find.text('Un fidèle')), findsOneWidget);
      expect(find.text('portée par 3 intercesseurs'), findsOneWidget);
      expect(find.text('Bouaké · portée par 1 intercesseur', skipOffstage: false), findsOneWidget);
      // Texte entre guillemets, comme dans la maquette
      expect(find.text('« Ma mère est sortie de l’hôpital. Dieu est fidèle. »', skipOffstage: false), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Prière exaucée. Témoignage de Un fidèle')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('home-prayer-tab-prayer')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.byKey(const ValueKey('home-prayer-ask')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('prayer-text')), findsOneWidget, reason: 'le bouton ouvre le formulaire de demande');
      await _done(tester);
    });

    testWidgets('« Voir tout » : tous les témoignages publiés, texte complet, page suivante en défilant', (tester) async {
      final inter = FakeIntercessionRepository(highlightsData: highlights)
        ..allTestimonies = [
          for (var i = 0; i < 25; i++)
            HighlightTestimony(id: 'a$i', text: 'Témoignage numéro $i : Dieu a répondu à notre prière.', displayName: 'Fidèle $i', city: i.isEven ? 'Abidjan' : null),
        ];
      await _pump(tester, location: '/home-block', inter: inter);
      await _answeredTab(tester);
      await _tap(tester, find.byKey(const ValueKey('home-prayer-see-all')));
      await _settle(tester);
      expect(find.byType(AnsweredTestimoniesScreen), findsOneWidget);
      expect(find.text('« Témoignage numéro 0 : Dieu a répondu à notre prière. »'), findsOneWidget);
      expect(find.text('Fidèle 0'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('home-prayer-testimony-a0')), matching: find.text('Abidjan')), findsOneWidget);
      expect(find.text('Fidèle 1'), findsOneWidget);
      expect(inter.answeredPages, [1]);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('home-prayer-testimony-a24')), 400, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      expect(inter.answeredPages, [1, 2]);
      await _done(tester);
    });

    testWidgets('rangée : 10 cartes au plus, la 11e est « Voir tout »', (tester) async {
      final many = PrayerHighlights(
        intercessorsTotal: 12,
        faces: highlights.faces,
        testimonies: [for (var i = 0; i < 11; i++) HighlightTestimony(id: 'm$i', text: 'Prière exaucée numéro $i.', displayName: 'Fidèle $i')],
      );
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: many));
      await _answeredTab(tester);
      final row = find.byKey(const ValueKey('home-prayer-testimonies'));
      expect(find.descendant(of: row, matching: find.byType(AnsweredTestimonyCard)), findsNWidgets(10));
      expect(find.text('« Prière exaucée numéro 10. »'), findsNothing);
      final seeAll = find.byKey(const ValueKey('home-prayer-testimonies-see-all'));
      expect(seeAll, findsOneWidget);
      await tester.ensureVisible(seeAll);
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, seeAll);
      await _settle(tester);
      expect(find.byType(AnsweredTestimoniesScreen), findsOneWidget);
      await _done(tester);
    });

    testWidgets('10 témoignages ou moins : pas de carte « Voir tout » dans la rangée', (tester) async {
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-testimonies-see-all')), findsNothing);
      await _done(tester);
    });

    testWidgets('sans témoignage publié : pas de « Voir tout »', (tester) async {
      await _pump(tester, location: '/home-block');
      expect(find.byKey(const ValueKey('home-prayer-see-all')), findsNothing);
      await _done(tester);
    });

    testWidgets('liens : annuaire des intercesseurs et mur de prière', (tester) async {
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      await _tap(tester, find.byKey(const ValueKey('home-prayer-intercessors')));
      await _settle(tester);
      expect(find.byType(IntercessorDirectoryScreen), findsOneWidget);
      await _done(tester);
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      await _tap(tester, find.byKey(const ValueKey('home-prayer-wall')));
      await _settle(tester);
      expect(find.byType(PrayerWallScreen), findsOneWidget);
      await _done(tester);
    });

    testWidgets('sans intercesseur ni témoignage : texte et bouton, jamais vide ; sans demande, pas de « Témoignez »', (tester) async {
      await _pump(tester, location: '/home-block');
      expect(find.text('Vous n’êtes pas seul.'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-ask')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-intercessors')), findsNothing);
      // Ni témoignage ni demande dont témoigner : pas de rangée « Prières exaucées »
      expect(find.byKey(const ValueKey('home-prayer-answered')), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-wall')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('suivi : demande en cours à la place de l’intro, qui a prié, jamais le texte', (tester) async {
      final repo = FakePrayerRepository(mine: [_request()]);
      await _pump(tester, location: '/home-block', prayer: repo, inter: FakeIntercessionRepository(highlightsData: highlights));
      expect(find.byKey(const ValueKey('home-prayer-follow-r1')), findsOneWidget);
      expect(find.text('Vous n’êtes pas seul.'), findsNothing);
      expect(find.text('VOTRE DEMANDE DE PRIÈRE'), findsOneWidget);
      expect(find.text('Voir le journal'), findsOneWidget);
      expect(find.text('1 intercesseur a prié pour vous'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^envoyée .+ aux intercesseurs$')), findsOneWidget);
      expect(find.textContaining('Priez pour ma famille'), findsNothing, reason: 'le texte de la demande n’apparaît jamais à l’accueil');
      expect(find.byKey(const ValueKey('home-prayer-follow-more')), findsNothing);
      // Les témoignages restent accessibles dans l'onglet « Prières exaucées »
      expect(find.byKey(const ValueKey('home-prayer-tab-answered')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('home-prayer-follow-open')));
      await _settle(tester);
      expect(find.byType(PrayerLogScreen), findsOneWidget, reason: '« Voir le journal » ouvre l’historique des prières');
      await _done(tester);
    });

    testWidgets('suivi : demande reçue sans intercesseur, autres demandes en cours', (tester) async {
      PrayerRequest req(String id, int daysAgo) => PrayerRequest(
          id: id, church: const PrayerChurch(id: '', name: ''), text: 'Secret.', toIntercessors: true, createdAt: _now.subtract(Duration(days: daysAgo)));
      final repo = FakePrayerRepository(mine: [req('a', 1), req('b', 3), req('c', 5)]);
      await _pump(tester, location: '/home-block', prayer: repo);
      expect(find.byKey(const ValueKey('home-prayer-follow-a')), findsOneWidget);
      expect(find.text('Votre demande est bien reçue'), findsOneWidget);
      expect(find.text('Des intercesseurs vont la porter dans la prière.'), findsOneWidget);
      expect(find.text('+ 2 autres demandes en cours'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('home-prayer-follow-more')));
      await _settle(tester);
      expect(find.byType(MyPrayersScreen), findsOneWidget);
      await _done(tester);
    });

    testWidgets('témoigner : choix du sujet (ouvertes et exaucées sans témoignage), texte obligatoire, exaucée du même coup', (tester) async {
      final repo = FakePrayerRepository(mine: [
        PrayerRequest(id: 'o1', church: _churches.first, text: 'Un emploi pour mon frère.', createdAt: _now.subtract(const Duration(days: 2))),
        PrayerRequest(id: 'a1', church: _churches.first, text: 'Guérison.', status: PrayerStatus.answered),
        PrayerRequest(
          id: 'a2',
          church: _churches.first,
          text: 'Déjà témoigné.',
          status: PrayerStatus.answered,
          testimony: const PrayerTestimony(id: 'tm', text: 'Merci Seigneur pour tout.'),
        ),
      ]);
      await _pump(tester, location: '/home-block', prayer: repo);
      await _answeredTab(tester);
      await _tap(tester, find.byKey(const ValueKey('home-prayer-testify')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('testify-subject-o1')), findsOneWidget);
      expect(find.byKey(const ValueKey('testify-subject-a1')), findsOneWidget);
      expect(find.byKey(const ValueKey('testify-subject-a2')), findsNothing, reason: 'déjà un témoignage');
      await _tap(tester, find.byKey(const ValueKey('testify-subject-o1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('testify-marks-answered')), findsOneWidget);
      // Sans texte : rien n'est envoyé
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.answeredIds, isEmpty);
      expect(find.byKey(const ValueKey('answer-error')), findsOneWidget);
      await tester.enterText(_in('answer-text'), 'Mon frère a trouvé un emploi.');
      await _settle(tester);
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.answeredIds, ['o1']);
      expect(repo.answeredTestimonies.single!.toJson()['publicConsent'], isTrue);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('témoigner : demande déjà exaucée → témoignage créé', (tester) async {
      final repo = FakePrayerRepository(mine: [PrayerRequest(id: 'a1', church: _churches.first, text: 'Guérison.', status: PrayerStatus.answered)]);
      await _pump(tester, location: '/home-block', prayer: repo);
      await _answeredTab(tester);
      await _tap(tester, find.byKey(const ValueKey('home-prayer-testify')));
      await _settle(tester);
      await _tap(tester, find.byKey(const ValueKey('testify-subject-a1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('testify-marks-answered')), findsNothing);
      await tester.enterText(_in('answer-text'), 'Ma mère est sortie de l’hôpital.');
      await _tap(tester, find.byKey(const ValueKey('answer-confirm')));
      await _settle(tester);
      expect(repo.testimonyWrites, ['create']);
      expect(repo.answeredIds, isEmpty);
      await tester.pump(const Duration(seconds: 4));
      await _done(tester);
    });

    testWidgets('« Témoignez » caché sans demande, ou si aucune ne peut recevoir de témoignage', (tester) async {
      // Aucune demande soumise
      await _pump(tester, location: '/home-block', prayer: FakePrayerRepository(churchList: _churches));
      await _settle(tester);
      expect(find.byKey(const ValueKey('home-prayer-ask')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-tab-answered')), findsNothing, reason: 'rien à montrer : pas d’onglets');
      await _done(tester);
      // Seulement une demande close : rien dont témoigner
      await _pump(
        tester,
        location: '/home-block',
        prayer: FakePrayerRepository(churchList: _churches, mine: [PrayerRequest(id: 'c1', church: _churches.first, text: 'Merci.', status: PrayerStatus.closed)]),
      );
      await _settle(tester);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-tab-answered')), findsNothing);
      await _done(tester);
      // Une demande exaucée sans témoignage : l'onglet « Prières exaucées » propose de témoigner
      await _pump(
        tester,
        location: '/home-block',
        prayer: FakePrayerRepository(churchList: _churches, mine: [PrayerRequest(id: 'a1', church: _churches.first, text: 'Merci.', status: PrayerStatus.answered)]),
      );
      await _settle(tester);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsNothing, reason: 'onglet « Prière » par défaut');
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('onglets : discrets, bascule Prière ↔ Prières exaucées, état sélectionné annoncé', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      expect(find.byKey(const ValueKey('home-prayer-tab-prayer')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-tab-answered')), findsOneWidget);
      expect(find.text('Prière'), findsOneWidget);
      expect(tester.getSemantics(find.byKey(const ValueKey('home-prayer-tab-prayer'))).flagsCollection.isSelected, ui.Tristate.isTrue);
      expect(tester.getSemantics(find.byKey(const ValueKey('home-prayer-tab-answered'))).flagsCollection.isSelected, ui.Tristate.isFalse);
      expect(find.byKey(const ValueKey('home-prayer-ask')), findsOneWidget);
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-ask')), findsNothing);
      expect(find.byKey(const ValueKey('home-prayer-testimonies')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-see-all')), findsOneWidget);
      expect(tester.getSemantics(find.byKey(const ValueKey('home-prayer-tab-answered'))).flagsCollection.isSelected, ui.Tristate.isTrue);
      await tester.tap(find.byKey(const ValueKey('home-prayer-tab-prayer')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('home-prayer-ask')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-testimonies')), findsNothing);
      handle.dispose();
      await _done(tester);
    });

    testWidgets('« Témoignez » seulement si le fidèle a une demande dont témoigner (avec témoignages publics)', (tester) async {
      // Témoignages publics, aucune demande : onglets, mais pas de carte « Témoignez »
      await _pump(tester, location: '/home-block', inter: FakeIntercessionRepository(highlightsData: highlights));
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-testimony-t1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsNothing);
      await _done(tester);
      // Avec une demande ouverte : la carte « Témoignez » suit les témoignages
      await _pump(tester, location: '/home-block', prayer: FakePrayerRepository(mine: [_request()]), inter: FakeIntercessionRepository(highlightsData: highlights));
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-testimony-t1')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('home-prayer-testify')));
      expect(find.byKey(const ValueKey('home-prayer-testify')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('texte à 1,6× en mode sombre : rien ne déborde', (tester) async {
      await _pump(tester, location: '/home-block-large', inter: FakeIntercessionRepository(highlightsData: highlights));
      expect(find.byKey(const ValueKey('home-prayer-tab-answered')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _answeredTab(tester);
      expect(find.byKey(const ValueKey('home-prayer-testimony-t1')), findsOneWidget);
      await _done(tester);
    });
  });

  group('espace intercesseur', () {
    testWidgets('candidature : nom, présentation, selfie facultatif (plus d’adresse de photo) ; puis « en attente »', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/intercession', inter: inter);
      expect(find.text('Devenir intercesseur'), findsOneWidget);
      expect(find.byKey(const ValueKey('inter-photo')), findsNothing);
      expect(find.byKey(const ValueKey('selfie-button')), findsOneWidget);
      expect(find.text('Prendre mon selfie'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('inter-name')), 'Sœur Marie');
      await tester.enterText(_in('inter-bio'), 'Je prie depuis vingt ans.');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('inter-submit')));
      await _settle(tester);
      expect(inter.applied.single.toJson(), {'displayName': 'Sœur Marie', 'bio': 'Je prie depuis vingt ans.'});
      expect(find.text('Candidature en cours d’examen'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('refusée : motif affiché, correction possible', (tester) async {
      final inter = FakeIntercessionRepository(
          me: const Intercessor(id: 'ic', displayName: 'Marie', status: IntercessorStatus.rejected, verificationNote: 'Présentation trop courte.'));
      await _pump(tester, location: '/intercession', inter: inter);
      expect(find.text('Candidature non retenue'), findsOneWidget);
      expect(find.text('Motif : Présentation trop courte.'), findsOneWidget);
      expect(find.byKey(const ValueKey('inter-edit')), findsOneWidget);
      await _done(tester);
    });

    testWidgets('suspendue : motif affiché', (tester) async {
      final inter = FakeIntercessionRepository(
          me: const Intercessor(id: 'ic', displayName: 'Marie', status: IntercessorStatus.suspended, verificationNote: 'Signalements répétés.'));
      await _pump(tester, location: '/intercession', inter: inter);
      expect(find.text('Espace suspendu'), findsOneWidget);
      expect(find.text('Motif : Signalements répétés.'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('sujets : texte complet, X/max, complet ; « Je vais prier » en feuille', (tester) async {
      final inter = FakeIntercessionRepository(me: _verified, subjectPages: [
        [_subject('s1'), _subject('s2', full: true, count: 3)],
      ]);
      await _pump(tester, location: '/intercession', inter: inter, picks: ['05:00']);
      expect(find.text('Sujets à porter'), findsOneWidget);
      expect(find.text('Mes engagements'), findsOneWidget);
      expect(find.text('1 / 3 intercesseurs'), findsOneWidget);
      expect(find.text('3 / 3 intercesseurs'), findsOneWidget);
      expect(find.byKey(const ValueKey('full-s2')), findsOneWidget);
      expect(tester.widget<CupertinoButton>(find.descendant(of: find.byKey(const ValueKey('commit-s2')), matching: find.byType(CupertinoButton))).onPressed, isNull);
      await _tap(tester, find.byKey(const ValueKey('commit-s1')));
      await _settle(tester);
      await _tap(tester, find.text('Chaque jour'));
      await _tap(tester, find.byKey(const ValueKey('days-plus')));
      expect(find.text('8 jours'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('add-time')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('time-05:00')), findsOneWidget);
      await tester.enterText(_in('commit-note'), 'Je prierai pour vous.');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('commit-confirm')));
      await _settle(tester);
      final (id, draft) = inter.committed.single;
      expect(id, 's1');
      expect(draft.toJson(), {'mode': 'DAILY', 'days': 8, 'times': ['05:00', '20:00'], 'note': 'Je prierai pour vous.'});
      // Le sujet gagne un intercesseur et montre mon créneau
      expect(find.text('2 / 3 intercesseurs'), findsOneWidget);
      expect(find.text('Vous priez pour ce sujet'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('engagements : actifs puis terminés, exaucé en valeur, pointage', (tester) async {
      final inter = FakeIntercessionRepository(me: _verified, commitments: [
        _commitment('c1', _subject('s1')),
        _commitment('c2', _subject('s2', answered: true), status: CommitStatus.completed),
      ]);
      await _pump(tester, location: '/intercession/commitments', inter: inter);
      expect(find.text('En cours'), findsWidgets);
      expect(find.text('Terminés'), findsOneWidget);
      expect(find.text('Chaque jour pendant 7 jours à 05:00 et 21:00'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('answered-c2')), findsOneWidget);
      expect(find.byKey(const ValueKey('answered-c1')), findsNothing);
      expect(find.text('2 prières pointées'), findsNWidgets(2));
      await _tap(tester, find.byKey(const ValueKey('checkin-c1')));
      await _settle(tester);
      expect(inter.checkedIn, ['c1']);
      expect(find.text('3 prières pointées'), findsOneWidget);
      expect(find.text('Prière pointée aujourd’hui'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('se retirer : confirmation puis retrait', (tester) async {
      final inter = FakeIntercessionRepository(me: _verified, commitments: [_commitment('c1', _subject('s1'))]);
      await _pump(tester, location: '/intercession/commitments', inter: inter);
      await _tap(tester, find.byKey(const ValueKey('withdraw-c1')));
      await _settle(tester);
      expect(find.text('Vous retirer de ce sujet ?'), findsOneWidget);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Me retirer'));
      await _settle(tester);
      expect(inter.withdrawnIds, ['c1']);
      expect(find.byKey(const ValueKey('commitment-c1')), findsNothing);
      await _done(tester);
    });

    testWidgets('engagement refusé par l’API : message lisible dans la feuille', (tester) async {
      final inter = FakeIntercessionRepository(
        me: _verified,
        subjectPages: [
          [_subject('s1')],
        ],
        commitError: ApiException('Ce sujet a déjà tous ses intercesseurs.', 409),
      );
      await _pump(tester, location: '/intercession', inter: inter);
      await _tap(tester, find.byKey(const ValueKey('commit-s1')));
      await _settle(tester);
      await _tap(tester, find.byKey(const ValueKey('commit-confirm')));
      await _settle(tester);
      expect(find.text('Ce sujet a déjà tous ses intercesseurs.'), findsOneWidget);
      await _done(tester);
    });
  });
}

String _dateLabelFree([int daysAgo = 1]) {
  final d = _now.subtract(Duration(days: daysAgo));
  const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${d.day} ${months[d.month - 1]}';
}
