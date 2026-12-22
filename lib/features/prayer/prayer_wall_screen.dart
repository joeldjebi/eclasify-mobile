import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/spinner.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/haptics.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import 'package:go_router/go_router.dart';
import '../common/sheets.dart';
import 'intercession_widgets.dart';
import 'prayer_form_screen.dart';
import 'prayer_widgets.dart';

/// Mur de prière : les prières partagées (publiées dès l'envoi avec l'accord du fidèle). Lisible sans compte ;
/// « Je prie » et « Signaler » demandent de se connecter. Titre et filtres fixes, liste paginée.
class PrayerWallScreen extends ConsumerWidget {
  const PrayerWallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final myChurch = ref.watch(wallMyChurchProvider);
    final filter = ref.watch(wallFilterProvider);
    final state = ref.watch(prayerWallProvider);
    final notifier = ref.read(prayerWallProvider.notifier);
    // « Mon église » (première église suivie) et « Mes publications » : seulement s'ils servent
    final filters = [
      (WallFilter.all, l10n.prayerFilterAll),
      if (myChurch != null) (WallFilter.myChurch, l10n.prayerFilterMyChurch),
      (WallFilter.intercessors, l10n.prayerFilterIntercessors),
      if (me != null) (WallFilter.mine, l10n.prayerFilterMine),
    ];
    final showFilters = filters.length > 1;
    final active = filters.any((f) => f.$1 == filter) ? filter : WallFilter.all;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          header: true,
          child: Text(l10n.prayerWallTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
        ),
        const SizedBox(height: 4),
        Text(l10n.prayerWallLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        if (me != null) const IntercessorSpaceLink(),
      ]),
    );

    return FixedHeaderPage(
      header: header,
      tabs: showFilters
          ? Semantics(
              container: true,
              label: l10n.prayerFilterSemantics,
              explicitChildNodes: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ChipsRow(
                  key: const ValueKey('wall-filters'),
                  children: [
                    for (final (f, label) in filters)
                      FilterPill(label: label, selected: f == active, onTap: () => ref.read(wallFilterProvider.notifier).set(f)),
                  ],
                ),
              ),
            )
          : const SizedBox(height: 4),
      trailing: RoundIconButton(
        icon: CupertinoIcons.add,
        label: l10n.prayerTitle,
        size: 36,
        iconSize: 20,
        onPressed: () => openPrayerForm(context),
      ),
      body: PinnedScrollBody(
        storageKey: 'prayer-wall-${active.name}',
        onRefresh: () => notifier.refresh(),
        slivers: [
          if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(child: ErrorView(error: l10n.prayerWallLoadError, onRetry: notifier.refresh))
          else if (state.items.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.hand_raised,
                title: active == WallFilter.mine ? l10n.prayerMineEmptyPosts : l10n.prayerWallEmpty,
                message: active == WallFilter.mine ? l10n.prayerMineEmptyPostsText : l10n.prayerWallEmptyText,
                action: l10n.prayerTitle,
                onAction: () => openPrayerForm(context),
              ),
            )
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: WallPostCard(post: state.items[i]),
                );
              },
            ),
            if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
          ],
        ],
      ),
    );
  }
}

/// Une publication du mur : auteur, église, texte, « Je prie 🙏 » avec son compteur (mis à jour
/// tout de suite), « Signaler » (menu …). Les siennes sont repérées et peuvent être retirées.
class WallPostCard extends ConsumerWidget {
  const WallPostCard({super.key, required this.post});
  final WallPost post;

