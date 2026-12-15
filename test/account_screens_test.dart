import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/account_models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/auth/code_help_screen.dart';
import 'package:eclesify/features/auth/recover_screen.dart';
import 'package:eclesify/features/profile/delete_account_screen.dart';
import 'package:eclesify/ui/countdown.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Session simulée : aucun appel réseau, les appels sont enregistrés.
class FakeAccountAuth extends AuthController {
  FakeAccountAuth({this.challenge, this.deletionError, this.checkError});
  final DeletionChallenge? challenge;
  final ApiException? deletionError;
  final ApiException? checkError;
  final calls = <String>[];
  Map<String, Object?>? confirmed;
  Map<String, String>? recovered;

  @override
  Future<Me?> build() async => Me(id: 'u-1', phone: '+2250700000000', firstName: 'Awa');

  @override
  Future<DeletionChallenge> requestDeletion() async {
    calls.add('requestDeletion');
    if (deletionError != null) throw deletionError!;
    return challenge!;
  }

  @override
  Future<DeletionResult> confirmDeletion({String? code, String? password, DeletionReason? reason, bool immediate = false}) async {
    confirmed = {'code': code, 'password': password, 'reason': reason, 'immediate': immediate};
    state = const AsyncData(null);
    return immediate
        ? DeletionResult(deleted: true)
        : DeletionResult(deleted: false, scheduledAt: DateTime(2027, 1, 12));
  }

  @override
  Future<int> requestRecovery(String email) async {
    calls.add('requestRecovery $email');
    return 60;
  }

  @override
  Future<void> checkRecovery(String email, String code) async {
    calls.add('checkRecovery $code');
    if (checkError != null) throw checkError!;
  }

  @override
  Future<CodeSent> requestCode(String country, String phone) async {
    calls.add('requestCode $country $phone');
    return CodeSent(phone: '+225$phone', retryAfterSec: 60);
  }

  @override
  Future<bool> completeRecovery(
      {required String email, required String code, required String country, required String phone, required String phoneCode}) async {
    recovered = {'email': email, 'code': code, 'country': country, 'phone': phone, 'phoneCode': phoneCode};
    return false;
  }
}

final _ci = Country(
  iso2: 'CI',
  name: 'Côte d’Ivoire',
  phoneCode: '+225',
  phoneLength: 10,
  currencySymbol: 'FCFA',
  suggestedAmounts: const [500],
  minAmount: 100,
  maxAmount: 100000,
  paymentMethods: const [],
);

DeletionChallenge _sms({int codeLength = 4, int retryAfterSec = 60}) => DeletionChallenge(
      method: 'code',
      code: CodeSent(phone: '+2250700000000', retryAfterSec: retryAfterSec, codeLength: codeLength),
    );

/// Monte [screen] dans un routeur minimal (accueil et page de bienvenue simulées).
Future<GoRouter> _pump(
  WidgetTester tester,
  Widget screen,
  FakeAccountAuth auth, {
  double scale = 1,
  Brightness brightness = Brightness.dark,
}) async {
  tester.view.physicalSize = const Size(375 * 3, 812 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/welcome', builder: (_, _) => const Scaffold(body: Text('Bienvenue'))),
    GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('Accueil'))),
    GoRoute(path: '/recover', builder: (_, _) => const Scaffold(body: Text('Récupération'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      authProvider.overrideWith(() => auth),
      countriesProvider.overrideWith((ref) async => [_ci]),
    ],
    child: MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return router;
}

/// Saisit un code dans le champ invisible de CodeInput.
Future<void> _typeCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField).first, code);
  await tester.pump();
}

/// Fait défiler la page jusqu'au texte puis le touche (les listes ne construisent que l'écran visible).
Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.scrollUntilVisible(target, 120,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pump();
}

const _understand = 'Je comprends que la suppression est définitive.';

