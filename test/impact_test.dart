import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/impact/impact_widgets.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_impact.dart';

// « Ce message m'a aidé » et témoignages : l'API est simulée (FakeImpactRepository), aucun
// appel réseau.

final _org = OrgSummary(id: 'org-1', name: 'Église Source de Vie', slug: 'esv', acronym: 'ESV');
final _teaching = Teaching(
  id: 't-1',
  title: 'La paix au milieu de l’orage',
  bibleReferences: const [],
  preacher: Person(id: 'p-1', name: 'Grâce Bamba'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: _org,
  durationSec: 1800,
  helpedCount: 14,
);
final _now = DateTime(2026, 12, 15, 9);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget child, {
  required FakeImpactRepository impact,
  Me? me,
  double scale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(375, 812) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(me),
    impactRepositoryProvider.overrideWithValue(impact),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
      home: Scaffold(body: SafeArea(child: child)),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

final _awa = Me(id: 'u-1', firstName: 'Awa');

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('règles et textes', () {
    test('libellés accessibles et titre de section', () {
      expect(helpedLabel(14), 'Ce message m’a aidé, 14 personnes');
      expect(helpedLabel(1), 'Ce message m’a aidé, 1 personne');
      expect(helpedLabel(0), 'Ce message m’a aidé');
      expect(helpedLabel(1200), 'Ce message m’a aidé, 1 200 personnes');
      expect(helpedTitle(14), 'Ce message a aidé 14 personnes');
      expect(helpedTitle(1), 'Ce message a aidé 1 personne');
    });

    test('raisons : 1 à 3, témoignage facultatif de 20 à 500 caractères', () {
      var list = <ImpactReason>[];
      for (final r in ImpactReason.values) {
        list = toggleReason(list, r);
      }
      expect(list, [ImpactReason.consoled, ImpactReason.strengthened, ImpactReason.freed]);
      expect(toggleReason(list, ImpactReason.consoled), [ImpactReason.strengthened, ImpactReason.freed]);
      expect(const ImpactDraft().problem, isNotNull);
      expect(ImpactDraft(reasons: list).problem, isNull);
      expect(ImpactDraft(reasons: list, testimony: 'Trop court').problem, contains('Encore 10 caractères'));
      expect(ImpactDraft(reasons: list, testimony: 'a' * 501).problem, isNotNull);
      expect(ImpactDraft(reasons: list, testimony: 'a' * 20).problem, isNull);
    });

    test('corps envoyé : témoignage vide → null (l’API réelle retire alors le témoignage)', () {
      expect(const ImpactDraft(reasons: [ImpactReason.freed]).toJson(), {
        'reasons': ['FREED'],
        'testimony': null,
      });
      expect(
        const ImpactDraft(reasons: [ImpactReason.answered], testimony: '  Ce message a répondu à ma question.  ', anonymous: true).toJson(),
        {
          'reasons': ['ANSWERED'],
          'testimony': 'Ce message a répondu à ma question.',
          'anonymous': true,
        },
      );
    });

    test('répartition triée, accords ; raisons courtes', () {
      final b = reasonBreakdown({ImpactReason.strengthened: 8, ImpactReason.consoled: 12, ImpactReason.movedForward: 1, ImpactReason.freed: 0});
      expect(b.map((x) => x.text), ['12 consolés', '8 fortifiés', '1 a avancé']);
      expect(reasonsShort(const [ImpactReason.consoled, ImpactReason.strengthened]), 'Consolé · Fortifié');
    });

    test('statut de mon témoignage, en mots doux (motif, mise en retrait)', () {
      expect(testimonyStatusText(const MyTestimony(id: 'a', text: 'x', status: TestimonyStatus.pending)).title, 'En relecture');
      expect(testimonyStatusText(const MyTestimony(id: 'a', text: 'x', status: TestimonyStatus.approved)).title, 'Publié');
      final rejected = testimonyStatusText(const MyTestimony(id: 'a', text: 'x', status: TestimonyStatus.rejected, rejectionReason: 'Il cite le nom d’une personne'));
      expect(rejected.title, 'Non retenu');
      expect(rejected.detail, contains('Il cite le nom d’une personne.'));
      expect(testimonyStatusText(const MyTestimony(id: 'a', text: 'x', status: TestimonyStatus.approved, hidden: true)).title, 'Mis en retrait');
    });

    test('erreurs : 401 connexion, 403 équipe de l’église, 429 doux', () {
      expect(impactErrorText(ApiException('x', 401)), ImpactMessages.login);
      expect(impactErrorText(ApiException('x', 403)), startsWith('Vous faites partie de l’équipe de cette église'));
      expect(impactErrorText(ApiException('x', 429)), ImpactMessages.rateLimited);
    });

    test('réponses réelles de l’API : résumé, témoignage public, besoins', () {
      final s = ImpactSummary.fromJson({
        'helpedCount': 3,
        'reasons': {'CONSOLED': 2, 'FREED': 1, 'INCONNUE': 4},
        'mine': {
          'reasons': ['CONSOLED'],
          'testimony': {'id': 'tm', 'text': 'Merci', 'status': 'APPROVED', 'anonymous': true, 'rejectionReason': null, 'hidden': true},
        },
      });
      expect(s.helpedCount, 3);
      expect(s.reasons, {ImpactReason.consoled: 2, ImpactReason.freed: 1});
      expect(s.mine!.testimony!.hidden, isTrue);
      final t = TestimonyPublic.fromJson({
        'id': 'tm-1',
        'text': 'Ce message m’a libéré de la peur.',
        'reasons': ['FREED'],
        'author': {'displayName': 'Un fidèle'},
        'anonymous': true,
        'createdAt': '2026-12-14T09:00:00.000Z',
        'teaching': {'id': 'oops'}, // prédication incomplète : ignorée, la carte reste
      });
      expect(t.displayName, 'Un fidèle');
      expect(t.teaching, isNull);
      final n = Need.fromJson({'slug': 'deuil', 'label': 'Je traverse un deuil', 'shortLabel': 'Deuil', 'icon': 'cloud', 'themeSlug': 'esperance', 'themeName': 'Espérance'});
      expect(n.themeSlug, 'esperance');
      expect(needIcon('cloud'), CupertinoIcons.cloud);
      expect(needIcon('inconnue'), needIcon(null));
    });

    test('« Découvrir une église » : même ordre toute la journée, indépendant de l’ordre reçu', () {
      final ids = [for (var i = 0; i < 30; i++) 'org-$i'];
      final a = dailyShuffle(ids, 'eglises-2026-12-15', (s) => s);
      final b = dailyShuffle(ids.reversed, 'eglises-2026-12-15', (s) => s);
      expect(a, b);
      expect(a.toSet(), ids.toSet());
      expect(dailyShuffle(ids, 'eglises-2026-12-16', (s) => s), isNot(a));
      expect(dayKey(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });

  group('bouton « Ce message m’a aidé »', () {
    testWidgets('libellé accessible avec le nombre ; invité : connexion demandée, aucun envoi', (tester) async {
      final handle = tester.ensureSemantics();
      final impact = FakeImpactRepository();
      await _pump(tester, Row(children: [HelpedButton(teaching: _teaching)]), impact: impact);
      expect(find.bySemanticsLabel('Ce message m’a aidé, 14 personnes'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('helped-button')));
      await tester.pumpAndSettle();
      expect(find.text('Connectez-vous pour dire ce que ce message a fait pour vous'), findsOneWidget);
      expect(find.byType(HelpedSheet), findsNothing);
      expect(impact.submitted, isEmpty);
      handle.dispose();
    });

    testWidgets('état « aidé » visible (couleur d’accent) d’après le résumé de l’API', (tester) async {
      final impact = FakeImpactRepository(
        summaryValue: const ImpactSummary(helpedCount: 15, mine: MyImpact(reasons: [ImpactReason.consoled])),
      );
      await _pump(tester, Row(children: [HelpedButton(teaching: _teaching)]), impact: impact, me: _awa);
      await tester.pump();
      expect(find.text('15'), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(helpedIcon));
      expect(icon.color, AppPalette.light.accentText);
    });
  });

  group('feuille « Qu’est-ce que ce message a fait pour vous ? »', () {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, AppTextScale.max]) {
        testWidgets('raisons (3 au plus), récit avec compteur, anonyme, charte, puis merci (${brightness.name}, $scale×)', (tester) async {
          final impact = FakeImpactRepository();
          final c = await _pump(tester, HelpedSheet(teaching: _teaching), impact: impact, me: _awa, scale: scale, brightness: brightness);
          expect(find.text('Qu’est-ce que ce message a fait pour vous ?'), findsOneWidget);
          for (final r in ImpactReason.values) {
            expect(find.bySemanticsLabel(r.label), findsOneWidget);
          }
          // Rien à envoyer sans raison
          final send = find.byKey(const ValueKey('helped-send'));
          expect(tester.widget<CupertinoButton>(find.descendant(of: send, matching: find.byType(CupertinoButton))).onPressed, isNull);
          for (final r in [ImpactReason.consoled, ImpactReason.strengthened, ImpactReason.freed, ImpactReason.answered]) {
            await tester.ensureVisible(find.byKey(ValueKey('reason-${r.api}')));
            await tester.tap(find.byKey(ValueKey('reason-${r.api}')), warnIfMissed: false);
            await tester.pump();
          }
          // La 4e raison n'est pas prise
          expect(find.text('Trois raisons au plus.'), findsOneWidget);
          // Récit trop court : aide douce, envoi bloqué ; puis assez long
          await tester.enterText(find.byKey(const ValueKey('testimony-field')), 'Trop court');
          await tester.pump();
          expect(find.text('10 / 500'), findsOneWidget);
          expect(find.textContaining('Encore 10 caractères'), findsOneWidget);
          const story = 'Après le décès de ma mère, ce message m’a redonné la paix.';
          await tester.enterText(find.byKey(const ValueKey('testimony-field')), story);
          await tester.pump();
          expect(find.text('${story.length} / 500'), findsOneWidget);
          await tester.ensureVisible(find.byKey(const ValueKey('anonymous-switch')));
          await tester.tap(find.byKey(const ValueKey('anonymous-switch')));
          await tester.pump();
          expect(find.text('Lire la charte'), findsOneWidget);
          await tester.ensureVisible(send);
          await tester.tap(send);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 300));
          expect(impact.submitted.single.$2, {
            'reasons': ['CONSOLED', 'STRENGTHENED', 'FREED'],
            'testimony': story,
            'anonymous': true,
          });
          expect(find.text('Merci ! Votre témoignage sera relu par l’église avant d’être publié.'), findsOneWidget);
          expect(find.text('En relecture'), findsOneWidget);
          // Le bouton et la section voient le nouvel état
          final s = c.read(impactOverridesProvider)['t-1']!;
          expect(s.helpedCount, 15);
          expect(s.helped, isTrue);
          expect(s.reasons[ImpactReason.consoled], 1);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('« Lire la charte » : texte de repli si l’API ne répond pas', (tester) async {
      await _pump(tester, Builder(builder: (context) => CupertinoButton(onPressed: () => showCharterSheet(context), child: const Text('ouvrir'))),
          impact: FakeImpactRepository(), me: _awa);
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.text('Charte des témoignages'), findsOneWidget);
      expect(find.text(testimonyCharterFallback), findsOneWidget);
    });

    testWidgets('équipe de l’église (403) et trop d’envois (429) : messages bienveillants, jamais de rouge', (tester) async {
      for (final (status, text) in [(403, ImpactMessages.staff), (429, ImpactMessages.rateLimited)]) {
        final impact = FakeImpactRepository(submitError: ApiException('refusé', status));
        await _pump(tester, HelpedSheet(teaching: _teaching), impact: impact, me: _awa);
        await tester.tap(find.byKey(const ValueKey('reason-CONSOLED')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const ValueKey('helped-send')));
        await tester.tap(find.byKey(const ValueKey('helped-send')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(text), findsOneWidget);
        final notice = tester.widget<Container>(find.byKey(const ValueKey('impact-notice')));
        expect((notice.decoration as ShapeDecoration).color, AppPalette.light.accentSoft);
        expect(find.textContaining('Merci !'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('déjà aidé : formulaire prérempli, « Retirer » met à jour le compteur', (tester) async {
      final impact = FakeImpactRepository(
        summaryValue: const ImpactSummary(
          helpedCount: 15,
          reasons: {ImpactReason.consoled: 5},
          mine: MyImpact(
            reasons: [ImpactReason.consoled],
            testimony: MyTestimony(id: 'tm', text: 'Ce message m’a consolé dans un moment difficile.', status: TestimonyStatus.pending),
          ),
        ),
      );
      final c = await _pump(tester, const SizedBox(), impact: impact, me: _awa);
      await c.read(impactSummaryProvider('t-1').future);
      final sub = c.listen(impactSummaryProvider('t-1'), (_, _) {});
      addTearDown(sub.close);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), home: Scaffold(body: SafeArea(child: HelpedSheet(teaching: _teaching)))),
      ));
      await tester.pump();
      expect(find.text('Ce message m’a consolé dans un moment difficile.'), findsOneWidget);
      expect(tester.widget<ReasonPill>(find.byKey(const ValueKey('reason-CONSOLED'))).selected, isTrue);
      await tester.ensureVisible(find.byKey(const ValueKey('helped-remove')));
      await tester.tap(find.byKey(const ValueKey('helped-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retirer'));
      await tester.pumpAndSettle();
      expect(impact.removed, ['t-1']);
      final s = c.read(impactOverridesProvider)['t-1']!;
      expect(s.helped, isFalse);
      expect(s.helpedCount, 14);
      expect(s.reasons[ImpactReason.consoled], 4);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('section des témoignages', () {
    TestimonyPage page(List<TestimonyPublic> items, [String? next]) => TestimonyPage(items: items, nextCursor: next);

    for (final brightness in Brightness.values) {
      for (final scale in [1.0, AppTextScale.max]) {
        testWidgets('titre, répartition, cartes (prénom ou « Un fidèle », date relative), Voir plus (${brightness.name}, $scale×)', (tester) async {
          final impact = FakeImpactRepository(
            summaryValue: const ImpactSummary(helpedCount: 14, reasons: {ImpactReason.consoled: 12, ImpactReason.strengthened: 8}),
            pages: [
              page([
                sampleTestimony('a', at: _now.subtract(const Duration(days: 3))),
                sampleTestimony('b', name: null, text: 'Libéré de la peur grâce à ce message, merci.', at: _now.subtract(const Duration(hours: 5))),
              ], '1'),
              page([sampleTestimony('c', name: 'Koffi', text: 'Ce message a répondu à une question que je portais depuis longtemps.')]),
            ],
          );
          await _pump(tester, ImpactSection(teaching: _teaching, now: _now), impact: impact, scale: scale, brightness: brightness);
          await tester.pump();
          expect(find.text('Ce message a aidé 14 personnes'), findsOneWidget);
          expect(find.text('12 consolés'), findsOneWidget);
          expect(find.text('8 fortifiés'), findsOneWidget);
          expect(find.text('Aya · il y a 3 j'), findsOneWidget);
          await tester.scrollUntilVisible(find.text('Un fidèle · il y a 5 h'), 200);
          expect(find.text('Un fidèle · il y a 5 h'), findsOneWidget);
          await tester.scrollUntilVisible(find.byKey(const ValueKey('testimonies-more')), 200);
          await tester.tap(find.byKey(const ValueKey('testimonies-more')));
          await tester.pump();
          await tester.pump();
          expect(impact.cursors, [null, '1']);
          await tester.scrollUntilVisible(find.textContaining('Koffi'), 200);
          expect(find.textContaining('Koffi'), findsOneWidget);
          expect(find.byKey(const ValueKey('testimonies-more'), skipOffstage: false), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('« Signaler » dans le menu : motif en texte, merci doux', (tester) async {
      final impact = FakeImpactRepository(summaryValue: const ImpactSummary(helpedCount: 2), pages: [page([sampleTestimony('a')])]);
      await _pump(tester, ImpactSection(teaching: _teaching, now: _now), impact: impact, me: _awa);
      await tester.pump();
      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Signaler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publicité ou spam'));
      await tester.pumpAndSettle();
      expect(impact.reported, [('a', 'Publicité ou spam')]);
      expect(find.text(ImpactMessages.reported), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('mon témoignage non retenu : motif visible, Modifier et Retirer', (tester) async {
      final impact = FakeImpactRepository(
        summaryValue: const ImpactSummary(
          helpedCount: 3,
          mine: MyImpact(
            reasons: [ImpactReason.freed],
            testimony: MyTestimony(id: 'tm', text: 'Mon témoignage', status: TestimonyStatus.rejected, rejectionReason: 'Il cite le nom d’un voisin'),
          ),
        ),
      );
      await _pump(tester, ImpactSection(teaching: _teaching, now: _now), impact: impact, me: _awa, scale: AppTextScale.max);
      await tester.pump();
      expect(find.text('Non retenu'), findsOneWidget);
      expect(find.textContaining('Il cite le nom d’un voisin.'), findsOneWidget);
      expect(find.byKey(const ValueKey('my-impact-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('my-impact-remove')), findsOneWidget);
      expect(find.text('Aucun témoignage publié pour l’instant. Le vôtre pourrait encourager quelqu’un.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ligne « Ce message a aidé N personnes » : cachée à 0', (tester) async {
      final zero = Teaching(id: 't-0', title: 'Nouveau', bibleReferences: const [], preacher: Person(id: 'p', name: 'X'), branchId: 'b', branchName: 'B', org: _org, helpedCount: 0);
      await _pump(tester, Column(children: [ImpactPreviewRow(teaching: zero), ImpactPreviewRow(teaching: _teaching)]), impact: FakeImpactRepository());
      expect(find.byKey(const ValueKey('impact-preview')), findsOneWidget);
      expect(find.text('Ce message a aidé 14 personnes'), findsOneWidget);
    });
  });

  testWidgets('carte « Ce message a touché des vies » : citation, raisons, prénom, prédication (1,6×, sombre)', (tester) async {
    await _pump(
      tester,
      Center(child: SizedBox(height: 420, child: FeaturedTestimonyCard(testimony: sampleTestimony('a', teaching: _teaching)))),
      impact: FakeImpactRepository(),
      scale: AppTextScale.max,
      brightness: Brightness.dark,
    );
    expect(find.textContaining('J’étais à bout'), findsOneWidget);
    expect(find.text('Consolé · Fortifié'), findsOneWidget);
    expect(find.text('— Aya'), findsOneWidget);
    expect(find.text(_teaching.title), findsWidgets);
    expect(find.byIcon(CupertinoIcons.play_fill), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
