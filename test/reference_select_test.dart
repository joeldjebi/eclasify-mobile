import 'package:eclesify/core/api/reference.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/common/select_fields.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_reference.dart';

// Listes déroulantes ville / type de pièce : l'API est simulée, aucun appel réseau.

Future<ProviderContainer> _pump(WidgetTester tester, Widget child, {FakeReferenceRepository? reference, String? country = 'CI', String lang = 'fr'}) async {
  AppLanguage.debugReset(lang);
  addTearDown(AppLanguage.debugReset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    meProvider.overrideWithValue(Me(id: 'u-1', countryIso2: country)),
    referenceRepositoryProvider.overrideWithValue(reference ?? FakeReferenceRepository()),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return container;
}

Future<void> _end(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _go(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  group('accès aux listes', () {
    test('villes : on garde les entrées lisibles, dans l’ordre reçu', () {
      expect(CityOption.tryParse({'id': 'a', 'name': ' Abidjan '})!.name, 'Abidjan');
      expect(CityOption.tryParse({'id': 'a', 'name': ''}), isNull);
      expect(CityOption.tryParse('x'), isNull);
    });

    test('types de pièce : code et libellé', () {
      final t = IdDocType.tryParse({'code': 'PASSPORT', 'label': 'Passeport'})!;
      expect((t.code, t.label), ('PASSPORT', 'Passeport'));
      expect(IdDocType.tryParse({'code': 'CNI'})!.label, 'CNI');
      expect(IdDocType.tryParse({'label': 'x'}), isNull);
    });

    test('les villes viennent du pays du compte, sans pays : liste vide sans appel', () async {
      final ref = FakeReferenceRepository();
      final c = ProviderContainer(overrides: [
        meProvider.overrideWithValue(Me(id: 'u-1', countryIso2: 'CI')),
        referenceRepositoryProvider.overrideWithValue(ref),
      ]);
      addTearDown(c.dispose);
      expect((await c.read(citiesProvider.future)).map((e) => e.name), ['Abidjan', 'Bouaké', 'Yamoussoukro', 'Korhogo']);
      await c.read(citiesProvider.future);
      expect(ref.cityCalls, ['CI'], reason: 'mis en cache pour la session');

      final ref2 = FakeReferenceRepository();
      final c2 = ProviderContainer(overrides: [
        meProvider.overrideWithValue(Me(id: 'u-1')),
        referenceRepositoryProvider.overrideWithValue(ref2),
      ]);
      addTearDown(c2.dispose);
      expect(await c2.read(citiesProvider.future), isEmpty);
      expect(ref2.cityCalls, isEmpty);
    });
  });

  group('ville', () {
    testWidgets('valeur vide : invite, choix dans la liste', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl));
      expect(find.text('Choisir votre ville'), findsOneWidget);
      await tester.tap(_k('city'));
      await _go(tester);
      expect(find.text('Rechercher une ville'), findsOneWidget);
      await tester.tap(_k('city-option-Korhogo'));
      await _go(tester);
      expect(ctrl.text, 'Korhogo');
      expect(find.descendant(of: _k('city'), matching: find.text('Korhogo')), findsOneWidget);
      // Rouvrir : la ville choisie est cochée
      await tester.tap(_k('city'));
      await _go(tester);
      expect(find.descendant(of: _k('city-option-Korhogo'), matching: find.byIcon(CupertinoIcons.checkmark_alt)), findsOneWidget);
      await _end(tester);
    });

    testWidgets('recherche sans résultat : message, « Autre ville… » reste proposé', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl));
      await tester.tap(_k('city'));
      await _go(tester);
      await tester.enterText(find.descendant(of: _k('city-search'), matching: find.byType(EditableText)), 'zzz');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Aucune ville trouvée'), findsOneWidget);
      expect(_k('city-other'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('« Autre ville… » : 60 caractères au plus, bouton inactif si vide', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl));
      await tester.tap(_k('city'));
      await _go(tester);
      await tester.tap(_k('city-other'));
      await _go(tester);
      await tester.tap(_k('city-other-ok'));
      await _go(tester);
      expect(ctrl.text, isEmpty);
      await tester.enterText(_k('city-other-input'), 'x' * 80);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(_k('city-other-ok'));
      await _go(tester);
      expect(ctrl.text.length, otherCityMax);
      await _end(tester);
    });

    testWidgets('valeur hors liste affichée telle quelle, « Aucune » efface', (tester) async {
      final ctrl = TextEditingController(text: 'Petit-Bourg');
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl));
      expect(find.descendant(of: _k('city'), matching: find.text('Petit-Bourg')), findsOneWidget);
      await tester.tap(_k('city'));
      await _go(tester);
      expect(find.descendant(of: _k('city-other'), matching: find.text('Petit-Bourg')), findsOneWidget);
      await tester.tap(_k('city-none'));
      await _go(tester);
      expect(ctrl.text, isEmpty);
      await _end(tester);
    });

    testWidgets('liste en échec ou sans pays : champ texte libre', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl), reference: FakeReferenceRepository(citiesFail: true));
      await tester.enterText(_k('city'), 'Daloa');
      expect(ctrl.text, 'Daloa');
      await _end(tester);

      final ctrl2 = TextEditingController();
      addTearDown(ctrl2.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl2), country: null);
      await tester.enterText(_k('city'), 'Daloa');
      expect(ctrl2.text, 'Daloa');
      await _end(tester);
    });

    testWidgets('en anglais', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, CityField(fieldKey: const ValueKey('city'), controller: ctrl), lang: 'en');
      expect(find.text('Choose your city'), findsOneWidget);
      await tester.tap(_k('city'));
      await _go(tester);
      expect(find.text('Other city…'), findsOneWidget);
      expect(find.text('Search for a city'), findsOneWidget);
      await _end(tester);
    });
  });

  group('type de pièce', () {
    testWidgets('choix : le code est gardé, le libellé affiché', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, IdTypeField(fieldKey: const ValueKey('id'), controller: ctrl));
      expect(find.text('Choisir le type de pièce'), findsOneWidget);
      await tester.tap(_k('id'));
      await _go(tester);
      for (final t in idTypesFr) {
        expect(_k('idtype-option-${t.code}'), findsOneWidget);
      }
      await tester.tap(_k('idtype-option-CONSULAR_CARD'));
      await _go(tester);
      expect(ctrl.text, 'CONSULAR_CARD');
      expect(find.descendant(of: _k('id'), matching: find.text('Carte consulaire')), findsOneWidget);
      await _end(tester);
    });

    testWidgets('ancienne valeur en texte libre : affichée telle quelle', (tester) async {
      final ctrl = TextEditingController(text: 'Carte d’électeur');
      addTearDown(ctrl.dispose);
      await _pump(tester, IdTypeField(fieldKey: const ValueKey('id'), controller: ctrl));
      expect(find.descendant(of: _k('id'), matching: find.text('Carte d’électeur')), findsOneWidget);
      // Un code connu s'affiche avec son libellé
      ctrl.text = 'PASSPORT';
      await tester.pump();
      expect(find.descendant(of: _k('id'), matching: find.text('Passeport')), findsOneWidget);
      await _end(tester);
    });

    testWidgets('liste en échec : champ texte', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await _pump(tester, IdTypeField(fieldKey: const ValueKey('id'), controller: ctrl), reference: FakeReferenceRepository(typesFail: true));
      await tester.enterText(_k('id'), 'Passeport');
      expect(ctrl.text, 'Passeport');
      await _end(tester);
    });

    testWidgets('changement de langue : les types sont rechargés', (tester) async {
      final ref = FakeReferenceRepository();
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      final c = await _pump(tester, IdTypeField(fieldKey: const ValueKey('id'), controller: ctrl), reference: ref);
      expect(ref.typeCalls, 1);
      c.read(languagePrefProvider.notifier).adoptAccount('en');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(ref.typeCalls, 2);
      await _end(tester);
    });
  });
}