  Future<void> _pray(BuildContext context, WidgetRef ref) async {
    if (post.prayedByMe) return;
    if (!await requireLogin(context, ref, reason: context.l10n.prayerLoginPray)) return;
    Haptics.light();
    try {
      await ref.read(prayerWallProvider.notifier).pray(post.id);
    } catch (e) {
      if (context.mounted) showBanner(context, friendlyMessage(e), kind: BannerKind.notice);
    }
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    if (!await requireLogin(context, ref, reason: l10n.prayerLoginReport)) return;
    if (!context.mounted) return;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.prayerReportConfirmTitle),
        content: Text(l10n.prayerReportConfirmBody),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.prayerReport)),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    try {
      await ref.read(prayerWallProvider.notifier).report(post.id);
      if (context.mounted) showBanner(context, l10n.prayerReported, kind: BannerKind.success);
    } catch (e) {
      if (context.mounted) showBanner(context, friendlyMessage(e), kind: BannerKind.notice);
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.prayerRemoveConfirmTitle),
        content: Text(l10n.prayerRemoveConfirmBody),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.prayerRemove)),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    try {
      await ref.read(prayerWallProvider.notifier).remove(post.id);
      if (context.mounted) showBanner(context, l10n.prayerRemoved, kind: BannerKind.success);
    } catch (e) {
      if (context.mounted) showBanner(context, friendlyMessage(e), kind: BannerKind.notice);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final who = post.displayName.trim().isEmpty ? l10n.prayerAnonymousName : post.displayName;
    final date = post.createdAt == null ? null : prayerDate(context, post.createdAt!);
    final statusNote = post.status == null || post.status == WallStatus.approved && !post.hidden
        ? null
        : post.hidden
            ? l10n.prayerPostHidden
            : post.status == WallStatus.pending
                ? l10n.prayerPostPending
                : l10n.prayerPostRejected;
    return Container(
      key: ValueKey('wall-${post.id}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: ShapeDecoration(
        color: c.secondaryBackground,
        shape: post.mine
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg), side: BorderSide(color: c.accent.withValues(alpha: 0.5), width: 1.5))
            : AppRadius.shape(AppRadius.lg),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
              if (post.hasChurch)
                Text([l10n.prayerForChurch(post.church.name), ?date].join(' · '),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel))
              else
                GestureDetector(
                  key: ValueKey('to-intercessors-${post.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push('/intercessors'),
                  child: Text([l10n.prayerEntrustedToIntercessors, ?date].join(' · '),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.accentText)),
                ),
            ]),
          ),
          if (!post.mine)
            Semantics(
              button: true,
              label: l10n.prayerMoreActions(who),
              child: CupertinoButton(
                key: ValueKey('more-${post.id}'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: () => showCupertinoModalPopup<void>(
                  context: context,
                  builder: (sheet) => CupertinoActionSheet(
                    actions: [
                      CupertinoActionSheetAction(
                        isDestructiveAction: true,
                        onPressed: () {
                          Navigator.pop(sheet);
                          _report(context, ref);
                        },
                        child: Text(l10n.prayerReport),
                      ),
                    ],
                    cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
                  ),
                ),
                child: Icon(CupertinoIcons.ellipsis, size: 20, color: c.secondaryLabel),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(post.text, style: AppText.body.copyWith(height: 1.42)),
        ),
        if (post.mine) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(children: [
              Icon(CupertinoIcons.person_crop_circle_fill, size: 16, color: c.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text([l10n.prayerOwn, ?statusNote].join(' · '),
                    key: ValueKey('own-${post.id}'), style: AppText.footnoteEmphasized.tint(c.accentText)),
              ),
            ]),
          ),
          if ((post.rejectionReason ?? '').isNotEmpty && post.status == WallStatus.rejected)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Text(l10n.prayerReason(post.rejectionReason!), style: AppText.footnote.tint(c.secondaryLabel)),
            ),
        ],
        const SizedBox(height: 4),
        Row(children: [
          if (!post.mine) ...[
            _PrayButton(post: post, onTap: () => _pray(context, ref)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: statusNote != null
                ? const SizedBox.shrink()
                : Semantics(
                    liveRegion: true,
                    child: Text(
                        [
                          l10n.prayerPrayCount(post.prayCount),
                          if ((post.intercessorsCount ?? 0) > 0) l10n.wallIntercessorsPraying(post.intercessorsCount!),
                        ].join(' · '),
                        key: ValueKey('count-${post.id}'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.footnote.tint(c.secondaryLabel).tabular),
                  ),
          ),
          if (post.mine)
            CupertinoButton(
              key: ValueKey('remove-${post.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(44, 44),
              onPressed: () => _remove(context, ref),
              child: Text(l10n.prayerRemove, style: AppText.subheadlineEmphasized.tint(c.danger)),
            ),
        ]),
      ]),
    );
  }
}

/// « Je prie 🙏 » : pilule pleine une fois qu'on prie.
class _PrayButton extends StatelessWidget {
  const _PrayButton({required this.post, required this.onTap});
  final WallPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final on = post.prayedByMe;
    return Semantics(
      button: true,
      selected: on,
      label: on ? l10n.prayerPrayedSemantics : l10n.prayerPraySemantics,
      excludeSemantics: true,
      child: CupertinoButton(
        key: ValueKey('pray-${post.id}'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: on ? null : onTap,
        child: AnimatedContainer(
          duration: AppMotion.fade(context, AppMotion.fast),
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          alignment: Alignment.center,
          decoration: ShapeDecoration(color: on ? c.accent : c.background, shape: const StadiumBorder()),
          child: Text(l10n.prayerPray, maxLines: 1, style: AppText.subheadlineEmphasized.tint(on ? c.onAccent : c.label)),
        ),
      ),
    );
  }
}
