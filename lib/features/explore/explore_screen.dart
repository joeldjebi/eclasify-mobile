import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement.dart';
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
import '../common/film_widgets.dart';
import '../common/see_all.dart';
import '../live/live_widgets.dart';
import '../home/home_screen.dart' show preacherShelf, RankingShelf;
import 'theme_icons.dart';
import '../common/page_skeletons.dart';
import '../servants/servant_directory.dart';
import '../../core/servants/servant_state.dart';

/// Explorer : recherche, thèmes de besoin (icônes + nombre de messages), formats, pasteurs,
/// classements (plus aimés, plus partagés, en progression) et églises vérifiées.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final themes = ref.watch(themesProvider);
    final orgs = ref.watch(organizationsProvider(null));
    final preachers = ref.watch(preachersProvider);
    final films = ref.watch(filmItemsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final tile = (width - 32 - 10) / 2;
    // Filtre de sécurité : l'API ne renvoie déjà que les thèmes non vides
    final exploreThemes = nonEmptyThemes(themes.value ?? const []);

    return LargeTitlePage(
      reselectTab: 1,
      title: l10n.exploreTitle,
      onRefresh: () async {
        ref.read(catalogSeedProvider.notifier).reshuffle();
        ref.invalidate(themesProvider);
        ref.invalidate(preachersProvider);
        ref.invalidate(servantFilterTypesProvider);
        ref.invalidate(servantShelfProvider);
        ref.invalidate(rankingProvider);
        await ref.read(organizationsProvider(null).future).catchError((_) => Paginated<OrgSummary>(items: const [], total: 0));
      },
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Semantics(
              button: true,
              label: l10n.exploreSearch,
              child: GestureDetector(
                onTap: () => context.push('/explore/search'),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: ShapeDecoration(color: c.fill, shape: AppRadius.shape(10)),
                  child: Row(children: [
                    Icon(CupertinoIcons.search, color: c.secondaryLabel, size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(l10n.exploreSearchPlaceholder,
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
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SectionTitle(l10n.exploreByNeed, compact: true))),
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
        // Prière : le mur de prière et la demande de prière
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: InsetGroup(
              header: l10n.prayerExploreHeader,
              children: [
                InsetRow(
                  key: const ValueKey('explore-prayer-wall'),
                  icon: CupertinoIcons.hand_raised_fill,
                  iconColor: AppColors.violet,
                  title: l10n.prayerWallTitle,
                  subtitle: l10n.prayerWallRowSubtitle,
                  onTap: () => context.push('/prayer-wall'),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: InsetGroup(
              header: l10n.exploreByFormat,
              children: [
                InsetRow(icon: CupertinoIcons.headphones, title: l10n.exploreFormatAudio, onTap: () => context.push('/explore/format/audio')),
                InsetRow(
                    icon: CupertinoIcons.play_rectangle_fill,
                    iconColor: AppColors.pink,
                    title: l10n.exploreFormatVideo,
                    onTap: () => context.push('/explore/format/video')),
                InsetRow(
                    icon: CupertinoIcons.square_stack_fill,
                    iconColor: AppColors.indigo,
                    title: l10n.exploreFormatSeries,
                    onTap: () => context.push('/explore/format/series')),
                InsetRow(
                    icon: CupertinoIcons.timer,
                    iconColor: AppColors.teal,
                    title: l10n.exploreFormatShort,
                    onTap: () => context.push('/explore/format/short')),
              ],
            ),
          ),
        ),
        // Films, documentaires et dramas des ministères (masqué tant qu'il n'y en a pas)
        if (films.isNotEmpty)
          SliverSection(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionTitle(l10n.homeFilms, compact: true, subtitle: l10n.homeFilmsSubtitle),
              ),
              const FilmsShelf(key: ValueKey('explore-films')),
            ]),
          ),
        if (preachers.isLoading && !preachers.hasValue)
          const SliverToBoxAdapter(child: PreacherShelfSkeleton())
        else if ((preachers.value ?? const []).isNotEmpty)
          SliverSection(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionTitle(l10n.explorePastors, compact: true, onAction: () => openSeeAll(context, ref, const SeeAllList(SeeAllKind.preachers))),
              ),
              preacherShelf(context, ref, preachers.value!),
            ]),
          ),
        // Serviteurs de Dieu : filtres par type et cartes (masqué sans serviteur validé)
        const SliverToBoxAdapter(child: ServantsExploreSection()),
        // Classements (popularité) : ils ont quitté l'accueil, qui met en avant l'impact des messages
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RankingShelf(key: const ValueKey('explore-most-liked'), title: l10n.exploreMostLiked, type: RankingType.mostLiked),
            RankingShelf(key: const ValueKey('explore-most-shared'), title: l10n.exploreMostShared, type: RankingType.mostShared),
            RankingShelf(key: const ValueKey('explore-rising'), title: l10n.exploreRising, type: RankingType.rising),
          ]),
        ),
        SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SectionTitle(l10n.exploreVerifiedChurches, compact: true))),
        orgs.whenSliver(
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
      label: context.l10n.exploreThemeSemantics(theme.name, theme.count ?? 0),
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
              child: Icon(themeIcon(theme.iconKey), color: AppColors.onMedia, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(theme.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600, height: 1.2)),
                if (theme.count != null)
                  Text(theme.count == 0 ? context.l10n.exploreThemeSoon : context.l10n.exploreThemeCount(theme.count!),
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
              LiveOrgAvatar(orgId: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, catalogFlag: org.isLive),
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
                          org.countryName ?? context.l10n.orgVerifiedMinistry,
                          if (org.followerCount != null) context.l10n.orgFollowers(formatCount(org.followerCount!)),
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
            if (!following && !await requireLogin(context, ref, reason: context.l10n.orgFollowLoginReason(org.name))) return;
            toggleOrgFollow(ref, org);
          },
        ),
      ]),
    );
  }
}
