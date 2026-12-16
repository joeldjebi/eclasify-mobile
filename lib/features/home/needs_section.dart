import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/haptics.dart';
import '../../ui/page.dart';
import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/see_all.dart';
import '../common/teaching_tiles.dart';
import '../impact/impact_widgets.dart' show needIcon;
import '../prayer/prayer_form_screen.dart' show openPrayerForm;

/// Messages d'un onglet « Pour ce que vous vivez » : ceux du thème lié au besoin, dans l'ordre
/// aléatoire de la visite (stable pendant celle-ci, nouveau à chaque ouverture de l'app). Un de plus que la rangée n'en montre ([kShelfMax] + 1) et le total : la carte
/// « Voir tout » n'apparaît que s'il y en a plus de [kShelfMax].
final needTeachingsProvider = FutureProvider.family<Paginated<Teaching>, String>((ref, themeSlug) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final seed = subSeed(ref.watch(catalogSeedProvider), 'need-$themeSlug');
  final page = await ref.read(catalogProvider).teachings(theme: themeSlug, limit: kShelfMax + 1, seed: seed);
  ref.read(playbackHistoryProvider.notifier).refreshFrom(page.items);
  return page;
});

/// Onglet choisi dans « Pour ce que vous vivez » (slug du besoin ; null : le premier).
class SelectedNeedNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String slug) => state = slug;
}

final selectedNeedProvider = NotifierProvider<SelectedNeedNotifier, String?>(SelectedNeedNotifier.new);

