import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/lives/lives_state.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../live/live_widgets.dart';
import '../common/teaching_tiles.dart';
import '../preacher/preacher_screen.dart' show channelStats;
import '../common/page_skeletons.dart';

/// Page d'une église (le garant) : logo, nom, badge vérifié, sigle, branches, abonnés, Suivre,
/// église locale ; onglets Messages / Séries / Pasteurs / À propos (masqués s'ils sont vides).
class OrgScreen extends ConsumerStatefulWidget {
  const OrgScreen({super.key, required this.slug});
  final String slug;
  @override
  ConsumerState<OrgScreen> createState() => _OrgScreenState();
}

class _OrgScreenState extends ConsumerState<OrgScreen> {
  String _tab = 'messages';

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(organizationProvider(widget.slug));
    return detail.when(
      loading: () => const ChannelPage(title: 'Église', header: ChannelSkeleton(kind: ChannelKind.org), slivers: []),
      error: (e, _) => ChannelPage(
        title: 'Église',
        header: ErrorView(error: e, onRetry: () => ref.invalidate(organizationProvider(widget.slug))),
        slivers: const [],
      ),
      data: (d) {
        final org = d.org;
        final teachings = ref.watch(orgTeachingsProvider(org.id));
        final list = teachings.value ?? const <Teaching>[];
        // Pasteurs : fournis par l'API, sinon déduits des messages
        final preachers = d.preachers.isNotEmpty ? d.preachers : {for (final t in list) t.preacher.id: t.preacher}.values.toList();
        final tabs = {
          'messages': 'Messages',
          if (d.series.isNotEmpty) 'series': 'Séries',
          if (preachers.isNotEmpty) 'preachers': 'Pasteurs',
          'about': 'À propos',
        };
        final tab = tabs.containsKey(_tab) ? _tab : 'messages';
        return ChannelPage(
          title: org.shortName,
          onRefresh: () async {
            ref.invalidate(organizationProvider(widget.slug));
            ref.invalidate(orgTeachingsProvider(org.id));
            await ref.read(organizationProvider(widget.slug).future).catchError((_) => d);
          },
          header: _OrgHeader(detail: d, latest: list.firstOrNull),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Segmented<String>(value: tab, segments: tabs, onChanged: (v) => setState(() => _tab = v)),
              ),
            ),
            ...switch (tab) {
              'messages' => teachings.when(
                  loading: () => [const SliverToBoxAdapter(child: TeachingListSkeleton())],
                  error: (e, _) => [SliverToBoxAdapter(child: ErrorView(error: e))],
                  data: (l) => l.isEmpty
                      ? [const SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.mic, title: 'Aucun message publié pour le moment'))]
                      : [SliverList.list(children: [for (final t in l) TeachingRow(teaching: t)])],
                ),
              'series' => [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
              _ => [SliverToBoxAdapter(child: _OrgAbout(detail: d))],
            },
          ],
        );
      },
    );
  }
}

class _OrgHeader extends ConsumerWidget {
  const _OrgHeader({required this.detail, this.latest});
  final OrgDetail detail;
  final Teaching? latest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final org = detail.org;
    final following = ref.watch(followsProvider).any((o) => o.id == org.id);
    // Direct en cours (temps réel) ; avant sa réponse, l'indication du catalogue
    final live = ref.watch(orgLiveProvider(org.id));
    final isLive = orgIsLive(ref, org.id, catalogFlag: org.isLive);
    final upcoming = ref.watch(livesProvider.select((s) => s.upcoming.where((l) => l.org.id == org.id).take(2).toList()));
    final localId = ref.watch(localChurchProvider)[org.id];
    final local = detail.branches.where((b) => b.id == localId).firstOrNull;
    final base = org.followerCount;
    final followers = base == null ? null : (base + (following ? 1 : 0) - ((org.followedByMe ?? false) ? 1 : 0)).clamp(0, 1 << 31);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          GestureDetector(
            onTap: live == null ? null : () => openLive(context, live.id),
            child: LiveAvatarRing(
              live: isLive,
              size: 84,
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.separator)),
                child: OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: 84),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(org.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.title2.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const VerifiedBadge(size: 13),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('Ministère vérifié',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          [
            if (org.acronym != null && org.acronym!.isNotEmpty) org.acronym!,
            if (org.countryName != null) org.countryName!,
            '${detail.branches.length} ${detail.branches.length > 1 ? 'églises' : 'église'}',
            if (channelStats(followers: followers).isNotEmpty) channelStats(followers: followers),
          ].join(' · '),
          style: AppText.footnote.tint(c.secondaryLabel).tabular,
        ),
        if (org.description != null && org.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(org.description!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.45)),
        ],
        if (live != null) ...[
          const SizedBox(height: 12),
          OrgLiveBanner(live: live),
        ],
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 8),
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
                          Text('Direct · ${formatLiveDate(l.scheduledAt)}',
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
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FollowButton(
              following: following,
              onPressed: () async {
                if (!following && !await requireLogin(context, ref, reason: 'suivre ${org.name}')) return;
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
                borderRadius: BorderRadius.circular(999),
                onPressed: () => playAndOpen(context, ref, latest!),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.play_fill, size: 16, color: c.label),
                  const SizedBox(width: 6),
                  Flexible(child: Text('Écouter', maxLines: 1, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.label))),
                ]),
              ),
            ),
          ],
        ]),
        if (detail.branches.length > 1) ...[
          const SizedBox(height: 10),
          InsetGroup(
            margin: EdgeInsets.zero,
            children: [
              InsetRow(
                icon: CupertinoIcons.location_solid,
                title: 'Mon église',
                value: local?.name ?? 'Choisir',
                onTap: () => showChurchChoice(context, ref, detail),
              ),
            ],
          ),
        ],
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
      if (detail.org.description != null && detail.org.description!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Text(detail.org.description!, style: AppText.subheadline.copyWith(height: 1.45)),
        ),
      if (ordered.isNotEmpty)
        InsetGroup(
          header: 'Églises (${ordered.length})',
          footer: 'Les semences vont au compte vérifié de l’église, jamais à une personne.',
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
