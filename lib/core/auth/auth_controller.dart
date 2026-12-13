import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// Session du fidèle : null = écoute sans compte.
class AuthController extends AsyncNotifier<Me?> {
  ApiClient get _api => ref.read(apiProvider);

  @override
  Future<Me?> build() async {
    _api.onSessionExpired = () => state = const AsyncData(null);
    if (await ref.read(tokenStoreProvider).access == null) return null;
    try {
      return await _fetchMe();
    } on ApiException {
      return null;
    }
  }

  Future<Me> _fetchMe() async => Me.fromJson(await _api.get<Map<String, dynamic>>('/auth/me'));

  /// Étape 1 : envoie le code ; renvoie le numéro au format international.
  Future<String> requestCode(String country, String phone) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/otp/request', {'country': country, 'phone': phone});
    return res['phone'] as String;
  }

  /// Étape 2 : vérifie le code et ouvre la session.
  Future<void> verifyCode(String country, String phone, String code) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/otp/verify',
      {'country': country, 'phone': phone, 'code': code},
    );
    await ref.read(tokenStoreProvider).save(res['accessToken'] as String, res['refreshToken'] as String);
    state = AsyncData(await _fetchMe());
  }

  Future<void> updateProfile({String? firstName, String? lastName, String? email}) async {
    final data = await _api.patch<Map<String, dynamic>>('/auth/me', {
      'firstName': ?firstName,
      'lastName': ?lastName,
      'email': ?email,
    });
    state = AsyncData(Me.fromJson(data));
  }

  /// Envoie une nouvelle photo de profil (recadrée en carré par le serveur).
  Future<void> setAvatar(String filePath, {required String contentType, void Function(double)? onProgress}) async {
    final data = await _api.upload<Map<String, dynamic>>(
      '/auth/me/avatar',
      filePath,
      contentType: contentType,
      onProgress: onProgress,
    );
    state = AsyncData(Me.fromJson(data));
  }

  /// Retire la photo de profil (retour aux initiales).
  Future<void> removeAvatar() async {
    final data = await _api.delete<Map<String, dynamic>>('/auth/me/avatar');
    state = AsyncData(Me.fromJson(data));
  }

  Future<String> requestPhoneChange(String country, String phone) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/me/phone/request', {'country': country, 'phone': phone});
    return res['phone'] as String;
  }

  Future<void> confirmPhoneChange(String country, String phone, String code) async {
    await _api.post<dynamic>('/auth/me/phone/verify', {'country': country, 'phone': phone, 'code': code});
    state = AsyncData(await _fetchMe());
  }

  Future<void> logout() async {
    final refresh = await ref.read(tokenStoreProvider).refresh;
    if (refresh != null) {
      try {
        await _api.post<dynamic>('/auth/logout', {'refreshToken': refresh});
      } catch (_) {}
    }
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(null);
  }
}

final authProvider = AsyncNotifierProvider<AuthController, Me?>(AuthController.new);

/// Raccourci : utilisateur connecté (ou null).
final meProvider = Provider<Me?>((ref) => ref.watch(authProvider).value);
