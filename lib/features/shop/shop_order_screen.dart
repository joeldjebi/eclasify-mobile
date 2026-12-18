import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/pay_channels.dart';
import '../../core/api/shop.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../payments/pay_widgets.dart';
import '../seed/seed_models.dart' show seedPaymentLaunchMode;

/// Libellé lisible du statut d'une commande.
String shopStatusLabel(BuildContext context, String status) {
  final l10n = context.l10n;
  return switch (status) {
    'PENDING_PAYMENT' => l10n.shopStatusPending,
    'PAID' => l10n.shopStatusPaid,
    'READY' => l10n.shopStatusReady,
    'PICKED_UP' => l10n.shopStatusPickedUp,
    'CANCELLED' => l10n.shopStatusCancelled,
    _ => l10n.shopStatusExpired,
  };
}

void _leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go('/home');

/// Une commande : attente du paiement FineoPay (interroge l'état toutes les 3 s et au retour dans
/// l'app) puis résultat, avec le CODE DE RETRAIT et son QR quand elle est payée. Ouvert après l'achat,
/// depuis « Mes achats » et par `eclesify://app/shop/orders/<id>` (notification, retour du paiement :
/// [orderId] peut être celui du paiement). La dernière version reçue est gardée sur le téléphone : le
/// code reste affichable sans connexion.
class ShopOrderScreen extends ConsumerStatefulWidget {
  const ShopOrderScreen({
    super.key,
    required this.orderId,
    this.order,
    this.pollInterval = const Duration(seconds: 3),
  });
  final String orderId;
  final ShopOrder? order;
  final Duration pollInterval;
  @override
  ConsumerState<ShopOrderScreen> createState() => _ShopOrderScreenState();
}

class _ShopOrderScreenState extends ConsumerState<ShopOrderScreen>
    with WidgetsBindingObserver {
  /// Au-delà (3 minutes), on arrête d'interroger : le fidèle peut vérifier à la main.
  static const _maxPolls = 60;
  Timer? _timer;
  ShopOrder? _order;
  List<ValidationItem> _validation = const [];
  Object? _error;
  bool _stale = false;
  bool _checking = false;
  bool _gaveUp = false;
  int _polls = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final cache = ref.read(shopOrdersCacheProvider);
    _order =
        widget.order ??
        cache[widget.orderId] ??
        cache.values.where((o) => o.id == widget.orderId).firstOrNull;
    _validation = widget.order?.validationData ?? const [];
    _check();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.pollInterval, (_) {
      if (_order != null && !_order!.isPending) return _timer?.cancel();
      _check();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Retour de la page de paiement (navigateur fermé) : on vérifie tout de suite
    if (state == AppLifecycleState.resumed &&
        (_order == null || _order!.isPending)) {
      _check(force: true);
    }
  }

  Future<void> _check({bool force = false}) async {
    if (_checking || (_gaveUp && !force)) return;
    _checking = true;
    try {
      final o = await ref.read(shopGatewayProvider).order(widget.orderId);
      ref.read(shopOrdersCacheProvider.notifier).save([o]);
      if (!mounted) return;
      if (!o.isPending) _timer?.cancel();
      setState(() {
        _order = o;
        if (o.validationData.isNotEmpty) _validation = o.validationData;
        _error = null;
        _stale = false;
      });
    } catch (e) {
      // Réseau coupé ou erreur passagère : la copie gardée reste affichée, on réessaiera
      if (mounted) {
        setState(() {
          _stale = true;
          if (_order == null) _error = e;
        });
      }
    } finally {
      _checking = false;
    }
    if (mounted &&
        _order?.isPending == true &&
        ++_polls >= _maxPolls &&
        !_gaveUp) {
      _timer?.cancel();
      setState(() => _gaveUp = true);
    }
  }

  void _checkAgain() {
    setState(() {
      _gaveUp = false;
      _polls = 0;
    });
    _startTimer();
    _check(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final Widget body;
    if (o == null) {
      body = _error == null
          ? const LoadingView()
          : ErrorView(
              error: _error!,
              onRetry: () {
                setState(() => _error = null);
                _check(force: true);
              },
            );
    } else {
      body = o.isPending
          ? _Waiting(order: o, validation: _validation, gaveUp: _gaveUp, onCheckAgain: _checkAgain)
          : _Result(order: o, stale: _stale);
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: o == null
            ? Column(
                children: [
                  _TopBar(),
                  Expanded(child: body),
                ],
              )
            : body,
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(left: 4),
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => _leave(context),
        child: Icon(
          CupertinoIcons.chevron_back,
          color: context.colors.accentText,
          size: 26,
          semanticLabel: context.l10n.commonBack,
        ),
      ),
    ),
  );
}

