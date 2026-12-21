import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

// Outils partagés par « Mon espace » et la page d'une série : ligne d'un message, état lisible,
// actions (modifier, publier, retirer, supprimer) et confirmation.

/// Confirmation d'une action destructive ; true si la personne confirme.
Future<bool> servantConfirm(BuildContext context, String title, String body, String okLabel) async {
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (d) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(context.l10n.commonCancel)),
        CupertinoDialogAction(key: const ValueKey('servant-confirm'), isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(okLabel)),
      ],
    ),
  );
  return ok == true;
}

/// Exécute une action sur mes contenus, recharge Mon espace (et les pages de séries), dit le résultat ou l'erreur.
Future<bool> servantRun(BuildContext context, WidgetRef ref, Future<void> Function() action, {String? done}) async {
  try {
    await action();
    if (!context.mounted) return true;
    refreshServantSpace(ref);
    if (done != null) showBanner(context, done, kind: BannerKind.success);
    return true;
  } catch (e) {
    if (context.mounted) showBanner(context, friendlyMessage(e));
    return false;
  }
}

/// Menu d'un de mes messages : modifier, publier (ou republier), retirer de la publication, supprimer un brouillon.
Future<void> showServantTeachingActions(BuildContext context, WidgetRef ref, ServantTeaching t, {required bool canWrite}) async {
  final l10n = context.l10n;
  final repo = ref.read(servantRepositoryProvider);
  final action = await showCupertinoModalPopup<String>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      message: Text(servantVisibilityLabel(l10n, t)),
      actions: [
        if (canWrite) CupertinoActionSheetAction(key: const ValueKey('act-edit'), onPressed: () => Navigator.pop(sheet, 'edit'), child: Text(l10n.servantActionEdit)),
        if (canWrite && t.canPublish) CupertinoActionSheetAction(key: const ValueKey('act-publish'), onPressed: () => Navigator.pop(sheet, 'publish'), child: Text(t.isArchived ? l10n.servantActionRepublish : l10n.servantActionPublish)),
        if (canWrite && t.canArchive) CupertinoActionSheetAction(key: const ValueKey('act-archive'), onPressed: () => Navigator.pop(sheet, 'archive'), child: Text(l10n.servantActionArchive)),
        if (canWrite && t.canDelete) CupertinoActionSheetAction(key: const ValueKey('act-delete'), isDestructiveAction: true, onPressed: () => Navigator.pop(sheet, 'delete'), child: Text(l10n.servantActionDelete)),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case 'edit':
      await context.push('/servant-publish?edit=${t.id}');
      refreshServantSpace(ref);
    case 'publish':
      await servantRun(context, ref, () => repo.publishTeaching(t.id), done: l10n.servantPublishedDone);
    case 'archive':
      await servantRun(context, ref, () => repo.archiveTeaching(t.id), done: l10n.servantArchivedDone);
    case 'delete':
      final ok = await servantConfirm(context, l10n.servantDeleteDraftTitle, l10n.servantDeleteDraftBody(t.title), l10n.servantActionDelete);
      if (ok && context.mounted) await servantRun(context, ref, () => repo.deleteTeaching(t.id), done: l10n.servantDeletedDone);
  }
}

/// Libellé lisible de l'état d'un message.
String servantVisibilityLabel(AppLocalizations l10n, ServantTeaching t) => switch (t.visibility) {
      ServantVisibility.visible => l10n.servantStateOnline,
      ServantVisibility.processing => l10n.servantStateProcessing,
      ServantVisibility.failed => l10n.servantStateFailed,
      ServantVisibility.draft => l10n.servantStateDraft,
      ServantVisibility.archived => l10n.servantStateArchived,
      ServantVisibility.hiddenByAdmin => l10n.servantStateHidden,
      ServantVisibility.suspended => l10n.servantStateSuspended,
    };

/// Ligne d'un de mes messages : pochette, titre, état lisible (et motif si masqué ou en échec).
class ServantTeachingRow extends StatelessWidget {
  const ServantTeachingRow({super.key, required this.teaching, required this.onTap, this.inSeries = false});
  final ServantTeaching teaching;
  final VoidCallback onTap;

  /// Dans la page d'une série : « Épisode N » à la place du nom de la série.
  final bool inSeries;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final t = teaching;
    final reason = t.visibility == ServantVisibility.hiddenByAdmin
        ? t.adminHiddenReason
        : (t.visibility == ServantVisibility.failed ? t.media?.error : null);
    final color = switch (t.visibility) {
      ServantVisibility.visible => AppColors.green,
      ServantVisibility.processing => c.accentText,
      ServantVisibility.failed || ServantVisibility.hiddenByAdmin || ServantVisibility.suspended => c.danger,
      _ => c.secondaryLabel,
    };
    final meta = [
      t.isVideo ? l10n.servantKindVideo : l10n.servantKindAudio,
      if ((t.media?.durationSec ?? 0) > 0) formatDuration(t.media!.durationSec),
      if (inSeries && t.episodeNumber != null) l10n.sbatchEpisodeN(t.episodeNumber!) else if (t.series != null) t.series!.title,
    ].join(' · ');
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(seed: t.id, imageUrl: t.coverUrl, size: 52, radius: 8, label: null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(height: 1.25)),
              const SizedBox(height: 2),
              Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.tertiaryLabel)),
              const SizedBox(height: 4),
              // État en pastille colorée : en ligne (vert), en traitement (bleu), échec ou masqué (rouge)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(color: color.withValues(alpha: 0.12), shape: const StadiumBorder()),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (t.visibility == ServantVisibility.processing)
                    CupertinoActivityIndicator(radius: 5, color: color)
                  else
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Flexible(child: Text(servantVisibilityLabel(l10n, t), key: ValueKey('servant-state-${t.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.copyWith(fontWeight: FontWeight.w600, color: color))),
                ]),
              ),
              if (reason != null) ...[
                const SizedBox(height: 2),
                Text(l10n.servantReason(reason), key: ValueKey('servant-state-reason-${t.id}'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.35)),
              ],
            ]),
          ),
          const SizedBox(width: 6),
          Icon(CupertinoIcons.ellipsis, size: 20, color: c.tertiaryLabel),
        ]),
      ),
    );
  }
}

