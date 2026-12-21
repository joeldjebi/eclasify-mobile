import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/impact.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_state.dart' show PagedState;
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'impact_widgets.dart' show FeaturedTestimonyCard;

/// Tous les témoignages publiés (« Voir tout » de « Ce message a touché des vies »), page par page.
class AllTestimoniesNotifier extends Notifier<PagedState<TestimonyPublic>> {
  int _generation = 0;

  @override
  PagedState<TestimonyPublic> build() {
    ref.watch(appLanguageProvider);
    final gen = ++_generation;
    Future.microtask(() => _loadFirst(gen));
    return const PagedState();
  }

  Future<void> _loadFirst(int gen) async {
    try {
      final page = await ref.read(impactRepositoryProvider).all();
      if (!ref.mounted || gen != _generation) return;
      state = PagedState(items: page.items, cursor: page.nextCursor, loading: false);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.items.isEmpty ? PagedState(loading: false, error: e) : state.copyWith(loading: false, error: null);
    }
  }

  Future<void> refresh() {
    if (state.items.isEmpty) state = const PagedState();
    return _loadFirst(_generation);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _generation;
    state = state.copyWith(loadingMore: true);
    try {
      final page = await ref.read(impactRepositoryProvider).all(cursor: state.cursor);
      if (!ref.mounted || gen != _generation) return;
      final known = state.items.map((t) => t.id).toSet();
      state = state.copyWith(items: [...state.items, ...page.items.where((t) => !known.contains(t.id))], cursor: page.nextCursor, loadingMore: false);
    } catch (_) {
      if (ref.mounted && gen == _generation) state = state.copyWith(loadingMore: false);
    }
  }
}

final allTestimoniesProvider = NotifierProvider.autoDispose<AllTestimoniesNotifier, PagedState<TestimonyPublic>>(AllTestimoniesNotifier.new);

/// « Voir tout » de « Ce message a touché des vies » : tous les témoignages publiés, du plus récent
/// au plus ancien, avec la même carte que l'accueil. Lisible sans compte.
class AllTestimoniesScreen extends ConsumerWidget {
  const AllTestimoniesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(allTestimoniesProvider);
    final notifier = ref.read(allTestimoniesProvider.notifier);
    final cardWidth = MediaQuery.sizeOf(context).width - 32;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.homeTestimonies, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.homeTestimoniesSubtitle, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      body: PinnedScrollBody(
        storageKey: 'all-testimonies',
        onRefresh: () => notifier.refresh(),
        slivers: [
          if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(child: ErrorView(error: state.error!, onRetry: notifier.refresh))
          else if (state.items.isEmpty)
            SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.heart, title: l10n.allTestimoniesEmpty))
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(
                  key: ValueKey('all-testimony-${state.items[i].id}'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  // La carte remplit la hauteur de sa rangée sur l'accueil : ici, elle prend celle de son contenu
                  child: IntrinsicHeight(child: FeaturedTestimonyCard(testimony: state.items[i], width: cardWidth)),
                );
              },
            ),
            if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
          ],
        ],
      ),
    );
  }
}
