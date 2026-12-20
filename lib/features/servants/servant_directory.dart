import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_widgets.dart';

/// Section « Serviteurs de Dieu » d'Explorer : pastilles « Tous · Pasteurs · Prophètes… » (types qui
/// ont au moins un serviteur validé, dans l'ordre de l'API), cartes, « Tout voir ». Aucun serviteur
/// validé (ou erreur) : la section n'apparaît pas.
class ServantsExploreSection extends ConsumerStatefulWidget {
  const ServantsExploreSection({super.key});

  @override
  ConsumerState<ServantsExploreSection> createState() => _ServantsExploreSectionState();
}

class _ServantsExploreSectionState extends ConsumerState<ServantsExploreSection> {
  /// Adresse fixe du type choisi (« prophete ») ; null : tous.
  String? _type;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final types = ref.watch(servantFilterTypesProvider).value;
    if (types == null || types.isEmpty) return const SizedBox.shrink();
    // Le type choisi n'a plus de serviteur (liste rechargée) : retour à « Tous »
    final selected = types.any((t) => t.slug == _type) ? _type : null;
    final shelf = ref.watch(servantShelfProvider(selected));
    final items = (shelf.value ?? const []).take(5).toList();
    return Padding(
      key: const ValueKey('explore-servants'),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionTitle(l10n.servantSectionTitle, compact: true, onAction: () => context.push(selected == null ? '/servants' : '/servants?type=$selected')),
        ),
        ChipsRow(children: [
          FilterPill(key: const ValueKey('servant-filter-all'), label: l10n.servantFilterAll, selected: selected == null, onTap: () => setState(() => _type = null)),
          for (final t in types)
            FilterPill(
              key: ValueKey('servant-filter-${t.slug}'),
              label: t.namePlural,
              icon: servantIcon(t.iconKey),
              selected: selected == t.slug,
              onTap: () => setState(() => _type = t.slug),
            ),
        ]),
        const SizedBox(height: 12),
        if (shelf.isLoading && !shelf.hasValue)
          const PrayerListSkeleton(count: 2)
        else
          for (final s in items) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: ServantCard(servant: s)),
      ]),
    );
  }
}

/// « Voir tout » : annuaire des serviteurs validés avec recherche, filtres par type et pagination.
class ServantDirectoryScreen extends ConsumerStatefulWidget {
  const ServantDirectoryScreen({super.key, this.initialType});
  final String? initialType;

  @override
  ConsumerState<ServantDirectoryScreen> createState() => _ServantDirectoryScreenState();
}

class _ServantDirectoryScreenState extends ConsumerState<ServantDirectoryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(servantDirectoryProvider(widget.initialType));
    final notifier = ref.read(servantDirectoryProvider(widget.initialType).notifier);
    final query = ref.watch(servantQueryProvider(widget.initialType));
    final queryNotifier = ref.read(servantQueryProvider(widget.initialType).notifier);
    final types = ref.watch(servantFilterTypesProvider).value ?? const [];
    final searching = query.q.isNotEmpty;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.servantSectionTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.servantDirectoryLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      tabs: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CupertinoSearchTextField(
              key: const ValueKey('servant-search'),
              controller: _search,
              placeholder: l10n.servantDirectorySearch,
              onSubmitted: (v) => queryNotifier.set(query.copyWith(q: v.trim())),
              onSuffixTap: () {
                _search.clear();
                queryNotifier.set(query.copyWith(q: ''));
              },
            ),
          ),
          if (types.isNotEmpty) ...[
            const SizedBox(height: 10),
            ChipsRow(children: [
              FilterPill(key: const ValueKey('servant-filter-all'), label: l10n.servantFilterAll, selected: query.type == null, onTap: () => queryNotifier.set(query.copyWith(type: null))),
              for (final t in types)
                FilterPill(
                  key: ValueKey('servant-filter-${t.slug}'),
                  label: t.namePlural,
                  icon: servantIcon(t.iconKey),
                  selected: query.type == t.slug,
                  onTap: () => queryNotifier.set(query.copyWith(type: t.slug)),
                ),
            ]),
          ],
        ]),
      ),
      body: PinnedScrollBody(
        storageKey: 'servant-directory',
        onRefresh: () => notifier.refresh(),
        slivers: [
          if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(child: ErrorView(error: state.error!, onRetry: notifier.refresh))
          else if (state.items.isEmpty)
            SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.person_2, title: searching || query.type != null ? l10n.servantDirectoryNoResult : l10n.servantDirectoryEmpty))
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: ServantCard(servant: state.items[i]));
              },
            ),
            if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
          ],
        ],
      ),
    );
  }
}
