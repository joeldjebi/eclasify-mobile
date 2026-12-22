import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';

/// L'app est-elle en ligne ? Faux dès que le téléphone n'a plus de réseau, ou qu'une requête
/// reste sans réponse du serveur ; vrai à nouveau dès que le réseau revient ou qu'une requête passe.
class ConnectionNotifier extends Notifier<bool> {
  bool _device = true;

  @override
  bool build() {
    final api = ref.watch(apiProvider);
    void sync() {
      if (ref.mounted) state = _device && api.reachable.value;
    }

    api.reachable.addListener(sync);
    StreamSubscription<List<ConnectivityResult>>? sub;
    var disposed = false;
    void onDevice(List<ConnectivityResult> r) {
      final had = _device;
      _device = r.isEmpty || !r.every((e) => e == ConnectivityResult.none);
      // Réseau revenu : on fait de nouveau confiance au serveur (la prochaine requête le dira)
      if (_device && !had) api.reachable.value = true;
      sync();
    }

    // Le module natif est d'abord interrogé : absent (tests), on ne s'abonne pas au flux
    () async {
      try {
        final first = await Connectivity().checkConnectivity();
        if (disposed) return;
        onDevice(first);
        sub = Connectivity().onConnectivityChanged.listen(onDevice, onError: (Object _) {});
      } catch (_) {
        // Pas de module : seule la réponse du serveur compte
      }
    }();
    ref.onDispose(() {
      disposed = true;
      api.reachable.removeListener(sync);
      sub?.cancel();
    });
    return api.reachable.value;
  }
}

final connectionProvider = NotifierProvider<ConnectionNotifier, bool>(ConnectionNotifier.new);
