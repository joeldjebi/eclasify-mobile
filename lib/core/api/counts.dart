import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';

/// Compteurs « partages » et « téléchargements » mis à jour sur le téléphone juste après le
/// geste (sans attendre de recharger le message). On garde un total absolu et on affiche le
/// plus grand des deux (serveur, téléphone) : un message rechargé qui inclut déjà le partage
/// n'est pas compté deux fois.
class CountOverridesNotifier extends Notifier<Map<String, ({int? shares, int? downloads})>> {
  @override
  Map<String, ({int? shares, int? downloads})> build() => const {};

  /// Un lien de partage vient d'être créé pour [t].
  void shared(Teaching t) {
    final cur = state[t.id];
    final base = _max(cur?.shares, t.shareCount) ?? 0;
    state = {...state, t.id: (shares: base + 1, downloads: cur?.downloads)};
  }

  /// Total renvoyé par le serveur après un téléchargement.
  void downloaded(String id, int total) {
    final cur = state[id];
    state = {...state, id: (shares: cur?.shares, downloads: total)};
  }

  static int? _max(int? a, int? b) => a == null ? b : (b == null ? a : (a > b ? a : b));
}

final countOverridesProvider =
    NotifierProvider<CountOverridesNotifier, Map<String, ({int? shares, int? downloads})>>(CountOverridesNotifier.new);

/// Partages affichés pour [t] (serveur ou téléphone, le plus grand) ; reconstruit le widget
/// appelant quand le compteur du téléphone change.
int watchShareCount(WidgetRef ref, Teaching t) =>
    CountOverridesNotifier._max(ref.watch(countOverridesProvider.select((m) => m[t.id]?.shares)), t.shareCount) ?? 0;

/// Téléchargements affichés pour [t] (serveur ou téléphone, le plus grand).
int watchDownloadCount(WidgetRef ref, Teaching t) =>
    CountOverridesNotifier._max(ref.watch(countOverridesProvider.select((m) => m[t.id]?.downloads)), t.downloadCount) ?? 0;
