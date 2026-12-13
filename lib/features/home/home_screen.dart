import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/history_widgets.dart';
import '../common/teaching_tiles.dart';
import '../explore/theme_icons.dart';
import '../profile/avatar.dart';

String greeting([DateTime? now]) => (now ?? DateTime.now()).hour < 18 ? 'Bonjour' : 'Bonsoir';

/// Verset du jour (Louis Segond 1910), choisi selon le jour de l'année.
const _verses = [
  ('Ps 23.1', 'L’Éternel est mon berger : je ne manquerai de rien.'),
  ('Jn 14.27', 'Je vous laisse la paix, je vous donne ma paix.'),
  ('Ph 4.13', 'Je puis tout par celui qui me fortifie.'),
  ('Es 40.31', 'Ceux qui se confient en l’Éternel renouvellent leur force.'),
  ('Jos 1.9', 'Fortifie-toi et prends courage ; ne t’effraie point.'),
  ('Rm 8.28', 'Toutes choses concourent au bien de ceux qui aiment Dieu.'),
  ('Ps 46.2', 'Dieu est pour nous un refuge et un appui.'),
  ('Mt 11.28', 'Venez à moi, vous tous qui êtes fatigués et chargés.'),
  ('Jn 8.12', 'Je suis la lumière du monde.'),
  ('Pr 3.5', 'Confie-toi en l’Éternel de tout ton cœur.'),
  ('Ps 119.105', 'Ta parole est une lampe à mes pieds.'),
  ('Lm 3.23', 'Ses compassions se renouvellent chaque matin.'),
  ('2 Co 12.9', 'Ma grâce te suffit.'),
  ('Hé 11.1', 'La foi est une ferme assurance des choses qu’on espère.'),
];

(String, String) verseOfTheDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final day = d.difference(DateTime(d.year)).inDays;
  return _verses[day % _verses.length];
}

/// Enseignements récents des églises suivies, du plus récent au plus ancien.
final followedFeedProvider = FutureProvider<List<Teaching>>((ref) async {
  final follows = ref.watch(followsProvider);
  final lists = await Future.wait(follows.map((o) => ref.watch(orgTeachingsProvider(o.id).future)));
  final all = lists.expand((l) => l).toList()
    ..sort((a, b) => (b.publishedAt ?? DateTime(0)).compareTo(a.publishedAt ?? DateTime(0)));
  return all;
});

/// Classement court de l'accueil (7 jours, 10 messages).
RankingQuery homeRanking(RankingType type) => (type: type, days: 7, theme: null, limit: 10);

/// Filtre de l'accueil : Tout, Audio, Vidéo ou un thème (slug).
class HomeFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';
  void set(String v) => state = v;
}

