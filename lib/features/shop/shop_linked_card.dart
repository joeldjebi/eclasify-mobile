import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/shop.dart';
import '../../core/i18n/i18n.dart';
import '../../router.dart' show AppNav;
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../player/leave_player.dart' show leavePlayerTo;
import 'shop_tab.dart' show shopCardPrice;

/// Ligne discrète « 📖 Le livre de ce message — 5 000 FCFA » sous le lecteur : ouvre la fiche du
/// premier produit lié (ou la boutique de l'église s'il y en a plusieurs). Rien (et aucun bruit) si
/// l'API n'a rien pour ce message.
class ShopLinkedCard extends ConsumerWidget {
  const ShopLinkedCard({
    super.key,
    required this.teachingId,
    this.padding = EdgeInsets.zero,
  });
  final String teachingId;
  final EdgeInsets padding;

  /// true quand la carte s'affiche pour [teachingId] (le lecteur en tient compte pour sa mise en page).
  static bool shown(WidgetRef ref, String teachingId) =>
      ref.watch(teachingProductsProvider(teachingId)).value?.isNotEmpty ??
      false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(teachingProductsProvider(teachingId)).value;
    if (products == null || products.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final first = products.first;
    final several = products.length > 1;
    final text = several
        ? context.l10n.shopSeeShopLinked
        : context.l10n.shopBookOfMessage(shopCardPrice(context, first));
    return Padding(
      padding: padding,
      child: Semantics(
        button: true,
        child: Pressable(
          key: const ValueKey('shop-linked-card'),
          onTap: () => several
              ? leavePlayerTo(
                  context,
                  () => context.openOrg(first.orgSlug, tab: 'shop'),
                  '/explore/org/${first.orgSlug}?tab=shop',
                )
              : context.push('/shop/products/${first.id}'),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnoteEmphasized.tint(c.label),
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 13,
                  color: c.tertiaryLabel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
