import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/friendly_errors.dart';
import 'package:eclesify/core/api/comments.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/comments/comments_sheet.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_comments.dart';

// Feuille des commentaires : liste (badges, épinglé, réponses repliées, texte repliable), états
// vide / désactivé / indisponible, envoi optimiste avec bannière, invité → connexion requise,
// compteur de caractères, menu Modifier / Supprimer / Signaler, tri Top / Récents ;
// sans débordement en clair et en sombre, texte 1× et 1,6×.

final _org = OrgSummary(id: 'org-1', name: 'Ministère de la Parole de Vie', slug: 'vie');
final _teaching = Teaching(
  id: 't-1',
  title: 'La grâce qui relève',
  bibleReferences: const [],
  preacher: Person(id: 'p-1', firstName: 'Jean-Baptiste', lastName: 'Kouassi-N’Guessan'),
  branchId: 'b-1',
  branchName: 'Cocody',
  org: _org,
  mediaKind: 'VIDEO',
);
final _me = Me(id: 'me', firstName: 'Awa', lastName: 'Koné');

Future<FakeComments> _pump(
  WidgetTester tester, {
  FakeComments? repo,
  Me? me,
  double scale = 1,
  Brightness brightness = Brightness.light,
  Size size = const Size(393, 852),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final comments = repo ?? FakeComments(page: sampleComments(), replyPage: sampleReplies());
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      meProvider.overrideWithValue(me),
      commentsRepositoryProvider.overrideWithValue(comments),
    ],
    child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: SafeArea(child: CommentsSheet(teaching: _teaching))),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return comments;
}

