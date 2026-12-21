import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/auth/code_help_screen.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/features/profile/delete_account_screen.dart';
import 'package:eclesify/features/profile/my_seeds_screen.dart';
import 'package:eclesify/core/api/payments.dart';
import 'fake_payments.dart';
import 'package:eclesify/features/seed/seed_models.dart';
import 'package:eclesify/features/seed/seed_pending_screen.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Vérifie qu'aucun texte ne déborde avec la plus grande taille de texte permise ([AppTextScale.max])
/// sur un téléphone de 375 px de large.
void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  const longTitle = 'La grâce qui transforme : vivre la foi au quotidien au milieu des épreuves et de la persévérance';
  const longOrg = 'Ministère International de la Parole de Vie et de la Restauration';

  final org = OrgSummary(id: 'org-1', name: longOrg, slug: 'parole-de-vie', countryName: 'Côte d’Ivoire');

  Teaching teaching(String id, {String mediaKind = 'AUDIO'}) => Teaching(
        id: id,
        title: longTitle,
        bibleReferences: const ['Jean 3:16'],
        publishedAt: DateTime(2026, 11, 28),
        preacher: Person(id: 'p-1', firstName: 'Jean-Baptiste', lastName: 'Kouassi-N’Guessan'),
        series: SeriesSummary(id: 's-1', title: 'Les fondements de la foi chrétienne', type: 'SERIES'),
        branchId: 'b-1',
        branchName: 'Église de Cocody-Angré',
        org: org,
        durationSec: 4100,
        mediaKind: mediaKind,
      );

  Future<ProviderContainer> pumpScaled(WidgetTester tester, Widget home, {void Function(ProviderContainer)? setup}) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), paymentGatewayProvider.overrideWithValue(FakePaymentGateway())]);
    addTearDown(container.dispose);
    setup?.call(container);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(AppTextScale.max)),
          child: child!,
        ),
        home: home,
      ),
    ));
    await tester.pump();
    return container;
  }

  /// Démonte l'arbre (arrête les minuteries) et vérifie l'absence de débordement.
  Future<void> expectNoOverflow(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('lignes, cartes et étagères d’enseignements', (tester) async {
    await pumpScaled(
      tester,
      Scaffold(
        body: ListView(children: [
          const SectionTitle('Récemment publiés dans les églises que vous suivez', action: 'Tout voir'),
          const SectionTitle('Séries et podcasts de ce ministère', compact: true),
          Shelf(children: [
            TeachingCard(teaching: teaching('t-1')),
            TeachingCard(teaching: teaching('t-2', mediaKind: 'VIDEO')),
          ]),
          Shelf(children: [RankCard(teaching: teaching('t-3'), rank: 1), FeaturedCardBox(teaching: teaching('t-3'))]),
          Shelf(spacing: 16, children: [OrgCircle(org: org), OrgCircle(org: org)]),
          Shelf(children: [PreacherCircle(preacher: Preacher.fromTeachings([teaching('t-1')]))]),
          Padding(
            padding: EdgeInsets.zero,
            child: Column(children: [
              TeachingRow(teaching: teaching('t-4'), highlight: true),
              TeachingRow(teaching: teaching('t-5', mediaKind: 'VIDEO')),
              RankRow(teaching: teaching('t-6'), rank: 12, metric: '1,2 k auditeurs qualifiés · il y a 3 j'),
              OrgListTile(org: org),
              OrgListTile(org: org, subtitle: 'Abidjan, Bouaké, Yamoussoukro et 12 autres églises'),
            ]),
          ),
        ]),
      ),
    );
    await expectNoOverflow(tester);
  });

  testWidgets('boutons et pilules', (tester) async {
    await pumpScaled(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            PrimaryButton(label: 'Suivre 3 églises et continuer vers l’accueil', onPressed: () {}),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Donner 25 000 FCFA', icon: Icons.favorite, onPressed: () {}),
            const SizedBox(height: 8),
            SecondaryButton(label: 'Je n’ai rien reçu : renvoyer la demande', icon: Icons.refresh, onPressed: () {}),
            const SizedBox(height: 8),
            // Même disposition que l'en-tête d'une série : suivre, télécharger, écouter
            Row(children: [
              Expanded(
                child: Row(children: [
                  Flexible(child: FollowButton(following: false, labelOff: 'Suivre la série', onPressed: () {})),
                  const SizedBox(width: 14),
                  RoundIconButton(icon: Icons.download, label: 'Tout télécharger', iconSize: 30, onPressed: () {}),
                ]),
              ),
              const SizedBox(width: 12),
              const SizedBox(width: 54, height: 54),
            ]),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final f in ['Tout', 'Enseignements', 'Podcasts', 'Prédicateurs']) ...[
                  FilterPill(label: f, selected: f == 'Tout', onTap: () {}),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
    await expectNoOverflow(tester);
  });

  testWidgets('attente de paiement', (tester) async {
    await pumpScaled(
      tester,
      SeedPendingScreen(
        seedId: 's1',
        seed: SeedInfo(
          id: 's1',
          reference: 'ECL-AB12CD34-EF56GH78',
          status: 'PENDING',
          amount: 25000,
          symbol: 'FCFA',
          createdAt: DateTime(2026, 12, 21),
          targetType: 'TEACHING',
          targetId: 't-6',
          targetTitle: longTitle,
          orgId: 'org-1',
          orgName: longOrg,
        ),
        pollInterval: const Duration(days: 1),
      ),
    );
    await expectNoOverflow(tester);
  });

  testWidgets('mes semences', (tester) async {
    await pumpScaled(
      tester,
      const MySeedsScreen(),
      setup: (c) {
        c.read(seedsProvider.notifier)
          ..add(SeedRecord(
          reference: 'ECL-AB12-CD34',
          title: longTitle,
          orgName: '$longOrg · Église de Cocody-Angré',
          seed: 'org-1',
          amount: 1250000,
          symbol: 'FCFA',
          method: 'Orange Money',
          at: DateTime.now(),
          success: true,
        ))
        ..add(SeedRecord(
          reference: 'ECL-EF56-GH78',
          title: longTitle,
          orgName: longOrg,
          seed: 'org-1',
          amount: 500,
          symbol: 'FCFA',
          method: 'Wave',
          at: DateTime.now(),
          success: false,
          ));
      },
    );
    await expectNoOverflow(tester);
  });

  testWidgets('aide au code et suppression du compte', (tester) async {
    await pumpScaled(tester, const CodeHelpScreen(phone: '+225 07 08 09 10 11'));
    await expectNoOverflow(tester);

    await pumpScaled(tester, const DeleteAccountScreen());
    await expectNoOverflow(tester);
  });
}

/// Carte « À la une » à largeur de téléphone dans une étagère.
class FeaturedCardBox extends StatelessWidget {
  const FeaturedCardBox({super.key, required this.teaching});
  final Teaching teaching;
  @override
  Widget build(BuildContext context) => SizedBox(width: 343, child: FeaturedCard(teaching: teaching));
}