/// Attente de la confirmation du paiement (même parcours que la semence).
class _Waiting extends StatelessWidget {
  const _Waiting({
    required this.order,
    this.validation = const [],
    required this.gaveUp,
    required this.onCheckAgain,
  });
  final ShopOrder order;
  final List<ValidationItem> validation;
  final bool gaveUp;
  final VoidCallback onCheckAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final steps = [
      (l10n.shopStepPageOpened, 'done'),
      (l10n.shopStepPayOnPage, 'current'),
      (l10n.shopStepCode, 'todo'),
    ];
    // FineoPay PSP sans page de paiement : instructions à suivre au lieu des étapes de la page
    final instructions = order.checkoutUrl == null && validation.isNotEmpty;
    final until = order.reservedUntil?.toLocal();
    return FillScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.shopOrderNumber(order.number),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subheadlineEmphasized,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: c.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(CupertinoIcons.bag_fill, color: c.onAccent, size: 34),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          gaveUp
              ? l10n.shopStillWaitingTitle
              : instructions
              ? l10n.payInstructionsTitle
              : l10n.shopPayTitle,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.title1,
        ),
        const SizedBox(height: 10),
        if (instructions)
          Text(
            l10n.payInstructionsRequest(order.money(order.total), order.orgName),
            textAlign: TextAlign.center,
            style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5),
          )
        else
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: l10n.shopPayRequestBefore),
              TextSpan(
                text: order.money(order.total),
                style: AppText.subheadlineEmphasized.tabular,
              ),
              TextSpan(text: l10n.shopPayRequestAfter(order.orgName)),
            ],
          ),
          textAlign: TextAlign.center,
          style: AppText.subheadline
              .tint(c.secondaryLabel)
              .copyWith(height: 1.5),
        ),
        if (until != null) ...[
          const SizedBox(height: 6),
          Text(
            l10n.shopStockHeld(DateFormat.Hm(context.intlLocale).format(until)),
            textAlign: TextAlign.center,
            style: AppText.footnote.tint(c.secondaryLabel).tabular,
          ),
        ],
        const SizedBox(height: 20),
        if (instructions)
          PaymentInstructions(items: validation)
        else
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: c.secondaryBackground,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: [
              for (var i = 0; i < steps.length; i++)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: switch (steps[i].$2) {
                            'done' => c.accent,
                            'current' => c.accentSoft,
                            _ => c.fill,
                          },
                        ),
                        child: steps[i].$2 == 'done'
                            ? Icon(
                                CupertinoIcons.checkmark,
                                size: 14,
                                color: c.onAccent,
                              )
                            : Text(
                                '${i + 1}',
                                style: AppText.footnoteEmphasized
                                    .tint(
                                      steps[i].$2 == 'current'
                                          ? c.accentText
                                          : c.tertiaryLabel,
                                    )
                                    .tabular,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          steps[i].$1,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: steps[i].$2 == 'todo'
                              ? AppText.subheadline.tint(c.tertiaryLabel)
                              : AppText.subheadline,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: c.accentText,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                gaveUp
                    ? l10n.shopStillWaitingText
                    : instructions
                    ? l10n.payWaitingValidation
                    : l10n.shopWaitingConfirmation,
                textAlign: TextAlign.center,
                style: AppText.footnote.tint(c.secondaryLabel),
              ),
            ),
          ],
        ),
        const Spacer(),
        const SizedBox(height: 16),
        if (gaveUp)
          PrimaryButton(label: l10n.shopCheckAgain, onPressed: onCheckAgain),
        if (order.checkoutUrl != null)
          SecondaryButton(
            key: const ValueKey('shop-reopen'),
            label: l10n.shopReopenPayment,
            onPressed: () => launchUrl(
              Uri.parse(order.checkoutUrl!),
              mode: seedPaymentLaunchMode,
            ),
          ),
        CupertinoButton(
          onPressed: () => _leave(context),
          child: Text(
            l10n.commonClose,
            style: AppText.subheadlineEmphasized.tint(c.secondaryLabel),
          ),
        ),
      ],
    );
  }
}

