import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../../ui/code_fields.dart' show phoneDigits;
import '../config.dart' show sendAcceptTerms;
import '../i18n/i18n.dart';
import '../player/downloads.dart';
import '../push/push_service.dart';
import '../player/player_controller.dart';
import '../player/video_controller.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';
import 'account_models.dart';

/// Session du fidèle : null = écoute sans compte.
class AuthController extends AsyncNotifier<Me?> {
  ApiClient get _api => ref.read(apiProvider);

  @override
  Future<Me?> build() async {
    _api.onSessionExpired = () {
      // Session perdue : lecture arrêtée (position gardée dans l'historique du compte), données du compte masquées
      _endPlayback();
      _forgetOwner();
      state = const AsyncData(null);
    };
    if (await ref.read(tokenStoreProvider).access == null) {
      _forgetOwner();
      return null;
    }
    try {
      return await _fetchMe();
    } on ApiException catch (e) {
      // Hors connexion, la session reste ouverte : les téléchargements du compte restent visibles
      if (e.status == 401 || e.status == 403) _forgetOwner();
      return null;
    }
  }

  void _forgetOwner() => ref.read(sessionOwnerProvider.notifier).forget();

  /// Arrête toute lecture (audio, vidéo) avant de changer de compte : la position est
  /// enregistrée dans l'historique du compte qui s'en va, pas dans celui du suivant.
  /// Les lecteurs vident leur état tout de suite ; l'arrêt natif est attendu, borné dans le temps.
  Future<void> _endPlayback() async {
    final stops = <Future<void>>[
      if (ref.exists(videoProvider)) ref.read(videoProvider.notifier).close(),
      if (ref.exists(playerProvider)) ref.read(playerProvider.notifier).stop(),
    ];
    await Future.wait(stops.map((f) => f.timeout(const Duration(seconds: 4)).catchError((Object _) {})));
  }

  /// Compte du fidèle ; sa langue (si elle est choisie) devient celle de l'app.
  Future<Me> _fetchMe() async {
    final me = Me.fromJson(await _api.get<Map<String, dynamic>>('/auth/me'));
    ref.read(languagePrefProvider.notifier).adoptAccount(me.locale);
    return me;
  }

  /// Enregistre la langue du compte (null = automatique) : `PATCH /auth/me { locale }`.
  Future<void> setLocale(String? locale) async {
    final data = await _api.patch<Map<String, dynamic>>('/auth/me', {'locale': locale});
    state = AsyncData(Me.fromJson(data));
  }

  /// Étape 1 : envoie le code ; renvoie le numéro (format international) et le délai avant renvoi.
  Future<CodeSent> requestCode(String country, String phone) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/otp/request', {'country': country, 'phone': phoneDigits(phone)});
    return CodeSent.fromJson(res);
  }

  /// Étape 2 : vérifie le code et ouvre la session. Renvoie true si une suppression
  /// programmée du compte vient d'être annulée par cette connexion.
  Future<bool> verifyCode(String country, String phone, String code) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/otp/verify',
      {'country': country, 'phone': phoneDigits(phone), 'code': code, if (sendAcceptTerms) 'acceptTerms': true},
    );
    return _openSession(res);
  }

  Future<bool> _openSession(Map<String, dynamic> res) async {
    // Nouveau compte : les pages gardées de l'ancien partent
    await _api.offlineCache.clear();
    await ref.read(tokenStoreProvider).save(res['accessToken'] as String, res['refreshToken'] as String);
    state = AsyncData(await _fetchMe());
    return res['deletionCancelled'] == true;
  }

  // ── Suppression du compte ──

  /// Vérifie que le compte peut être supprimé et envoie un code par SMS (ou demande le mot de passe).
  /// 409 (ApiException.code « SOLE_ORG_ADMIN ») : seul administrateur d'un ministère.
  Future<DeletionChallenge> requestDeletion() async =>
      DeletionChallenge.fromJson(await _api.post<Map<String, dynamic>>('/auth/me/deletion/request'));

  /// Confirme la suppression (programmée, ou immédiate) ; la session de ce téléphone est fermée.
  Future<DeletionResult> confirmDeletion({String? code, String? password, DeletionReason? reason, bool immediate = false}) async {
    final res = await _api.delete<Map<String, dynamic>>('/auth/me', {
      'code': ?code,
      'password': ?password,
      'reason': ?reason?.code,
      'immediate': immediate,
    });
    // Toutes les sessions sont fermées côté serveur : on oublie les jetons de ce téléphone,
    // et les données du compte gardées sur le téléphone (fichiers téléchargés, historique)
    final userId = state.value?.id ?? ref.read(sessionOwnerProvider);
    await _endPlayback();
    await ref.read(tokenStoreProvider).clear();
    if (userId != null) {
      await deleteAccountDownloads(ref, userId);
      await forgetAccountData(ref.read(prefsProvider), userId);
    }
    _forgetOwner();
    state = const AsyncData(null);
    return DeletionResult.fromJson(res);
  }

  // ── Récupération du compte (numéro perdu) ──

  /// Envoie un code à l'e-mail de secours (réponse identique si l'adresse est inconnue).
  /// Renvoie le délai avant de pouvoir redemander un code, en secondes.
  Future<int> requestRecovery(String email) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/recovery/request', {'email': email});
    return (res['retryAfterSec'] as num?)?.toInt() ?? 60;
  }

  /// Vérifie le code reçu par e-mail (lève ApiException s'il est faux ou expiré).
  Future<void> checkRecovery(String email, String code) =>
      _api.post<dynamic>('/auth/recovery/check', {'email': email, 'code': code});

  /// Remplace le numéro et ouvre la session. Renvoie true si une suppression programmée est annulée.
  Future<bool> completeRecovery(
      {required String email, required String code, required String country, required String phone, required String phoneCode}) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/recovery/verify', {
      'email': email,
      'code': code,
      'country': country,
      'newPhone': phoneDigits(phone),
      'phoneCode': phoneCode,
    });
    return _openSession(res);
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

  Future<CodeSent> requestPhoneChange(String country, String phone) async {
    final res = await _api.post<Map<String, dynamic>>('/auth/me/phone/request', {'country': country, 'phone': phoneDigits(phone)});
    return CodeSent.fromJson(res);
  }

  Future<void> confirmPhoneChange(String country, String phone, String code) async {
    await _api.post<dynamic>('/auth/me/phone/verify', {'country': country, 'phone': phoneDigits(phone), 'code': code});
    state = AsyncData(await _fetchMe());
  }

  /// Déconnexion : la lecture s'arrête ; les téléchargements disparaissent de la liste mais
  /// restent sur le téléphone (ils réapparaissent si le même compte se reconnecte).
  Future<void> logout() async {
    await _endPlayback();
    // Ce téléphone ne reçoit plus les notifications du compte (avant d'effacer la session)
    try {
      await ref.read(pushProvider).unregister().timeout(const Duration(seconds: 4));
    } catch (_) {}
    final refresh = await ref.read(tokenStoreProvider).refresh;
    if (refresh != null) {
      try {
        await _api.post<dynamic>('/auth/logout', {'refreshToken': refresh});
      } catch (_) {}
    }
    await ref.read(tokenStoreProvider).clear();
    await _api.offlineCache.clear();
    _forgetOwner();
    state = const AsyncData(null);
  }
}

final authProvider = AsyncNotifierProvider<AuthController, Me?>(AuthController.new);

/// Raccourci : utilisateur connecté (ou null).
final meProvider = Provider<Me?>((ref) => ref.watch(authProvider).value);
