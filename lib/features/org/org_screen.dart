import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/api/shop.dart' show orgShopCountProvider, orgShopProvider;
import '../../core/i18n/i18n.dart';
import '../../core/lives/lives_state.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/logo_refresh.dart';
import '../../ui/page.dart';
import '../../ui/async_fade.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../live/live_widgets.dart';
import '../common/teaching_tiles.dart';
import '../preacher/preacher_screen.dart' show channelStats;
import '../common/page_skeletons.dart';
import '../prayer/prayer_form_screen.dart' show openPrayerForm;
import '../shop/shop_tab.dart';

/// Page d'une église (le garant) : logo, nom, badge vérifié, sigle, branches, abonnés, Suivre,
/// église locale ; onglets Messages / Séries / Pasteurs / À propos (masqués s'ils sont vides).
/// L'en-tête se replie en défilant, les onglets restent collés en haut ; seule la liste de l'onglet actif défile.
class OrgScreen extends ConsumerStatefulWidget {
  const OrgScreen({super.key, required this.slug, this.initialTab});
  final String slug;

  /// Onglet ouvert d'abord (« shop » : la boutique) ; messages par défaut.
  final String? initialTab;
  @override
  ConsumerState<OrgScreen> createState() => _OrgScreenState();
}

class _OrgScreenState extends ConsumerState<OrgScreen> {
  late String _tab = widget.initialTab ?? 'messages';

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(organizationProvider(widget.slug));
    final l10n = context.l10n;
    return detail.whenFade(
      // Squelette : même disposition (en-tête et segments en haut, liste dessous), sans défilement
      loading: () => const FixedHeaderPage(
        body: SingleChildScrollView(physics: NeverScrollableScrollPhysics(), primary: false, child: ChannelSkeleton(kind: ChannelKind.org)),
      ),
      error: (e, _) => FixedHeaderPage(
        body: PinnedScrollBody(
          storageKey: 'org-error',
          slivers: [SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(organizationProvider(widget.slug))))],
        ),
      ),
      data: (d) {
        final org = d.org;
        final teachings = ref.watch(orgTeachingsProvider(org.id));
        final list = teachings.value ?? const <Teaching>[];
        // Pasteurs : fournis par l'API, sinon déduits des messages
        final preachers = d.preachers.isNotEmpty ? d.preachers : {for (final t in list) t.preacher.id: t.preacher}.values.toList();
        final tabs = {
          'messages': l10n.orgTabMessages,
          if (d.series.isNotEmpty) 'series': l10n.orgTabSeries,
          if (preachers.isNotEmpty) 'preachers': l10n.orgTabPastors,
          if (ref.watch(orgShopCountProvider(widget.slug)) > 0) 'shop': l10n.orgTabShop,
          'about': l10n.orgTabAbout,
        };
        final tab = tabs.containsKey(_tab) ? _tab : 'messages';
        // En-tête repliable ; onglets collés en haut ; seule la liste de l'onglet actif défile dessous
        // (position gardée par onglet)
        return CollapsingHeaderPage(
          header: _OrgHeader(detail: d, latest: list.firstOrNull),
          tabs: Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Segmented<String>(value: tab, segments: tabs, onChanged: (v) => setState(() => _tab = v)),
          ),
          bodyBuilder: (ctx) => PinnedScrollBody(
            key: ValueKey('org-tab-$tab'),
            storageKey: 'org-${widget.slug}-$tab',
            slivers: [
              // Tirer pour actualiser : reçu par la liste de l'onglet (sous les onglets collés)
              LogoSliverRefreshControl(onRefresh: () async {
                ref.invalidate(organizationProvider(widget.slug));
                ref.invalidate(orgTeachingsProvider(org.id));
                ref.invalidate(orgMessagesProvider(org.id));
                ref.invalidate(orgShopProvider);
                await ref.read(organizationProvider(widget.slug).future).catchError((_) => d);
              }),
              SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(ctx)),
              ...switch (tab) {
                'messages' => [
                    SliverToBoxAdapter(child: _OrgLives(orgId: org.id)),
                    // Messages de l'église : ordre aléatoire de la visite (l'en-tête garde le plus récent)
                    ...ref.watch(orgMessagesProvider(org.id)).whenSlivers(
                      loading: () => [const SliverToBoxAdapter(child: TeachingListSkeleton())],
                      error: (e, _) => [SliverToBoxAdapter(child: ErrorView(error: e))],
                      data: (l) => l.isEmpty
                          ? [SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.mic, title: l10n.orgNoMessages))]
                          : [SliverList.list(children: [for (final t in l) TeachingRow(teaching: t)])],
                    ),
                  ],
                'series' => [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: Wrap(spacing: 12, runSpacing: 16, children: [
                          for (final s in d.series) SeriesCard(series: s, width: (MediaQuery.sizeOf(context).width - 44) / 2),
                        ]),
                      ),
                    ),
                  ],
                'preachers' => [
                    SliverToBoxAdapter(
                      child: InsetGroup(dividerIndent: 68, children: [
                        for (final p in preachers)
                          InsetRow(
                            leading: PreacherAvatar(person: p, size: 40),
                            title: p.fullName,
                            subtitle: p.title,
                            onTap: () => context.openPreacher(p.id),
                          ),
                      ]),
                    ),
                  ],
                'shop' => [ShopTabSlivers(slug: widget.slug)],
                _ => [SliverToBoxAdapter(child: _OrgAbout(detail: d))],
              },
            ],
          ),
        );
      },
    );
  }
}

