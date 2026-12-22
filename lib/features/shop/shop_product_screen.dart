import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/pay_channels.dart';
import '../../core/api/shop.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../ui/motion.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../common/sheets.dart';
import '../payments/pay_widgets.dart';
import '../seed/seed_models.dart' show seedPaymentLaunchMode;

/// Fiche produit : photos, titre, prix, description, choix de la variante, de la branche de retrait
/// et de la quantité, devis (prix, frais de service, total) et « Acheter ». Le paiement se fait chez
/// FineoPay (comme la semence) ; l'écran de commande prend ensuite le relais.
class ShopProductScreen extends ConsumerStatefulWidget {
  const ShopProductScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ShopProductScreen> createState() => _ShopProductScreenState();
}

class _ShopProductScreenState extends ConsumerState<ShopProductScreen> {
  String? _variantId;
  String? _branchId;
  int _quantity = 1;
  bool _busy = false;

  // Devis : demandé après un court délai, jamais bloquant (échec = prix × quantité)
  ShopQuote? _quote;
  String? _quoteKey;
  String? _quotedKey;
  bool _quoting = false;
  Timer? _quoteTimer;

  // FineoPay PSP : moyens de paiement du dernier devis et choix de l'acheteur (null avec FineoPay Lien)
  List<PayChannel>? _channels;
  String? _channel;
  String? _badChannel; // refusé par le devis : jamais représélectionné
  String? _payError;

  @override
  void dispose() {
    _quoteTimer?.cancel();
    super.dispose();
  }

