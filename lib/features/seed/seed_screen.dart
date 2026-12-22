import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/api/pay_channels.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/player_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../common/sheets.dart';
import '../payments/pay_widgets.dart';
import 'seed_models.dart';

final _teachingProvider = FutureProvider.family<Teaching, String>((ref, id) async {
  final playing = ref.read(playerProvider).teaching;
  if (playing?.id == id) return playing!;
  return ref.read(catalogProvider).teaching(id);
});

class SeedScreen extends ConsumerStatefulWidget {
  const SeedScreen({super.key, required this.teachingId, this.target});
  final String teachingId;

  /// Cible déjà connue (direct d'une église : voir liveSeedTarget), sans chargement.
  final Teaching? target;
  @override
  ConsumerState<SeedScreen> createState() => _SeedScreenState();
}

class _SeedScreenState extends ConsumerState<SeedScreen> {
  int? _amount;
  final _custom = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;

  // Devis des frais de service : demandé après un court délai, jamais bloquant (échec = montant seul)
  SeedQuote? _quote;
  String? _quoteKey;
  String? _quotedKey;
  bool _quoting = false;
  Timer? _quoteTimer;

  // FineoPay PSP : moyens de paiement du dernier devis et choix du fidèle (null avec FineoPay Lien)
  List<PayChannel>? _channels;
  String? _channel;
  String? _badChannel; // refusé par le devis : jamais représélectionné
  String? _payError;

