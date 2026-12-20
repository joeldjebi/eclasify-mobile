import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_widgets.dart';

/// Racine du 5ᵉ onglet « Mon espace » : ma carte (page publique, modifier le profil), mes chiffres,
/// Publier, mes messages, séries et podcasts ; bandeau avec le motif et la réactivation si suspendu.
class ServantSpaceScreen extends ConsumerWidget {
  const ServantSpaceScreen({super.key});

  /// Numéro de l'onglet dans la barre du bas.
  static const tabIndex = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profile = ref.watch(servantProfileProvider);
    final p = profile.value;
    return LargeTitlePage(
      reselectTab: tabIndex,
      title: l10n.servantSpaceTitle,
      onRefresh: () async {
        refreshServantSpace(ref);
        await ref.read(servantProfileProvider.notifier).reload();
      },
      slivers: [
        if (p == null)
          SliverToBoxAdapter(
            child: profile.hasError
                ? ErrorView(error: profile.error!, onRetry: () => ref.invalidate(servantProfileProvider))
                : const PrayerListSkeleton(count: 1),
          )
        else
          SliverToBoxAdapter(child: _SpaceBody(profile: p)),
      ],
    );
  }
}

class _SpaceBody extends ConsumerStatefulWidget {
  const _SpaceBody({required this.profile});
  final ServantProfile profile;

  @override
  ConsumerState<_SpaceBody> createState() => _SpaceBodyState();
}

