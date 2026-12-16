import 'dart:async';

import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/account_models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/auth/login_screen.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Connexion simulée : aucun appel réseau.
class FakeLoginAuth extends AuthController {
  final requested = <String>[];
  final verified = <String>[];
  @override
  Future<Me?> build() async => null;
  @override
  Future<CodeSent> requestCode(String country, String phone) async {
    requested.add(phone);
    return CodeSent(phone: '+225 07 12 34 56 78', retryAfterSec: 60);
  }

  @override
  Future<bool> verifyCode(String country, String phone, String code) async {
    verified.add(code);
    return false;
  }
}

final countries = [
  Country(iso2: 'CI', name: "Côte d'Ivoire", phoneCode: '+225', phoneLength: 10, currencySymbol: 'F', suggestedAmounts: [], minAmount: 100, maxAmount: 1000000, paymentMethods: []),
  Country(iso2: 'SN', name: 'Sénégal', phoneCode: '+221', phoneLength: 9, currencySymbol: 'F', suggestedAmounts: [], minAmount: 100, maxAmount: 1000000, paymentMethods: []),
];

Future<FakeLoginAuth> pumpLogin(WidgetTester tester, Size size,
    {double textScale = 1, double keyboard = 0, Brightness brightness = Brightness.light}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final auth = FakeLoginAuth();
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('ACCUEIL'))),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      countriesProvider.overrideWith((ref) async => countries),
      authProvider.overrideWith(() => auth),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(brightness),
    ),
  ));
  unawaited(router.push('/login'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return auth;
}

/// Fait défiler la page jusqu'à l'élément (petit écran, grand texte ou clavier ouvert).
Future<void> reveal(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 60, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Future<void> goToCodeStep(WidgetTester tester) async {
  await tester.enterText(find.byType(EditableText).first, '0712345678');
  await reveal(tester, find.byKey(const ValueKey('terms-checkbox')));
  await tester.tap(find.byKey(const ValueKey('terms-checkbox')));
  await tester.pump();
  await reveal(tester, find.text('Recevoir un code'));
  await tester.tap(find.text('Recevoir un code'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  for (final (name, size) in [('iPhone SE', Size(375, 667)), ('iPhone 16 Pro Max', Size(440, 956))]) {
    for (final scale in [1.0, 1.3]) {
      for (final keyboard in [0.0, 300.0]) {
        testWidgets('$name, texte $scale, clavier ${keyboard > 0}: les deux étapes sans débordement', (tester) async {
          await pumpLogin(tester, size, textScale: scale, keyboard: keyboard);
          expect(tester.takeException(), isNull);
          expect(find.text('Recevoir un code'), findsOneWidget);
          await goToCodeStep(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Entrez le code'), findsOneWidget);
          expect(find.text('Modifier'), findsOneWidget);
          expect(find.text('Code non reçu ?'), findsOneWidget);
          await tester.pump(const Duration(seconds: 61));
          expect(find.text('Renvoyer le code'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('clavier fermé : la page ne défile pas (hors très grand texte)', (tester) async {
    await pumpLogin(tester, const Size(393, 852));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, 0);
  });

  testWidgets('code complet : vérification puis fermeture de la page', (tester) async {
    final auth = await pumpLogin(tester, const Size(393, 852));
    await goToCodeStep(tester);
    expect(auth.requested, ['0712345678']);
    expect(find.textContaining('+225 07 12 34 56 78'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, '1234');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(auth.verified, ['1234']);
    expect(find.text('ACCUEIL'), findsOneWidget);
  });

  testWidgets('CGU : « Recevoir un code » reste bloqué tant que la case n’est pas cochée', (tester) async {
    final auth = await pumpLogin(tester, const Size(393, 852));
    await tester.enterText(find.byType(EditableText).first, '0712345678');
    // Numéro saisi par paires ; l'API ne reçoit que les chiffres
    expect(find.text('07 12 34 56 78'), findsOneWidget);
    expect(find.textContaining('conditions générales d’utilisation'), findsOneWidget);
    expect(find.textContaining('politique de confidentialité'), findsOneWidget);
    await tester.tap(find.text('Recevoir un code'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(auth.requested, isEmpty);
    expect(find.text('Entrez le code'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('terms-checkbox')));
    await tester.pump();
    await tester.tap(find.text('Recevoir un code'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(auth.requested, ['0712345678']);
    expect(find.text('Entrez le code'), findsOneWidget);
  });

  testWidgets('drapeau du pays avant l’indicatif et placeholder « 07 00 00 00 00 »', (tester) async {
    await pumpLogin(tester, const Size(393, 852));
    expect(find.text('🇨🇮 +225'), findsOneWidget);
    expect(find.text('07 00 00 00 00'), findsOneWidget);
  });

  testWidgets('« Modifier » ramène au numéro', (tester) async {
    await pumpLogin(tester, const Size(393, 852));
    await goToCodeStep(tester);
    await tester.tap(find.text('Modifier'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Recevoir un code'), findsOneWidget);
    expect(find.text('Entrez le code'), findsNothing);
  });
}
