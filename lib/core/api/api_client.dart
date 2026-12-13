import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config.dart';

/// Erreur lisible renvoyée par l'API.
class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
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

final apiProvider = Provider<ApiClient>((ref) => ApiClient(ref.read(tokenStoreProvider)));

class ApiClient {
  ApiClient(this.tokens) {
    _dio = Dio(BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokens.access;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) async {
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
  late final Dio _dio;
  Future<bool>? _refreshing;

  /// Appelé quand la session ne peut plus être renouvelée.
  void Function()? onSessionExpired;

  Future<bool> _refreshSession() {
    return _refreshing ??= () async {
      try {
        final refresh = await tokens.refresh;
        if (refresh == null) return false;
        final res = await Dio(BaseOptions(baseUrl: apiBaseUrl))
            .post<Map<String, dynamic>>('/auth/refresh', data: {'refreshToken': refresh});
        await tokens.save(res.data!['accessToken'] as String, res.data!['refreshToken'] as String);
        return true;
      } catch (_) {
        await tokens.clear();
        onSessionExpired?.call();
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

  ApiException _toApiException(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      final m = data['message'];
      return ApiException(m is List ? m.join(' · ') : m.toString(), e.response?.statusCode);
    }
    if (e.response?.statusCode == 429) {
      return ApiException('Trop de tentatives. Réessayez dans une minute.', 429);
    }
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return ApiException('Pas de connexion. Vérifiez votre réseau.');
    }
    return ApiException('Une erreur est survenue. Réessayez.', e.response?.statusCode);
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _call<T>(() => _dio.get<dynamic>(
            path,
            queryParameters: query == null ? null : (Map.of(query)..removeWhere((_, v) => v == null)),
          ));

  Future<T> post<T>(String path, [Object? body]) => _call<T>(() => _dio.post<dynamic>(path, data: body));

  Future<T> patch<T>(String path, [Object? body]) => _call<T>(() => _dio.patch<dynamic>(path, data: body));

  Future<T> put<T>(String path, [Object? body]) => _call<T>(() => _dio.put<dynamic>(path, data: body));

  Future<T> delete<T>(String path) => _call<T>(() => _dio.delete<dynamic>(path));

  /// Envoi d'un fichier (multipart, champ `file`) ; [onProgress] reçoit la part envoyée, de 0 à 1.
  Future<T> upload<T>(String path, String filePath,
          {required String contentType, void Function(double progress)? onProgress}) =>
      _call<T>(() async => _dio.post<dynamic>(
            path,
            data: FormData.fromMap({
              'file': await MultipartFile.fromFile(
                filePath,
                filename: filePath.split('/').last,
                contentType: DioMediaType.parse(contentType),
              ),
            }),
            options: Options(sendTimeout: const Duration(minutes: 2)),
            onSendProgress: onProgress == null
                ? null
                : (sent, total) {
                    if (total > 0) onProgress(sent / total);
                  },
          ));
}
