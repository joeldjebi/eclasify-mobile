import 'dart:async';

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import 'friendly_errors.dart';
import 'offline_cache.dart';

/// Erreur lisible renvoyée par l'API.
class ApiException implements Exception {
  ApiException(this.message, [this.status, this.body]);
  final String message;
  final int? status;

  /// Corps JSON de la réponse d'erreur (ex : `retryAfterSec`, `organizations`).
  final Map<String, dynamic>? body;

  /// Délai d'attente avant de réessayer (429), en secondes.
  int? get retryAfterSec => (body?['retryAfterSec'] as num?)?.toInt();

  /// Code d'erreur métier (ex : « SOLE_ORG_ADMIN »).
  String? get code => body?['code'] as String?;

  @override
  String toString() => message;
}

/// Jetons de session, gardés dans le stockage chiffré du téléphone.
class TokenStore {
  static const _storage = FlutterSecureStorage();
  static const _access = 'eclesify.access';
  static const _refresh = 'eclesify.refresh';

  Future<String?> get access => _storage.read(key: _access);
  Future<String?> get refresh => _storage.read(key: _refresh);

  Future<void> save(String access, String refresh) async {
    await _storage.write(key: _access, value: access);
    await _storage.write(key: _refresh, value: refresh);
  }

  Future<void> clear() async {
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
  }
}

final tokenStoreProvider = Provider((_) => TokenStore());

final apiProvider = Provider<ApiClient>(
    (ref) => ApiClient(ref.read(tokenStoreProvider), languageOf: () => ref.read(appLanguageProvider)));

/// Le serveur refuse le renouvellement : jeton expiré, révoqué ou invalide (400, 401, 403).
/// Tout autre cas (pas de réponse, 5xx, 429) n'est pas une raison de déconnecter.
bool sessionRefused(int? status) => status == 400 || status == 401 || status == 403;