final homeFilterProvider = NotifierProvider<HomeFilterNotifier, String>(HomeFilterNotifier.new);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final me = ref.watch(meProvider);
    final filter = ref.watch(homeFilterProvider);
    final themes = ref.watch(themesProvider).value ?? defaultThemes;
    final (ref_, verse) = verseOfTheDay();

    List<Teaching> media(List<Teaching> list) => switch (filter) {
          'audio' => list.where((t) => !t.isVideo).toList(),
          'video' => list.where((t) => t.isVideo).toList(),
          _ => list,
        };
    final themeSlug = (filter == 'all' || filter == 'audio' || filter == 'video') ? null : filter;

    return LargeTitlePage(
      title: 'Accueil',
      trailing: Semantics(
        button: true,
        label: 'Mon profil',
        child: GestureDetector(onTap: context.openProfile, child: const MyAvatar(size: 32)),
      ),
      onRefresh: () async {
        ref.read(catalogSeedProvider.notifier).reshuffle();
        ref.invalidate(rankingProvider);
        ref.invalidate(preachersProvider);
        ref.invalidate(themesProvider);
        ref.invalidate(orgTeachingsProvider);
        ref.invalidate(homePoolProvider);
        await ref.read(homePoolProvider.future).catchError((_) => <Teaching>[]);
      },
      slivers: [
        // Salutation et verset du jour, sur une ligne
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${greeting()}${me?.firstName != null ? ', ${me!.firstName}' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$ref_  ', style: AppText.footnote.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                  TextSpan(text: '« $verse »', style: AppText.footnote.copyWith(fontStyle: FontStyle.italic, color: c.secondaryLabel)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: ChipsRow(children: [
              for (final (key, label) in [('all', 'Tout'), ('audio', 'Audio'), ('video', 'Vidéo')])
                FilterPill(label: label, selected: filter == key, onTap: () => ref.read(homeFilterProvider.notifier).set(key)),
              for (final t in themes.take(10))
                FilterPill(
                  label: t.name,
                  icon: themeIcon(t.iconKey),
                  selected: filter == t.slug,
                  onTap: () => ref.read(homeFilterProvider.notifier).set(filter == t.slug ? 'all' : t.slug),
                ),
            ]),
          ),
        ),
        if (themeSlug != null) ..._themeResults(context, ref, themeSlug) else ..._feed(context, ref, media),
      ],
    );
  }

  /// Puce de thème sélectionnée : les messages du thème en liste compacte.
  List<Widget> _themeResults(BuildContext context, WidgetRef ref, String slug) {
    final list = ref.watch(themeTeachingsProvider(slug));
    return [
      list.when(
        loading: () => const SliverToBoxAdapter(child: LoadingView()),
        error: (e, _) => SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(themeTeachingsProvider(slug)))),
        data: (items) => items.isEmpty
            ? const SliverToBoxAdapter(
                child: EmptyState(icon: CupertinoIcons.square_stack_3d_up, title: 'Pas encore de message', message: 'Aucun message n’est encore classé dans ce thème.'))
            : SliverList.list(children: [for (final t in items) TeachingRow(teaching: t)]),
      ),
    ];
  }

  List<Widget> _feed(BuildContext context, WidgetRef ref, List<Teaching> Function(List<Teaching>) media) {
    final follows = ref.watch(followsProvider);
    final trending = ref.watch(rankingProvider(homeRanking(RankingType.trending)));
    final liked = ref.watch(rankingProvider(homeRanking(RankingType.mostLiked)));
    final shared = ref.watch(rankingProvider(homeRanking(RankingType.mostShared)));
    final rising = ref.watch(rankingProvider(homeRanking(RankingType.rising)));
    final preachers = ref.watch(preachersProvider);
    final pool = ref.watch(homePoolProvider);
    final feed = follows.isEmpty ? null : ref.watch(followedFeedProvider);

    final trendItems = media(trending.value?.items ?? const []);
    final featured = trendItems.firstOrNull ?? media(pool.value ?? const []).firstOrNull;

    Widget shelf(String title, AsyncValue<RankingResult> v, RankingType type) {
      final items = media(v.value?.items ?? const []).where((t) => t.id != featured?.id).toList();
      if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
      return SliverSection(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionTitle(title, compact: true, onAction: () => context.openRankings(ref, type)),
          ),
          Shelf(children: [for (final t in items) TeachingCard(teaching: t)]),
        ]),
      );
    }

    final loading = trending.isLoading && pool.isLoading;
    if (loading) return const [SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 40), child: LoadingView()))];
    if (trending.hasError && pool.hasError) {
      return [
        SliverToBoxAdapter(
          child: ErrorView(error: pool.error!, onRetry: () {
            ref.invalidate(rankingProvider);
            ref.invalidate(homePoolProvider);
          }),
        ),
      ];
    }

    final all = media(pool.value ?? const []);
    final short = all.where((t) => (t.durationSec ?? 0) > 0 && t.durationSec! < 600).toList();
    // Séries et podcasts : une carte par série (pochette de son premier épisode)
    final series = <String, (SeriesSummary, Teaching)>{};
    for (final t in pool.value ?? const <Teaching>[]) {
      final s = t.series;
      if (s != null) series.putIfAbsent(s.id, () => (s, t));
    }

    return [
      const SliverToBoxAdapter(child: ResumeShelf()),
      if (featured != null)
        SliverSection(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FeaturedCard(teaching: featured, label: featured.series == null ? 'À LA UNE' : 'À LA UNE · ${featured.series!.isPodcast ? 'PODCAST' : 'SÉRIE'}'),
          ),
        ),
      if (trendItems.length > 1)
        SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionTitle('Tendances cette semaine', compact: true, onAction: () => context.openRankings(ref)),
            ),
            Shelf(children: [
              for (var i = 0; i < trendItems.length; i++) RankCard(teaching: trendItems[i], rank: trendItems[i].rank ?? i + 1),
            ]),
          ]),
        ),
      if ((preachers.value ?? const []).isNotEmpty)
        SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Pasteurs à découvrir', compact: true)),
            Shelf(spacing: 8, children: [for (final p in preachers.value!) PreacherCircle(preacher: p)]),
          ]),
        ),
      if (feed != null && media(feed.value ?? const []).isNotEmpty)
        SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Nouveautés de vos églises', compact: true)),
            for (final t in media(feed.value!).take(4)) TeachingRow(teaching: t),
          ]),
        ),
      shelf('Les plus aimés', liked, RankingType.mostLiked),
      shelf('Les plus partagés', shared, RankingType.mostShared),
      shelf('En progression', rising, RankingType.rising),
      if (series.isNotEmpty)
        SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Séries & podcasts', compact: true)),
            Shelf(children: [
              for (final (s, t) in series.values)
                SeriesCard(
                  series: SeriesSummary(id: s.id, title: s.title, type: s.type, coverUrl: t.coverUrl),
                  subtitle: '${t.preacher.fullName} · ${s.isPodcast ? 'Podcast' : 'Série'}',
                ),
            ]),
          ]),
        ),
      if (short.isNotEmpty)
        SliverSection(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Courts messages (< 10 min)', compact: true)),
            Shelf(children: [for (final t in short) TeachingCard(teaching: t)]),
          ]),
        ),
      if (follows.isEmpty)
        SliverSection(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _FollowPrompt(onTap: () => context.push('/welcome')),
          ),
        ),
    ];
  }
}

/// Invitation à suivre des églises (aucune église suivie).
class _FollowPrompt extends StatelessWidget {
  const _FollowPrompt({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
          child: Icon(CupertinoIcons.building_2_fill, color: c.accentText, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Suivez vos églises', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
            Text('Leurs nouveaux messages apparaîtront ici.', style: AppText.footnote.tint(c.secondaryLabel)),
          ]),
        ),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          minimumSize: const Size(0, 36),
          color: c.accent,
          borderRadius: BorderRadius.circular(999),
          onPressed: onTap,
          child: Text('Choisir', style: AppText.subheadlineEmphasized.tint(c.onAccent)),
        ),
      ]),
    );
  }
}
