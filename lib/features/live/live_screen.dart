import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/lives/live_alerts.dart';
import '../../core/lives/live_models.dart';
import '../../core/lives/lives_state.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/video_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../player/leave_player.dart';
import '../player/playback_sheets.dart' show SeedPill;
import 'live_embed.dart';
import '../../core/i18n/i18n.dart';
import 'live_widgets.dart';

/// Ouvre la plateforme du direct (app YouTube / Facebook / TikTok, sinon le navigateur).
Future<void> openLiveExternally(LivePublic live) async {
  final uri = Uri.tryParse(live.url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Cible d'une semence faite pendant un direct : l'église (et sa branche) qui diffuse.
Teaching liveSeedTarget(LivePublic live) => Teaching(
  id: 'live-${live.id}',
  title: live.title,
  description: live.description,
  bibleReferences: const [],
  preacher: Person(id: '', name: live.org.name),
  branchId: live.branch?.id ?? '',
  branchName: live.branch?.name ?? live.org.shortName,
  org: live.org.toSummary(),
  mediaKind: 'VIDEO',
);

/// Adresse de la page d'une église vue dans un direct : fournie par l'API, sinon celle d'une
/// église suivie, sinon cherchée dans le catalogue (null si introuvable).
Future<String?> resolveLiveOrgSlug(WidgetRef ref, LiveOrg org) async {
  if (org.slug?.isNotEmpty ?? false) return org.slug;
  final followed = ref.read(followsProvider).where((o) => o.id == org.id && o.slug.isNotEmpty).firstOrNull;
  if (followed != null) return followed.slug;
  try {
    final page = await ref.read(catalogProvider).organizations(search: org.name, limit: 10);
    return page.items.where((o) => o.id == org.id).firstOrNull?.slug;
  } catch (_) {
    return null;
  }
}

/// Écran d'un direct (/live/:id) : lecteur YouTube / Facebook intégré en 16:9 (lecture
/// automatique, plein écran possible ; en cas d'échec, « Regarder sur YouTube »), carte
/// « Rejoindre le live sur TikTok », ou compte à rebours d'un direct à venir. Dessous :
/// l'église (Suivre, Semer toujours visibles), le titre, la description et « Partager ».
/// Le direct s'arrête quand on quitte l'écran ; la lecture Eclesify en cours est mise en pause.
class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  bool _embedFailed = false;
  bool _pausedAppMedia = false;

  /// Dernier état connu du direct (gardé quand il se termine pendant qu'on le regarde).
  LivePublic? _last;
  late final WatchingLiveNotifier _watching = ref.read(watchingLiveProvider.notifier);

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) _watching.set(widget.id);
    });
  }

  @override
  void dispose() {
    final id = widget.id;
    final watching = _watching;
    Future.microtask(() => watching.clear(id));
    super.dispose();
  }

  /// Un direct démarre à l'écran : l'audio ou la vidéo Eclesify en cours se met en pause.
  void _pauseAppMedia() {
    if (_pausedAppMedia) return;
    _pausedAppMedia = true;
    Future.microtask(() {
      if (!mounted) return;
      if (ref.exists(playerProvider)) ref.read(playerProvider.notifier).pause();
      if (ref.exists(videoProvider)) ref.read(videoProvider.notifier).pause();
    });
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Le direct connu du temps réel (mis à jour en direct) prime sur celui chargé à l'ouverture
    final known = ref.watch(livesProvider.select((s) => s.byId[widget.id]));
    final ended = ref.watch(livesProvider.select((s) => s.ended.contains(widget.id)));
    // Chargé depuis l'API seulement s'il n'a jamais été connu (un direct terminé garde ses infos)
    final detail = known == null && _last == null ? ref.watch(liveDetailProvider(widget.id)) : null;
    final live = known ?? detail?.value ?? _last;
    _last = live;

    Widget body;
    if (live == null) {
      body = detail?.hasError ?? false
          ? Column(
              children: [
                _TopBar(onClose: _close),
                Expanded(
                  child: ErrorView(error: detail!.error!, onRetry: () => ref.invalidate(liveDetailProvider(widget.id))),
                ),
              ],
            )
          : Column(
              children: [
                _TopBar(onClose: _close),
                const Expanded(child: _LiveSkeleton()),
              ],
            );
    } else {
      final isEnded = ended || live.isEnded;
      final showsEmbed = live.isLive && !isEnded && live.embeddable && !_embedFailed;
      if (showsEmbed || (live.isLive && !isEnded)) _pauseAppMedia();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(onClose: _close, live: live, ended: isEnded),
          // Zone du lecteur, 16:9, toujours sur fond noir
          ColoredBox(
            color: AppColors.videoBackground,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: showsEmbed
                  ? ref.watch(liveEmbedBuilderProvider)(live, () {
                      if (mounted) setState(() => _embedFailed = true);
                    })
                  : _PlayerPlaceholder(live: live, ended: isEnded, embedFailed: _embedFailed),
            ),
          ),
          Expanded(
            child: _LiveInfo(live: live, ended: isEnded),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: c.background,
      body: ColoredBox(
        color: AppColors.videoBackground,
        child: SafeArea(
          bottom: false,
          child: ColoredBox(color: c.background, child: body),
        ),
      ),
    );
  }
}