  void _syncQuote(
    String? key,
    String variantId,
    String branchId,
    int quantity,
  ) {
    if (key == _quoteKey) return;
    _quoteKey = key;
    _quoteTimer?.cancel();
    _quoting = key != null;
    if (key == null) return;
    _quoteTimer = Timer(const Duration(milliseconds: 350), () async {
      ShopQuote? q;
      final asked = _channel;
      var badChannel = false;
      try {
        q = await ref
            .read(shopGatewayProvider)
            .quote(
              variantId: variantId,
              branchId: branchId,
              quantity: quantity,
              channel: asked,
            );
      } catch (e) {
        q = null;
        // Moyen de paiement refusé (inconnu) : on le retire, l'acheteur en choisit un autre
        badChannel = asked != null && e is ApiException && e.status == 400;
      }
      if (!mounted || _quoteKey != key) return;
      setState(() {
        _quote = q;
        _quotedKey = key;
        _quoting = false;
        if (q != null) {
          _channels = q.isPsp ? q.channels : null;
          if (_channels == null) {
            _channel = null;
          } else if (_channel == null ||
              !_channels!.any((c) => c.code == _channel)) {
            // Présélection du dernier moyen utilisé, s'il est proposé : relance le devis avec ce canal
            final pre = preselectedChannel(ref, _channels!);
            _channel = pre == _badChannel ? null : pre;
          }
        } else if (badChannel) {
          _badChannel = _channel;
          _channel = null;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = ref.watch(shopProductProvider(widget.id));
    return Scaffold(
      backgroundColor: context.colors.background,
      body: product.whenFade(
        loading: () => _Frame(child: const LoadingView()),
        error: (e, _) => _Frame(
          child: ErrorView(
            error: e,
            onRetry: () => ref.invalidate(shopProductProvider(widget.id)),
          ),
        ),
        data: (p) => _body(context, p),
      ),
    );
  }

  Widget _body(BuildContext context, ShopProduct p) {
    final l10n = context.l10n;
    final c = context.colors;
    final purchasable = p.variants
        .where((v) => p.branchesFor(v.id).isNotEmpty)
        .toList();
    if (purchasable.isEmpty) {
      return _Frame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            _Gallery(images: p.images),
            const SizedBox(height: 16),
            Text(p.card.title, style: AppText.title2),
            const SizedBox(height: 12),
            Text(
              l10n.shopProductUnavailable,
              style: AppText.subheadline
                  .tint(c.secondaryLabel)
                  .copyWith(height: 1.5),
            ),
          ],
        ),
      );
    }
    final variant = purchasable.firstWhere(
      (v) => v.id == _variantId,
      orElse: () => purchasable.first,
    );
    final branches = p.branchesFor(variant.id);
    final localId = ref.read(localChurchProvider)[p.card.orgId];
    final branch = branches.firstWhere(
      (b) => b.id == _branchId,
      orElse: () => branches.firstWhere(
        (b) => b.id == localId,
        orElse: () => branches.first,
      ),
    );
    final maxQty = (branch.stock[variant.id] ?? 1).clamp(
      1,
      p.maxPerOrder ?? 100,
    );
    final qty = _quantity.clamp(1, maxQty);
    _syncQuote(
      '${variant.id}:${branch.id}:$qty:${_channel ?? ''}',
      variant.id,
      branch.id,
      qty,
    );
    final quote =
        _quote != null &&
            _quote!.quantity == qty &&
            _quoteKey != null &&
            _quotedKey == _quoteKey
        ? _quote
        : null;
    final channels = _channels;
    final needChannel = channels != null && _channel == null;
    final sym = p.card.symbol;
    final dec = p.card.decimals;
    final payTotal = quote?.total ?? variant.price * qty;

    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(t, style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
    );

    return _Frame(
      bottom: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          MediaQuery.paddingOf(context).bottom + 10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_payError != null) ...[
              Text(
                _payError!,
                key: const ValueKey('pay-error'),
                textAlign: TextAlign.center,
                style: AppText.footnote.tint(c.accentText),
              ),
              const SizedBox(height: 8),
            ] else if (needChannel) ...[
              Text(
                l10n.payChooseMethod,
                key: const ValueKey('pay-choose-hint'),
                textAlign: TextAlign.center,
                style: AppText.footnote.tint(c.secondaryLabel),
              ),
              const SizedBox(height: 8),
            ],
            PrimaryButton(
              key: const ValueKey('shop-buy'),
              label: l10n.shopBuy(formatMoney(payTotal, sym, decimals: dec)),
              loading: _busy,
              onPressed: _busy || needChannel
                  ? null
                  : () => _buy(context, p, variant, branch, qty),
            ),
          ],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _Gallery(images: p.images),
          const SizedBox(height: 16),
          Text(p.card.title, style: AppText.title2),
          const SizedBox(height: 4),
          Text(p.card.orgName, style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 8),
          Text(
            formatMoney(variant.price, sym, decimals: dec),
            style: AppText.title3.tabular,
          ),
          if ((p.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              p.description!,
              style: AppText.subheadline
                  .tint(c.secondaryLabel)
                  .copyWith(height: 1.5),
            ),
          ],
          if (purchasable.length > 1) ...[
            const SizedBox(height: 20),
            label(l10n.shopChooseVariant),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in purchasable)
                  _Pill(
                    key: ValueKey('shop-variant-${v.id}'),
                    selected: v.id == variant.id,
                    onTap: () => setState(() {
                      _variantId = v.id;
                      _quantity = 1;
                    }),
                    child: Text(
                      '${v.name} · ${formatMoney(v.price, sym, decimals: dec)}',
                      maxLines: 2,
                      style: AppText.subheadlineEmphasized.tint(
                        v.id == variant.id ? c.accentText : c.label,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          label(l10n.shopPickupBranch),
          for (final b in branches)
            _BranchRow(
              key: ValueKey('shop-branch-${b.id}'),
              branch: b,
              selected: b.id == branch.id,
              onTap: () => setState(() {
                _branchId = b.id;
                _quantity = 1;
              }),
            ),
          const SizedBox(height: 4),
          Text(
            l10n.shopPickupHelp,
            style: AppText.caption1
                .tint(c.secondaryLabel)
                .copyWith(height: 1.4),
          ),
          const SizedBox(height: 20),
          label(l10n.shopQuantity),
          Row(
            children: [
              _StepButton(
                key: const ValueKey('shop-qty-minus'),
                icon: CupertinoIcons.minus,
                label: l10n.shopQuantityLess,
                onPressed: qty > 1
                    ? () => setState(() => _quantity = qty - 1)
                    : null,
              ),
              SizedBox(
                width: 56,
                child: Text(
                  '$qty',
                  textAlign: TextAlign.center,
                  key: const ValueKey('shop-qty'),
                  style: AppText.title3.tabular,
                ),
              ),
              _StepButton(
                key: const ValueKey('shop-qty-plus'),
                icon: CupertinoIcons.plus,
                label: l10n.shopQuantityMore,
                onPressed: qty < maxQty
                    ? () => setState(() => _quantity = qty + 1)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.shopQuantityLeft(maxQty),
                  maxLines: 2,
                  style: AppText.footnote.tint(c.secondaryLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (quote != null)
            _QuoteBox(quote: quote)
          else if (_quoting)
            Text(
              l10n.shopQuoteLoading,
              style: AppText.caption1.tint(c.tertiaryLabel),
            )
          else
            _QuoteBox(
              quote: ShopQuote(
                quantity: qty,
                unitPrice: variant.price,
                subtotal: variant.price * qty,
                serviceFee: 0,
                total: variant.price * qty,
                symbol: sym,
                decimals: dec,
              ),
            ),
          if (channels != null) ...[
            const SizedBox(height: 20),
            ChannelPicker(
              channels: channels,
              selected: _channel,
              enabled: !_busy,
              onSelect: (code) => setState(() {
                _channel = code;
                _payError = null;
              }),
            ),
          ],
          if (p.teachings.isNotEmpty || p.series.isNotEmpty) ...[
            const SizedBox(height: 24),
            InsetGroup(
              header: l10n.shopLinkedHeader,
              margin: EdgeInsets.zero,
              children: [
                for (final t in p.teachings)
                  InsetRow(
                    key: ValueKey('shop-linked-t-${t.id}'),
                    icon: CupertinoIcons.mic_fill,
                    title: t.title,
                    onTap: () => context.push('/t/${t.id}'),
                  ),
                for (final s in p.series)
                  InsetRow(
                    key: ValueKey('shop-linked-s-${s.id}'),
                    icon: CupertinoIcons.collections,
                    title: s.title,
                    onTap: () => context.push('/series/${s.id}'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Crée la commande, ouvre la page de paiement FineoPay puis laisse l'écran de commande attendre la confirmation.
  Future<void> _buy(
    BuildContext context,
    ShopProduct p,
    ShopVariant v,
    ShopBranch b,
    int qty,
  ) async {
    if (!await requireLogin(context, ref, reason: context.l10n.shopLoginReason)) {
      return;
    }
    if (!context.mounted) return;
    final unavailable = context.l10n.shopUnavailable;
    final router = GoRouter.of(context);
    final channel = _channel;
    setState(() {
      _busy = true;
      _payError = null;
    });
    try {
      final order = await ref
          .read(shopGatewayProvider)
          .createOrder(
            variantId: v.id,
            branchId: b.id,
            quantity: qty,
            channel: channel,
          );
      ref.read(shopOrdersCacheProvider.notifier).save([order]);
      final url = order.checkoutUrl == null
          ? null
          : Uri.tryParse(order.checkoutUrl!);
      // Ni page de paiement ni instructions : rien à montrer à l'acheteur
      if (url == null && order.validationData.isEmpty) {
        throw ApiException(unavailable);
      }
      if (!mounted) return;
      if (channel != null) saveLastPayChannel(ref, channel);
      router.pushReplacement('/shop/orders/${order.id}', extra: order);
      if (url != null) await launchUrl(url, mode: seedPaymentLaunchMode);
    } catch (e) {
      if (!mounted) return;
      final msg = shopErrorMessage(e, unavailable);
      setState(() {
        _busy = false;
        _payError = channel != null ? msg : null;
      });
      // ignore: use_build_context_synchronously
      showToast(context, msg);
    }
  }
}

/// Page sans contenu (chargement, erreur) ou avec contenu : barre de retour, corps, pied fixe.
class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.bottom});
  final Widget child;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 4,
          left: 4,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
            child: Icon(
              CupertinoIcons.chevron_back,
              color: context.colors.accentText,
              size: 26,
              semanticLabel: context.l10n.commonBack,
            ),
          ),
        ),
      ),
      Expanded(child: child),
      if (bottom != null)
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.background,
            border: Border(top: BorderSide(color: context.colors.separator)),
          ),
          child: bottom,
        ),
    ],
  );
}

/// Carrousel de photos (la première est la principale), avec points.
class _Gallery extends StatefulWidget {
  const _Gallery({required this.images});
  final List<String> images;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final images = widget.images;
    final width = MediaQuery.sizeOf(context).width - 32;
    final size = width.clamp(200.0, 420.0);
    return Column(
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: SizedBox(
              width: size,
              height: size,
              child: ColoredBox(
                color: c.fill,
                child: images.isEmpty
                    ? Icon(CupertinoIcons.bag, size: 48, color: c.tertiaryLabel)
                    : PageView.builder(
                        key: const ValueKey('shop-gallery'),
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (_, i) => NetImage(
                          url: images[i],
                          width: size,
                          height: size,
                          placeholder: ColoredBox(color: c.fill),
                        ),
                      ),
              ),
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < images.length; i++)
                AnimatedContainer(
                  duration: AppMotion.fade(context, AppMotion.fast),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page ? c.accentText : c.opaqueSeparator,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
  });
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? c.accentSoft : c.fill,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? c.accentText : c.fill,
                width: 2,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({
    super.key,
    required this.branch,
    required this.selected,
    required this.onTap,
  });
  final ShopBranch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? c.accentSoft : c.fill,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? c.accentText : c.fill,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  size: 22,
                  color: selected ? c.accentText : c.tertiaryLabel,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        branch.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subheadlineEmphasized,
                      ),
                      if (branch.place.isNotEmpty)
                        Text(
                          branch.place,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption1.tint(c.secondaryLabel),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      color: context.colors.fill,
      disabledColor: context.colors.fill,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      onPressed: onPressed,
      child: Icon(
        icon,
        size: 18,
        color: onPressed == null
            ? context.colors.tertiaryLabel
            : context.colors.label,
      ),
    ),
  );
}

/// Détail avant paiement : prix, frais de service (si le fidèle les paie) et total.
class _QuoteBox extends StatelessWidget {
  const _QuoteBox({required this.quote});
  final ShopQuote quote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    String money(num v) =>
        formatMoney(v, quote.symbol, decimals: quote.decimals);
    Widget row(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style:
                  (bold ? AppText.subheadlineEmphasized : AppText.subheadline)
                      .tint(bold ? c.label : c.secondaryLabel),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline)
                .tabular,
          ),
        ],
      ),
    );
    return Container(
      key: const ValueKey('shop-quote'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row(l10n.shopUnitPrice, money(quote.subtotal)),
          if (quote.payerPaysFee)
            row(l10n.shopServiceFee, money(quote.serviceFee)),
          row(l10n.shopTotal, money(quote.total), bold: true),
          if (quote.providerFeesPaidByPayer) ...[
            const SizedBox(height: 4),
            Text(
              l10n.shopProviderFeeNote,
              style: AppText.caption1
                  .tint(c.secondaryLabel)
                  .copyWith(height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