class ApiClient {
  /// [languageOf] : langue des réponses (en-tête `Accept-Language` de chaque requête : données
  /// de référence et messages d'erreur traduits par l'API). Par défaut, la langue de l'app.
  ApiClient(this.tokens, {String Function()? languageOf, OfflineCache? offlineCache})
      : language = languageOf ?? (() => AppLanguage.current),
        offlineCache = offlineCache ?? FileOfflineCache() {
    _dio = Dio(BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ));
    // Client à part pour le renouvellement (sans l'intercepteur : pas de boucle sur un 401)
    _refreshDio = Dio(BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        options.headers['Accept-Language'] = language();
        final token = await tokens.access;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onResponse: (response, handler) {
        reachable.value = true;
        final o = response.requestOptions;
        if (o.method == 'GET' && response.statusCode == 200 && response.data != null && isCacheablePath(o.path)) {
          // Page visitée : gardée pour l'afficher hors connexion
          this.offlineCache.write(_cacheKey(o), jsonEncode(response.data)).ignore();
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        if (_isNetworkError(error)) {
          reachable.value = false;
          final o = error.requestOptions;
          if (o.method == 'GET' && isCacheablePath(o.path)) {
            final saved = await this.offlineCache.read(_cacheKey(o));
            if (saved != null) {
              // Hors connexion : la dernière version vue de la page
              return handler.resolve(Response<dynamic>(
                requestOptions: o,
                statusCode: 200,
                data: jsonDecode(saved),
                extra: {fromOfflineCache: true},
              ));
            }
          }
          return handler.next(error);
        }
        final retried = error.requestOptions.extra['retried'] == true;
        if (error.response?.statusCode == 401 && !retried && await _refreshSession()) {
          final opts = error.requestOptions..extra['retried'] = true;
          opts.headers['Authorization'] = 'Bearer ${await tokens.access}';
          try {
            return handler.resolve(await _dio.fetch(opts));
          } on DioException catch (e) {
            return handler.next(e);
          }
        }
        handler.next(error);
      },
    ));
  }

  final TokenStore tokens;
  final String Function() language;

  /// Pages déjà visitées, réaffichées hors connexion.
  final OfflineCache offlineCache;

  /// Le serveur répond-il ? false après une requête restée sans réponse, true à la suivante qui passe.
  final reachable = ValueNotifier<bool>(true);

  /// Marque d'une réponse servie par la copie gardée sur le téléphone.
  static const fromOfflineCache = 'offlineCache';

  static String _cacheKey(RequestOptions o) =>
      offlineCacheKey(o.path, o.queryParameters, '${o.headers['Accept-Language'] ?? ''}');

  static bool _isNetworkError(DioException e) =>
      e.response == null &&
      (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          (e.type == DioExceptionType.unknown && e.error != null && isNetworkFailure(e.error!)));
  late final Dio _dio;
  late final Dio _refreshDio;

  /// Client HTTP (tests : adaptateur simulé).
  Dio get dio => _dio;

  /// Client du renouvellement de session (tests : adaptateur simulé).
  Dio get refreshDio => _refreshDio;
  Future<bool>? _refreshing;

  /// Appelé quand la session ne peut plus être renouvelée.
  void Function()? onSessionExpired;

  Future<bool> _refreshSession() {
    return _refreshing ??= () async {
      try {
        final refresh = await tokens.refresh;
        if (refresh == null) return false;
        final res = await _refreshDio.post<Map<String, dynamic>>('/auth/refresh',
            data: {'refreshToken': refresh}, options: Options(headers: {'Accept-Language': language()}));
        await tokens.save(res.data!['accessToken'] as String, res.data!['refreshToken'] as String);
        return true;
      } on DioException catch (e) {
        // Déconnexion seulement si le serveur refuse vraiment la session. Réseau coupé, lent ou
        // serveur indisponible : la session est gardée, le prochain appel réessaiera.
        if (sessionRefused(e.response?.statusCode)) {
          await tokens.clear();
          await clearCaches();
          onSessionExpired?.call();
        }
        return false;
      } catch (_) {
        // Réponse inattendue : rien n'est effacé
        return false;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<T> _call<T>(Future<Response<dynamic>> Function() run) async {
    try {
      final res = await run();
      return res.data as T;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Message rassurant (voir friendly_errors.dart), détail technique dans les journaux.
  ApiException _toApiException(DioException e) => apiExceptionFromDio(e);


  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _call<T>(() => _dio.get<dynamic>(
            path,
            queryParameters: query == null ? null : (Map.of(query)..removeWhere((_, v) => v == null)),
          ));

  /// Réponses fraîches des lectures « copie d'abord » ([getCacheFirst]), par requête complète.
  final _fresh = <String, (DateTime, dynamic)>{};

  /// Durée pendant laquelle une réponse fraîche est resservie sans nouvel appel.
  static const freshFor = Duration(minutes: 1);

  /// Lecture « copie d'abord » des listes de découverte : la dernière version gardée sur le
  /// téléphone est rendue tout de suite (écran rempli sans attendre le réseau), et la version du
  /// serveur est demandée en même temps ; si elle diffère, [onFresh] est appelé (le fournisseur se
  /// recharge et reçoit alors la réponse fraîche, gardée en mémoire [freshFor]).
  /// La copie ignore la graine d'ordre aléatoire (`seed`) : à l'ouverture de l'app, la liste de la
  /// visite précédente s'affiche, puis le nouvel ordre la remplace.
  /// Jamais pour une réponse contenant des liens de lecture (ils expirent) ni des données sensibles.
  Future<T> getCacheFirst<T>(String path, {Map<String, dynamic>? query, required void Function() onFresh}) async {
    final q = query == null ? <String, dynamic>{} : (Map.of(query)..removeWhere((_, v) => v == null));
    final lang = language();
    final key = offlineCacheKey(path, q, lang);
    final hit = _fresh[key];
    if (hit != null && DateTime.now().difference(hit.$1) < freshFor) return hit.$2 as T;
    final copyKey = 'copie ${offlineCacheKey(path, Map.of(q)..remove('seed'), lang)}';

    Future<T> network() async {
      final data = await get<T>(path, query: q);
      _fresh.remove(key);
      _fresh[key] = (DateTime.now(), data);
      if (_fresh.length > 100) _fresh.remove(_fresh.keys.first);
      offlineCache.write(copyKey, jsonEncode(data)).ignore();
      return data;
    }

    final saved = await offlineCache.read(copyKey);
    if (saved == null) return network();
    unawaited(network().then((data) {
      if (jsonEncode(data) != saved) onFresh();
    }, onError: (_) {}));
    return jsonDecode(saved) as T;
  }

  /// Vide les copies des pages (changement de compte, déconnexion).
  Future<void> clearCaches() {
    _fresh.clear();
    return offlineCache.clear();
  }

  Future<T> post<T>(String path, [Object? body]) => _call<T>(() => _dio.post<dynamic>(path, data: body));

  Future<T> patch<T>(String path, [Object? body]) => _call<T>(() => _dio.patch<dynamic>(path, data: body));

  Future<T> put<T>(String path, [Object? body]) => _call<T>(() => _dio.put<dynamic>(path, data: body));

  Future<T> delete<T>(String path, [Object? body]) => _call<T>(() => _dio.delete<dynamic>(path, data: body));

  /// Envoi d'un fichier (multipart, champ `file`) ; [onProgress] reçoit la part envoyée, de 0 à 1.
  Future<T> upload<T>(String path, String filePath,
          {required String contentType, Map<String, String>? fields, String fileField = 'file', void Function(double progress)? onProgress}) =>
      _call<T>(() async => _dio.post<dynamic>(
            path,
            data: FormData.fromMap({
              ...?fields,
              fileField: await MultipartFile.fromFile(
                filePath,
                filename: filePath.split('/').last,
                contentType: DioMediaType.parse(contentType),
              ),
            }),
            options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 2)),
            onSendProgress: onProgress == null
                ? null
                : (sent, total) {
                    if (total > 0) onProgress(sent / total);
                  },
          ));
}