/// Résultat : payée (code et QR), prête, retirée, annulée ou expirée.
class _Result extends StatelessWidget {
  const _Result({required this.order, required this.stale});
  final ShopOrder order;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final o = order;
    final failed = o.status == 'CANCELLED' || o.status == 'EXPIRED';
    final title = switch (o.status) {
      'READY' => l10n.shopReadyTitle,
      'PICKED_UP' => l10n.shopPickedUpTitle,
      'CANCELLED' => l10n.shopCancelledTitle,
      'EXPIRED' => l10n.shopExpiredTitle,
      _ => l10n.shopPaidTitle,
    };
    final at = (o.paidAt ?? o.createdAt).toLocal();
    final rows = <(String, String)>[
      (
        l10n.shopPickupPlace,
        [
          o.orgName,
          if (o.branchName != null) o.branchName!,
          if (o.branchPlace.isNotEmpty) o.branchPlace,
        ].where((s) => s.isNotEmpty).join('\n'),
      ),
      for (final i in o.items)
        (i.label, '${i.quantity} × ${o.money(i.unitPrice)}'),
      if (o.serviceFee > 0) (l10n.shopServiceFee, o.money(o.serviceFee)),
      (failed ? l10n.shopTotal : l10n.shopTotalPaid, o.money(o.total)),
      (
        l10n.shopOrderDate,
        DateFormat.yMMMd(context.intlLocale).add_Hm().format(at),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      children: [
        _TopBar(),
        const SizedBox(height: 4),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: failed ? c.accentSoft : c.accentText,
              shape: BoxShape.circle,
            ),
            child: Icon(
              failed
                  ? CupertinoIcons.arrow_counterclockwise
                  : CupertinoIcons.checkmark_alt,
              color: failed ? c.accentText : c.onAccent,
              size: failed ? 34 : 38,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          key: const ValueKey('shop-result-title'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.title1,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.shopOrderNumber(o.number),
          textAlign: TextAlign.center,
          style: AppText.subheadline.tint(c.secondaryLabel).tabular,
        ),
        if (failed) ...[
          const SizedBox(height: 12),
          Text(
            o.status == 'EXPIRED'
                ? l10n.shopExpiredBody
                : l10n.shopCancelledBody,
            textAlign: TextAlign.center,
            style: AppText.subheadline
                .tint(c.secondaryLabel)
                .copyWith(height: 1.5),
          ),
        ],
        if (o.hasPickupCode) ...[
          const SizedBox(height: 20),
          _PickupCard(order: o),
        ],
        if (stale) ...[
          const SizedBox(height: 12),
          Text(
            l10n.shopOfflineCopy,
            key: const ValueKey('shop-offline'),
            textAlign: TextAlign.center,
            style: AppText.caption1
                .tint(c.secondaryLabel)
                .copyWith(height: 1.4),
          ),
        ],
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: c.secondaryBackground,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: i == rows.length - 1
                        ? null
                        : Border(bottom: BorderSide(color: c.separator)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(
                          rows[i].$1,
                          style: AppText.subheadline.tint(c.secondaryLabel),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 6,
                        child: Text(
                          rows[i].$2,
                          textAlign: TextAlign.right,
                          style: AppText.subheadlineEmphasized.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (failed && o.items.firstOrNull?.productId != null) ...[
          PrimaryButton(
            label: context.l10n.commonRetry,
            onPressed: () => context.pushReplacement(
              '/shop/products/${o.items.first.productId}',
            ),
          ),
          const SizedBox(height: 10),
        ],
        SecondaryButton(
          label: l10n.shopMyOrdersTitle,
          onPressed: () => context.go('/home/profile/orders'),
        ),
        CupertinoButton(
          onPressed: () => _leave(context),
          child: Text(
            l10n.commonClose,
            style: AppText.subheadlineEmphasized.tint(c.secondaryLabel),
          ),
        ),
      ],
    );
  }
}

/// Code de retrait en grand + QR (le jeton signé), à présenter au comptoir de l'église.
class _PickupCard extends StatelessWidget {
  const _PickupCard({required this.order});
  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        children: [
          Text(
            l10n.shopPickupCode,
            style: AppText.footnoteEmphasized.tint(c.secondaryLabel),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              order.pickupCode!,
              key: const ValueKey('shop-pickup-code'),
              maxLines: 1,
              style: AppText.largeTitle
                  .copyWith(
                    fontSize: 40,
                    letterSpacing: 6,
                    fontWeight: FontWeight.w800,
                  )
                  .tabular,
            ),
          ),
          if (order.pickupToken != null) ...[
            const SizedBox(height: 14),
            PickupQr(token: order.pickupToken!),
          ],
          const SizedBox(height: 12),
          Text(
            l10n.shopPickupInstruction,
            textAlign: TextAlign.center,
            style: AppText.subheadline.tint(c.label).copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// QR de retrait : contient EXACTEMENT le `pickupToken` de l'API (sans préfixe ni adresse), que le
/// scanner de la console du ministère lit tel quel. Fond blanc en clair comme en sombre.
class PickupQr extends StatelessWidget {
  const PickupQr({super.key, required this.token});
  final String token;

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.l10n.shopQrSemantics,
        image: true,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: QrImageView(key: const ValueKey('shop-qr'), data: token, size: 180, padding: EdgeInsets.zero, backgroundColor: const Color(0xFFFFFFFF)),
        ),
      );
}
