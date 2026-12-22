import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType, Theme;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/counts.dart';
import '../../core/api/engagement.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/downloads.dart';
import '../../core/player/playback_options.dart' show shareLinkFor;
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/haptics.dart';
import '../../ui/widgets.dart';
import 'sheets.dart';
import '../servants/servant_widgets.dart' show reportServantTeaching;

// Actions communes sur une prédication : lire, aimer, partager, télécharger, voir le pasteur ou
// l'église. Utilisées par les cartes (menu contextuel), les lignes (« … ») et les lecteurs.

/// Lance l'enseignement et ouvre le lecteur adapté (vidéo ou audio).
void playAndOpen(BuildContext context, WidgetRef ref, Teaching t) => context.openTeaching(ref, t);

/// « J'aime » (connexion requise) avec retour haptique.
Future<void> toggleLike(BuildContext context, WidgetRef ref, Teaching t) async {
  final liked = ref.read(likesProvider.notifier).isLiked(t);
  if (!liked && !await requireLogin(context, ref, reason: context.l10n.teachingLikeReason)) return;
  Haptics.light();
  await ref.read(likesProvider.notifier).toggle(t);
}

/// Texte partagé : titre, pasteur, église, et le lien suivi de l'API (s'il existe).
String shareText(Teaching t, String? url) {
  final l10n = AppLanguage.l10n;
  final who = [t.preacher.fullName, t.org.shortName].where((s) => s.isNotEmpty).join(' · ');
  return [
    l10n.teachingQuotedTitle(t.title),
    who,
    url == null ? l10n.teachingShareListen : l10n.teachingShareListenUrl(url),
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
      title: Text(context.l10n.teachingShareTitle),
      message: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      actions: [
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.whatsapp),
          child: const Text('WhatsApp'),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.copy),
          child: Text(context.l10n.teachingCopyLink),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet, ShareChannel.other),
          child: Text(context.l10n.teachingOtherApps),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(sheet),
        child: Text(context.l10n.commonCancel),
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
      if (context.mounted) showToast(context, link == null ? context.l10n.teachingTextCopied : context.l10n.teachingLinkCopied, kind: BannerKind.success);
    case ShareChannel.facebook:
    case ShareChannel.other:
      await SharePlus.instance.share(ShareParams(text: text, subject: t.title));
  }
}

/// Partage d'une série ou d'un podcast : même feuille que pour un message (WhatsApp, copier le
/// lien, autres applications) ; le lien suivi vient de l'API, sinon le lien profond de la série.
Future<void> shareSeries(BuildContext context, WidgetRef ref, SeriesDetail s) async {
  Haptics.selection();
  final channel = await showCupertinoModalPopup<ShareChannel>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(context.l10n.commonShare),
      message: Text(s.series.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      actions: [
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, ShareChannel.whatsapp), child: const Text('WhatsApp')),
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, ShareChannel.copy), child: Text(context.l10n.teachingCopyLink)),
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, ShareChannel.other), child: Text(context.l10n.teachingOtherApps)),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(sheet),
        child: Text(context.l10n.commonCancel),
      ),
    ),
  );
  if (channel == null) return;
  ShareLink? link;
  try {
    link = await ref.read(engagementProvider).createSeriesShare(s.series.id, channel, deviceId: ref.read(deviceIdProvider));
  } catch (_) {
    // Sans réseau : le texte part avec le lien profond
  }
  final url = link?.url ?? 'eclesify://app/series/${s.series.id}';
  final l10n = AppLanguage.l10n;
  final text = [l10n.teachingQuotedTitle(s.series.title), s.org.shortName, l10n.seriesShareUrl(url)].where((e) => e.isNotEmpty).join('\n');
  switch (channel) {
    case ShareChannel.whatsapp:
      final uri = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
      final ok = await canLaunchUrl(uri) && await launchUrl(uri);
      if (!ok) await SharePlus.instance.share(ShareParams(text: text));
    case ShareChannel.copy:
      await Clipboard.setData(ClipboardData(text: link?.url ?? text));
      if (context.mounted) showToast(context, link == null ? context.l10n.teachingTextCopied : context.l10n.teachingLinkCopied, kind: BannerKind.success);
    case ShareChannel.facebook:
    case ShareChannel.other:
      await SharePlus.instance.share(ShareParams(text: text, subject: s.series.title));
  }
}

