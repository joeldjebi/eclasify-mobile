import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/counts.dart';
import '../../core/api/engagement.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/player/downloads.dart';
import '../../core/player/playback_options.dart' show shareLinkFor;
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/haptics.dart';
import '../../ui/widgets.dart';
import 'sheets.dart';

// Actions communes sur une prédication : lire, aimer, partager, télécharger, voir le pasteur ou
// l'église. Utilisées par les cartes (menu contextuel), les lignes (« … ») et les lecteurs.

/// Lance l'enseignement et ouvre le lecteur adapté (vidéo ou audio).
void playAndOpen(BuildContext context, WidgetRef ref, Teaching t) => context.openTeaching(ref, t);

/// « J'aime » (connexion requise) avec retour haptique.
Future<void> toggleLike(BuildContext context, WidgetRef ref, Teaching t) async {
  final liked = ref.read(likesProvider.notifier).isLiked(t);
  if (!liked && !await requireLogin(context, ref, reason: 'aimer ce message')) return;
  Haptics.light();
  await ref.read(likesProvider.notifier).toggle(t);
}

/// Texte partagé : titre, pasteur, église, et le lien suivi de l'API (s'il existe).
String shareText(Teaching t, String? url) {
  final who = [t.preacher.fullName, t.org.shortName].where((s) => s.isNotEmpty).join(' · ');
  return [
    '« ${t.title} »',
    who,
    url == null ? 'À écouter sur Eclesify.' : 'À écouter sur Eclesify : $url',
  ].join('\n');
}

/// Feuille de partage : WhatsApp d'abord (usage dominant), puis copier le lien, puis le
/// partage du système. Le lien vient de l'API (partage suivi : il compte s'il est ouvert).
Future<void> shareTeaching(BuildContext context, WidgetRef ref, Teaching t) async {
  Haptics.selection();
  final channel = await showCupertinoModalPopup<ShareChannel>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: const Text('Partager ce message'),
      message: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      actions: [
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.whatsapp),
          child: const Text('WhatsApp'),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.copy),
          child: const Text('Copier le lien'),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.other),
          child: const Text('Autres applications…'),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(sheet),
        child: const Text('Annuler'),
      ),
    ),
  );
  if (channel == null) return;
  ShareLink? link;
  try {
    link = await ref.read(engagementProvider).createShare(t.id, channel, deviceId: ref.read(deviceIdProvider));
    if (link != null) ref.read(countOverridesProvider.notifier).shared(t);
  } catch (_) {
    // Sans réseau : le texte part sans lien suivi
  }
  // Sans lien suivi (API plus ancienne, hors ligne) : lien profond de l'app
  final text = shareText(t, link?.url ?? shareLinkFor(t.id));
  switch (channel) {
    case ShareChannel.whatsapp:
      final uri = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
      final ok = await canLaunchUrl(uri) && await launchUrl(uri);
      if (!ok) await SharePlus.instance.share(ShareParams(text: text));
    case ShareChannel.copy:
      await Clipboard.setData(ClipboardData(text: link?.url ?? text));
      if (context.mounted) showToast(context, link == null ? 'Texte copié.' : 'Lien copié.', kind: BannerKind.success);
    case ShareChannel.facebook:
    case ShareChannel.other:
      await SharePlus.instance.share(ShareParams(text: text, subject: t.title));
  }
}