Future<void> _done(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, AppTextScale.max]) {
      testWidgets('liste : badges, épinglé, réponses repliées, texte repliable (${brightness.name}, $scale×)', (tester) async {
        await _pump(tester, scale: scale, brightness: brightness, me: _me, size: const Size(375, 667));
        expect(find.text('Commentaires  12', findRichText: true), findsOneWidget);
        expect(find.text('Top'), findsOneWidget);
        expect(find.text('Récents'), findsOneWidget);
        expect(find.text('Épinglé'), findsOneWidget);
        expect(find.text('Pasteur'), findsOneWidget);
        expect(find.text('Voir 3 réponses'), findsOneWidget);
        expect(find.text('48'), findsOneWidget);
        final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
        await tester.scrollUntilVisible(find.text('Lire la suite').first, 120, scrollable: list);
        await tester.ensureVisible(find.text('Lire la suite').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lire la suite').first);
        await tester.pump();
        expect(find.text('Moins'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Équipe de l’église'), 120, scrollable: list);
        expect(find.textContaining('modifié'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Gloire à Dieu !'), 120, scrollable: list);
        // Champ de saisie et bouton d'envoi toujours en bas
        expect(find.byKey(const ValueKey('comment-input')), findsOneWidget);
        await _done(tester);
      });

      testWidgets('états vide, désactivé et indisponible (${brightness.name}, $scale×)', (tester) async {
        await _pump(tester, repo: FakeComments(page: const CommentPage(items: [], total: 0)), scale: scale, brightness: brightness, size: const Size(375, 667));
        expect(find.text('Soyez le premier à commenter'), findsOneWidget);
        expect(find.byKey(const ValueKey('comment-input')), findsOneWidget);
        await _done(tester);

        await _pump(tester, repo: FakeComments(page: sampleComments(enabled: false)), scale: scale, brightness: brightness, size: const Size(375, 667));
        expect(find.text('Les commentaires sont désactivés'), findsOneWidget);
        expect(find.byKey(const ValueKey('comment-input')), findsNothing);
        await _done(tester);

        await _pump(tester, repo: FakeComments(), scale: scale, brightness: brightness, size: const Size(375, 667));
        expect(find.text('Commentaires bientôt disponibles'), findsOneWidget);
        expect(find.byKey(const ValueKey('comment-input')), findsNothing);
        await _done(tester);
      });
    }
  }

  testWidgets('invité : « Connexion requise » avant de publier, rien n’est envoyé', (tester) async {
    final repo = await _pump(tester);
    await tester.enterText(find.byKey(const ValueKey('comment-input')), 'Amen');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('comment-send')));
    await tester.pumpAndSettle();
    // Panneau « Connectez-vous pour commenter » (le texte figure aussi dans le champ vide)
    expect(find.text('Continuer avec mon numéro'), findsOneWidget);
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(repo.sent, isEmpty);
    await _done(tester);
  });

  testWidgets('envoi optimiste : affiché tout de suite, bannière de succès', (tester) async {
    final repo = await _pump(tester, me: _me);
    await tester.enterText(find.byKey(const ValueKey('comment-input')), 'Merci pour ce message');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('comment-send')));
    await tester.pump(const Duration(milliseconds: 50));
    // En tête de liste avant même la réponse du serveur
    expect(find.text('Merci pour ce message'), findsOneWidget);
    expect(find.text('Envoi…'), findsOneWidget);
    expect(find.text('Commentaires  13', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(repo.sent.single.body, 'Merci pour ce message');
    expect(find.text('Envoi…'), findsNothing);
    expect(find.text('Commentaire publié.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _done(tester);
  });

  testWidgets('échec de l’envoi : commentaire retiré, texte rendu, bannière d’erreur', (tester) async {
    await _pump(tester, me: _me, repo: FakeComments(page: sampleComments(), failSend: true));
    await tester.enterText(find.byKey(const ValueKey('comment-input')), 'Hors ligne');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('comment-send')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('hors connexion'), findsOneWidget);
    expect(tester.widget<CupertinoTextField>(find.byKey(const ValueKey('comment-input'))).controller!.text, 'Hors ligne');
    expect(find.text('Commentaires  12', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _done(tester);
  });

  testWidgets('compteur près de la limite de 1000 caractères ; envoi bloqué au-delà', (tester) async {
    await _pump(tester, me: _me);
    final field = find.byKey(const ValueKey('comment-input'));
    await tester.enterText(field, 'a' * 950);
    await tester.pump();
    expect(find.byKey(const ValueKey('comment-counter')), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    await tester.enterText(field, 'a' * (commentMaxLength + 1));
    await tester.pump();
    expect(find.text('-1'), findsOneWidget);
    expect(tester.widget<CupertinoButton>(find.byKey(const ValueKey('comment-send'))).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('menu : Modifier / Supprimer pour mon commentaire, Signaler (motifs) pour les autres', (tester) async {
    final repo = await _pump(tester, me: _me, size: const Size(393, 1400));
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Gloire à Dieu !'), 120, scrollable: list);
    await tester.ensureVisible(find.text('Gloire à Dieu !'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Gloire à Dieu !'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier'), findsOneWidget);
    expect(find.text('Supprimer'), findsOneWidget);
    expect(find.text('Signaler'), findsNothing);
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();
    expect(repo.deleted, ['c-4']);
    expect(find.text('Gloire à Dieu !'), findsNothing);
    // Commentaire d'un autre fidèle : Signaler, puis un motif
    await tester.longPress(find.text('Koffi A.'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier'), findsNothing);
    expect(find.text('Signaler'), findsOneWidget);
    await tester.tap(find.text('Signaler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hors sujet'));
    await tester.pumpAndSettle();
    expect(repo.reports.single, ('c-2', CommentReportReason.offTopic));
    expect(find.text('Merci, le commentaire a été signalé.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _done(tester);
  });

  testWidgets('réponses dépliées puis repliées ; tri « Récents »', (tester) async {
    await _pump(tester, me: _me);
    await tester.tap(find.text('Voir 3 réponses'));
    await tester.pumpAndSettle();
    expect(find.text('Amen, réponse 1'), findsOneWidget);
    expect(find.text('Masquer les réponses'), findsOneWidget);
    await tester.tap(find.text('Masquer les réponses'));
    await tester.pumpAndSettle();
    expect(find.text('Amen, réponse 1'), findsNothing);
    // Récents : le plus récent (« Gloire à Dieu ! », il y a 3 min) en tête
    await tester.tap(find.text('Récents'));
    await tester.pumpAndSettle();
    final first = tester.getRect(find.text('Gloire à Dieu !')).top;
    expect(first, lessThan(tester.getRect(find.text('Koffi A.')).top));
    await _done(tester);
  });

  testWidgets('J’aime sur un commentaire : connexion requise pour un invité, sinon immédiat', (tester) async {
    final repo = await _pump(tester, me: _me);
    expect(find.text('48'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('J’aime ce commentaire').first);
    await tester.pump();
    expect(find.text('49'), findsOneWidget);
    expect(repo.liked.single, ('c-1', true));
    await _done(tester);
  });

  test('contrat de l’API : supprimé sans auteur, canEdit du serveur, erreurs en français', () {
    final deleted = Comment.fromJson({
      'id': 'c-9',
      'teachingId': 't-1',
      'parentId': null,
      'body': 'Commentaire supprimé',
      'createdAt': '2026-12-13T10:00:00.000Z',
      'editedAt': null,
      'likeCount': 0,
      'likedByMe': false,
      'replyCount': 2,
      'isPinned': false,
      'isDeleted': true,
      'author': null,
      'isMine': false,
      'canEdit': false,
      'canDelete': false,
    });
    expect(deleted.isDeleted, isTrue);
    expect(deleted.replyCount, 2);
    expect(deleted.canEdit(), isFalse);
    final mine = Comment.fromJson({
      'id': 'c-10',
      'body': 'Amen',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'author': {'id': 'me', 'name': 'Awa K.', 'avatarUrl': null, 'badge': null},
      'isMine': true,
      'canEdit': false,
      'canDelete': true,
    });
    // Le serveur décide (« canEdit ») même dans les 15 minutes
    expect(mine.canEdit(), isFalse);
    expect(mine.author.name, 'Awa K.');
    expect(CommentBadge.parse('CHURCH_STAFF'), CommentBadge.churchStaff);
    final page = CommentPage.fromJson({'items': [], 'total': 0, 'page': 1, 'limit': 20, 'commentsEnabled': false});
    expect(page.commentsEnabled, isFalse);
    expect(commentErrorText(ApiException('Une erreur est survenue. Réessayez.', 429)), contains('Patientez quelques minutes'));
    expect(commentErrorText(ApiException('Vous venez déjà de publier ce commentaire.', 409)), 'Vous venez déjà de publier ce commentaire.');
    expect(commentErrorText(ApiException(messageForStatus(409), 409)), contains('déjà publié'));
  });

  testWidgets('commentaire supprimé gardé pour ses réponses : grisé, sans auteur ni actions', (tester) async {
    final page = CommentPage(total: 1, items: [
      Comment.fromJson({
        'id': 'c-9',
        'body': 'Commentaire supprimé',
        'createdAt': '2026-12-13T10:00:00.000Z',
        'replyCount': 2,
        'isDeleted': true,
        'author': null,
      }),
    ]);
    await _pump(tester, repo: FakeComments(page: page, replyPage: sampleReplies()), scale: AppTextScale.max);
    expect(find.text('Commentaire supprimé'), findsOneWidget);
    expect(find.text('Répondre'), findsNothing);
    expect(find.bySemanticsLabel('Actions du commentaire'), findsNothing);
    expect(find.text('Voir 2 réponses'), findsOneWidget);
    await _done(tester);
  });
}