class _SpaceBodyState extends ConsumerState<_SpaceBody> {
  bool _asking = false;
  String _tab = 'messages';
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Tant qu'un message est en traitement, on recharge la liste de temps en temps.
  void _syncPolling(bool processing) {
    if (processing && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.invalidate(servantMyTeachingsProvider);
      });
    } else if (!processing && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  Future<void> _reactivate() async {
    final l10n = context.l10n;
    setState(() => _asking = true);
    final router = GoRouter.of(context);
    try {
      await ref.read(servantProfileProvider.notifier).requestReactivation();
      if (!mounted) return;
      showBanner(context, l10n.servantReactivated, kind: BannerKind.success);
      // Le profil repasse en vérification : l'onglet disparaît, le suivi prend le relais
      router.push('/servant-status');
    } catch (e) {
      if (!mounted) return;
      setState(() => _asking = false);
      showBanner(context, friendlyMessage(e));
    }
  }

  /// Exécute une action sur mes contenus, recharge l'espace, dit le résultat ou l'erreur.
  Future<void> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (!mounted) return;
      refreshServantSpace(ref);
      if (done != null) showBanner(context, done, kind: BannerKind.success);
    } catch (e) {
      if (mounted) showBanner(context, friendlyMessage(e));
    }
  }

  Future<void> _teachingActions(ServantTeaching t, bool canWrite) async {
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
    if (action == null || !mounted) return;
    switch (action) {
      case 'edit':
        await context.push('/servant-publish?edit=${t.id}');
        if (mounted) refreshServantSpace(ref);
      case 'publish':
        await _run(() => repo.publishTeaching(t.id), done: l10n.servantPublishedDone);
      case 'archive':
        await _run(() => repo.archiveTeaching(t.id), done: l10n.servantArchivedDone);
      case 'delete':
        final ok = await _confirm(l10n.servantDeleteDraftTitle, l10n.servantDeleteDraftBody(t.title), l10n.servantActionDelete);
        if (ok && mounted) await _run(() => repo.deleteTeaching(t.id), done: l10n.servantDeletedDone);
    }
  }

  Future<bool> _confirm(String title, String body, String okLabel) async {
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

  /// Saisie d'un titre (création ou renommage d'une série) ; null si annulé.
  Future<String?> _promptTitle(String title, String okLabel, {String initial = ''}) async {
    final ctrl = TextEditingController(text: initial);
    final l10n = context.l10n;
    final r = await showCupertinoDialog<String>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(key: const ValueKey('servant-series-title'), controller: ctrl, autofocus: true, maxLength: 150, placeholder: l10n.servantSeriesTitleHint, textCapitalization: TextCapitalization.sentences),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(key: const ValueKey('servant-series-ok'), isDefaultAction: true, onPressed: () => Navigator.pop(d, ctrl.text.trim()), child: Text(okLabel)),
        ],
      ),
    );
    ctrl.dispose();
    if (r == null) return null;
    if (r.length < servantTitleMin) {
      if (mounted) showBanner(context, l10n.servantErrSeriesTitle);
      return null;
    }
    return r;
  }

  /// Nouvelle série ou nouveau podcast : le parcours en plusieurs épisodes.
  Future<void> _newSeries(String type) async {
    await context.push('/servant-series?type=$type');
    if (mounted) refreshServantSpace(ref);
  }

  /// Compléter une série (ou reprendre ses brouillons) : on arrive directement aux épisodes.
  Future<void> _addEpisodes(ServantSeries sr) async {
    await context.push('/servant-series?series=${sr.id}');
    if (mounted) refreshServantSpace(ref);
  }

  /// « Publier » : un message seul, ou une série / un podcast en plusieurs épisodes.
  Future<void> _choosePublish() async {
    final l10n = context.l10n;
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(l10n.sbatchChooseTitle),
        actions: [
          CupertinoActionSheetAction(key: const ValueKey('publish-choose-message'), onPressed: () => Navigator.pop(sheet, 'message'), child: Text(l10n.sbatchChooseMessage)),
          CupertinoActionSheetAction(key: const ValueKey('publish-choose-series'), onPressed: () => Navigator.pop(sheet, 'SERIES'), child: Text(l10n.sbatchChooseSeries)),
          CupertinoActionSheetAction(key: const ValueKey('publish-choose-podcast'), onPressed: () => Navigator.pop(sheet, 'PODCAST'), child: Text(l10n.sbatchChoosePodcast)),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'message') {
      await context.push('/servant-publish');
      if (mounted) refreshServantSpace(ref);
    } else {
      await _newSeries(choice);
    }
  }

  Future<void> _seriesActions(ServantSeries sr) async {
    final l10n = context.l10n;
    final action = await showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(sr.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        message: sr.isEmpty ? null : Text(l10n.servantSeriesNotEmpty),
        actions: [
          CupertinoActionSheetAction(
              key: const ValueKey('act-add-episodes'), onPressed: () => Navigator.pop(sheet, 'add'), child: Text(sr.draftCount > 0 ? l10n.sbatchResume : l10n.sbatchAddTitle)),
          CupertinoActionSheetAction(key: const ValueKey('act-rename'), onPressed: () => Navigator.pop(sheet, 'rename'), child: Text(l10n.servantActionRename)),
          if (sr.isEmpty) CupertinoActionSheetAction(key: const ValueKey('act-delete-series'), isDestructiveAction: true, onPressed: () => Navigator.pop(sheet, 'delete'), child: Text(l10n.servantActionDelete)),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
      ),
    );
    if (action == null || !mounted) return;
    final repo = ref.read(servantRepositoryProvider);
    if (action == 'add') {
      await _addEpisodes(sr);
    } else if (action == 'rename') {
      final title = await _promptTitle(l10n.servantActionRename, l10n.commonSave, initial: sr.title);
      if (title == null || !mounted) return;
      await _run(() => repo.updateSeries(sr.id, title: title), done: l10n.servantSeriesRenamed);
    } else {
      final ok = await _confirm(l10n.servantDeleteSeriesTitle, l10n.servantDeleteSeriesBody(sr.title), l10n.servantActionDelete);
      if (ok && mounted) await _run(() => repo.deleteSeries(sr.id), done: l10n.servantSeriesDeleted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = widget.profile;
    final suspended = p.suspended;
    final channel = ref.watch(servantChannelProvider);
    final ch = channel.value;
    final teachings = ref.watch(servantMyTeachingsProvider);
    final seriesAll = ref.watch(servantMySeriesProvider);
    final canWrite = ch?.canPublish ?? false;
    final items = teachings.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPolling(items?.any((t) => t.visibility == ServantVisibility.processing) ?? false);
    });
    final stats = ch?.stats ?? ServantChannelStats(followers: p.followers);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (suspended) ...[
          _SuspendedBanner(profile: p, asking: _asking, onReactivate: _reactivate),
          const SizedBox(height: 14),
        ] else if (ch != null && !ch.canPublish) ...[
          _ReadOnlyBanner(message: ch.reasonMessage ?? l10n.servantReadOnlyDefault),
          const SizedBox(height: 14),
        ],
        Container(
          key: const ValueKey('servant-space-card'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(seed: p.id, name: p.displayName, imageUrl: p.photoUrl, size: 60),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    ServantTypeBadge(type: p.type),
                    if (p.verified) const ServantVerifiedLabel(),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            // Page publique et profil : en haut, toujours à portée, quelle que soit la longueur de la liste
            Row(children: [
              Expanded(
                child: _HeaderAction(
                  key: const ValueKey('servant-view-page'),
                  icon: CupertinoIcons.eye,
                  label: l10n.servantViewPageShort,
                  onTap: () => context.push('/servants/${Uri.encodeComponent(p.slug.isEmpty ? p.id : p.slug)}'),
                ),
              ),
              if (!suspended) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _HeaderAction(
                    key: const ValueKey('servant-edit-profile'),
                    icon: CupertinoIcons.pencil,
                    label: l10n.servantEditProfileShort,
                    onTap: () => context.push('/servant-edit'),
                  ),
                ),
              ],
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        _StatsRow(stats: stats),
        if (canWrite) ...[
          const SizedBox(height: 16),
          PrimaryButton(
            key: const ValueKey('servant-publish'),
            label: l10n.sbatchPublishCta,
            icon: CupertinoIcons.add_circled_solid,
            height: 58,
            onPressed: _choosePublish,
          ),
          // Séries en cours : épisodes restés en brouillon, à reprendre en un geste
          for (final sr in (seriesAll.value ?? const <ServantSeries>[]).where((s) => s.draftCount > 0).take(2)) ...[
            const SizedBox(height: 10),
            _ResumeCard(key: ValueKey('servant-resume-${sr.id}'), series: sr, onTap: () => _addEpisodes(sr)),
          ],
        ],
        const SizedBox(height: 18),
        Segmented<String>(
          key: const ValueKey('servant-space-tabs'),
          value: _tab,
          segments: {'messages': l10n.servantTabMessages, 'series': l10n.servantTabSeries, 'podcasts': l10n.servantTabPodcasts},
          onChanged: (v) => setState(() => _tab = v),
        ),
        const SizedBox(height: 12),
        if (_tab == 'messages')
          _messages(teachings, canWrite)
        else
          _seriesList(seriesAll, _tab == 'podcasts' ? 'PODCAST' : 'SERIES', canWrite),
        const SizedBox(height: 12),
      ]),
    );
  }

  Widget _messages(AsyncValue<List<ServantTeaching>> async, bool canWrite) {
    final l10n = context.l10n;
    return async.when(
      loading: () => const PrayerListSkeleton(count: 2),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantMyTeachingsProvider)),
      data: (list) => list.isEmpty
          ? EmptyState(icon: CupertinoIcons.mic, title: l10n.servantNoMessagesTitle, message: canWrite ? l10n.servantNoMessagesBody : null)
          : InsetGroup(key: const ValueKey('servant-messages-list'), margin: EdgeInsets.zero, dividerIndent: 76, children: [
              for (final t in list) _TeachingRow(key: ValueKey('servant-teaching-${t.id}'), teaching: t, onTap: () => _teachingActions(t, canWrite)),
            ]),
    );
  }

  Widget _seriesList(AsyncValue<List<ServantSeries>> async, String type, bool canWrite) {
    final l10n = context.l10n;
    final podcast = type == 'PODCAST';
    return async.when(
      loading: () => const PrayerListSkeleton(count: 2),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantMySeriesProvider)),
      data: (all) {
        final list = [for (final s in all) if (s.type == type) s];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (list.isEmpty)
            EmptyState(icon: CupertinoIcons.square_stack, title: podcast ? l10n.servantNoPodcasts : l10n.servantNoSeries, message: l10n.servantSeriesHint)
          else
            InsetGroup(key: ValueKey('servant-${podcast ? 'podcasts' : 'series'}-list'), margin: EdgeInsets.zero, dividerIndent: 68, children: [
              for (final sr in list)
                InsetRow(
                  key: ValueKey('servant-series-${sr.id}'),
                  leading: Cover(seed: sr.id, imageUrl: sr.coverUrl, size: 40, radius: 6, label: null),
                  title: sr.title,
                  subtitle: [l10n.servantEpisodeCount(sr.teachingCount), if (sr.draftCount > 0) l10n.sbatchDrafts(sr.draftCount)].join(' · '),
                  onTap: canWrite ? () => _seriesActions(sr) : null,
                ),
            ]),
          if (canWrite) ...[
            const SizedBox(height: 12),
            SecondaryButton(
              key: ValueKey('servant-new-${podcast ? 'podcast' : 'series'}'),
              label: podcast ? l10n.servantNewPodcast : l10n.servantNewSeries,
              icon: CupertinoIcons.add,
              onPressed: () => _newSeries(type),
            ),
          ],
        ]);
      },
    );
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
class _TeachingRow extends StatelessWidget {
  const _TeachingRow({super.key, required this.teaching, required this.onTap});
  final ServantTeaching teaching;
  final VoidCallback onTap;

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
      if (t.series != null) t.series!.title,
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

/// Petit bouton de l'en-tête (page publique, modifier le profil).
/// « « La foi » : 3 épisodes en brouillon — Reprendre ».
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({super.key, required this.series, required this.onTap});
  final ServantSeries series;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
        child: Row(children: [
          Icon(series.isPodcast ? CupertinoIcons.dot_radiowaves_left_right : CupertinoIcons.square_stack, size: 20, color: c.accentText),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.sbatchInProgress(series.draftCount, series.title), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadline)),
          const SizedBox(width: 8),
          Text(l10n.sbatchResume, style: AppText.subheadlineEmphasized.tint(c.accentText)),
        ]),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: ShapeDecoration(color: c.tertiaryBackground, shape: AppRadius.shape(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: c.label),
          const SizedBox(width: 6),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.copyWith(fontWeight: FontWeight.w600, color: c.label))),
        ]),
      ),
    );
  }
}

