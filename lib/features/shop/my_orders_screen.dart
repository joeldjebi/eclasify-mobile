import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/shop.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'shop_order_screen.dart' show shopStatusLabel;

/// « Mes achats » : commandes de la boutique, les plus récentes d'abord (pages par curseur). Sans
/// connexion, les dernières commandes gardées sur le téléphone restent lisibles (code et QR compris).
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});
  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  final _orders = <ShopOrder>[];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  bool _offline = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await ref
          .read(shopGatewayProvider)
          .mine(cursor: more ? _cursor : null);
      ref.read(shopOrdersCacheProvider.notifier).save(page.items);
      if (!mounted) return;
      setState(() {
        if (!more) _orders.clear();
        _orders.addAll(page.items);
        _cursor = page.nextCursor;
        _offline = false;
      });
    } catch (e) {
      if (!mounted) return;
      final cached = ref.read(shopOrdersCacheProvider.notifier).all;
      setState(() {
        if (!more && cached.isNotEmpty) {
          _orders
            ..clear()
            ..addAll(cached);
          _cursor = null;
          _offline = true;
        } else if (!more) {
          _error = e;
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: c.background,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          top + 8,
          16,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go('/home/profile'),
              child: Icon(
                CupertinoIcons.chevron_back,
                color: c.accentText,
                size: 26,
                semanticLabel: l10n.commonBack,
              ),
            ),
          ),
          Text(
            l10n.shopMyOrdersTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.largeTitle,
          ),
          const SizedBox(height: 16),
          if (_loading && _orders.isEmpty)
            const LoadingView()
          else if (_error != null && _orders.isEmpty)
            ErrorView(error: _error!, onRetry: _load)
          else if (_orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                l10n.shopMyOrdersEmpty,
                textAlign: TextAlign.center,
                style: AppText.footnote.tint(c.secondaryLabel),
              ),
            )
          else ...[
            if (_offline)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  l10n.shopOfflineCopy,
                  key: const ValueKey('shop-orders-offline'),
                  style: AppText.caption1
                      .tint(c.secondaryLabel)
                      .copyWith(height: 1.4),
                ),
              ),
            for (final o in _orders) _OrderRow(order: o),
            if (_cursor != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SecondaryButton(
                  key: const ValueKey('shop-orders-more'),
                  label: l10n.shopMyOrdersMore,
                  onPressed: _loadingMore ? null : () => _load(more: true),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});
  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final o = order;
    final first = o.items.firstOrNull;
    final good = o.status == 'PAID' || o.status == 'READY';
    final date = DateFormat.MMMd(
      context.intlLocale,
    ).format((o.paidAt ?? o.createdAt).toLocal());
    return Pressable(
      key: ValueKey('shop-order-${o.id}'),
      onTap: () => context.push('/shop/orders/${o.id}', extra: o),
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.separator)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(
                width: 52,
                height: 52,
                child: ColoredBox(
                  color: c.fill,
                  child: first?.image == null
                      ? Icon(
                          CupertinoIcons.bag,
                          size: 22,
                          color: c.tertiaryLabel,
                        )
                      : NetImage(
                          url: first!.image!,
                          width: 52,
                          height: 52,
                          placeholder: ColoredBox(color: c.fill),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    first?.label ?? o.orgName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subheadlineEmphasized,
                  ),
                  if (o.items.length > 1)
                    Text(
                      context.l10n.shopOrderMore(o.items.length - 1),
                      style: AppText.caption1.tint(c.secondaryLabel),
                    ),
                  Text(
                    '${o.orgName} · $date',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption1.tint(c.secondaryLabel).tabular,
                  ),
                  Text(
                    shopStatusLabel(context, o.status),
                    maxLines: 2,
                    style: AppText.caption1Emphasized.tint(good ? c.accentText : c.secondaryLabel),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(o.money(o.total), maxLines: 1, style: AppText.subheadlineEmphasized.tabular),
            ),
          ],
        ),
      ),
    );
  }
}
