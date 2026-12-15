import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../lives/live_alerts.dart';
import '../storage/local_store.dart';
import 'prayer_state.dart';

// Temps réel et notifications des demandes de prière (événements de eclasify-back/docs/prayer-api.md).
//
//  • `prayer.request.prayed` : l'église a prié pour une de mes demandes. Notification LOCALE
//    neutre « <Église> a prié pour vous 🙏 » qui ouvre la demande. Aucun contenu de prière :
//    l'événement n'en porte pas, et l'app n'en met jamais dans une notification.
//  • `prayer.wall.prayed` : quelqu'un prie pour ma publication ; le compteur affiché est mis à jour.
// Le réglage « Notifications » du Profil s'applique aussi. Les événements sont éphémères : hors
// ligne, « Mes demandes » est relue au retour (reconnexion).

/// Événements de l'API écoutés pour les demandes de prière.
const prayerEvents = ['prayer.request.prayed', 'prayer.wall.prayed'];

/// Lien de la demande ouverte par une notification touchée.
String prayerPayload(String requestId) => '/prayers/$requestId';

/// Identifiant stable de la notification d'une demande (une seule à la fois par demande).
int prayerNotificationId(String requestId) => notificationIdFor('prayer.request.prayed:$requestId');

final _safeId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Présentation dans l'app (bannière « Voir ») d'une prière de l'église, branchée dans main.dart.
final prayerInAppNoticeProvider = Provider<void Function(String title, String location)>((_) => (_, _) {});

class PrayerAlerts {
  PrayerAlerts(this.ref);
  final Ref ref;

  bool get enabled => ref.read(settingsProvider)['notifications'] ?? true;

  void onEvent(String event, Object? data) {
    final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
    switch (event) {
      case 'prayer.request.prayed':
        onRequestPrayed(map);
      case 'prayer.wall.prayed':
        final id = map['postId'];
        final count = map['prayCount'];
        if (id is! String || count is! num) return;
        if (ref.exists(prayerWallProvider)) ref.read(prayerWallProvider.notifier).applyCount(id, count.toInt());
        if (ref.exists(myPrayersProvider)) ref.read(myPrayersProvider.notifier).wallCount(id, count.toInt());
    }
  }

  /// Reconnexion du temps réel : rattrape ce qui a été manqué (compteurs, « prayedCount »).
  void onReconnect() {
    if (ref.exists(myPrayersProvider)) ref.read(myPrayersProvider.notifier).refresh();
  }

  Future<void> onRequestPrayed(Map<String, dynamic> data) async {
    final id = data['requestId'];
    if (id is! String || !_safeId.hasMatch(id)) return;
    // « Mes demandes » à jour (compteur, dernière prière)
    if (ref.exists(myPrayersProvider)) ref.read(myPrayersProvider.notifier).refresh();
    if (!enabled) return;
    final church = (data['organizationName'] as String?)?.trim() ?? '';
    final l10n = AppLanguage.l10n;
    final title = church.isEmpty ? l10n.prayerNotificationTitleNoName : l10n.prayerNotificationTitle(church);
    final location = prayerPayload(id);
    if (ref.read(appInForegroundProvider)()) {
      ref.read(prayerInAppNoticeProvider)(title, location);
      return;
    }
    try {
      await ref.read(liveNotificationsBackendProvider).show(
            id: prayerNotificationId(id),
            title: title,
            body: l10n.prayerNotificationBody,
            payload: location,
            prayer: true,
          );
    } catch (_) {
      // Notifications indisponibles : l'app fonctionne sans
    }
  }
}

final prayerAlertsProvider = Provider<PrayerAlerts>((ref) => PrayerAlerts(ref));