/// Téléchargement : taille affichée avant (« 18 Mo »), réglage « Wi-Fi uniquement » respecté.
Future<void> downloadTeaching(BuildContext context, WidgetRef ref, Teaching t) async {
  final downloads = ref.read(downloadsProvider.notifier);
  if (ref.read(downloadsProvider).containsKey(t.id)) {
    showToast(context, 'Déjà disponible hors ligne.');
    return;
  }
  if (!await requireLogin(context, ref, reason: 'télécharger ce message')) return;
  if (ref.read(settingsProvider)['wifiOnly'] ?? true) {
    final net = await Connectivity().checkConnectivity();
    final onWifi = net.contains(ConnectivityResult.wifi) || net.contains(ConnectivityResult.ethernet);
    if (!onWifi) {
      if (context.mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (d) => CupertinoAlertDialog(
            title: const Text('Wi-Fi uniquement'),
            content: const Text(
                'Les téléchargements se font en Wi-Fi pour préserver vos données mobiles. Connectez-vous à un Wi-Fi, ou changez ce réglage dans Profil.'),
            actions: [CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d), child: const Text('OK'))],
          ),
        );
      }
      return;
    }
  }
  final size = await downloads.sizeOf(t);
  if (!context.mounted) return;
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (d) => CupertinoAlertDialog(
      title: Text(size == null ? 'Télécharger ce message ?' : 'Télécharger (${formatBytes(size)}) ?'),
      content: Text('« ${t.title} » sera disponible sans connexion.'),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, true), child: const Text('Télécharger')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  showToast(context, 'Téléchargement en cours…');
  try {
    await downloads.download(t);
    if (context.mounted) showToast(context, 'Disponible hors ligne.', kind: BannerKind.success);
  } catch (e) {
    debugPrint('[Téléchargement] $e');
    if (context.mounted) {
      showToast(context, FriendlyMessages.download, kind: BannerKind.notice, action: 'Réessayer', onAction: () => downloadTeaching(context, ref, t));
    }
  }
}

/// Feuille d'actions d'une prédication (bouton « … » d'une ligne, appui long).
Future<void> showTeachingActions(BuildContext context, WidgetRef ref, Teaching t) async {
  Haptics.medium();
  final liked = ref.read(likesProvider.notifier).isLiked(t);
  final action = await showCupertinoModalPopup<String>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      message: Text('${t.preacher.fullName} · ${t.org.shortName}'),
      actions: [
        for (final (key, label) in [
          ('play', 'Lire'),
          ('like', liked ? 'Je n’aime plus' : 'J’aime'),
          ('share', 'Partager'),
          ('download', 'Télécharger'),
          ('preacher', 'Voir le pasteur'),
          ('org', 'Voir l’église'),
        ])
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, key), child: Text(label)),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(sheet),
        child: const Text('Annuler'),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  await runTeachingAction(context, ref, t, action);
}

/// Exécute une action du menu (clé : play, like, share, download, preacher, org).
Future<void> runTeachingAction(BuildContext context, WidgetRef ref, Teaching t, String action) async {
  switch (action) {
    case 'play':
      playAndOpen(context, ref, t);
    case 'like':
      await toggleLike(context, ref, t);
    case 'share':
      await shareTeaching(context, ref, t);
    case 'download':
      await downloadTeaching(context, ref, t);
    case 'preacher':
      if (t.preacher.id.isNotEmpty) context.openPreacher(t.preacher.id);
    case 'org':
      if (t.org.slug.isNotEmpty) context.openOrg(t.org.slug);
  }
}

/// Menu contextuel iOS (appui long) d'une carte : aperçu agrandi + actions.
class TeachingContextMenu extends ConsumerWidget {
  const TeachingContextMenu({super.key, required this.teaching, required this.child});
  final Teaching teaching;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final liked = ref.watch(likesProvider.select((m) => m[t.id]?.liked ?? t.likedByMe));
    CupertinoContextMenuAction item(String key, String label, IconData icon, {bool primary = false}) =>
        CupertinoContextMenuAction(
          isDefaultAction: primary,
          trailingIcon: icon,
          onPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            runTeachingAction(context, ref, t, key);
          },
          child: Text(label),
        );
    return CupertinoContextMenu.builder(
      enableHapticFeedback: true,
      actions: [
        item('play', 'Lire', CupertinoIcons.play_fill, primary: true),
        item('like', liked ? 'Je n’aime plus' : 'J’aime', liked ? CupertinoIcons.heart_slash : CupertinoIcons.heart),
        item('share', 'Partager', CupertinoIcons.square_arrow_up),
        item('download', 'Télécharger', CupertinoIcons.arrow_down_circle),
        item('preacher', 'Voir le pasteur', CupertinoIcons.person_crop_circle),
        item('org', 'Voir l’église', CupertinoIcons.building_2_fill),
      ],
      builder: (context, animation) => child,
    );
  }
}
