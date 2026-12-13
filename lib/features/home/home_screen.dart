import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/storage/local_store.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/teaching_tiles.dart';

String greeting() => DateTime.now().hour < 18 ? 'Bonjour' : 'Bonsoir';

/// Enseignements récents des églises suivies, du plus récent au plus ancien.
final followedFeedProvider = FutureProvider<List<Teaching>>((ref) async {
  final follows = ref.watch(followsProvider);
  final lists = await Future.wait(follows.map((o) => ref.watch(orgTeachingsProvider(o.id).future)));
  final all = lists.expand((l) => l).toList()
    ..sort((a, b) => (b.publishedAt ?? DateTime(0)).compareTo(a.publishedAt ?? DateTime(0)));
  return all;
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _filter = 'Tout';

  @override
  Widget build(BuildContext context) {
    final follows = ref.watch(followsProvider);
    if (follows.isEmpty) return const _NewMemberHome();

    final me = ref.watch(meProvider);
    final feed = ref.watch(followedFeedProvider);
    final history = ref.watch(historyProvider);
    final orgs = ref.watch(organizationsProvider(null));
    final followedIds = follows.map((o) => o.id).toSet();

    List<Teaching> filtered(List<Teaching> list) => switch (_filter) {
          'Podcasts' => list.where((t) => t.series?.isPodcast ?? false).toList(),
          'Enseignements' => list.where((t) => !(t.series?.isPodcast ?? false)).toList(),
          _ => list,
        };

    return Stack(children: [
      Container(
        height: 200,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2C12), AppColors.bg]),
        ),
      ),
      RefreshIndicator(
        color: AppColors.gold,
        onRefresh: () async {
          ref.invalidate(orgTeachingsProvider);
          ref.invalidate(organizationsProvider);
          await ref.read(followedFeedProvider.future);
        },
        child: ListView(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 16, bottom: MediaQuery.paddingOf(context).bottom + 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                GestureDetector(
                  onTap: () => context.go('/profile'),
                  child: Semantics(
                    label: 'Mon profil',
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.gold,
                      child: Text((me?.firstName ?? 'E').characters.first.toUpperCase(),
                          textScaler: TextScaler.noScaling, style: AppText.subheadlineEmphasized.onGold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final f in ['Tout', 'Enseignements', 'Podcasts']) ...[
                        FilterPill(label: f, selected: _filter == f, onTap: () => setState(() => _filter = f)),
                        const SizedBox(width: 8),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
              child: Text('${greeting()}${me?.firstName != null ? ', ${me!.firstName}' : ''}',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
            ),
            if (history.isNotEmpty) _QuickGrid(items: history.take(4).toList()),
            const SizedBox(height: 18),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('De vos églises')),
            feed.when(
              loading: () => const SizedBox(height: 190, child: LoadingView()),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(orgTeachingsProvider)),
              data: (list) {
                final items = filtered(list);
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text('Pas encore de message dans cette catégorie.', style: AppText.footnote.secondary),
                  );
                }
                return Shelf(height: 190, textHeight: 40, children: [for (final t in items.take(12)) TeachingCard(teaching: t)]);
              },
            ),
            const SizedBox(height: 18),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Ministères à découvrir')),
            orgs.when(
              loading: () => const SizedBox(height: 132, child: LoadingView()),
              error: (e, _) => const SizedBox.shrink(),
              data: (page) {
                final others = page.items.where((o) => !followedIds.contains(o.id)).toList();
                if (others.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Vous suivez tous les ministères disponibles.', style: AppText.footnote.secondary),
                  );
                }
                return Shelf(height: 132, spacing: 16, textHeight: 20, children: [for (final o in others) OrgCircle(org: o)]);
              },
            ),
          ],
        ),
      ),
    ]);
  }
}

/// Raccourcis 2 × 2 vers les dernières écoutes.
class _QuickGrid extends ConsumerWidget {
  const _QuickGrid({required this.items});
  final List<StoredItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les titres (2 lignes ≈ 33 px sur 56) grandissent avec la taille de texte du téléphone.
    final textGrowth = (MediaQuery.textScalerOf(context).scale(33) - 33).clamp(0.0, double.infinity);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
          padding: EdgeInsets.zero,
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 175 / (56 + textGrowth),
        children: [
          for (final it in items)
            GestureDetector(
              onTap: () async {
                final t = await ref.read(catalogProvider).teaching(it.id);
                if (context.mounted) playAndOpen(context, ref, t);
              },
              child: Container(
                decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(6)),
                clipBehavior: Clip.antiAlias,
                child: Row(children: [
                  Container(
                    width: 56,
                    alignment: Alignment.center,
                    color: AppColors.coverFor(it.seed ?? it.id),
                    child: Text(initialsOf(it.subtitle), textScaler: TextScaler.noScaling, style: AppText.subheadlineEmphasized),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: AppText.footnoteEmphasized.copyWith(height: 1.25)),
                  ),
                  const SizedBox(width: 8),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Accueil d'un nouveau fidèle (aucune église suivie).
class _NewMemberHome extends ConsumerWidget {
  const _NewMemberHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final orgs = ref.watch(organizationsProvider(null));
    final recent = ref.watch(recentTeachingsProvider);
    return Stack(children: [
      Container(
        height: 200,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2C12), AppColors.bg]),
        ),
      ),
      ListView(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 16, bottom: MediaQuery.paddingOf(context).bottom + 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(greeting(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
              if (me == null)
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 34),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  onPressed: () => context.push('/login'),
                  child: Text('Se connecter', style: AppText.footnoteEmphasized.onGold),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(CupertinoIcons.house_fill, color: AppColors.gold, size: 22),
                ),
                const SizedBox(height: 12),
                const Text('Retrouvez ici vos églises', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
                const SizedBox(height: 4),
                Text(
                  'Suivez les églises qui vous nourrissent : leurs nouveaux messages apparaîtront ici dès leur publication.',
                  style: AppText.subheadline.secondary.copyWith(height: 1.5),
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  minimumSize: const Size(0, 40),
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(999),
                  onPressed: () => context.push('/welcome'),
                  child: Text('Choisir mes églises', style: AppText.subheadlineEmphasized.onGold),
                ),
              ]),
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Ministères vérifiés')),
          orgs.when(
            loading: () => const SizedBox(height: 132, child: LoadingView()),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
            data: (page) => Shelf(height: 132, spacing: 16, textHeight: 20, children: [for (final o in page.items) OrgCircle(org: o)]),
          ),
          const SizedBox(height: 20),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Récemment publiés')),
          recent.when(
            loading: () => const SizedBox(height: 180, child: LoadingView()),
            error: (e, _) => const SizedBox.shrink(),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Aucun message publié pour le moment.', style: AppText.footnote.secondary),
                  )
                : Shelf(height: 180, textHeight: 40, children: [for (final t in list) TeachingCard(teaching: t, size: 128)]),
          ),
        ],
      ),
    ]);
  }
}