/// En-tête compact et fixe d'une église : logo (anneau LIVE), nom ✓, chiffres sur une ligne,
/// Suivre / Écouter, puis « Mon église » (s'il y a plusieurs églises). La description complète
/// est dans « À propos » ; le direct et les directs à venir, en tête de l'onglet Messages.
class _OrgHeader extends ConsumerWidget {
  const _OrgHeader({required this.detail, this.latest});
  final OrgDetail detail;
  final Teaching? latest;

  static const logoSize = 64.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final org = detail.org;
    final following = ref.watch(followsProvider).any((o) => o.id == org.id);
    // Direct en cours (temps réel) ; avant sa réponse, l'indication du catalogue
    final live = ref.watch(orgLiveProvider(org.id));
    final isLive = orgIsLive(ref, org.id, catalogFlag: org.isLive);
    final localId = ref.watch(localChurchProvider)[org.id];
    final local = detail.branches.where((b) => b.id == localId).firstOrNull;
    final base = org.followerCount;
    final followers = base == null ? null : (base + (following ? 1 : 0) - ((org.followedByMe ?? false) ? 1 : 0)).clamp(0, 1 << 31);
    // Chiffres sur une ligne, du plus utile au moins utile (la fin s'efface si la place manque)
    final stats = [
      if (channelStats(followers: followers).isNotEmpty) channelStats(followers: followers),
      l10n.orgChurchCount(detail.branches.length),
      if (org.acronym != null && org.acronym!.isNotEmpty) org.acronym!,
      if (org.countryName != null) org.countryName!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Semantics(
            button: live != null,
            label: isLive ? l10n.liveOrgOnAirSemantics(org.name) : null,
            excludeSemantics: isLive,
            child: GestureDetector(
            onTap: live == null ? null : () => openLive(context, live.id),
            child: LiveAvatarRing(
              live: isLive,
              size: logoSize,
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.separator)),
                child: OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: logoSize),
              ),
            ),
          ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(org.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              // Badge vérifié (toujours visible, même si le nom est coupé), puis les chiffres
              Row(children: [
                const VerifiedBadge(size: 14),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(stats, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel).tabular),
                ),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FollowButton(
              following: following,
              onPressed: () async {
                if (!following && !await requireLogin(context, ref, reason: l10n.orgFollowLoginReason(org.name))) return;
                toggleOrgFollow(ref, org);
              },
            ),
          ),
          if (latest != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 44),
                color: c.fill,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onPressed: () => playAndOpen(context, ref, latest!),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.play_fill, size: 16, color: c.label),
                  const SizedBox(width: 6),
                  Flexible(child: Text(l10n.orgListen, maxLines: 1, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.label))),
                ]),
              ),
            ),
          ],
        ]),
        // Direct en cours (le plus récent) : bandeau « En direct maintenant … Regarder », visible sous tous les onglets
        if (live != null) ...[
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: OrgLiveBanner(live: live)),
        ],
        if (detail.branches.length > 1)
          // « Mon église » : une ligne fine (au lieu d'une cellule), touchée pour choisir
          Semantics(
            button: true,
            child: Pressable(
              key: const ValueKey('org-my-church'),
              onTap: () => showChurchChoice(context, ref, detail),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 36),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    Icon(CupertinoIcons.location_solid, size: 16, color: c.accentText),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${l10n.orgMyChurch} · ${local?.name ?? l10n.orgChoose}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.footnote.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(CupertinoIcons.chevron_right, size: 12, color: c.accentText),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// En tête de l'onglet Messages : directs à venir (rappel). Le direct en cours est dans l'en-tête.
class _OrgLives extends ConsumerWidget {
  const _OrgLives({required this.orgId});
  final String orgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final upcoming = ref.watch(livesProvider.select((s) => s.upcoming.where((l) => l.org.id == orgId).take(2).toList()));
    if (upcoming.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final l in upcoming)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
                  child: Row(children: [
                    Icon(CupertinoIcons.dot_radiowaves_left_right, size: 18, color: c.secondaryLabel),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => openLive(context, l.id),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l10n.orgUpcomingLive(formatLiveDate(l.scheduledAt)),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel).tabular),
                          Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
                        ]),
                      ),
                    ),
                    RemindButton(live: l, iconOnly: true),
                  ]),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _OrgAbout extends StatelessWidget {
  const _OrgAbout({required this.detail});
  final OrgDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Branches dans l'ordre de l'arbre (église mère puis rattachées)
    final ordered = <(BranchSummary, int)>[];
    void walk(String? parent, int depth) {
      for (final b in detail.branches.where((b) => b.parentId == parent)) {
        ordered.add((b, depth));
        walk(b.id, depth + 1);
      }
    }

    walk(null, 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Demander la prière à cette église (l'en-tête fixe reste léger)
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.md),
        child: InsetGroup(children: [
          InsetRow(
            key: const ValueKey('org-ask-prayer'),
            icon: CupertinoIcons.hand_raised_fill,
            title: context.l10n.prayerTitle,
            subtitle: context.l10n.prayerAskRowSubtitle,
            onTap: () => openPrayerForm(context, orgId: detail.org.id),
          ),
        ]),
      ),
      if (detail.org.description != null && detail.org.description!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Text(detail.org.description!, style: AppText.subheadline.copyWith(height: 1.45)),
        ),
      if (ordered.isNotEmpty)
        InsetGroup(
          header: context.l10n.orgChurchesHeader(ordered.length),
          footer: context.l10n.orgSeedsFooter,
          children: [
            for (final (b, depth) in ordered)
              Padding(
                padding: EdgeInsets.only(left: depth * 18.0),
                child: InsetRow(
                  icon: depth == 0 ? CupertinoIcons.building_2_fill : CupertinoIcons.arrow_turn_down_right,
                  iconColor: depth == 0 ? null : c.tertiaryLabel,
                  title: b.name,
                  subtitle: b.city,
                ),
              ),
          ],
        ),
    ]);
  }
}
