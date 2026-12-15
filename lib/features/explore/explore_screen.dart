import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/lives/lives_state.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/see_all.dart';
import '../live/live_widgets.dart';
import '../home/home_screen.dart' show preacherShelf, RankingShelf;
import 'theme_icons.dart';
import '../common/page_skeletons.dart';

/// Explorer : recherche, thèmes de besoin (icônes + nombre de messages), formats, pasteurs,
/// classements (plus aimés, plus partagés, en progression) et églises vérifiées.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final themes = ref.watch(themesProvider);
    final orgs = ref.watch(organizationsProvider(null));
    final preachers = ref.watch(preachersProvider);
    final width = MediaQuery.sizeOf(context).width;
    final tile = (width - 32 - 10) / 2;
    // Filtre de sécurité : l'API ne renvoie déjà que les thèmes non vides
    final exploreThemes = nonEmptyThemes(themes.value ?? const []);

    return LargeTitlePage(
      reselectTab: 1,
      title: 'Explorer',
      onRefresh: () async {
        ref.read(catalogSeedProvider.notifier).reshuffle();
        ref.invalidate(themesProvider);
        ref.invalidate(preachersProvider);
        ref.invalidate(rankingProvider);
        await ref.read(organizationsProvider(null).future).catchError((_) => Paginated<OrgSummary>(items: const [], total: 0));
      },
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Semantics(
              button: true,
              label: 'Rechercher',
              child: GestureDetector(
                onTap: () => context.push('/explore/search'),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: ShapeDecoration(color: c.fill, shape: AppRadius.shape(10)),
                  child: Row(children: [
                    Icon(CupertinoIcons.search, color: c.secondaryLabel, size: 19),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Un besoin, un pasteur, une église…',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.tint(c.secondaryLabel)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
        // Par besoin : seulement les thèmes qui ont au moins un message (rien s'il n'y en a aucun)
        if (themes.isLoading && !themes.hasValue)
          SliverToBoxAdapter(child: ThemeGridSkeleton(tileWidth: tile))
        else if (exploreThemes.isNotEmpty) ...[
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Par besoin', compact: true))),
          SliverToBoxAdapter(
            child: Padding(
              key: const ValueKey('explore-themes'),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final t in exploreThemes) ThemeTile(theme: t, width: tile),
              ]),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: InsetGroup(
              header: 'Par format',
              children: [
                InsetRow(icon: CupertinoIcons.headphones, title: 'Audio', onTap: () => context.push('/explore/format/audio')),
                InsetRow(
                    icon: CupertinoIcons.play_rectangle_fill,
                    iconColor: AppColors.pink,
                    title: 'Vidéo',
                    onTap: () => context.push('/explore/format/video')),
                InsetRow(
                    icon: CupertinoIcons.square_stack_fill,
                    iconColor: AppColors.indigo,
                    title: 'Séries & podcasts',
                    onTap: () => context.push('/explore/format/series')),
                InsetRow(
                    icon: CupertinoIcons.timer,
                    iconColor: AppColors.teal,
                    title: 'Courts (< 10 min)',
                    onTap: () => context.push('/explore/format/short')),
              ],
            ),
          ),
        ),
        if (preachers.isLoading && !preachers.hasValue)
          const SliverToBoxAdapter(child: PreacherShelfSkeleton())
        else if ((preachers.value ?? const []).isNotEmpty)
          SliverSection(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionTitle('Pasteurs', compact: true, onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.preachers))),
              ),
              preacherShelf(context, ref, preachers.value!),
            ]),
          ),
        // Classements (popularité) : ils ont quitté l'accueil, qui met en avant l'impact des messages
        const SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RankingShelf(key: ValueKey('explore-most-liked'), title: 'Les plus aimés', type: RankingType.mostLiked),
            RankingShelf(key: ValueKey('explore-most-shared'), title: 'Les plus partagés', type: RankingType.mostShared),
            RankingShelf(key: ValueKey('explore-rising'), title: 'En progression', type: RankingType.rising),
          ]),
        ),
        const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Églises vérifiées', compact: true))),
        orgs.when(
          loading: () => SliverToBoxAdapter(child: OrgListSkeleton(announce: !(preachers.isLoading && !preachers.hasValue))),
          error: (e, _) => SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider))),
          data: (page) => SliverToBoxAdapter(
            child: InsetGroup(dividerIndent: 76, children: [for (final o in page.items) OrgListTile(org: o)]),
          ),
        ),
      ],
    );
  }
}

/// Tuile d'un thème : icône, nom, nombre de messages.
class ThemeTile extends StatelessWidget {
  const ThemeTile({super.key, required this.theme, required this.width});
  final ThemeInfo theme;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = themeTint(theme.slug);
    return Semantics(
      button: true,
      label: '${theme.name}${theme.count == null || theme.count == 0 ? '' : ', ${theme.count} messages'}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => context.openTheme(theme.slug),
        child: Container(
          width: width,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md, side: BorderSide(color: c.separator, width: 0.5))),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: ShapeDecoration(color: tint, shape: AppRadius.shape(9)),
              child: Icon(themeIcon(theme.iconKey), color: AppColors.onMedia, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(theme.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600, height: 1.2)),
                if (theme.count != null)
                  Text(theme.count == 0 ? 'Bientôt' : '${theme.count} message${theme.count! > 1 ? 's' : ''}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel).tabular),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Ligne « église » (dans un groupe) : logo, nom ou sigle, badge vérifié, bouton Suivre.
class OrgListTile extends ConsumerWidget {
  const OrgListTile({super.key, required this.org, this.subtitle});
  final OrgSummary org;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final following = ref.watch(followsProvider).any((o) => o.id == org.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Expanded(
          child: Pressable(
            scale: 0.98,
            onTap: () => context.openOrg(org.slug),
            child: Row(children: [
              LiveAvatarRing(
                live: orgIsLive(ref, org.id, catalogFlag: org.isLive),
                size: 48,
                child: OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: OrgName(org.name, acronym: org.acronym, style: AppText.subheadlineEmphasized)),
                    const SizedBox(width: 5),
                    const VerifiedBadge(),
                  ]),
                  Text(
                    subtitle ??
                        [
                          org.countryName ?? 'Ministère vérifié',
                          if (org.followerCount != null) '${formatCount(org.followerCount!)} abonnés',
                        ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote.tint(c.secondaryLabel),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        // Espace net entre le nom et le bouton (le nom passe au sigle ou se tronque avant)
        const SizedBox(width: 12),
        FollowButton(
          compact: true,
          following: following,
          onPressed: () async {
            if (!following && !await requireLogin(context, ref, reason: 'suivre ${org.name}')) return;
            toggleOrgFollow(ref, org);
          },
        ),
      ]),
    );
  }
}
