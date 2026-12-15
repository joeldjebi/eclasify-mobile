import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/explore/explore_screen.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Affichage des ministères : sigle quand le nom ne tient pas, logo, ligne « Suivre ».
void main() {
  const longName = 'Ministère International de la Parole de Vie et de la Restauration';

  Future<ProviderContainer> pump(WidgetTester tester, Widget child, {double scale = 1, double width = 375}) async {
    tester.view.physicalSize = Size(width * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    ));
    return container;
  }

  group('OrgName', () {
    testWidgets('nom complet quand il tient', (tester) async {
      await pump(tester, const OrgName('Église Béthel', acronym: 'EB'));
      expect(find.text('Église Béthel'), findsOneWidget);
      expect(find.text('EB'), findsNothing);
    });

    testWidgets('sigle quand le nom est trop long', (tester) async {
      await pump(tester, const SizedBox(width: 160, child: OrgName(longName, acronym: 'MIPVR')));
      expect(find.text('MIPVR'), findsOneWidget);
    });

    testWidgets('nom tronqué sans sigle', (tester) async {
      await pump(tester, const SizedBox(width: 160, child: OrgName(longName)));
      final text = tester.widget<Text>(find.text(longName));
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('préfixe et suffixe gardés autour du sigle', (tester) async {
      await pump(tester, const SizedBox(width: 200, child: OrgName(longName, acronym: 'MIPVR', prefix: 'Vidéo · ', suffix: ' · 43 min')));
      expect(find.text('Vidéo · MIPVR · 43 min'), findsOneWidget);
    });

    testWidgets('tient compte de la taille de texte du téléphone', (tester) async {
      const name = 'Église Parole Vivante';
      await pump(tester, const SizedBox(width: 340, child: OrgName(name, acronym: 'EPV', style: TextStyle(fontSize: 15))));
      expect(find.text(name), findsOneWidget);
      await pump(tester, const SizedBox(width: 340, child: OrgName(name, acronym: 'EPV', style: TextStyle(fontSize: 15))),
          scale: AppTextScale.max);
      expect(find.text('EPV'), findsOneWidget);
    });
  });

  group('OrgAvatar', () {
    testWidgets('sigle à la place des initiales sans logo', (tester) async {
      await pump(tester, const OrgAvatar(seed: 'o', name: longName, acronym: 'MIPVR'));
      expect(find.text('MIPVR'), findsOneWidget);
    });

    testWidgets('initiales sans sigle ni logo', (tester) async {
      await pump(tester, const OrgAvatar(seed: 'o', name: 'Ministère de la Grâce'));
      expect(find.text('MG'), findsOneWidget);
    });
  });

  testWidgets('ligne ministère : nom séparé du bouton Suivre, sans débordement à 1,6×', (tester) async {
    final org = OrgSummary(id: 'o-1', name: longName, slug: 'mipvr', acronym: 'MIPVR', countryName: 'Côte d’Ivoire');
    await pump(tester, OrgListTile(org: org), scale: AppTextScale.max);
    expect(tester.takeException(), isNull);
    final name = tester.getRect(find.descendant(of: find.byType(OrgName), matching: find.text('MIPVR')));
    final button = tester.getRect(find.byType(FollowButton));
    expect(button.left - name.right, greaterThanOrEqualTo(12));
    expect(find.text('Suivre'), findsOneWidget);
  });

  test('clé de cache stable pour un lien signé', () {
    expect(imageCacheKey('https://api/files/abc?expires=1&signature=x'), 'https://api/files/abc');
    expect(imageCacheKey('https://api/files/abc'), 'https://api/files/abc');
    expect(imageCacheKey(null), isNull);
  });

  test('les églises suivies reprennent le logo et le sigle frais du catalogue', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    final follows = c.read(followsProvider.notifier);
    follows.toggle(OrgSummary(id: 'o', name: 'Ancien nom', slug: 'o', logoUrl: 'https://x/logo?expires=1'));
    follows.refreshFrom([
      OrgSummary(id: 'o', name: 'Nouveau nom', slug: 'o', acronym: 'NN', logoUrl: 'https://x/logo?expires=2'),
      OrgSummary(id: 'autre', name: 'Non suivi', slug: 'autre'),
    ]);
    final list = c.read(followsProvider);
    expect(list, hasLength(1));
    expect(list.single.name, 'Nouveau nom');
    expect(list.single.acronym, 'NN');
    expect(list.single.logoUrl, 'https://x/logo?expires=2');
    // Gardé sur le téléphone
    expect(prefs.getString('eclesify.follows'), contains('"acronym":"NN"'));
  });
}