/// Cinq chiffres de la chaîne : abonnés, écoutes, messages, séries, podcasts.
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});
  final ServantChannelStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    Widget tile(String key, int value, String label) => Expanded(
          child: Column(key: ValueKey('servant-stat-$key'), children: [
            Text(formatCount(value), style: AppText.title3.copyWith(fontWeight: FontWeight.w700).tabular),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption2.tint(c.secondaryLabel)),
          ]),
        );
    return Container(
      key: const ValueKey('servant-space-followers'),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(children: [
        tile('followers', stats.followers, l10n.servantStatFollowers),
        tile('listens', stats.listens, l10n.servantStatListens),
        tile('teachings', stats.teachings, l10n.servantStatMessages),
        tile('series', stats.series, l10n.servantStatSeries),
        tile('podcasts', stats.podcasts, l10n.servantStatPodcasts),
      ]),
    );
  }
}

/// Bandeau « lecture seule » : pourquoi publier est impossible (motif donné par l'API).
class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('servant-readonly'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.danger, width: 1))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(CupertinoIcons.lock_fill, size: 20, color: c.danger),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: AppText.subheadlineEmphasized.copyWith(height: 1.4))),
      ]),
    );
  }
}

/// Bandeau « Votre page est suspendue » : motif, explication (église) et réactivation.
class _SuspendedBanner extends ConsumerWidget {
  const _SuspendedBanner({required this.profile, required this.asking, required this.onReactivate});
  final ServantProfile profile;
  final bool asking;
  final VoidCallback onReactivate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = profile;
    final note = p.verificationNote;
    return Container(
      key: const ValueKey('servant-suspended'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.danger, width: 1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(CupertinoIcons.pause_circle_fill, size: 22, color: c.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.servantSuspendedTitle, style: AppText.headline)),
        ]),
        const SizedBox(height: 8),
        Text(l10n.servantSuspendedHidden, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
        if ((note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l10n.servantReason(note!), key: const ValueKey('servant-suspended-note'), style: AppText.subheadlineEmphasized.copyWith(height: 1.4)),
        ],
        if (p.suspendedForChurch) ...[
          const SizedBox(height: 8),
          Text(l10n.servantSuspendedChurch, key: const ValueKey('servant-suspended-church'), style: AppText.subheadline.copyWith(height: 1.45)),
          if (p.church != null) ...[
            const SizedBox(height: 4),
            Text(p.church!.name, style: AppText.subheadlineEmphasized),
          ],
        ],
        if (p.suspendedForChurch && p.church != null) ...[
          const SizedBox(height: 12),
          SecondaryButton(key: const ValueKey('servant-open-pro'), label: l10n.servantChurchCta, onPressed: () => openProSite(ref)),
        ],
        if (p.canRequestReactivation) ...[
          const SizedBox(height: 12),
          Text(l10n.servantReactivateBody, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
          const SizedBox(height: 10),
          PrimaryButton(key: const ValueKey('servant-reactivate'), label: l10n.servantReactivate, loading: asking, onPressed: onReactivate),
        ],
      ]),
    );
  }
}
