import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../ui/spinner.dart';
import '../../core/api/api_client.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_repository.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'intercession_widgets.dart';
import 'prayer_form_screen.dart';
import 'prayer_widgets.dart';
import 'testimony_widgets.dart';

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
        if (me != null) const IntercessorSpaceLink(),
        const IntercessorDirectoryLink(),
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
String prayedSummary(BuildContext context, PrayerRequest r) => r.toIntercessors && r.committedCount > 0
    ? (r.maxIntercessors > 0 ? context.l10n.interPrayingCount(r.committedCount, r.maxIntercessors) : context.l10n.interPrayingCountNoMax(r.committedCount))
    : r.prayedCount == 0 || r.lastPrayedAt == null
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
    final meta = [destinationLabel(l10n, r), ?date].join(' · ');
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
              Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
            ]),
            if (r.wallPost != null) ...[
              const SizedBox(height: 6),
              Text(l10n.prayerWallLine(wallStatusLabel(l10n, r.wallPost!, noChurch: !r.hasChurch)),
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

  @override
  void initState() {
    super.initState();
    // Ouverte depuis une notification : on relit la demande pour voir les intercesseurs à jour
    Future.microtask(() async {
      try {
        final fresh = await ref.read(prayerRepositoryProvider).one(widget.id);
        if (mounted) ref.read(myPrayersProvider.notifier).upsert(fresh);
      } catch (_) {}
    });
  }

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
    final router = GoRouter.of(context);
    final notifier = ref.read(myPrayersProvider.notifier);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final locale = context.intlLocale;
    await _run(() async {
      DateTime? blocked;
      try {
        blocked = await notifier.delete(widget.id);
      } on ApiException catch (e) {
        // Des intercesseurs prient : l'avertissement de l'API, puis « Supprimer quand même »
        if (e.status != 409 || e.body?['errorCode'] != 'INTERCESSORS_ACTIVE' || !mounted) rethrow;
        final really = await showCupertinoDialog<bool>(
          context: context,
          builder: (d) => CupertinoAlertDialog(
            title: Text(l10n.prayerDeleteWarningTitle),
            content: Text(e.message),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.prayerDeleteAnyway)),
            ],
          ),
        );
        if (really != true || !mounted) return;
        blocked = await notifier.delete(widget.id, confirm: true);
      }
      final message = blocked == null ? l10n.prayerDeleted : l10n.prayerDeletedBlocked(DateFormat.yMMMMd(locale).format(blocked));
      if (router.canPop()) router.pop();
      showBanner(null, message, kind: BannerKind.success, overlay: overlay);
    });
  }

  Future<void> _deleteTestimony(PrayerRequest r) async {
    final l10n = context.l10n;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.testimonyDeleteTitle),
        content: Text(l10n.testimonyDeleteBody),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.testimonyDelete)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _run(() => ref.read(myPrayersProvider.notifier).deleteTestimony(r.id), done: l10n.testimonyDeleted);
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
      (r.hasChurch ? CupertinoIcons.building_2_fill : CupertinoIcons.person_2_fill, [destinationLabel(l10n, r), ?date].join(' · ')),
      if (r.need != null) (CupertinoIcons.tag_fill, r.need!.label),
      if (r.hasChurch) (CupertinoIcons.lock_fill, r.visibility == PrayerVisibility.prayerTeam ? l10n.prayerVisibilityTeam : l10n.prayerVisibilityPastor),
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
              Icon(icon, size: 16, color: c.secondaryLabel),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppText.footnote.tint(c.secondaryLabel))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(CupertinoIcons.hand_raised_fill, size: 16, color: c.accentText),
            const SizedBox(width: 10),
            Expanded(child: Text(prayedSummary(context, r), key: const ValueKey('prayer-detail-prayed'), style: AppText.footnoteEmphasized.tint(c.accentText))),
          ]),
        ),
        if (r.status == PrayerStatus.answered) ...[
          const SizedBox(height: 10),
          if (r.testimony != null)
            TestimonyCard(
              testimony: r.testimony!,
              busy: _busy,
              onEdit: () => showTestimonySheet(context, request: r, mode: TestimonySheetMode.edit),
              onDelete: () => _deleteTestimony(r),
            )
          else
            SecondaryButton(
              key: const ValueKey('write-testimony'),
              label: l10n.testimonyWrite,
              icon: CupertinoIcons.pencil,
              onPressed: () => showTestimonySheet(context, request: r, mode: TestimonySheetMode.create),
            ),
        ],
        if (r.toIntercessors) ...[
          const SizedBox(height: 10),
          _IntercessorsSection(request: r),
        ],
        if (wall != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('prayer-detail-wall'),
            padding: const EdgeInsets.all(16),
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.prayerWallLine(wallStatusLabel(l10n, wall, noChurch: !r.hasChurch)), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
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
            onPressed: _busy
                ? null
                : () async {
                    final overlay = Overlay.maybeOf(context, rootOverlay: true);
                    final done = await showTestimonySheet(context, request: r, mode: TestimonySheetMode.answer);
                    if (done) showBanner(null, l10n.prayerAnsweredThanks, kind: BannerKind.success, overlay: overlay);
                  },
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


/// « Mon église », « Intercesseurs » ou « Mon église + intercesseurs ».
String destinationLabel(AppLocalizations l10n, PrayerRequest r) {
  if (!r.hasChurch) return l10n.prayerMineToIntercessors;
  return r.toIntercessors ? l10n.prayerMineChurchAndIntercessors(r.church.name) : r.church.name;
}

/// « Ils prient pour vous » : les intercesseurs engagés sur ma demande.
class _IntercessorsSection extends ConsumerWidget {
  const _IntercessorsSection({required this.request});
  final PrayerRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final intercessors = request.intercessors;
    return Column(key: const ValueKey('prayer-detail-intercessors'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Semantics(header: true, child: Text(l10n.interYoursTitle, style: AppText.headline)),
      ),
      if (intercessors.isEmpty)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Text(l10n.interYoursEmpty, key: const ValueKey('intercessors-empty'), style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        )
      else
        for (final i in intercessors) Padding(padding: const EdgeInsets.only(bottom: 10), child: PrayerIntercessorCard(intercessor: i, requestId: request.id)),
      // Historique des prières et notification à chaque prière
      if (intercessors.isNotEmpty)
        InsetGroup(margin: EdgeInsets.zero, children: [
          InsetRow(
            key: const ValueKey('prayer-log-open'),
            icon: CupertinoIcons.clock_fill,
            iconColor: c.accent,
            title: l10n.prayerLogTitle,
            onTap: () => context.push('/prayers/${request.id}/log'),
          ),
          if (request.status.isOpen)
            InsetRow(
              title: l10n.prayerNotifyEach,
              subtitle: l10n.prayerNotifyEachHint,
              chevron: false,
              trailing: CupertinoSwitch(
                key: const ValueKey('switch-notify'),
                value: request.notifyOnPrayer,
                activeTrackColor: c.accent,
                onChanged: (v) async {
                  try {
                    await ref.read(myPrayersProvider.notifier).setNotify(request.id, v);
                  } catch (e) {
                    if (context.mounted) showBanner(context, friendlyMessage(e), kind: BannerKind.notice);
                  }
                },
              ),
            ),
        ]),
      // Exaucée sans témoignage : l'offrande n'est possible qu'après le témoignage
      if (intercessors.isNotEmpty && request.status == PrayerStatus.answered && request.testimony == null)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(l10n.interOfferNeedTestimony, key: const ValueKey('offer-need-testimony'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ),
    ]);
  }
}