/// Téléchargement : taille affichée avant (« 18 Mo »), réglage « Wi-Fi uniquement » respecté.
Future<void> downloadTeaching(BuildContext context, WidgetRef ref, Teaching t) async {
  final downloads = ref.read(downloadsProvider.notifier);
  if (ref.read(downloadsProvider).containsKey(t.id)) {
    showToast(context, context.l10n.teachingAlreadyOffline);
    return;
  }
  if (!await requireLogin(context, ref, reason: context.l10n.teachingDownloadReason)) return;
  if (ref.read(settingsProvider)['wifiOnly'] ?? true) {
    final net = await Connectivity().checkConnectivity();
    final onWifi = net.contains(ConnectivityResult.wifi) || net.contains(ConnectivityResult.ethernet);
    if (!onWifi) {
      if (context.mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (d) => CupertinoAlertDialog(
            title: Text(context.l10n.teachingWifiOnlyTitle),
            content: Text(context.l10n.teachingWifiOnlyBody),
            actions: [CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d), child: Text(context.l10n.commonOk))],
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
      title: Text(size == null ? context.l10n.teachingDownloadConfirm : context.l10n.teachingDownloadConfirmSize(formatBytes(size))),
      content: Text(context.l10n.teachingDownloadConfirmBody(t.title)),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(context.l10n.commonCancel)),
        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, true), child: Text(context.l10n.teachingDownload)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  showToast(context, context.l10n.teachingDownloading);
  try {
    await downloads.download(t);
    if (context.mounted) showToast(context, context.l10n.teachingAvailableOffline, kind: BannerKind.success);
  } catch (e) {
    debugPrint('[Téléchargement] $e');
    if (context.mounted) {
      showToast(context, FriendlyMessages.download, kind: BannerKind.notice, action: context.l10n.commonRetry, onAction: () => downloadTeaching(context, ref, t));
    }
  }
}

/// Entrées « auteur » du menu : page du serviteur et signalement pour un message de serviteur,
/// pasteur et église sinon (une chaîne de serviteur n'est pas une église).
List<(String, String)> _ownerEntries(BuildContext context, Teaching t) => t.servant != null
    ? [('servant', context.l10n.teachingViewServant(t.servant!.displayName)), ('report', context.l10n.servantReportTeaching)]
    : [('preacher', context.l10n.teachingViewPastor), ('org', context.l10n.teachingViewChurch)];

/// Feuille d'actions d'une prédication (bouton « … » d'une ligne, appui long).
Future<void> showTeachingActions(BuildContext context, WidgetRef ref, Teaching t) async {
  Haptics.medium();
  final liked = ref.read(likesProvider.notifier).isLiked(t);
  final action = await showCupertinoModalPopup<String>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      message: Text(t.servant != null ? t.servant!.displayName : '${t.preacher.fullName} · ${t.org.shortName}'),
      actions: [
        for (final (key, label) in [
          ('play', context.l10n.teachingPlay),
          ('like', liked ? context.l10n.teachingUnlike : context.l10n.teachingLike),
          ('share', context.l10n.commonShare),
          // Vidéo YouTube : pas de hors ligne
          if (!t.isYoutube) ('download', context.l10n.teachingDownload),
          ..._ownerEntries(context, t),
        ])
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet, key), child: Text(label)),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(sheet),
        child: Text(context.l10n.commonCancel),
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
    case 'servant':
      if (t.servant != null) context.openServant(t.servant!.pageKey);
    case 'report':
      await reportServantTeaching(context, ref, t);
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
        item('play', context.l10n.teachingPlay, CupertinoIcons.play_fill, primary: true),
        item('like', liked ? context.l10n.teachingUnlike : context.l10n.teachingLike, liked ? CupertinoIcons.heart_slash : CupertinoIcons.heart),
        item('share', context.l10n.commonShare, CupertinoIcons.square_arrow_up),
        item('download', context.l10n.teachingDownload, CupertinoIcons.arrow_down_circle),
        if (t.servant != null) ...[
          item('servant', context.l10n.teachingViewServant(t.servant!.displayName), CupertinoIcons.person_crop_circle),
          item('report', context.l10n.servantReportTeaching, CupertinoIcons.flag),
        ] else ...[
          item('preacher', context.l10n.teachingViewPastor, CupertinoIcons.person_crop_circle),
          item('org', context.l10n.teachingViewChurch, CupertinoIcons.building_2_fill),
        ],
      ],
      // L'aperçu soulevé est dessiné au-dessus de la page, hors du Material de l'écran : sans ce
      // cadre, Flutter applique son style de secours (texte rouge souligné de jaune). FittedBox,
      // comme l'aperçu par défaut de Flutter : la carte se met à l'échelle au lieu de dépasser.
      builder: (context, animation) => Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!,
          child: FittedBox(fit: BoxFit.cover, child: child),
        ),
      ),
    );
  }
}
