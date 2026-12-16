import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_store.dart';
import 'push_service.dart';

/// Délai minimal entre deux rappels « Activez les notifications » sur l'accueil.
const pushReminderInterval = Duration(days: 3);

/// Date (millisecondes) du dernier rappel affiché.
const pushReminderKey = 'eclesify.pushReminderAt';

/// Faut-il montrer le rappel ? Seulement si les notifications ne sont pas autorisées
/// ([granted] == false), et au plus tôt [pushReminderInterval] après le précédent ([lastMs]).
bool shouldShowPushReminder({
  required DateTime now,
  required int? lastMs,
  required bool? granted,
}) {
  if (granted != false) return false;
  if (lastMs == null) return true;
  return now.difference(DateTime.fromMillisecondsSinceEpoch(lastMs)) >=
      pushReminderInterval;
}

/// Rappel de l'accueil : décidé une fois par lancement (dès que l'état de l'autorisation est connu),
/// la date est notée à l'affichage : l'ignorer, ou toucher « Plus tard », le fait revenir 3 jours après.
/// Il disparaît pour de bon dès que les notifications sont autorisées.
class PushReminderNotifier extends Notifier<bool> {
  bool _decided = false;

  @override
  bool build() {
    ref.listen(pushPermissionProvider, (_, granted) => _decide(granted));
    Future.microtask(() {
      if (ref.mounted) _decide(ref.read(pushPermissionProvider));
    });
    return false;
  }

  void _decide(bool? granted) {
    if (granted == true) {
      state = false;
      return;
    }
    if (granted == null || _decided) return;
    _decided = true;
    // Réglage « Notifications » coupé à la main dans l'app : pas de rappel
    if (!(ref.read(settingsProvider)['notifications'] ?? true)) return;
    final prefs = ref.read(prefsProvider);
    final now = DateTime.now();
    if (shouldShowPushReminder(
      now: now,
      lastMs: prefs.getInt(pushReminderKey),
      granted: granted,
    )) {
      prefs.setInt(pushReminderKey, now.millisecondsSinceEpoch);
      state = true;
    }
  }

  /// « Plus tard » : masque le rappel (il reviendra dans 3 jours).
  void later() => state = false;

  /// « Activer » : demande l'autorisation (ou ouvre les réglages du téléphone) ; masque le rappel.
  Future<void> enable() async {
    state = false;
    await ref.read(pushProvider).enableFromSettings();
  }
}

final pushReminderProvider = NotifierProvider<PushReminderNotifier, bool>(
  PushReminderNotifier.new,
);
