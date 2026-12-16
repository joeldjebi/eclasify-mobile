import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/spinner.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_repository.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'prayer_form_screen.dart';
import 'prayer_widgets.dart';

/// Mes demandes de prière : statut, église, date et nombre de fois où l'équipe a prié.
/// C'est le seul écran où le texte d'une demande privée est affiché (à son auteur).
class MyPrayersScreen extends ConsumerWidget {
  const MyPrayersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final state = ref.watch(myPrayersProvider);
    final notifier = ref.read(myPrayersProvider.notifier);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          header: true,
          child: Text(l10n.prayerMineTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
        ),
        const SizedBox(height: 4),
        Text(l10n.prayerMineLead, style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
      ]),
    );

    return FixedHeaderPage(
      header: header,
      trailing: me == null
          ? null
          : RoundIconButton(
              icon: CupertinoIcons.add,
              label: l10n.prayerMineNew,
              size: 36,
              iconSize: 20,
              onPressed: () => openPrayerForm(context),
            ),
      body: PinnedScrollBody(
        storageKey: 'my-prayers',
        onRefresh: me == null ? null : () => notifier.refresh(),
        slivers: [
          if (me == null)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.lock_fill,
                title: l10n.prayerMineGuestTitle,
                action: l10n.prayerSignIn,
                onAction: () => context.push('/login'),
              ),
            )
          else if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(child: ErrorView(error: state.error!, onRetry: notifier.refresh))
          else if (state.items.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.heart,
                title: l10n.prayerMineEmpty,
                message: l10n.prayerMineEmptyText,
                action: l10n.prayerMineNew,
                onAction: () => openPrayerForm(context),
              ),
            )
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                // Fin de liste atteinte : la suite se charge
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _RequestCard(request: state.items[i]),
                );
              },
            ),
            if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: Text(l10n.prayerRetention, textAlign: TextAlign.center, style: AppText.caption1.tint(context.colors.tertiaryLabel)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Texte « Portée en prière 3 fois » (et dernière prière).
String prayedSummary(BuildContext context, PrayerRequest r) => r.prayedCount == 0 || r.lastPrayedAt == null
    ? context.l10n.prayerPrayedTimes(r.prayedCount)
    : '${context.l10n.prayerPrayedTimes(r.prayedCount)} · ${prayerDate(context, r.lastPrayedAt!)}';

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});
  final PrayerRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final r = request;
    final date = r.createdAt == null ? null : prayerDate(context, r.createdAt!);
    final meta = [r.church.name, ?date].join(' · ');
    return Semantics(
      button: true,
      label: '${r.status.label}. $meta. ${prayedSummary(context, r)}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.985,
        onTap: () => context.push('/prayers/${r.id}'),
        child: Container(
          key: ValueKey('prayer-${r.id}'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel))),
              const SizedBox(width: 8),
              Flexible(child: PrayerStatusPill(r.status)),
            ]),
            const SizedBox(height: 8),
            Text(r.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(height: 1.4)),
            const SizedBox(height: 10),
            Row(children: [
              Icon(CupertinoIcons.hand_raised_fill, size: 14, color: c.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(prayedSummary(context, r), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.accentText)),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 15, color: c.tertiaryLabel),
            ]),
            if (r.wallPost != null) ...[
              const SizedBox(height: 6),
              Text(l10n.prayerWallLine(wallStatusLabel(l10n, r.wallPost!)),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Détail d'une de mes demandes : texte complet, statut, publication du mur, et les actions
/// « Marquer comme exaucée », « Clore », « Supprimer » (définitif, avec confirmation).
class PrayerDetailScreen extends ConsumerStatefulWidget {
  const PrayerDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PrayerDetailScreen> createState() => _PrayerDetailScreenState();
}

class _PrayerDetailScreenState extends ConsumerState<PrayerDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (done != null) showBanner(context, done, kind: BannerKind.success);
    } catch (e) {
      if (mounted) showBanner(context, friendlyMessage(e), kind: BannerKind.notice);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final l10n = context.l10n;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.prayerConfirmDeleteTitle),
        content: Text(l10n.prayerConfirmDelete),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.prayerConfirmYes)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final done = l10n.prayerDeleted;
    final router = GoRouter.of(context);
    final notifier = ref.read(myPrayersProvider.notifier);
    await _run(() async {
      await notifier.delete(widget.id);
      if (router.canPop()) router.pop();
    }, done: done);
  }

  Future<void> _removeWallPost(PrayerWallLink post) async {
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
    if (yes != true || !mounted) return;
    await _run(() async {
      await ref.read(prayerRepositoryProvider).removePost(post.id);
      ref.read(myPrayersProvider.notifier).wallPostRemoved(post.id);
      if (ref.exists(prayerWallProvider)) ref.invalidate(prayerWallProvider);
    }, done: l10n.prayerRemoved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // La demande est lue dans la liste (mise à jour en direct) ; ouverte par une notification, elle est chargée
    final listed = ref.watch(myPrayersProvider.select((s) => s.items.where((r) => r.id == widget.id).firstOrNull));
    final loaded = listed == null ? ref.watch(prayerRequestProvider(widget.id)) : null;
    final request = listed ?? loaded?.value;

    Widget body;
    if (request == null) {
      body = loaded?.hasError == true
          ? SliverToBoxAdapter(child: ErrorView(error: loaded!.error!, onRetry: () => ref.invalidate(prayerRequestProvider(widget.id))))
          : const SliverToBoxAdapter(child: PrayerListSkeleton(count: 2));
    } else {
      body = SliverToBoxAdapter(child: _detail(context, request));
    }
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(
          header: true,
          child: Text(l10n.prayerDetailTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
        ),
      ),
      body: PinnedScrollBody(storageKey: 'prayer-detail-${widget.id}', slivers: [body]),
    );
  }

  Widget _detail(BuildContext context, PrayerRequest r) {
    final c = context.colors;
    final l10n = context.l10n;
    final notifier = ref.read(myPrayersProvider.notifier);
    final date = r.createdAt == null ? null : prayerDate(context, r.createdAt!);
    final channel = r.contactChannel == PrayerChannel.whatsapp ? l10n.prayerChannelWhatsapp : l10n.prayerChannelCall;
    final facts = [
      (CupertinoIcons.building_2_fill, [r.church.name, ?date].join(' · ')),
      if (r.need != null) (CupertinoIcons.tag_fill, r.need!.label),
      (CupertinoIcons.lock_fill, r.visibility == PrayerVisibility.prayerTeam ? l10n.prayerVisibilityTeam : l10n.prayerVisibilityPastor),
      if (r.anonymous) (CupertinoIcons.eye_slash_fill, l10n.prayerAnonymousName),
      if (r.contactMe) (CupertinoIcons.phone_fill, l10n.prayerContactLine(channel)),
    ];
    final wall = r.wallPost;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [PrayerStatusPill(r.status)]),
        const SizedBox(height: 12),
        Container(
          key: const ValueKey('prayer-detail-text'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.prayerYourRequest, style: AppText.footnote.tint(c.secondaryLabel)),
            const SizedBox(height: 6),
            Text(r.text, style: AppText.body.copyWith(height: 1.45)),
          ]),
        ),
        const SizedBox(height: 14),
        for (final (icon, text) in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 15, color: c.secondaryLabel),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppText.footnote.tint(c.secondaryLabel))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(CupertinoIcons.hand_raised_fill, size: 15, color: c.accentText),
            const SizedBox(width: 10),
            Expanded(child: Text(prayedSummary(context, r), key: const ValueKey('prayer-detail-prayed'), style: AppText.footnoteEmphasized.tint(c.accentText))),
          ]),
        ),
        if (wall != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('prayer-detail-wall'),
            padding: const EdgeInsets.all(16),
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.prayerWallLine(wallStatusLabel(l10n, wall)), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
              const SizedBox(height: 6),
              Text(wall.text, style: AppText.subheadline.copyWith(height: 1.4)),
              if (wall.status == WallStatus.rejected && (wall.rejectionReason ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(l10n.prayerReason(wall.rejectionReason!), style: AppText.footnote.tint(c.secondaryLabel)),
              ],
              if (wall.status == WallStatus.approved && !wall.hidden) ...[
                const SizedBox(height: 6),
                Text(l10n.prayerPrayCount(wall.prayCount), style: AppText.footnote.tint(c.accentText)),
              ],
              const SizedBox(height: 8),
              CupertinoButton(
                key: const ValueKey('remove-wall-post'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: _busy ? null : () => _removeWallPost(wall),
                child: Text(l10n.prayerRemoveFromWall, style: AppText.subheadlineEmphasized.tint(c.accentText)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        if (r.status.isOpen)
          PrimaryButton(
            key: const ValueKey('mark-answered'),
            label: l10n.prayerMarkAnswered,
            icon: CupertinoIcons.checkmark_seal_fill,
            loading: _busy,
            onPressed: () => _run(() async => notifier.markAnswered(r.id), done: l10n.prayerAnsweredThanks),
          ),
        if (r.status.isOpen) ...[
          const SizedBox(height: 10),
          SecondaryButton(
            key: const ValueKey('close-request'),
            label: l10n.prayerCloseRequest,
            onPressed: _busy ? null : () => _run(() async => notifier.close(r.id), done: l10n.prayerClosedDone),
          ),
        ],
        const SizedBox(height: 6),
        Center(
          child: CupertinoButton(
            key: const ValueKey('delete-request'),
            minimumSize: const Size(44, 44),
            onPressed: _busy ? null : _confirmDelete,
            child: Text(l10n.prayerDelete, style: AppText.subheadlineEmphasized.tint(c.danger)),
          ),
        ),
        const SizedBox(height: 4),
        Text(l10n.prayerRetention, textAlign: TextAlign.center, style: AppText.caption1.tint(c.tertiaryLabel)),
      ]),
    );
  }
}
