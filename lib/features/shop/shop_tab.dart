import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/shop.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Nom lisible d'une catégorie de produits.
String shopCategoryLabel(BuildContext context, String category) {
  final l10n = context.l10n;
  return switch (category) {
    'BOOK' => l10n.shopCatBook,
    'MAGAZINE' => l10n.shopCatMagazine,
    'MUSIC' => l10n.shopCatMusic,
    'BIBLE' => l10n.shopCatBible,
    'CLOTHING' => l10n.shopCatClothing,
    _ => l10n.shopCatOther,
  };
}

/// Prix d'une carte : « 2 000 FCFA », ou « À partir de 2 000 FCFA » quand les variantes diffèrent.
String shopCardPrice(BuildContext context, ShopCard p) {
  final min = p.priceMin;
  if (min == null) return '';
  final price = formatMoney(min, p.symbol, decimals: p.decimals);
  return p.hasPriceRange ? context.l10n.shopFromPrice(price) : price;
}

/// Contenu de l'onglet « Boutique » d'une église (à poser dans les slivers de la page) : recherche,
/// puces de catégories et grille de produits. Les catégories proposées sont celles des produits de l'église.
class ShopTabSlivers extends ConsumerStatefulWidget {
  const ShopTabSlivers({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<ShopTabSlivers> createState() => _ShopTabSliversState();
}

class _ShopTabSliversState extends ConsumerState<ShopTabSlivers> {
  String? _category;
  String _query = '';
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _query = v.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all =
        ref.watch(orgShopProvider((widget.slug, null, ''))).value?.items ??
        const <ShopCard>[];
    final categories = [
      for (final c in shopCategories)
        if (all.any((p) => p.category == c)) c,
    ];
    final result = ref.watch(orgShopProvider((widget.slug, _category, _query)));
    final width = (MediaQuery.sizeOf(context).width - 44) / 2;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CupertinoSearchTextField(
              key: const ValueKey('shop-search'),
              controller: _search,
              placeholder: l10n.shopSearchHint,
              style: AppText.subheadline.tint(context.colors.label),
              onChanged: _onSearch,
              onSubmitted: (v) {
                _debounce?.cancel();
                setState(() => _query = v.trim());
              },
            ),
          ),
        ),
        if (categories.length > 1)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                children: [
                  _Chip(
                    label: l10n.shopAll,
                    selected: _category == null,
                    onTap: () => setState(() => _category = null),
                  ),
                  for (final c in categories)
                    _Chip(
                      key: ValueKey('shop-chip-$c'),
                      label: shopCategoryLabel(context, c),
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: result.when(
            loading: () => const Padding(
              padding: EdgeInsets.only(top: 40),
              child: LoadingView(),
            ),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () => ref.invalidate(
                orgShopProvider((widget.slug, _category, _query)),
              ),
            ),
            data: (list) => list.items.isEmpty
                ? EmptyState(
                    icon: CupertinoIcons.bag,
                    title: l10n.shopNoResults,
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 16,
                      children: [
                        for (final p in list.items)
                          ShopProductCard(product: p, width: width),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: ShapeDecoration(
              color: selected ? c.accent : c.fill,
              shape: const StadiumBorder(),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: AppText.subheadlineEmphasized.tint(
                selected ? c.onAccent : c.label,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Carte produit : photo carrée, titre, prix ; « Épuisé » quand il n'y a plus de stock.
class ShopProductCard extends StatelessWidget {
  const ShopProductCard({
    super.key,
    required this.product,
    required this.width,
  });
  final ShopCard product;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = product;
    return SizedBox(
      width: width,
      child: Pressable(
        key: ValueKey('shop-product-${p.id}'),
        onTap: () => context.push('/shop/products/${p.id}'),
        child: Semantics(
          button: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: c.fill,
                        child: p.image == null
                            ? Icon(
                                CupertinoIcons.bag,
                                size: 36,
                                color: c.tertiaryLabel,
                              )
                            : NetImage(
                                url: p.image!,
                                width: width,
                                height: width,
                                placeholder: ColoredBox(color: c.fill),
                              ),
                      ),
                      if (!p.available)
                        Align(
                          alignment: Alignment.topLeft,
                          child: Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: ShapeDecoration(
                              color: c.inverseBackground,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              context.l10n.shopSoldOut,
                              style: AppText.caption1Emphasized.tint(
                                c.background,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                p.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.subheadlineEmphasized.copyWith(height: 1.25),
              ),
              const SizedBox(height: 2),
              Text(
                shopCardPrice(context, p),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.footnote
                    .tint(p.available ? c.accentText : c.tertiaryLabel)
                    .tabular,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
