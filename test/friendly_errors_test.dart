import 'dart:async';
import 'dart:io';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:dio/dio.dart';
import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/friendly_errors.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _response(int status, [Object? data]) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  group('apiExceptionFromDio', () {
    test('hors ligne et délais dépassés : messages rassurants, sans détail technique', () {
      final offline = apiExceptionFromDio(DioException(
          requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError, message: 'SocketException: Failed host lookup'));
      expect(offline.message, FriendlyMessages.offline);
      expect(offline.status, isNull);
      final slow = apiExceptionFromDio(DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.receiveTimeout));
      expect(slow.message, FriendlyMessages.slow);
    });

    test('statuts HTTP sans message du serveur', () {
      expect(apiExceptionFromDio(_response(400)).message, FriendlyMessages.badRequest);
      expect(apiExceptionFromDio(_response(401)).message, FriendlyMessages.session);
      expect(apiExceptionFromDio(_response(403)).message, FriendlyMessages.forbidden);
      expect(apiExceptionFromDio(_response(404)).message, FriendlyMessages.notFound);
      expect(apiExceptionFromDio(_response(409)).message, FriendlyMessages.conflict);
      expect(apiExceptionFromDio(_response(413)).message, contains('300 Mo'));
      expect(apiExceptionFromDio(_response(422)).message, FriendlyMessages.badRequest);
      expect(apiExceptionFromDio(_response(429)).message, startsWith('Doucement'));
      expect(apiExceptionFromDio(_response(500)).message, FriendlyMessages.server);
      expect(apiExceptionFromDio(_response(502)).message, FriendlyMessages.server);
      expect(apiExceptionFromDio(_response(503)).message, FriendlyMessages.maintenance);
    });

    test('garde le message français du serveur, écarte les messages techniques', () {
      final kept = apiExceptionFromDio(_response(429, {'message': 'Patientez 42 s avant de demander un nouveau code.', 'retryAfterSec': 42}));
      expect(kept.message, 'Patientez 42 s avant de demander un nouveau code.');
      expect(kept.retryAfterSec, 42);
      expect(apiExceptionFromDio(_response(404, {'message': 'Cannot GET /api/v1/x'})).message, FriendlyMessages.notFound);
      expect(apiExceptionFromDio(_response(400, {'message': ['title must be a string']})).message, FriendlyMessages.badRequest);
      // Jamais le détail d'une erreur serveur, même en français
      expect(apiExceptionFromDio(_response(500, {'message': 'Erreur interne.'})).message, FriendlyMessages.server);
    });

    test('garde le code métier stable', () {
      final e = apiExceptionFromDio(_response(409, {'message': 'Une étape avant de supprimer.', 'code': 'SOLE_ORG_ADMIN'}));
      expect(e.code, 'SOLE_ORG_ADMIN');
    });
  });

  group('friendlyMessage', () {
    test('erreurs du téléphone', () {
      expect(friendlyMessage(const SocketException('Connection refused')), FriendlyMessages.offline);
      expect(friendlyMessage(TimeoutException('trop long')), FriendlyMessages.slow);
      expect(friendlyMessage(StateError('Bad state: no element')), FriendlyMessages.generic);
      expect(friendlyMessage(Exception('boom')), FriendlyMessages.generic);
      expect(friendlyMessage(null), FriendlyMessages.generic);
    });

    test('textes déjà rédigés pour les fidèles', () {
      expect(friendlyMessage('Ce message n’est plus disponible.'), 'Ce message n’est plus disponible.');
      expect(friendlyMessage('Null check operator used on a null value'), FriendlyMessages.generic);
      expect(friendlyMessage(ApiException('Code invalide.', 400)), 'Code invalide.');
      expect(friendlyMessage(ApiException('DioException [bad response]', 500)), FriendlyMessages.server);
    });

    test('nature du problème', () {
      expect(troubleKind(ApiException(FriendlyMessages.offline)), TroubleKind.offline);
      expect(troubleKind(ApiException('x', 404)), TroubleKind.notFound);
      expect(troubleKind(ApiException('x', 401)), TroubleKind.session);
      expect(troubleKind(ApiException('x', 503)), TroubleKind.server);
      expect(troubleKind(const SocketException('x')), TroubleKind.offline);
    });
  });

  testWidgets('ErrorView : état « oups » doux, jamais de texte technique', (tester) async {
    var retried = 0;
    await tester.pumpWidget(MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: ErrorView(error: const SocketException('Failed host lookup'), onRetry: () => retried++)),
    ));
    // Page hors connexion dédiée
    expect(find.text('Vous êtes hors connexion'), findsOneWidget);
    expect(find.textContaining('pages déjà visitées'), findsOneWidget);
    expect(find.textContaining('Socket'), findsNothing);
    await tester.tap(find.text('Réessayer'));
    expect(retried, 1);
  });
}
