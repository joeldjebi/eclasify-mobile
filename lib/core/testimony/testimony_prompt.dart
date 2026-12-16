import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/impact.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../player/playback_sync.dart';
import '../storage/account_scope.dart';
import '../storage/local_store.dart';

/// Relance « Ce message vous a parlé ? 🙏 » : une seule fois par message et par fidèle.
///
/// Dès que le lecteur a mesuré 80 % d'écoute réelle et que le fidèle est connecté, on envoie la
/// progression, puis on interroge `GET /teachings/:id/testimony-eligibility`. Si le droit est
/// acquis et qu'il n'a pas encore de témoignage, la carte s'affiche (lecteur plein écran et
/// bannière au-dessus du mini-lecteur) et le couple (compte, message) est mémorisé sur le
/// téléphone : aucune autre relance, même après fermeture ou rechargement.
class TestimonyPromptNotifier extends Notifier<Teaching?> {
  /// Essais de vérification par message (le serveur peut avoir un peu de retard sur le lecteur).
  static const maxChecks = 3;

  /// Délai avant un nouvel essai quand le serveur n'est pas encore à 80 %.
  static const retryDelay = Duration(seconds: 20);

  final _checks = <String, int>{};
  final _retryAt = <String, DateTime>{};
  bool _busy = false;

  @override
  Teaching? build() {
    ref.watch(meProvider.select((m) => m?.id)); // autre compte : on repart de zéro
    _checks.clear();
    _retryAt.clear();
    return null;
  }

  String? get _userId => ref.read(meProvider)?.id;

  String _key(String? userId) => AccountData.key(AccountData.testimonyPrompted, userId);

  Set<String> _prompted(String userId) {
    final raw = ref.read(prefsProvider).getString(_key(userId));
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet();
    } catch (_) {
      return {};
    }
  }

  /// La relance a-t-elle déjà été montrée (ou rendue inutile) pour ce message ?
  bool wasPrompted(String teachingId) {
    final u = _userId;
    return u != null && _prompted(u).contains(teachingId);
  }

  void _remember(String userId, String teachingId) {
    final all = _prompted(userId)..add(teachingId);
    ref.read(prefsProvider).setString(_key(userId), jsonEncode(all.toList()));
  }

  /// Le lecteur vient de mesurer au moins 80 % d'écoute réelle de [t].
  Future<void> reached(Teaching t) async {
    final userId = _userId;
    if (userId == null || _busy || state?.id == t.id || _prompted(userId).contains(t.id)) return;
    if ((_checks[t.id] ?? 0) >= maxChecks) return;
    final retry = _retryAt[t.id];
    if (retry != null && retry.isAfter(DateTime.now())) return;
    _busy = true;
    final attempt = (_checks[t.id] ?? 0) + 1;
    _checks[t.id] = attempt;
    try {
      // La progression part d'abord : le serveur doit connaître l'écoute avant de juger
      await ref.read(playbackSyncProvider).flush();
      final e = await ref.read(impactRepositoryProvider).eligibility(t.id);
      if (_userId != userId) return;
      if (e.hasTestimony) {
        _remember(userId, t.id);
      } else if (e.eligible) {
        _remember(userId, t.id);
        state = t;
      } else if (e.reason == 'NOT_ENOUGH_LISTENED' && attempt < maxChecks) {
        _retryAt[t.id] = DateTime.now().add(retryDelay);
      } else {
        _remember(userId, t.id);
      }
    } catch (err) {
      // API injoignable : on réessaiera au prochain enregistrement de la position
      debugPrint('Éligibilité indisponible : $err');
    } finally {
      _busy = false;
    }
  }

  /// « Plus tard » / un choix a été fait : la carte se ferme (elle ne reviendra pas).
  void dismiss() => state = null;
}

final testimonyPromptProvider = NotifierProvider<TestimonyPromptNotifier, Teaching?>(TestimonyPromptNotifier.new);
