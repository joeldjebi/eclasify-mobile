import 'dart:async';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/prayer/intercession_models.dart';
import 'package:eclesify/core/prayer/intercession_repository.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';
import 'package:eclesify/core/prayer/prayer_repository.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/prayer/intercessor_screen.dart';
import 'package:eclesify/features/prayer/my_prayers_screen.dart';
import 'package:eclesify/features/prayer/prayer_form_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_intercession.dart';
import 'fake_prayer.dart';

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
    meProvider.overrideWithValue(_awa),
    prayerRepositoryProvider.overrideWithValue(prayer ?? FakePrayerRepository(churchList: _churches)),
    intercessionRepositoryProvider.overrideWithValue(inter ?? FakeIntercessionRepository()),
    timePickerProvider.overrideWithValue((context, initial) async => queue.isEmpty ? null : queue.removeAt(0)),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('ACCUEIL'))),
    GoRoute(path: '/prayer/new', builder: (_, _) => const PrayerFormScreen()),
    GoRoute(path: '/prayers', builder: (_, _) => const MyPrayersScreen(), routes: [
      GoRoute(path: ':id', builder: (_, s) => PrayerDetailScreen(id: s.pathParameters['id']!)),
    ]),
    GoRoute(path: '/intercession', builder: (_, _) => const IntercessorScreen(), routes: [
      GoRoute(path: 'commitments', builder: (_, _) => const IntercessorScreen(initialTab: IntercessorTab.commitments)),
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
Finder _in(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoTextField));

void main() {
  group('formulaire', () {
    testWidgets('intercesseurs seuls : consentement obligatoire, église/mur/recontact indisponibles', (tester) async {
      final repo = FakePrayerRepository(churchList: _churches);
      await _pump(tester, location: '/prayer/new', prayer: repo);
      await _tap(tester, find.text('Les intercesseurs'));
      // Plus de choix d'église ni de visibilité ; mur et recontact désactivés
      expect(find.text('Église Source de Vie'), findsNothing);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-contact'))).onChanged, isNull);
      expect(tester.widget<CupertinoSwitch>(find.byKey(const ValueKey('switch-wall'))).onChanged, isNull);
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

  group('espace intercesseur', () {
    testWidgets('candidature : nom, présentation, photo https ; puis « en attente »', (tester) async {
      final inter = FakeIntercessionRepository();
      await _pump(tester, location: '/intercession', inter: inter);
      expect(find.text('Devenir intercesseur'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('inter-name')), 'Sœur Marie');
      await tester.enterText(_in('inter-bio'), 'Je prie depuis vingt ans.');
      await tester.enterText(find.byKey(const ValueKey('inter-photo')), 'http://exemple.org/p.jpg');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('inter-submit')));
      expect(find.text('Le lien de la photo doit commencer par https://.'), findsOneWidget);
      expect(inter.applied, isEmpty);
      await tester.enterText(find.byKey(const ValueKey('inter-photo')), 'https://exemple.org/p.jpg');
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('inter-submit')));
      await _settle(tester);
      expect(inter.applied.single.toJson(), {'displayName': 'Sœur Marie', 'bio': 'Je prie depuis vingt ans.', 'photoUrl': 'https://exemple.org/p.jpg'});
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

String _dateLabelFree() {
  final d = _now.subtract(const Duration(days: 1));
  const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${d.day} ${months[d.month - 1]}';
}
