import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/i18n.dart';
import '../../core/lives/live_alerts.dart';
import '../../core/lives/live_models.dart';
import '../../core/lives/lives_state.dart';
import '../../core/storage/local_store.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';

/// Ouvre l'écran d'un direct.
void openLive(BuildContext context, String id) => context.push('/live/$id');

/// Date d'un direct à venir : « Aujourd'hui · 19:00 », « Demain · 10:00 », « sam. 20 déc. · 10:00 ».
String formatLiveDate(DateTime? at, {DateTime? now}) {
  final l10n = AppLanguage.l10n;
  if (at == null) return l10n.liveSoon;
  final local = at.toLocal();
  final today = now ?? DateTime.now();
  final days = DateTime(local.year, local.month, local.day).difference(DateTime(today.year, today.month, today.day)).inDays;
  final locale = AppLanguage.intlLocale;
  final time = (AppLanguage.current == 'en' ? DateFormat.jm(locale) : DateFormat('HH:mm', locale)).format(local);
  final day = switch (days) {
    0 => l10n.liveToday,
    1 => l10n.liveTomorrow,
    _ => DateFormat(AppLanguage.current == 'en' ? 'EEE, MMM d' : 'EEE d MMM', locale).format(local),
  };
  return l10n.liveDateTime(day, time);
}

/// Badge « LIVE » rouge ; son point blanc pulse doucement (immobile si « Réduire les animations »).
class LiveBadge extends StatefulWidget {
  const LiveBadge({super.key, this.small = false});
  final bool small;

  @override
  State<LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: AppMotion.pulsePeriod);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _pulse.value = 1;
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = widget.small ? 5.0 : 6.0;
    // Pastille de taille fixe : elle grandit peu avec la taille du texte
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Semantics(
        label: context.l10n.liveOnAir,
        excludeSemantics: true,
        child: Container(
          key: const ValueKey('live-badge'),
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 5 : 7, vertical: widget.small ? 1.5 : 2.5),
          decoration: ShapeDecoration(color: AppColors.live, shape: AppRadius.shape(AppRadius.xs)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: Tween<double>(begin: 0.35, end: 1).animate(_pulse),
                child: Container(
                  width: dot,
                  height: dot,
                  decoration: const BoxDecoration(color: AppColors.onMedia, shape: BoxShape.circle),
                ),
              ),
              SizedBox(width: widget.small ? 3 : 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    context.l10n.liveBadgeLabel,
                    maxLines: 1,
                    style: (widget.small ? AppText.caption2 : AppText.caption1).copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: AppColors.onMedia,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar d'église entouré de rouge avec le badge LIVE dessous, quand l'église est en direct.
class LiveAvatarRing extends StatelessWidget {
  const LiveAvatarRing({super.key, required this.live, required this.size, required this.child});
  final bool live;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!live) return child;
    return SizedBox(
      width: size,
      height: size + 6,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.live, width: 2),
            ),
            child: FittedBox(child: child),
          ),
          // Pastille centrée sur le bas de l'avatar, au plus 6 pt plus large que lui (réduite sinon)
          Positioned(
            left: -6,
            right: -6,
            bottom: 0,
            child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: LiveBadge(small: size <= 72))),
          ),
        ],
      ),
    );
  }
}

/// Logo d'église qui indique si elle est en direct : anneau rouge + pastille « EN DIRECT »
/// chevauchant le bas, et toucher le logo ouvre le direct (sinon, rien : le parent agit).
/// À utiliser pour les logos d'au moins 40 pt. Libellé : « <Église>, en direct ».
class LiveOrgAvatar extends ConsumerWidget {
  const LiveOrgAvatar({
    super.key,
    required this.orgId,
    required this.name,
    this.acronym,
    this.imageUrl,
    this.size = 48,
    this.catalogFlag = false,
    this.semantics = true,
  });
  final String orgId;
  final String name;
  final String? acronym;
  final String? imageUrl;
  final double size;

  /// `isLive` du catalogue, avant la première réponse des directs.
  final bool catalogFlag;

  /// false : le parent fournit déjà le libellé sémantique.
  final bool semantics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = OrgAvatar(seed: orgId, name: name, acronym: acronym, imageUrl: imageUrl, size: size);
    final live = ref.watch(orgLiveProvider(orgId));
    if (live == null && !orgIsLive(ref, orgId, catalogFlag: catalogFlag)) return avatar;
    Widget ring = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: live == null ? null : () => openLive(context, live.id),
      child: LiveAvatarRing(live: true, size: size, child: avatar),
    );
    if (semantics) {
      ring = Semantics(
        button: live != null,
        label: context.l10n.liveOrgOnAirSemantics(name),
        excludeSemantics: true,
        child: ring,
      );
    }
    return ring;
  }
}