/// « Pour ce que vous vivez » sur l'accueil : une rangée d'onglets (un par besoin, libellé
/// court), et sous l'onglet choisi les messages du besoin en rangée horizontale (10 au plus,
/// puis « Voir tout » vers la page du thème s'il y en a davantage).
///
/// L'API ne renvoie que les besoins qui ont des messages : pas d'onglet vide. Aucun besoin :
/// la section disparaît. Le contenu garde la hauteur d'une rangée de cartes carrées pendant le
/// chargement, avec un message ou une erreur : changer d'onglet ne fait pas sauter la page.
class HomeNeedsSection extends ConsumerWidget {
  const HomeNeedsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(needsProvider);
    if (async.isLoading && !async.hasValue) return const SliverToBoxAdapter(child: NeedsSectionSkeleton());
    final needs = async.value ?? const <Need>[];
    if (needs.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    final chosen = ref.watch(selectedNeedProvider);
    final need = needs.firstWhere((n) => n.slug == chosen, orElse: () => needs.first);

    return SliverSection(
      child: Column(
        key: const ValueKey('home-needs'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionTitle(context.l10n.needsTitle, compact: true),
          ),
          Semantics(
            container: true,
            label: context.l10n.needsTabsSemantics,
            explicitChildNodes: true,
            child: ChipsRow(
              key: const ValueKey('home-needs-tabs'),
              children: [
                for (final n in needs)
                  NeedTab(
                    need: n,
                    selected: n.slug == need.slug,
                    onTap: () {
                      if (n.slug != need.slug) ref.read(selectedNeedProvider.notifier).select(n.slug);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _NeedShelf(key: ValueKey('need-shelf-${need.slug}'), need: need),
          const _PrayerEntry(),
        ],
      ),
    );
  }
}

/// Messages de l'onglet choisi.
class _NeedShelf extends ConsumerWidget {
  const _NeedShelf({super.key, required this.need});
  final Need need;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(needTeachingsProvider(need.themeSlug));
    if (page.isLoading && !page.hasValue) {
      return Skeleton(child: SkeletonShelf.teachings(key: const ValueKey('need-shelf-loading')));
    }
    if (page.hasError && !page.hasValue) {
      return _ShelfMessage(
        text: context.l10n.needsLoadError,
        action: context.l10n.commonRetry,
        onAction: () => ref.invalidate(needTeachingsProvider(need.themeSlug)),
      );
    }
    final data = page.value!;
    final items = data.items;
    if (items.isEmpty) return _ShelfMessage(text: context.l10n.needsEmpty);
    final row = capShelf(items);
    final more = row.seeAll || data.total > kShelfMax;
    return Shelf(
      seeAll: more
          ? SeeAllCard(
              key: const ValueKey('need-see-all'),
              width: shelfCardWidth(false),
              height: shelfCardWidth(false),
              total: data.total > kShelfMax ? data.total : null,
              onTap: () => context.openTheme(need.themeSlug),
            )
          : null,
      children: [for (final t in row.shown) TeachingCard(teaching: t, width: shelfCardWidth(false))],
    );
  }
}

/// Message sobre à la place des cartes (aucun message, erreur), à la hauteur d'une rangée de
/// cartes : la page ne saute pas.
class _ShelfMessage extends StatelessWidget {
  const _ShelfMessage({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Stack(children: [
        // Réserve la hauteur d'une carte, sans rien afficher
        const ExcludeSemantics(child: Opacity(opacity: 0, child: SkeletonTeachingCard())),
        Positioned.fill(
          child: Container(
            key: const ValueKey('need-shelf-message'),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(16),
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel)),
              if (action != null && onAction != null)
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(44, 44),
                  onPressed: onAction,
                  child: Text(action!, style: AppText.subheadlineEmphasized.tint(c.accentText)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Onglet d'un besoin : icône et libellé court, rempli quand il est choisi.
class NeedTab extends StatelessWidget {
  const NeedTab({super.key, required this.need, required this.selected, required this.onTap});
  final Need need;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onSelectedFill : c.label;
    return Semantics(
      button: true,
      selected: selected,
      label: need.label,
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          if (!selected) Haptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: AppMotion.fade(context, AppMotion.fast),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: ShapeDecoration(
            color: selected ? c.selectedFill : c.secondaryBackground,
            shape: StadiumBorder(side: BorderSide(color: selected ? c.selectedFill : c.separator, width: 0.5)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(needIcon(need.icon), size: 16, color: selected ? fg : c.accentText),
            const SizedBox(width: 6),
            Text(need.tabLabel,
                maxLines: 1,
                style: AppText.subheadline.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w600, color: fg)),
          ]),
        ),
      ),
    );
  }
}

/// Chargement de « Pour ce que vous vivez » : titre, onglets, rangée de cartes carrées.
class NeedsSectionSkeleton extends StatelessWidget {
  const NeedsSectionSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Skeleton(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SkeletonSectionTitle(width: 190),
            needTabsSkeleton(),
            const SizedBox(height: 14),
            SkeletonShelf.teachings(),
          ]),
        ),
      );
}

/// Onglets factices (largeurs variées, 40 px de haut, comme [NeedTab]).
Widget needTabsSkeleton() => SkeletonShelf(
      count: 4,
      spacing: 8,
      itemBuilder: (i) => SkeletonBox(width: const [92.0, 108.0, 84.0, 100.0][i % 4], height: 40, radius: 20),
    );

/// Entrée discrète vers la demande de prière, sous les messages de « Pour ce que vous vivez ».
class _PrayerEntry extends StatelessWidget {
  const _PrayerEntry();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Semantics(
        button: true,
        label: '${l10n.prayerHomeEntry} ${l10n.prayerHomeEntryAction}',
        excludeSemantics: true,
        child: Pressable(
          scale: 0.98,
          onTap: () => openPrayerForm(context),
          child: Container(
            key: const ValueKey('home-prayer-entry'),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
            child: Row(children: [
              Icon(CupertinoIcons.hand_raised_fill, size: 18, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${l10n.prayerHomeEntry} ', style: AppText.footnote.tint(c.secondaryLabel)),
                    TextSpan(text: l10n.prayerHomeEntryAction, style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                  ]),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 15, color: c.tertiaryLabel),
            ]),
          ),
        ),
      ),
    );
  }
}
