import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../i18n/i18n.dart';
import 'api_client.dart';

/// Messages montrés aux fidèles quand quelque chose n'aboutit pas.
///
/// Règle d'Eclesify : jamais de message technique ni alarmant (pas de code HTTP, pas de
/// « Error », pas de rouge). Toujours une phrase rassurante, avec une piste pour continuer.
/// Le détail technique part dans les journaux (`debugPrint`), jamais à l'écran.
/// Textes dans la langue de l'app (au moment de l'erreur).
abstract final class FriendlyMessages {
  static String get offline => AppLanguage.l10n.errorOffline;
  static String get slow => AppLanguage.l10n.errorSlow;
  static String get server => AppLanguage.l10n.errorServer;
  static String get maintenance => AppLanguage.l10n.errorMaintenance;
  static String get generic => AppLanguage.l10n.errorGeneric;
  static String get badRequest => AppLanguage.l10n.errorBadRequest;
  static String get session => AppLanguage.l10n.errorSession;
  static String get forbidden => AppLanguage.l10n.errorForbidden;
  static String get notFound => AppLanguage.l10n.errorNotFound;
  static String get conflict => AppLanguage.l10n.errorConflict;
  static String get tooLarge => AppLanguage.l10n.errorTooLarge;
  static String get unsupported => AppLanguage.l10n.errorUnsupported;
  static String get rateLimited => AppLanguage.l10n.errorRateLimited;
  static String get playback => AppLanguage.l10n.errorPlayback;
  static String get download => AppLanguage.l10n.errorDownload;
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

/// Termes techniques d'un message en anglais (app en anglais : l'API rédige alors ses phrases
/// en anglais, seules celles-ci sont écartées).
final _technicalEnglish = RegExp(
  r'\b(exception|unexpected|unauthorized|forbidden|bad request|not found|internal server|validation failed|json|property|token|socket|timeout|null|undefined|status code|entity)\b',
  caseSensitive: false,
);

/// Vrai si un message n'est pas fait pour être lu par un fidèle (technique ; en français,
/// aussi un message anglais).
bool looksTechnical(String message) {
  if (_alwaysTechnical.hasMatch(message)) return true;
  final ascii = RegExp(r'^[\x20-\x7E]*$').hasMatch(message);
  if (AppLanguage.current == 'en') return ascii && _technicalEnglish.hasMatch(message);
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
      DioExceptionType.cancel => AppLanguage.l10n.errorCancelled,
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
