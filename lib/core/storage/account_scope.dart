import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_controller.dart';
import 'local_store.dart';

/// Données gardées sur le téléphone **par compte** : téléchargements, historique d'écoute
/// (« Récents ») et positions de reprise, envois en attente vers le serveur. Deux comptes
/// connectés tour à tour sur le même téléphone ne voient jamais les données l'un de l'autre.
///
/// Chaque donnée est rangée sous `<clé>.<identifiant du compte>` ; sans compte, sous
/// `<clé>.guest` (l'historique d'une écoute sans compte reste à part).
abstract final class AccountData {
  static const downloads = 'eclesify.downloads';
  static const playbackHistory = 'eclesify.playbackHistory';
  static const playbackSync = 'eclesify.playbackSync';

  /// Messages pour lesquels la relance « Ce message vous a parlé ? » a déjà été affichée (une seule fois).
  static const testimonyPrompted = 'eclesify.testimonyPrompted';

  /// Dernières commandes de la boutique (code de retrait et QR lisibles hors connexion).
  static const shopOrders = 'eclesify.shopOrders';

  /// Anciennes clés de l'historique (avant `eclesify.playbackHistory`).
  static const oldHistory = 'eclesify.history';
  static const oldPositions = 'eclesify.positions';

  /// Clés globales d'avant la séparation par compte.
  static const legacyKeys = [downloads, playbackHistory, playbackSync, oldHistory, oldPositions];

  /// Suffixe des données d'une écoute sans compte.
  static const guest = 'guest';

  /// Dernier compte connecté sur ce téléphone (pour retrouver ses données hors connexion).
  static const ownerKey = 'eclesify.session.owner';

  static String key(String base, String? userId) => '$base.${userId ?? guest}';
}

/// Attribue les données globales d'avant la mise à jour au compte [userId] (le premier qui
/// se connecte) : elles sont recopiées sous ses clés, puis les clés globales sont supprimées.
/// Sans effet s'il n'y a plus rien à reprendre. Renvoie true si quelque chose a été repris.
bool claimLegacyAccountData(SharedPreferences prefs, String userId) {
  var claimed = false;
  for (final base in AccountData.legacyKeys) {
    if (!prefs.containsKey(base)) continue;
    final value = prefs.getString(base);
    final target = AccountData.key(base, userId);
    if (value != null && !prefs.containsKey(target)) prefs.setString(target, value);
    prefs.remove(base);
    claimed = true;
  }
  return claimed;
}

/// Efface les données d'un compte gardées dans les préférences (suppression du compte).
/// Les fichiers téléchargés sont effacés à part (downloads.dart : deleteAccountDownloads).
Future<void> forgetAccountData(SharedPreferences prefs, String userId) async {
  for (final base in AccountData.legacyKeys) {
    await prefs.remove(AccountData.key(base, userId));
  }
  await prefs.remove(AccountData.key(AccountData.testimonyPrompted, userId));
  await prefs.remove(AccountData.key(AccountData.shopOrders, userId));
  if (prefs.getString(AccountData.ownerKey) == userId) await prefs.remove(AccountData.ownerKey);
}

/// Compte dont la session est ouverte sur ce téléphone, même si son profil n'a pas encore pu
/// être chargé (démarrage hors connexion) : oublié à la déconnexion, à l'expiration de la
/// session et à la suppression du compte.
class SessionOwnerNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(prefsProvider).getString(AccountData.ownerKey);

  void forget() {
    ref.read(prefsProvider).remove(AccountData.ownerKey);
    state = null;
  }
}

final sessionOwnerProvider = NotifierProvider<SessionOwnerNotifier, String?>(SessionOwnerNotifier.new);

/// Identifiant du compte dont les données locales sont affichées (null : sans compte).
/// Les fournisseurs de données par compte le surveillent (`ref.watch`) : ils se reconstruisent
/// à chaque changement de compte. À la première connexion après la mise à jour, les données
/// globales d'avant sont attribuées à ce compte.
final accountScopeProvider = Provider<String?>((ref) {
  final prefs = ref.read(prefsProvider);
  final me = ref.watch(meProvider);
  if (me != null && prefs.getString(AccountData.ownerKey) != me.id) prefs.setString(AccountData.ownerKey, me.id);
  final id = me?.id ?? ref.watch(sessionOwnerProvider);
  if (id != null) claimLegacyAccountData(prefs, id);
  return id;
});
