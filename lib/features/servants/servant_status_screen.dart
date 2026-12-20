import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_widgets.dart';

/// Suivi de la demande (tant que le profil n'est pas validé) : statut, motif de refus avec bouton
/// pour corriger, identité à envoyer ou à renvoyer.
class ServantStatusScreen extends ConsumerWidget {
  const ServantStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final profile = me == null ? null : ref.watch(servantProfileProvider);
    final p = profile?.value;

    Widget body;
    if (me == null) {
      body = PinnedScrollBody(storageKey: 'servant-status-guest', slivers: [
        SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.lock_fill, title: l10n.prayerMineGuestTitle, action: l10n.prayerSignIn, onAction: () => context.push('/login'))),
      ]);
    } else if (profile!.isLoading && p == null) {
      body = const PinnedScrollBody(storageKey: 'servant-status-loading', slivers: [SliverToBoxAdapter(child: PrayerListSkeleton(count: 2))]);
    } else if (p == null) {
      body = PinnedScrollBody(storageKey: 'servant-status-error', slivers: [
        SliverToBoxAdapter(
          child: profile.hasError
              ? ErrorView(error: profile.error!, onRetry: () => ref.invalidate(servantProfileProvider))
              : EmptyState(
                  icon: CupertinoIcons.person_crop_circle_badge_plus,
                  title: l10n.servantApplyTitle,
                  action: l10n.servantProfileBecome,
                  onAction: () => context.pushReplacement('/servant-apply')),
        ),
      ]);
    } else {
      body = PinnedScrollBody(
        storageKey: 'servant-status',
        onRefresh: () => ref.read(servantProfileProvider.notifier).reload(),
        slivers: [SliverToBoxAdapter(child: _StatusBody(profile: p))],
      );
    }

    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(l10n.servantStatusTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.tint(c.label))),
      ),
      body: body,
    );
  }
}

class _StatusBody extends ConsumerWidget {
  const _StatusBody({required this.profile});
  final ServantProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = profile;
    final (icon, title, text) = switch (p.status) {
      ServantStatus.rejected => (CupertinoIcons.info_circle_fill, l10n.servantRejectedTitle, l10n.servantRejectedText),
      ServantStatus.pending => (CupertinoIcons.hourglass, l10n.servantPendingTitle, l10n.servantPendingText),
      _ => (CupertinoIcons.checkmark_seal_fill, l10n.servantSpaceTitle, l10n.servantApprovedText),
    };
    final note = p.verificationNote;
    final id = p.identity;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          key: ValueKey('servant-status-${p.status.api}'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 22, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppText.headline)),
            ]),
            const SizedBox(height: 8),
            Text(text, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
            if ((note ?? '').isNotEmpty && p.status == ServantStatus.rejected) ...[
              const SizedBox(height: 10),
              Text(l10n.servantReason(note!), key: const ValueKey('servant-note'), style: AppText.subheadlineEmphasized.copyWith(height: 1.4)),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        _Summary(profile: p),
        const SizedBox(height: 14),
        _IdentityCard(identity: id),
        const SizedBox(height: 16),
        if (p.status.hasSpace)
          PrimaryButton(key: const ValueKey('servant-open-space'), label: l10n.servantOpenSpace, onPressed: () => context.go('/space'))
        else ...[
          if (p.status == ServantStatus.rejected)
            PrimaryButton(key: const ValueKey('servant-fix'), label: l10n.servantFix, onPressed: () => context.push('/servant-edit')),
          if (id.needsSending) ...[
            const SizedBox(height: 10),
            if (p.status == ServantStatus.rejected)
              SecondaryButton(
                key: const ValueKey('servant-send-id'),
                label: id.rejected ? l10n.servantIdResend : l10n.servantIdSend,
                onPressed: () => context.push('/servant-kyc'),
              )
            else
              PrimaryButton(
                key: const ValueKey('servant-send-id'),
                label: id.rejected ? l10n.servantIdResend : l10n.servantIdSend,
                onPressed: () => context.push('/servant-kyc'),
              ),
          ],
        ],
      ]),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.profile});
  final ServantProfile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = profile;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(children: [
        Avatar(seed: p.id, name: p.displayName, imageUrl: p.photoUrl, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 3),
            Align(alignment: AlignmentDirectional.centerStart, child: ServantTypeBadge(type: p.type, small: true)),
          ]),
        ),
      ]),
    );
  }
}

/// Où en est l'identité : vérifiée, reprise d'intercesseur, en cours, refusée (motif), à envoyer.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.identity});
  final ServantIdentity identity;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final id = identity;
    final (icon, label) = id.verified
        ? (CupertinoIcons.checkmark_seal_fill, id.fromIntercessor ? l10n.servantIdFromIntercessor : l10n.servantIdVerified)
        : id.pending
            ? (CupertinoIcons.hourglass, l10n.servantIdPending)
            : id.rejected
                ? (CupertinoIcons.exclamationmark_circle_fill, l10n.servantIdRejected)
                : (CupertinoIcons.person_crop_square, l10n.servantIdMissing);
    return Container(
      key: const ValueKey('servant-identity'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 20, color: id.rejected ? c.danger : c.accentText),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: AppText.subheadlineEmphasized)),
        ]),
        if (id.rejected && (id.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(l10n.servantReason(id.note!), key: const ValueKey('servant-identity-note'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ],
      ]),
    );
  }
}