/// Barre du haut (fond noir, comme le lecteur vidéo) : fermer, état du direct.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onClose, this.live, this.ended = false});
  final VoidCallback onClose;
  final LivePublic? live;
  final bool ended;

  @override
  Widget build(BuildContext context) {
    final l = live;
    return ColoredBox(
      color: AppColors.videoBackground,
      child: SizedBox(
        height: 48,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            children: [
              const SizedBox(width: 4),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: onClose,
                child: Icon(CupertinoIcons.chevron_down, color: AppColors.onMedia, size: 24, semanticLabel: context.l10n.commonClose),
              ),
              const Spacer(),
              if (l != null && l.isLive && !ended)
                const LiveBadge()
              else if (l != null)
                MediaBadge(child: Text(ended || l.isEnded ? context.l10n.liveEnded : context.l10n.liveUpcoming, style: AppText.caption1Emphasized)),
              const SizedBox(width: 12),
              if (l != null)
                Flexible(
                  child: Text(
                    l.platform.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote.tint(AppColors.onMediaSecondary),
                  ),
                ),
              const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// À la place du lecteur : direct à venir (compte à rebours), terminé, sur TikTok ou lecture
/// intégrée impossible.
class _PlayerPlaceholder extends StatelessWidget {
  const _PlayerPlaceholder({required this.live, required this.ended, required this.embedFailed});
  final LivePublic live;
  final bool ended;
  final bool embedFailed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final platform = live.platform.label;
    final (IconData icon, String title, String? subtitle, String? action) = switch (live) {
      _ when ended => (
        CupertinoIcons.checkmark_circle,
        l10n.liveEndedTitle,
        l10n.liveEndedMessage,
        live.url.isEmpty ? null : l10n.liveReplayOn(platform),
      ),
      LivePublic(isScheduled: true) => (CupertinoIcons.clock, l10n.liveStartsSoon, formatLiveDate(live.scheduledAt), null),
      LivePublic(platform: LivePlatform.tiktok) => (
        CupertinoIcons.play_rectangle,
        l10n.liveOnTikTok,
        null,
        l10n.liveJoinTikTok,
      ),
      _ => (
        CupertinoIcons.play_rectangle,
        embedFailed ? l10n.liveEmbedFailed : l10n.liveWatchedOn(platform),
        embedFailed ? l10n.liveEmbedFailedMessage(platform) : null,
        l10n.liveWatchOn(platform),
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppColors.coverGradientFor(live.org.id)),
      child: ColoredBox(
        color: AppColors.mediaScrimLight,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 30, color: AppColors.onMedia),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      key: const ValueKey('live-placeholder-title'),
                      textAlign: TextAlign.center,
                      style: AppText.headline.tint(AppColors.onMedia),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle, textAlign: TextAlign.center, style: AppText.footnote.tint(AppColors.onMediaSecondary).tabular),
                    ],
                    if (action != null) ...[
                      const SizedBox(height: 12),
                      CupertinoButton(
                        key: const ValueKey('live-external'),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        minimumSize: const Size(0, 40),
                        color: live.platform == LivePlatform.tiktok || embedFailed || ended ? AppColors.onMedia : AppColors.mediaScrim,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        onPressed: () => openLiveExternally(live),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.arrow_up_right_square,
                              size: 18,
                              color: live.platform == LivePlatform.tiktok || embedFailed || ended
                                  ? AppColors.videoBackground
                                  : AppColors.onMedia,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                action,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                style: AppText.subheadline.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: live.platform == LivePlatform.tiktok || embedFailed || ended
                                      ? AppColors.videoBackground
                                      : AppColors.onMedia,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sous le lecteur : église (Suivre, Semer), titre, date, actions, description.
class _LiveInfo extends ConsumerWidget {
  const _LiveInfo({required this.live, required this.ended});
  final LivePublic live;
  final bool ended;

  Future<void> _openOrg(BuildContext context, WidgetRef ref) async {
    final slug = await resolveLiveOrgSlug(ref, live.org);
    if (!context.mounted) return;
    if (slug == null || slug.isEmpty) {
      showBanner(context, context.l10n.liveOrgPageUnavailable(live.org.shortName));
      return;
    }
    leavePlayerTo(context, () => context.openOrg(slug), '/explore/org/$slug');
  }

  Future<void> _toggleFollow(BuildContext context, WidgetRef ref, bool following) async {
    if (!following && !await requireLogin(context, ref, reason: context.l10n.orgFollowLoginReason(live.org.name))) return;
    final slug = following ? null : await resolveLiveOrgSlug(ref, live.org);
    toggleOrgFollow(ref, live.org.toSummary(slug: slug));
  }

  Future<void> _share() async {
    final l10n = AppLanguage.l10n;
    final when = live.isScheduled ? ' (${formatLiveDate(live.scheduledAt)})' : '';
    final lead = live.isLive ? l10n.liveShareIsLive(live.org.name) : l10n.liveShareScheduled(live.org.name, when);
    await SharePlus.instance.share(ShareParams(text: l10n.liveShareText(lead, live.title, live.url), subject: live.title));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final following = ref.watch(followsProvider).any((o) => o.id == live.org.id);
    final description = live.description?.trim() ?? '';
    final meta = [
      if (live.branch != null && live.branch!.name.isNotEmpty) live.branch!.name,
      if (live.isLive && live.startedAt != null) l10n.liveStarted(formatAgo(live.startedAt)),
      if (live.isScheduled) formatLiveDate(live.scheduledAt),
      l10n.liveOnPlatform(live.platform.label),
    ].join(' · ');

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        // Église + Suivre + Faire un don (toujours visibles, juste sous le lecteur)
        LayoutBuilder(
          builder: (context, box) {
            // Avatar + 80 pt de nom au moins + Suivre + Faire un don ; sinon pastille ronde
            final narrow = box.maxWidth < 54 + 80 + 8 + compactFollowWidth(context) + 8 + SeedPill.fullWidth(context);
            return Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: l10n.liveSeeChurch(live.org.name),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openOrg(context, ref),
                      child: Row(
                        children: [
                          LiveAvatarRing(
                            live: live.isLive && !ended,
                            size: 44,
                            child: OrgAvatar(
                              seed: live.org.id,
                              name: live.org.name,
                              acronym: live.org.acronym,
                              imageUrl: live.org.logoUrl,
                              size: 40,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OrgName(
                              live.org.name,
                              acronym: live.org.acronym,
                              style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 8),
                      FollowButton(compact: true, following: following, onPressed: () => _toggleFollow(context, ref, following)),
                      const SizedBox(width: 8),
                      SeedPill(
                        iconOnly: narrow,
                        onPressed: () {
                          final t = liveSeedTarget(live);
                          context.push('/seed/${t.id}', extra: t);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          live.title,
          key: const ValueKey('live-title'),
          style: AppText.title3.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(meta, style: AppText.footnote.tint(c.secondaryLabel).tabular),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (live.isScheduled && !ended) RemindButton(live: live),
            _PillButton(icon: CupertinoIcons.share, label: l10n.commonShare, onPressed: _share),
            if (live.isLive && !ended && live.platform != LivePlatform.tiktok)
              _PillButton(
                icon: CupertinoIcons.arrow_up_right_square,
                label: l10n.liveOpenIn(live.platform.label),
                onPressed: () => openLiveExternally(live),
              ),
          ],
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
            child: Text(description, style: AppText.subheadline.copyWith(height: 1.45)),
          ),
        ],
      ],
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 44),
      onPressed: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: ShapeDecoration(color: c.fill, shape: const StadiumBorder()),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: c.label),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Squelette de l'écran pendant le chargement : lecteur 16:9, église, titre.
class _LiveSkeleton extends StatelessWidget {
  const _LiveSkeleton();

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBox(aspectRatio: 16 / 9, radius: 0),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SkeletonBox.circle(size: 40),
                  const SizedBox(width: 10),
                  Expanded(child: SkeletonText(style: AppText.subheadline, widthFactor: 0.6)),
                  const SizedBox(width: 8),
                  const SkeletonBox(width: 76, height: 32, radius: 16),
                ],
              ),
              const SizedBox(height: 14),
              SkeletonText(style: AppText.title3, lines: 2, widthFactor: 0.95),
              const SizedBox(height: 6),
              SkeletonText(style: AppText.footnote, widthFactor: 0.5),
            ],
          ),
        ),
      ],
    ),
  );
}