  void _syncQuote(String? key, String branchId, int price) {
    if (key == _quoteKey) return;
    _quoteKey = key;
    _quoteTimer?.cancel();
    _quoting = key != null;
    if (key == null) return;
    _quoteTimer = Timer(const Duration(milliseconds: 350), () async {
      SeedQuote? q;
      final asked = _channel;
      var badChannel = false;
      try {
        q = await ref.read(paymentGatewayProvider).quote(branchId: branchId, amount: price, channel: asked);
      } catch (e) {
        q = null;
        // Moyen de paiement refusé (inconnu) : on le retire, le fidèle en choisit un autre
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
          } else if (_channel == null || !_channels!.any((c) => c.code == _channel)) {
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
  void dispose() {
    _quoteTimer?.cancel();
    _custom.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.target;
    final teaching = preset != null ? AsyncValue.data(preset) : ref.watch(_teachingProvider(widget.teachingId));
    final countries = ref.watch(countriesProvider);
    return Scaffold(
      backgroundColor: context.colors.secondaryBackground,
      body: SafeArea(
        child: teaching.whenFade(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e),
          data: (t) => countries.whenFade(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(error: e),
            data: (list) => _form(context, t, list.first),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, Teaching t, Country c) {
    // Seuls les montants compris dans les limites du pays (fixées par le Super Admin) sont proposés
    final inRange = (c.suggestedAmounts.isEmpty ? [500, 1000, 2000, 5000] : c.suggestedAmounts)
        .where((a) => a >= c.minAmount && a <= c.maxAmount)
        .toList();
    final amounts = inRange.isEmpty ? [c.minAmount] : inRange;
    _amount ??= amounts.length > 2 ? amounts[2] : amounts.first;
    final customValue = int.tryParse(_custom.text.replaceAll(RegExp(r'\D'), ''));
    final total = customValue ?? _amount!;
    final inBounds = total >= c.minAmount && total <= c.maxAmount;
    final valid = inBounds && !_busy;
    _syncQuote(inBounds && t.branchId.isNotEmpty ? '${t.branchId}:$total:${_channel ?? ''}' : null, t.branchId, total);
    final quote = _quote != null && _quote!.price == total && _quoteKey != null && _quotedKey == _quoteKey ? _quote : null;
    final channels = _channels;
    final needChannel = channels != null && _channel == null;
    final payTotal = quote?.total ?? total;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      children: [
        Center(
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: context.colors.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill))),
        ),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.id.startsWith('live-') ? context.l10n.seedDuringLive : context.l10n.seedForMessage, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
              const SizedBox(height: 4),
              Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
              Text('${t.org.name} · ${t.branchName}',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
            ]),
          ),
          RoundIconButton(
            icon: CupertinoIcons.xmark,
            label: context.l10n.commonClose,
            size: 32,
            iconSize: 16,
            background: context.colors.fill,
            onPressed: () => context.pop(),
          ),
        ]),
        const SizedBox(height: 16),
        _Label(context.l10n.seedAmount),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 171 / 48,
          children: [
            for (final a in amounts.take(4))
              _Choice(
                selected: customValue == null && _amount == a,
                filled: true,
                onTap: () => setState(() {
                  _amount = a;
                  _custom.clear();
                }),
                // Le montant reste entier : réduit plutôt que coupé si le texte est très grand
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatAmount(a, c.currencySymbol),
                        maxLines: 1,
                        style: (customValue == null && _amount == a ? AppText.calloutEmphasized.tint(context.colors.onAccent) : AppText.calloutEmphasized).tabular),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _custom,
          placeholder: context.l10n.seedOtherAmount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: AppText.subheadline.tabular,
          placeholderStyle: AppText.subheadline.tint(context.colors.tertiaryLabel),
          suffix: Padding(padding: const EdgeInsets.only(right: 14), child: Text(c.currencySymbol, style: AppText.footnote.tint(context.colors.secondaryLabel))),
          decoration: BoxDecoration(color: context.colors.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        if (customValue != null && (customValue < c.minAmount || customValue > c.maxAmount))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.l10n.seedAmountRange(formatAmount(c.minAmount, c.currencySymbol), formatAmount(c.maxAmount, c.currencySymbol)),
                style: AppText.caption1.tint(context.colors.accentText).tabular),
          ),
        if (quote != null) ...[
          const SizedBox(height: 12),
          _QuoteBox(quote: quote, symbol: c.currencySymbol),
        ] else if (_quoting) ...[
          const SizedBox(height: 10),
          Text(context.l10n.seedQuoteLoading, style: AppText.caption1.tint(context.colors.tertiaryLabel)),
        ],
        if (channels != null) ...[
          const SizedBox(height: 16),
          ChannelPicker(channels: channels, selected: _channel, enabled: !_busy, onSelect: (code) => setState(() {
                _channel = code;
                _payError = null;
              })),
        ] else ...[
          const SizedBox(height: 12),
          Text(context.l10n.seedMethodsAtCheckout,
              style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
        ],
        const SizedBox(height: 16),
        CupertinoTextField(
          controller: _message,
          placeholder: context.l10n.seedMessagePlaceholder,
          maxLength: 200,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: AppText.subheadline,
          placeholderStyle: AppText.subheadline.tint(context.colors.tertiaryLabel),
          decoration: BoxDecoration(color: context.colors.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        const SizedBox(height: 20),
        if (_payError != null) ...[
          Text(_payError!, key: const ValueKey('pay-error'), textAlign: TextAlign.center, style: AppText.footnote.tint(context.colors.accentText).copyWith(height: 1.4)),
          const SizedBox(height: 10),
        ] else if (needChannel && inBounds) ...[
          Text(context.l10n.payChooseMethod,
              key: const ValueKey('pay-choose-hint'), textAlign: TextAlign.center, style: AppText.footnote.tint(context.colors.secondaryLabel)),
          const SizedBox(height: 10),
        ],
        PrimaryButton(
          label: context.l10n.seedSowAmount(formatAmount(payTotal, c.currencySymbol)),
          onPressed: !valid || needChannel ? null : () => _sow(context, t, c, total),
        ),
        const SizedBox(height: 10),
        Text(
          context.l10n.seedSecureFooter('${t.org.name} · ${t.branchName}'),
          textAlign: TextAlign.center,
          style: AppText.caption1.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
        ),
      ],
    );
  }

  /// Crée la semence côté API, ouvre la page de paiement FineoPay (Safari sur iOS, navigateur intégré ailleurs), puis
  /// attend la confirmation (écran d'attente, ou lien profond eclesify://app/seed-return/ID au retour).
  Future<void> _sow(BuildContext context, Teaching t, Country c, int total) async {
    if (!await requireLogin(context, ref, reason: context.l10n.seedLoginReason)) return;
    if (!context.mounted) return;
    final message = _message.text.trim().isEmpty ? null : _message.text.trim();
    final unavailable = context.l10n.seedPaymentUnavailable;
    final router = GoRouter.of(context);
    final channel = _channel;
    setState(() {
      _busy = true;
      _payError = null;
    });
    try {
      final seed = await ref.read(paymentGatewayProvider).create(SeedRequest.forTarget(t.id, amount: total, message: message, channel: channel));
      final url = seed.paymentUrl == null ? null : Uri.tryParse(seed.paymentUrl!);
      // Ni page de paiement ni instructions : rien à montrer au fidèle
      if (url == null && seed.validationData.isEmpty) throw ApiException(unavailable);
      if (!mounted) return;
      if (channel != null) saveLastPayChannel(ref, channel);
      final args = SeedArgs(teaching: t, amount: total, symbol: c.currencySymbol, message: message);
      // Le fidèle paie chez FineoPay (ou suit les instructions) ; l'écran d'attente interroge le statut en continu
      router.pushReplacement('/seed-pending', extra: SeedPendingArgs(seed: seed, args: args));
      if (url != null) await launchUrl(url, mode: seedPaymentLaunchMode);
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : unavailable;
      setState(() {
        _busy = false;
        _payError = channel != null ? msg : null;
      });
      // ignore: use_build_context_synchronously
      showToast(context, msg);
    }
  }
}

/// Détail avant paiement : semence, frais de service (si le fidèle les paie) et total.
class _QuoteBox extends StatelessWidget {
  const _QuoteBox({required this.quote, required this.symbol});
  final SeedQuote quote;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(String label, int amount, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tint(bold ? context.colors.label : context.colors.secondaryLabel))),
            Text(formatAmount(amount, symbol), style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tabular),
          ]),
        );
    return Container(
      key: const ValueKey('seed-quote'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: context.colors.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row(l10n.seedPrice, quote.price),
        if (quote.payerPaysFee) row(l10n.seedServiceFee, quote.serviceFee),
        row(l10n.seedTotal, quote.payerPaysFee ? quote.total : quote.price, bold: true),
        if (quote.providerFeesPaidByPayer || quote.payerPaysFee || quote.churchPaysFee) ...[
          const SizedBox(height: 4),
          Text(quote.providerFeesPaidByPayer ? l10n.seedProviderFeeNote : quote.churchPaysFee ? l10n.seedFeeByChurch : l10n.seedFeeExplain,
              style: AppText.caption1.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
        ],
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.onTap, required this.child, this.filled = false});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final bool filled;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fade(context, AppMotion.fast),
          alignment: filled ? Alignment.center : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: filled && selected ? context.colors.accent : context.colors.fill,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: selected ? context.colors.accentText : context.colors.fill, width: 2),
          ),
          child: child,
        ),
      );
}
