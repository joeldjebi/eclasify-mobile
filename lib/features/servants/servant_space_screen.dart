import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_widgets.dart';

/// Racine du 5ᵉ onglet « Mon espace » : ma carte, mes abonnés, ma page publique, la modification du
/// profil, ce qui arrive bientôt ; bandeau avec le motif et la demande de réactivation si suspendu.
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
      onRefresh: () => ref.read(servantProfileProvider.notifier).reload(),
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = widget.profile;
    final suspended = p.suspended;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (suspended) ...[
          _SuspendedBanner(profile: p, asking: _asking, onReactivate: _reactivate),
          const SizedBox(height: 14),
        ],
        Container(
          key: const ValueKey('servant-space-card'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Row(children: [
            Avatar(seed: p.id, name: p.displayName, imageUrl: p.photoUrl, size: 72),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Align(alignment: AlignmentDirectional.centerStart, child: ServantTypeBadge(type: p.type)),
                const SizedBox(height: 4),
                if (p.verified) const ServantVerifiedLabel(),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          key: const ValueKey('servant-space-followers'),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Row(children: [
            Icon(CupertinoIcons.person_2_fill, size: 20, color: c.accentText),
            const SizedBox(width: 10),
            Expanded(child: Text(l10n.servantFollowers(p.followers), style: AppText.headline.tabular)),
          ]),
        ),
        if (!suspended) ...[
          const SizedBox(height: 16),
          PrimaryButton(
            key: const ValueKey('servant-view-page'),
            label: l10n.servantViewPage,
            icon: CupertinoIcons.eye_fill,
            onPressed: () => context.push('/servants/${Uri.encodeComponent(p.slug.isEmpty ? p.id : p.slug)}'),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            key: const ValueKey('servant-edit-profile'),
            label: l10n.servantEditProfile,
            icon: CupertinoIcons.pencil,
            onPressed: () => context.push('/servant-edit'),
          ),
        ],
        const SizedBox(height: 20),
        Container(
          key: const ValueKey('servant-soon'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(CupertinoIcons.sparkles, size: 22, color: c.accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.servantSoonTitle, style: AppText.headline),
                const SizedBox(height: 4),
                Text(l10n.servantSoonBody, style: AppText.subheadline.copyWith(height: 1.45)),
              ]),
            ),
          ]),
        ),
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
