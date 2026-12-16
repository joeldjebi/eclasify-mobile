import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/async_fade.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';
import '../common/page_skeletons.dart';

/// « 12,8 k abonnés · 146 messages · 5 séries ».
String channelStats({int? followers, int? messages, int? series}) {
  final l10n = AppLanguage.l10n;
  return [
    if (followers != null) l10n.channelFollowers(followers, formatCount(followers)),
    if (messages != null) l10n.channelMessages(messages),
    if (series != null && series > 0) l10n.channelSeries(series),
  ].join(' · ');
}

/// Page d'un pasteur, façon chaîne YouTube : photo, nom, titre, église ✓, abonnés, Suivre,
/// Semer (au bénéfice de l'église), onglets Messages / Séries / À propos (masqués s'ils sont vides).
class PreacherScreen extends ConsumerStatefulWidget {
  const PreacherScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<PreacherScreen> createState() => _PreacherScreenState();
}

class _PreacherScreenState extends ConsumerState<PreacherScreen> {
  String _tab = 'messages';

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(preacherProvider(widget.id));
    final l10n = context.l10n;
    return detail.whenFade(
      loading: () => ChannelPage(title: l10n.preacherPageTitle, header: const ChannelSkeleton(kind: ChannelKind.preacher), slivers: const []),
      error: (e, _) => ChannelPage(
        title: l10n.preacherPageTitle,
        header: ErrorView(error: e, onRetry: () => ref.invalidate(preacherProvider(widget.id))),
        slivers: const [],
      ),
      data: (d) {
        final p = d.preacher;
        final tabs = {
          if (d.teachings.isNotEmpty) 'messages': l10n.orgTabMessages,
          if (d.series.isNotEmpty) 'series': l10n.orgTabSeries,
          'about': l10n.orgTabAbout,
        };
        final tab = tabs.containsKey(_tab) ? _tab : tabs.keys.first;
        return ChannelPage(
          title: p.name,
          onRefresh: () async {
            ref.invalidate(preacherProvider(widget.id));
            await ref.read(preacherProvider(widget.id).future).catchError((_) => d);
          },
          header: _Header(detail: d),
          slivers: [
            if (tabs.length > 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Segmented<String>(value: tab, segments: tabs, onChanged: (v) => setState(() => _tab = v)),
                ),
              ),
            ...switch (tab) {
              'messages' => [SliverList.list(children: [for (final t in d.teachings) TeachingRow(teaching: t)])],
              'series' => [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: Wrap(spacing: 12, runSpacing: 16, children: [
                        for (final s in d.series)
                          SeriesCard(series: s, width: (MediaQuery.sizeOf(context).width - 44) / 2),
                      ]),
                    ),
                  ),
                ],
              _ => [SliverToBoxAdapter(child: _About(preacher: p))],
            },
          ],
        );
      },
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.detail});
  final PreacherDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final p = detail.preacher;
    final church = p.church;
    final followingLocal = ref.watch(followedPreachersProvider).any((x) => x.id == p.id);
    // Abonnés : le nombre du serveur, ajusté de l'abonnement fait sur ce téléphone
    final base = p.followerCount;
    final delta = (followingLocal ? 1 : 0) - ((p.followedByMe ?? false) ? 1 : 0);
    final followers = base == null ? null : (base + delta).clamp(0, 1 << 31);
    final latest = detail.teachings.firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          PreacherAvatar(person: p.asPerson, size: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title1.copyWith(fontWeight: FontWeight.w800)),
              if (p.title != null && p.title!.isNotEmpty)
                Text(p.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadline.tint(c.secondaryLabel)),
              if (church != null)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => context.openOrg(church.slug),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        OrgAvatar(seed: church.id, name: church.name, acronym: church.acronym, imageUrl: church.logoUrl, size: 20),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(church.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.label)),
                        ),
                        const SizedBox(width: 3),
                        const VerifiedBadge(size: 13),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          channelStats(followers: followers, messages: p.teachingCount ?? detail.teachings.length, series: detail.series.length),
          style: AppText.footnote.tint(c.secondaryLabel).tabular,
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FollowButton(
              following: followingLocal,
              onPressed: () async {
                if (!followingLocal && !await requireLogin(context, ref, reason: context.l10n.orgFollowLoginReason(p.name))) return;
                togglePreacherFollow(ref, p.asPerson);
              },
            ),
          ),
          if (latest != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 44),
                color: c.accent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onPressed: () => context.push('/seed/${latest.id}'),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.leaf_arrow_circlepath, size: 17, color: c.onAccent),
                  const SizedBox(width: 6),
                  Flexible(child: Text(context.l10n.preacherSow, maxLines: 1, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.onAccent))),
                ]),
              ),
            ),
          ],
        ]),
        if (latest != null && church != null) ...[
          const SizedBox(height: 6),
          Text(context.l10n.preacherSeedsNote(church.shortName),
              style: AppText.caption1.tint(c.tertiaryLabel)),
        ],
      ]),
    );
  }
}

class _About extends StatelessWidget {
  const _About({required this.preacher});
  final Preacher preacher;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (preacher.bio != null && preacher.bio!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Text(preacher.bio!, style: AppText.subheadline.tint(c.label).copyWith(height: 1.45)),
        ),
      if (preacher.churches.isNotEmpty)
        InsetGroup(
          header: context.l10n.preacherChurches(preacher.churches.length),
          dividerIndent: 60,
          children: [
            for (final o in preacher.churches)
              InsetRow(
                leading: OrgAvatar(seed: o.id, name: o.name, acronym: o.acronym, imageUrl: o.logoUrl, size: 32),
                title: o.name,
                subtitle: o.verified ? context.l10n.orgVerifiedMinistry : null,
                onTap: () => context.openOrg(o.slug),
              ),
          ],
        ),
    ]);
  }
}
