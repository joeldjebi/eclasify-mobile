import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Messages montrés aux fidèles quand quelque chose n'aboutit pas.
///
/// Règle d'Eclesify : jamais de message technique ni alarmant (pas de code HTTP, pas de
/// « Error », pas de rouge). Toujours une phrase rassurante, avec une piste pour continuer.
/// Le détail technique part dans les journaux (`debugPrint`), jamais à l'écran.
abstract final class FriendlyMessages {
  static const offline = 'Vous semblez hors connexion. Vos messages téléchargés restent disponibles.';
  static const slow = 'La connexion est un peu lente. Réessayez dans un instant.';
  static const server = 'Petit contretemps de notre côté. Réessayez dans un instant.';
  static const maintenance = 'Eclesify fait une courte pause. Réessayez dans un instant.';
  static const generic = 'Ça n’a pas fonctionné cette fois-ci. Réessayez dans un instant.';
  static const badRequest = 'Certaines informations sont à vérifier. Corrigez-les puis réessayez.';
  static const session = 'Pour continuer, reconnectez-vous en un instant.';
  static const forbidden = 'Cet espace ne vous est pas encore ouvert.';
  static const notFound = 'Ce message n’est plus disponible, découvrez d’autres prédications.';
  static const conflict = 'C’est déjà fait : rien à changer.';
  static const tooLarge = 'Ce fichier est un peu lourd (max 300 Mo). Essayez une version plus légère.';
  static const unsupported = 'Ce format n’est pas pris en charge. Essayez avec un autre fichier.';
  static const rateLimited = 'Doucement 🙂 Patientez quelques secondes avant de réessayer.';
  static const playback = 'La lecture n’a pas pu démarrer. Vérifiez votre connexion et réessayez.';
  static const download = 'Le téléchargement n’a pas pu aboutir. Réessayez une fois connecté au Wi-Fi ou au réseau mobile.';
}

/// Nature d'un problème, pour choisir l'illustration et l'action proposée.
enum TroubleKind { offline, server, notFound, session, rateLimited, other }

/// Message par défaut selon le statut HTTP (null : pas de réponse du serveur).
String messageForStatus(int? status) => switch (status) {
      null || 0 => FriendlyMessages.offline,
      400 || 422 => FriendlyMessages.badRequest,
      401 => FriendlyMessages.session,
      403 => FriendlyMessages.forbidden,
      404 || 410 => FriendlyMessages.notFound,
      408 => FriendlyMessages.slow,
      409 => FriendlyMessages.conflict,
      413 => FriendlyMessages.tooLarge,
      415 => FriendlyMessages.unsupported,
      429 => FriendlyMessages.rateLimited,
      503 => FriendlyMessages.maintenance,
      final s when s >= 500 => FriendlyMessages.server,
      _ => FriendlyMessages.generic,
    };

final _technical = RegExp(
  r'\b(the|is|are|not|must|should|cannot|failed|expected|error|exception|unexpected|resource|found|unauthorized|forbidden|request|entity|internal|server|validation|json|property|token|network|timeout|socket|connection|null|status code)\b',
  caseSensitive: false,
);
final _alwaysTechnical = RegExp(r'Exception|Error:|Prisma|SQL|ECONN|Dio|errno|HttpException|^Erreur \d+|^Une erreur est survenue');

/// Vrai si un message n'est pas fait pour être lu par un fidèle (anglais, technique).
bool looksTechnical(String message) {
  if (_alwaysTechnical.hasMatch(message)) return true;
  final ascii = RegExp(r'^[\x20-\x7E]*$').hasMatch(message);
  return ascii && _technical.hasMatch(message);
}

/// Message du serveur s'il est présentable (l'API rédige déjà des phrases rassurantes),
/// sinon le message du statut.
String friendlyServerMessage(int? status, Object? serverMessage) {
  final raw = switch (serverMessage) {
    final List<dynamic> list => list.join(' '),
    final String s => s,
    _ => '',
  }
      .trim();
  if (status != null && status >= 500) return messageForStatus(status);
  if (raw.isEmpty || looksTechnical(raw)) return messageForStatus(status);
  return raw;
}

/// Convertit une erreur Dio en [ApiException] au message rassurant ; le détail est journalisé.
ApiException apiExceptionFromDio(DioException e) {
  final status = e.response?.statusCode;
  final data = e.response?.data;
  final body = data is Map ? Map<String, dynamic>.from(data) : null;
  if (kDebugMode) {
    debugPrint('[API] ${e.requestOptions.method} ${e.requestOptions.path} → ${status ?? e.type.name} '
        '${body?['errorCode'] ?? ''} rid=${body?['requestId'] ?? e.response?.headers.value('x-request-id') ?? '-'} '
        '${e.message ?? ''}');
  }
  if (e.response == null) {
    final message = switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout =>
        FriendlyMessages.slow,
      DioExceptionType.cancel => 'Action annulée. Vous pouvez la relancer quand vous voulez.',
      _ => FriendlyMessages.offline,
    };
    return ApiException(message, null, body);
  }
  return ApiException(friendlyServerMessage(status, body?['message']), status, body);
}

/// Message rassurant pour n'importe quelle erreur attrapée dans l'app.
String friendlyMessage(Object? error) {
  if (error == null) return FriendlyMessages.generic;
  if (error is ApiException) {
    return looksTechnical(error.message) ? messageForStatus(error.status) : error.message;
  }
  if (error is DioException) return apiExceptionFromDio(error).message;
  if (error is SocketException || error is HandshakeException || error is HttpException) {
    return FriendlyMessages.offline;
  }
  if (error is TimeoutException) return FriendlyMessages.slow;
  if (error is String && error.trim().isNotEmpty && !looksTechnical(error)) return error;
  if (kDebugMode) debugPrint('[Eclesify] $error');
  return FriendlyMessages.generic;
}

/// Nature d'une erreur (illustration et action des états « oups »).
TroubleKind troubleKind(Object? error) {
  if (error is DioException) return troubleKind(apiExceptionFromDio(error));
  if (error is SocketException || error is HandshakeException || error is TimeoutException) {
    return TroubleKind.offline;
  }
  if (error is ApiException) {
    final status = error.status;
    if (status == null || status == 0) return TroubleKind.offline;
    if (status == 401) return TroubleKind.session;
    if (status == 404 || status == 410) return TroubleKind.notFound;
    if (status == 429) return TroubleKind.rateLimited;
    if (status >= 500) return TroubleKind.server;
  }
  if (error is String && error == FriendlyMessages.offline) return TroubleKind.offline;
  return TroubleKind.other;
}