Future<void> _end(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('Suppression du compte', () {
    testWidgets('motif, case à cocher, code SMS puis « Supprimer dans 30 jours » → écran final → bienvenue', (tester) async {
      final auth = FakeAccountAuth(challenge: _sms());
      await _pump(tester, const DeleteAccountScreen(), auth);

      // Bouton inactif tant que la case n'est pas cochée
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pump();
      expect(auth.calls, isEmpty);

      await _tapText(tester, 'J’ai un autre compte');
      await _tapText(tester, _understand);
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pumpAndSettle();
      expect(auth.calls, ['requestDeletion']);
      expect(find.text('Confirmez la suppression'), findsOneWidget);
      expect(find.textContaining('+2250700000000'), findsOneWidget);
      // Compte à rebours sur l'horloge réelle : 1:00, ou 0:59 si la machine de test est lente
      expect(find.textContaining(RegExp(r'^Renvoyer le code dans (1:00|0:59)$')), findsOneWidget);

      await _typeCode(tester, '2604');
      await tester.tap(find.widgetWithText(CupertinoButton, 'Supprimer dans 30 jours'));
      await tester.pumpAndSettle();
      expect(auth.confirmed, {'code': '2604', 'password': null, 'reason': DeletionReason.otherAccount, 'immediate': false});
      expect(find.text('Suppression programmée'), findsOneWidget);
      expect(find.textContaining('12 janvier 2027'), findsOneWidget);

      await tester.tap(find.text('Terminer'));
      await tester.pumpAndSettle();
      expect(find.text('Bienvenue'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('« Supprimer immédiatement » demande une confirmation', (tester) async {
      final auth = FakeAccountAuth(challenge: _sms(codeLength: 6));
      await _pump(tester, const DeleteAccountScreen(), auth);
      await _tapText(tester, _understand);
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pumpAndSettle();

      // Code à 6 chiffres : le bouton reste inactif avec 4 chiffres
      await _typeCode(tester, '1234');
      await tester.tap(find.text('Supprimer immédiatement').first);
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsNothing);

      await _typeCode(tester, '123456');
      await tester.tap(find.widgetWithText(CupertinoButton, 'Supprimer immédiatement'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Supprimer'));
      await tester.pumpAndSettle();
      expect(auth.confirmed?['immediate'], isTrue);
      expect(auth.confirmed?['code'], '123456');
      expect(find.text('Votre compte a été supprimé'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('seul administrateur d’un ministère : explication et liste des ministères', (tester) async {
      final auth = FakeAccountAuth(
        deletionError: ApiException('Vous êtes le seul administrateur de : Église de Vie.', 409, {
          'code': 'SOLE_ORG_ADMIN',
          'organizations': [
            {'id': 'o-1', 'name': 'Église de Vie'},
          ],
        }),
      );
      await _pump(tester, const DeleteAccountScreen(), auth);
      await _tapText(tester, _understand);
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pumpAndSettle();
      // La page remonte jusqu'à l'explication
      expect(find.text('Une étape avant de supprimer votre compte'), findsOneWidget);
      expect(find.text('• Église de Vie'), findsOneWidget);
      expect(find.text('SERA SUPPRIMÉ'), findsOneWidget); // reste sur la première étape
      await _end(tester);
    });

    testWidgets('compte sans numéro : mot de passe', (tester) async {
      final auth = FakeAccountAuth(challenge: DeletionChallenge(method: 'password'));
      await _pump(tester, const DeleteAccountScreen(), auth);
      await _tapText(tester, _understand);
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(CupertinoTextField), 'motdepasse1');
      await tester.pump();
      await tester.tap(find.widgetWithText(CupertinoButton, 'Supprimer dans 30 jours'));
      await tester.pumpAndSettle();
      expect(auth.confirmed?['password'], 'motdepasse1');
      expect(auth.confirmed?['code'], isNull);
      await _end(tester);
    });
  });

  testWidgets('récupération : e-mail → code e-mail → nouveau numéro → code SMS → accueil', (tester) async {
    final auth = FakeAccountAuth();
    await _pump(tester, const RecoverScreen(), auth);
    expect(find.text('Étape 1 sur 3'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), 'pas-une-adresse');
    await tester.tap(find.text('Recevoir un code par e-mail'));
    await tester.pump();
    expect(find.text('Saisissez une adresse e-mail valide.'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), ' Awa@Exemple.com ');
    await tester.tap(find.text('Recevoir un code par e-mail'));
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'requestRecovery awa@exemple.com');
    expect(find.text('Vérifiez vos e-mails'), findsOneWidget);
    expect(find.textContaining('a•••@exemple.com'), findsOneWidget);
    expect(find.text('Renvoyer l’e-mail dans 1:00'), findsOneWidget);

    await _typeCode(tester, '123456');
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'checkRecovery 123456');
    expect(find.text('Votre nouveau numéro'), findsOneWidget);
    expect(find.text('Étape 3 sur 3'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), '0711223344');
    await tester.tap(find.text('Recevoir un code SMS'));
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'requestCode CI 0711223344');
    expect(find.text('Code SMS'), findsOneWidget);

    await _typeCode(tester, '2604');
    await tester.pumpAndSettle();
    expect(auth.recovered,
        {'email': 'awa@exemple.com', 'code': '123456', 'country': 'CI', 'phone': '0711223344', 'phoneCode': '2604'});
    expect(find.text('Accueil'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('récupération : code e-mail refusé → message, on reste à l’étape 2', (tester) async {
    final auth = FakeAccountAuth(checkError: ApiException('Code invalide ou expiré.', 401));
    await _pump(tester, const RecoverScreen(), auth);
    await tester.enterText(find.byType(CupertinoTextField), 'awa@exemple.com');
    await tester.tap(find.text('Recevoir un code par e-mail'));
    await tester.pumpAndSettle();
    await _typeCode(tester, '000000');
    await tester.pumpAndSettle();
    expect(find.text('Code invalide ou expiré.'), findsOneWidget);
    expect(find.text('Vérifiez vos e-mails'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('code non reçu : compte à rebours du renvoi (retryAfterSec), puis renvoi possible', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Écran d'aide ouvert par-dessus un écran, renvoi possible dans 42 s
    String? popped;
    final helpRouter = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                popped = await context.push<String>('/help');
              },
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/help',
        builder: (_, _) => CodeHelpScreen(phone: '+225 07 11 22 33 44', resendAt: DateTime.now().add(const Duration(seconds: 42))),
      ),
      GoRoute(path: '/recover', builder: (_, _) => const Scaffold(body: Text('Récupération'))),
    ]);
    await tester.pumpWidget(MaterialApp.router(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, theme: buildTheme(Brightness.light), routerConfig: helpRouter));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Disponible dans 0:42'), findsOneWidget);

    // Renvoi indisponible pendant le délai
    await tester.tap(find.text('Renvoyer le SMS'));
    await tester.pump();
    expect(find.text('Disponible dans 0:42'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Disponible dans 0:40'), findsOneWidget);
    await tester.pump(const Duration(seconds: 41));
    expect(find.text('Recevoir un nouveau code au même numéro'), findsOneWidget);
    await tester.tap(find.text('Renvoyer le SMS'));
    await tester.pumpAndSettle();
    expect(popped, codeHelpResend);

    // « Recevoir un code par e-mail » mène à la récupération par e-mail
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recevoir un code par e-mail'));
    await tester.pumpAndSettle();
    expect(find.text('Récupération'), findsOneWidget);
    await _end(tester);
  });

  test('formatCountdown', () {
    expect(formatCountdown(42), '0:42');
    expect(formatCountdown(60), '1:00');
    expect(formatCountdown(-3), '0:00');
  });

  // ── Sans débordement : chaque étape, clair et sombre, texte 1× et 1,6× ──

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, AppTextScale.max]) {
      final label = '(${brightness.name}, $scale×)';

      testWidgets('suppression : chaque étape sans débordement $label', (tester) async {
        final auth = FakeAccountAuth(challenge: _sms(codeLength: 6));
        await _pump(tester, const DeleteAccountScreen(), auth, scale: scale, brightness: brightness);
        await _tapText(tester, _understand);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Supprimer mon compte').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _typeCode(tester, '123456');
        await tester.tap(find.widgetWithText(CupertinoButton, 'Supprimer dans 30 jours'));
        await tester.pumpAndSettle();
        expect(find.text('Suppression programmée'), findsOneWidget);
        await _end(tester);
      });

      testWidgets('suppression refusée (seul administrateur) sans débordement $label', (tester) async {
        final auth = FakeAccountAuth(
          deletionError: ApiException('Refus', 409, {
            'organizations': [
              {'name': 'Ministère International de la Parole de Vie et de la Restauration'},
            ],
          }),
        );
        await _pump(tester, const DeleteAccountScreen(), auth, scale: scale, brightness: brightness);
        await _tapText(tester, _understand);
        await tester.tap(find.text('Supprimer mon compte').last);
        await tester.pumpAndSettle();
        await _end(tester);
      });

      testWidgets('récupération : chaque étape sans débordement $label', (tester) async {
        final auth = FakeAccountAuth();
        await _pump(tester, const RecoverScreen(), auth, scale: scale, brightness: brightness);
        await tester.enterText(find.byType(CupertinoTextField), 'awa.kone.longue-adresse@exemple-tres-long.com');
        await tester.tap(find.text('Recevoir un code par e-mail'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _typeCode(tester, '123456');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(CupertinoTextField), '0711223344');
        await tester.tap(find.text('Recevoir un code SMS'));
        await tester.pumpAndSettle();
        await _end(tester);
      });

      testWidgets('code non reçu sans débordement $label', (tester) async {
        final auth = FakeAccountAuth();
        await _pump(tester, CodeHelpScreen(phone: '+225 07 11 22 33 44', resendAt: DateTime.now().add(const Duration(seconds: 42))),
            auth,
            scale: scale, brightness: brightness);
        expect(find.text('Disponible dans 0:42'), findsOneWidget);
        await _end(tester);
      });
    }
  }
}