/// Rangée « En direct » de l'accueil (rien s'il n'y a aucun direct) puis « À venir » compact.
class HomeLiveSections extends ConsumerWidget {
  const HomeLiveSections({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(livesProvider);
    final follows = ref.watch(followsProvider).map((o) => o.id).toSet();
    final live = state.live;
    final soon = DateTime.now().add(const Duration(days: 7));
    // À venir : églises suivies d'abord, dans les 7 jours, 3 au plus
    final upcoming = state.upcoming.where((l) => l.scheduledAt == null || l.scheduledAt!.isBefore(soon)).toList()
      ..sort((a, b) => (follows.contains(a.org.id) ? 0 : 1).compareTo(follows.contains(b.org.id) ? 0 : 1));
    if (live.isEmpty && upcoming.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (live.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SectionTitle(context.l10n.liveOnAir, compact: true)),
          SingleChildScrollView(
            key: const ValueKey('home-live-row'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < live.length; i++) ...[if (i > 0) const SizedBox(width: 12), LiveCard(live: live[i])],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        if (upcoming.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SectionTitle(context.l10n.liveUpcoming, compact: true)),
          for (final l in upcoming.take(3)) UpcomingLiveRow(live: l),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Carte d'un direct en cours : vignette (dégradé de l'église, logo, LIVE, plateforme), titre, église.
class LiveCard extends StatelessWidget {
  const LiveCard({super.key, required this.live, this.width = 220});
  final LivePublic live;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: context.l10n.liveInAppNotice(live.org.name, live.title),
      excludeSemantics: true,
      child: Pressable(
        scale: 0.97,
        onTap: () => openLive(context, live.id),
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: DecoratedBox(
                  decoration: ShapeDecoration(gradient: AppColors.coverGradientFor(live.org.id), shape: AppRadius.shape(AppRadius.md)),
                  child: Stack(
                    children: [
                      Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.onMedia, width: 2),
                          ),
                          child: OrgAvatar(
                            seed: live.org.id,
                            name: live.org.name,
                            acronym: live.org.acronym,
                            imageUrl: live.org.logoUrl,
                            size: 52,
                          ),
                        ),
                      ),
                      const Positioned(left: 8, top: 8, child: LiveBadge()),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.15,
                          child: MediaBadge(child: Text(live.platform.label, style: AppText.caption2Emphasized)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(live.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(height: 1.25)),
              const SizedBox(height: 2),
              OrgName(live.org.name, acronym: live.org.acronym, style: AppText.footnote.tint(c.secondaryLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne compacte d'un direct à venir : logo, titre, « MIPVR · Demain · 10:00 », « Me prévenir ».
class UpcomingLiveRow extends StatelessWidget {
  const UpcomingLiveRow({super.key, required this.live});
  final LivePublic live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 8, 5),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              scale: 0.98,
              onTap: () => openLive(context, live.id),
              child: Row(
                children: [
                  OrgAvatar(seed: live.org.id, name: live.org.name, acronym: live.org.acronym, imageUrl: live.org.logoUrl, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          live.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.subheadlineEmphasized.copyWith(height: 1.25),
                        ),
                        Text(
                          '${live.org.shortName} · ${formatLiveDate(live.scheduledAt)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.footnote.tint(c.secondaryLabel).tabular,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          RemindButton(live: live, iconOnly: true),
        ],
      ),
    );
  }
}

/// « Me prévenir » : rappel 10 min avant le direct (demande l'autorisation des notifications).
class RemindButton extends ConsumerWidget {
  const RemindButton({super.key, required this.live, this.iconOnly = false});
  final LivePublic live;
  final bool iconOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    // Dépendances de « willRemind » : le bouton se met à jour quand elles changent
    ref.watch(liveRemindersProvider);
    ref.watch(followsProvider);
    ref.watch(localChurchProvider);
    ref.watch(settingsProvider);
    final alerts = ref.read(liveAlertsProvider);
    final on = alerts.willRemind(live);
    final l10n = context.l10n;
    final label = on ? l10n.liveReminderSet : l10n.liveRemindMe;

    Future<void> tap() async {
      final explicit = ref.read(liveRemindersProvider).contains(live.id);
      if (on && !explicit) {
        showBanner(context, l10n.liveFollowingReminder(live.org.shortName));
        return;
      }
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      final granted = await alerts.toggleReminder(live);
      if (explicit) return;
      showBanner(
        null,
        granted
            ? l10n.liveReminderConfirmed
            : l10n.liveReminderNeedsPermission,
        kind: granted ? BannerKind.success : BannerKind.notice,
        overlay: overlay,
      );
    }

    final icon = Icon(on ? CupertinoIcons.bell_fill : CupertinoIcons.bell, size: 20, color: on ? c.accentText : c.label);
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: CupertinoButton(
        key: ValueKey('remind-${live.id}'),
        padding: EdgeInsets.symmetric(horizontal: iconOnly ? 8 : 0),
        minimumSize: const Size(44, 44),
        onPressed: tap,
        child: iconOnly
            ? icon
            : Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: ShapeDecoration(color: on ? c.accentSoft : c.fill, shape: const StadiumBorder()),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    icon,
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: on ? c.accentText : c.label),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Bandeau « En direct maintenant » d'une page d'église (vers l'écran du direct).
class OrgLiveBanner extends StatelessWidget {
  const OrgLiveBanner({super.key, required this.live});
  final LivePublic live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: context.l10n.liveNowSemantics(live.title),
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () => openLive(context, live.id),
        child: Container(
          key: const ValueKey('org-live-banner'),
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: c.secondaryBackground,
            shape: AppRadius.shape(AppRadius.md, side: const BorderSide(color: AppColors.live, width: 1.2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.live, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          context.l10n.liveNow,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption1Emphasized.copyWith(color: AppColors.live),
                        ),
                      ),
                    ]),
                    Text(live.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // « Regarder » : bouton visible (toute la carte est touchable)
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: ShapeDecoration(color: AppColors.live, shape: AppRadius.shape(AppRadius.pill)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(CupertinoIcons.play_fill, size: 12, color: AppColors.onMedia),
                  const SizedBox(width: 4),
                  Text(context.l10n.liveWatchAction,
                      maxLines: 1, style: AppText.footnoteEmphasized.copyWith(color: AppColors.onMedia)),
                ]),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
