import '../common/select_fields.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/catalog.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/api/models.dart';
import '../../core/api/pay_channels.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_repository.dart';
import '../../core/prayer/intercession_state.dart';
import '../../core/prayer/offering_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../payments/pay_widgets.dart';
import '../seed/seed_models.dart';
import 'intercession_widgets.dart';
import 'prayer_widgets.dart';

Widget _field(BuildContext context, TextEditingController ctrl, String placeholder,
    {Key? key, int? maxLength, TextInputType? type, List<TextInputFormatter>? formatters, ValueChanged<String>? onChanged, String? suffix}) {
  final c = context.colors;
  return CupertinoTextField(
    key: key,
    controller: ctrl,
    placeholder: placeholder,
    maxLength: maxLength,
    keyboardType: type,
    inputFormatters: formatters,
    onChanged: onChanged,
    padding: const EdgeInsets.all(12),
    style: AppText.body.tint(c.label),
    placeholderStyle: AppText.body.tint(c.tertiaryLabel),
    suffix: suffix == null ? null : Padding(padding: const EdgeInsets.only(right: 12), child: Text(suffix, style: AppText.footnote.tint(c.secondaryLabel))),
    decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Semantics(header: true, child: Text(text, style: AppText.subheadlineEmphasized)),
      );
}

// ── Offrande du fidèle ──

/// « Faire une offrande » à un intercesseur qui a prié pour ma demande exaucée : un paiement, un
/// intercesseur. Un remerciement libre, jamais une condition ; frais de service à la charge du fidèle.
class OfferingScreen extends ConsumerStatefulWidget {
  const OfferingScreen({super.key, required this.requestId, required this.intercessorId});
  final String requestId;
  final String intercessorId;

  @override
  ConsumerState<OfferingScreen> createState() => _OfferingScreenState();
}

class _OfferingScreenState extends ConsumerState<OfferingScreen> {
  int? _amount;
  final _custom = TextEditingController();
  final _message = TextEditingController();
  bool _anonymous = false;
  bool _busy = false;
  OfferingQuote? _quote;
  String? _quoteKey;
  String? _quotedKey;
  Timer? _timer;
  List<PayChannel>? _channels;
  String? _channel;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _custom.dispose();
    _message.dispose();
    super.dispose();
  }

  void _syncQuote(String? key, int amount) {
    if (key == _quoteKey) return;
    _quoteKey = key;
    _timer?.cancel();
    if (key == null) return;
    _timer = Timer(const Duration(milliseconds: 350), () async {
      final asked = _channel;
      OfferingQuote? q;
      try {
        q = await ref.read(intercessionRepositoryProvider).offeringQuote(widget.requestId, intercessorId: widget.intercessorId, amount: amount, channel: asked);
      } catch (_) {
        q = null;
      }
      if (!mounted || _quoteKey != key) return;
      setState(() {
        _quote = q;
        _quotedKey = key;
        if (q != null) {
          _channels = q.quote.isPsp ? q.quote.channels : null;
          if (_channels == null) {
            _channel = null;
          } else if (_channel == null || !_channels!.any((c) => c.code == _channel)) {
            _channel = preselectedChannel(ref, _channels!);
          }
        }
      });
    });
  }

  Future<void> _submit(int amount, String symbol) async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final channel = _channel;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final offering = await ref
          .read(intercessionRepositoryProvider)
          .createOffering(widget.requestId, OfferingRequest(intercessorId: widget.intercessorId, amount: amount, message: _message.text, anonymous: _anonymous, channel: channel));
      final url = offering.paymentUrl == null ? null : Uri.tryParse(offering.paymentUrl!);
      if (url == null && offering.validationData.isEmpty) throw ApiException(l10n.seedPaymentUnavailable);
      if (!mounted) return;
      if (channel != null) saveLastPayChannel(ref, channel);
      router.pushReplacement('/offering-pending/${offering.id}', extra: offering);
      if (url != null) await launchUrl(url, mode: seedPaymentLaunchMode);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = intercessionError(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final request = ref.watch(prayerRequestProvider(widget.requestId));
    final countries = ref.watch(countriesProvider);
    final who = request.value?.intercessors.where((i) => i.id == widget.intercessorId).firstOrNull;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.offerTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          if (who != null) ...[
            const SizedBox(height: 4),
            Text(l10n.offerTo(who.displayName), style: AppText.subheadline.tint(c.secondaryLabel)),
          ],
        ]),
      ),
      body: PinnedScrollBody(storageKey: 'offering-${widget.requestId}-${widget.intercessorId}', slivers: [
        if (who == null || countries.value == null)
          SliverToBoxAdapter(
            child: (request.hasError || countries.hasError)
                ? ErrorView(error: request.error ?? countries.error!, onRetry: () {
                    ref.invalidate(prayerRequestProvider(widget.requestId));
                    ref.invalidate(countriesProvider);
                  })
                : const PrayerListSkeleton(count: 2),
          )
        else
          SliverToBoxAdapter(child: _form(context, who, countries.value!.first)),
      ]),
    );
  }

  Widget _form(BuildContext context, PrayerIntercessor who, Country country) {
    final c = context.colors;
    final l10n = context.l10n;
    final amounts = (country.suggestedAmounts.isEmpty ? [500, 1000, 2000, 5000] : country.suggestedAmounts).where((a) => a >= country.minAmount && a <= country.maxAmount).take(4).toList();
    final customValue = int.tryParse(_custom.text.replaceAll(RegExp(r'\D'), ''));
    final amount = customValue ?? _amount ?? (amounts.isEmpty ? country.minAmount : (amounts.length > 1 ? amounts[1] : amounts.first));
    final inBounds = amount >= country.minAmount && amount <= country.maxAmount;
    _syncQuote(inBounds ? '${widget.intercessorId}:$amount:${_channel ?? ''}' : null, amount);
    final quote = _quote != null && _quote!.quote.price == amount && _quotedKey == _quoteKey ? _quote!.quote : null;
    final channels = _channels;
    final needChannel = channels != null && _channel == null;
    final symbol = country.currencySymbol;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.offerNote(who.displayName), key: const ValueKey('offer-note'), style: AppText.subheadline.copyWith(height: 1.45)),
            if (who.offeredTotal > 0) ...[
              const SizedBox(height: 6),
              Text(l10n.offerAlreadyGiven(formatAmount(who.offeredTotal, symbol)), key: const ValueKey('offer-already'), style: AppText.footnoteEmphasized.tint(c.accentText)),
            ],
          ]),
        ),
        _Label(l10n.seedAmount),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in amounts)
            IntrinsicWidth(
              child: FilterPill(
                key: ValueKey('offer-amount-$a'),
                label: formatAmount(a, symbol),
                selected: customValue == null && amount == a,
                onTap: () => setState(() {
                  _amount = a;
                  _custom.clear();
                }),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        _field(context, _custom, l10n.seedOtherAmount,
            key: const ValueKey('offer-custom'), type: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {}), suffix: symbol),
        if (customValue != null && !inBounds)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(l10n.seedAmountRange(formatAmount(country.minAmount, symbol), formatAmount(country.maxAmount, symbol)), style: AppText.caption1.tint(c.accentText)),
          ),
        if (quote != null) ...[
          const SizedBox(height: 12),
          _OfferQuoteBox(quote: quote, symbol: symbol),
        ],
        if (channels != null) ...[
          const SizedBox(height: 16),
          ChannelPicker(channels: channels, selected: _channel, enabled: !_busy, onSelect: (code) => setState(() => _channel = code)),
        ],
        _Label(l10n.offerMessage),
        PrayerTextField(key: const ValueKey('offer-message'), controller: _message, placeholder: l10n.offerMessageHint, maxLength: offeringMessageMax, minLines: 2),
        InsetGroup(margin: EdgeInsets.zero, children: [
          InsetRow(
            title: l10n.offerAnonymous,
            subtitle: l10n.offerAnonymousHint,
            chevron: false,
            trailing: CupertinoSwitch(key: const ValueKey('offer-anonymous'), value: _anonymous, activeTrackColor: c.accent, onChanged: (v) => setState(() => _anonymous = v)),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_error!, key: const ValueKey('offer-error'), textAlign: TextAlign.center, style: AppText.footnote.tint(c.label).copyWith(height: 1.4)),
          )
        else if (needChannel && inBounds)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(l10n.payChooseMethod, textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel))),
        PrimaryButton(
          key: const ValueKey('offer-submit'),
          label: l10n.offerGive(formatAmount(quote?.total ?? amount, symbol)),
          loading: _busy,
          onPressed: !inBounds || needChannel ? null : () => _submit(amount, symbol),
        ),
        const SizedBox(height: 10),
        Text(l10n.offerSecureFooter, textAlign: TextAlign.center, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.5)),
      ]),
    );
  }
}

class _OfferQuoteBox extends StatelessWidget {
  const _OfferQuoteBox({required this.quote, required this.symbol});
  final SeedQuote quote;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget row(String label, int amount, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tint(bold ? c.label : c.secondaryLabel))),
            Text(formatAmount(amount, symbol), style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tabular),
          ]),
        );
    return Container(
      key: const ValueKey('offer-quote'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row(l10n.offerReceives, quote.price),
        if (quote.payerPaysFee) row(l10n.seedServiceFee, quote.serviceFee),
        row(l10n.seedTotal, quote.payerPaysFee ? quote.total : quote.price, bold: true),
        const SizedBox(height: 4),
        Text(l10n.offerFeeExplain, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.4)),
      ]),
    );
  }
}

/// Attente puis résultat d'une offrande. Ouvert à la création (offrande connue) ou par le lien
/// profond `eclesify://app/offering-return/<id>` (seul l'identifiant est connu).
class OfferingPendingScreen extends ConsumerStatefulWidget {
  const OfferingPendingScreen({super.key, required this.id, this.offering, this.pollInterval = const Duration(seconds: 3)});
  final String id;
  final IntercessorOffering? offering;
  final Duration pollInterval;

  @override
  ConsumerState<OfferingPendingScreen> createState() => _OfferingPendingScreenState();
}

class _OfferingPendingScreenState extends ConsumerState<OfferingPendingScreen> with WidgetsBindingObserver {
  static const _maxPolls = 60;
  Timer? _timer;
  IntercessorOffering? _offering;
  List<ValidationItem> _validation = const [];
  String? _paymentUrl;
  int _polls = 0;
  bool _checking = false;
  bool _gaveUp = false;

  @override
  void initState() {
    super.initState();
    _offering = widget.offering;
    _validation = widget.offering?.validationData ?? const [];
    _paymentUrl = widget.offering?.paymentUrl;
    WidgetsBinding.instance.addObserver(this);
    _check();
    _timer = Timer.periodic(widget.pollInterval, (_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check(force: true);
  }

  Future<void> _check({bool force = false}) async {
    if (_checking || (_gaveUp && !force)) return;
    _checking = true;
    try {
      final o = await ref.read(intercessionRepositoryProvider).offering(widget.id);
      if (!mounted) return;
      setState(() {
        _offering = o;
        if (o.validationData.isNotEmpty) _validation = o.validationData;
        _paymentUrl = o.paymentUrl ?? _paymentUrl;
      });
      if (!o.isPending) {
        _timer?.cancel();
        // « Déjà donné » se met à jour dans « Ils prient pour vous »
        if (o.isSuccess && ref.exists(myPrayersProvider)) ref.read(myPrayersProvider.notifier).refresh();
        if (ref.exists(myOfferingsProvider)) ref.invalidate(myOfferingsProvider);
        return;
      }
    } catch (_) {
      // Réseau coupé : nouvel essai au prochain passage
    } finally {
      _checking = false;
    }
    if (mounted && ++_polls >= _maxPolls && !_gaveUp) {
      _timer?.cancel();
      setState(() => _gaveUp = true);
    }
  }

  void _again() {
    setState(() {
      _gaveUp = false;
      _polls = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(widget.pollInterval, (_) => _check());
    _check(force: true);
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final o = _offering;
    final done = o != null && !o.isPending;
    final ok = o?.isSuccess == true;
    final instructions = o != null && o.isPending && _paymentUrl == null && _validation.isNotEmpty;
    final title = ok ? l10n.offerThanksTitle : done ? l10n.offerFailedTitle : _gaveUp ? l10n.seedStillWaitingTitle : l10n.seedPayTitle;
    final text = o == null
        ? null
        : ok
            ? l10n.offerThanksText(formatAmount(o.amount, o.symbol), o.intercessor.displayName)
            : done
                ? l10n.offerFailedText
                : l10n.offerPayRequest(formatAmount(o.paid, o.symbol), o.intercessor.displayName);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: FillScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            Center(
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                child: done ? Icon(ok ? CupertinoIcons.heart_fill : CupertinoIcons.info, size: 38, color: c.accentText) : const Center(child: AppSpinner()),
              ),
            ),
            const SizedBox(height: 24),
            Text(title, key: const ValueKey('offer-result-title'), textAlign: TextAlign.center, style: AppText.title1),
            if (text != null) ...[
              const SizedBox(height: 10),
              Text(text, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
            ],
            if (instructions) ...[
              const SizedBox(height: 20),
              PaymentInstructions(items: _validation),
            ],
            const Spacer(),
            if (_gaveUp && !done) PrimaryButton(label: l10n.seedCheckAgain, onPressed: _again),
            if (!done && _paymentUrl != null)
              SecondaryButton(label: l10n.seedReopenPayment, onPressed: () => launchUrl(Uri.parse(_paymentUrl!), mode: seedPaymentLaunchMode)),
            CupertinoButton(
              key: const ValueKey('offer-close'),
              onPressed: _close,
              child: Text(l10n.commonClose, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Mes offrandes » (profil).
class MyOfferingsScreen extends ConsumerStatefulWidget {
  const MyOfferingsScreen({super.key});

  @override
  ConsumerState<MyOfferingsScreen> createState() => _MyOfferingsScreenState();
}

class _MyOfferingsScreenState extends ConsumerState<MyOfferingsScreen> {
  final _more = <IntercessorOffering>[];
  String? _cursor;
  bool _cursorSet = false;
  bool _loading = false;

  Future<void> _loadMore(String? first) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final page = await ref.read(intercessionRepositoryProvider).myOfferings(cursor: _cursorSet ? _cursor : first);
      if (!mounted) return;
      setState(() {
        _more.addAll(page.items);
        _cursor = page.nextCursor;
        _cursorSet = true;
      });
    } catch (_) {} finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final async = ref.watch(myOfferingsProvider);
    final page = async.value;
    final items = [...?page?.items, ..._more];
    final next = _cursorSet ? _cursor : page?.nextCursor;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(l10n.offeringsTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: PinnedScrollBody(storageKey: 'my-offerings', onRefresh: () async => ref.invalidate(myOfferingsProvider), slivers: [
        if (page == null)
          SliverToBoxAdapter(child: async.hasError ? ErrorView(error: async.error!, onRetry: () => ref.invalidate(myOfferingsProvider)) : const PrayerListSkeleton())
        else if (items.isEmpty)
          SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.heart, title: l10n.offeringsEmpty, message: l10n.offeringsEmptyText))
        else ...[
          SliverList.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final o = items[i];
              final date = o.paidAt ?? o.createdAt;
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Container(
                  key: ValueKey('offering-${o.id}'),
                  padding: const EdgeInsets.all(14),
                  decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                  child: Row(children: [
                    Avatar(seed: o.intercessor.id, name: o.intercessor.displayName, imageUrl: o.intercessor.photoUrl, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(o.intercessor.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                        Text([offeringStatusLabel(l10n, o.status), if (date != null) prayerDate(context, date)].join(' · '), style: AppText.footnote.tint(c.secondaryLabel)),
                      ]),
                    ),
                    Text(formatAmount(o.amount, o.symbol), style: AppText.subheadlineEmphasized.tabular),
                  ]),
                ),
              );
            },
          ),
          if (next != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _loading ? const AppSpinner() : SecondaryButton(key: const ValueKey('offerings-more'), label: l10n.interPublicMore, onPressed: () => _loadMore(next)),
              ),
            ),
        ],
      ]),
    );
  }
}

String offeringStatusLabel(AppLocalizations l10n, String status) => switch (status) {
      'SUCCEEDED' => l10n.offerStatusDone,
      'FAILED' || 'EXPIRED' => l10n.offerStatusFailed,
      'REFUNDED' => l10n.offerStatusRefunded,
      _ => l10n.offerStatusPending,
    };

// ── Portefeuille de l'intercesseur ──

/// Sélecteur de selfie : caméra frontale uniquement (pas de galerie). Renvoie le chemin ou null.
final pickSelfieProvider = Provider<Future<String?> Function()>((_) => () async {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      return file?.path;
    });

const kycSelfieMaxBytes = 5 * 1024 * 1024;

/// Mon portefeuille : solde, disponible, en cours de retrait, total reçu, offrandes reçues,
/// retraits (annulables en attente), vérification d'identité et demande de retrait.
class IntercessorWalletScreen extends ConsumerStatefulWidget {
  const IntercessorWalletScreen({super.key});

  @override
  ConsumerState<IntercessorWalletScreen> createState() => _IntercessorWalletScreenState();
}

class _IntercessorWalletScreenState extends ConsumerState<IntercessorWalletScreen> {
  final _more = <WalletOffering>[];
  String? _cursor;
  bool _cursorSet = false;
  bool _loading = false;
  bool _busy = false;

  Future<void> _loadMore(String? first) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final w = await ref.read(intercessionRepositoryProvider).wallet(cursor: _cursorSet ? _cursor : first);
      if (!mounted) return;
      setState(() {
        _more.addAll(w.offerings);
        _cursor = w.nextCursor;
        _cursorSet = true;
      });
    } catch (_) {} finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _refresh() {
    _more.clear();
    _cursorSet = false;
    ref.invalidate(walletProvider);
  }

  Future<void> _cancel(WalletWithdrawal w) async {
    final l10n = context.l10n;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.withdrawCancelTitle),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.withdrawCancelYes)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(intercessionRepositoryProvider).cancelWithdrawal(w.id);
      _refresh();
      if (mounted) showToast(context, l10n.withdrawCancelled);
    } catch (e) {
      if (mounted) showToast(context, intercessionError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(walletProvider);
    final w = async.value;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(l10n.walletTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: PinnedScrollBody(storageKey: 'inter-wallet', onRefresh: () async => _refresh(), slivers: [
        if (w == null)
          SliverToBoxAdapter(child: async.hasError ? ErrorView(error: async.error!, onRetry: _refresh) : const PrayerListSkeleton(count: 2))
        else
          SliverToBoxAdapter(child: _content(context, w)),
      ]),
    );
  }

  Widget _content(BuildContext context, IntercessorWallet w) {
    final c = context.colors;
    final l10n = context.l10n;
    final offerings = [...w.offerings, ..._more];
    final next = _cursorSet ? _cursor : w.nextCursor;
    Widget stat(String label, int v, {String? key, bool strong = false}) => Expanded(
          child: Container(
            key: key == null ? null : ValueKey(key),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: ShapeDecoration(color: strong ? c.accentSoft : c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(formatAmount(v, w.symbol), style: AppText.headline.tabular)),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [stat(l10n.walletBalance, w.balance, key: 'wallet-balance'), const SizedBox(width: 8), stat(l10n.walletAvailable, w.available, key: 'wallet-available', strong: true)]),
        const SizedBox(height: 8),
        Row(children: [stat(l10n.walletPending, w.pending, key: 'wallet-pending'), const SizedBox(width: 8), stat(l10n.walletTotalReceived, w.totalReceived, key: 'wallet-total')]),
        const SizedBox(height: 16),
        _KycCard(wallet: w),
        const SizedBox(height: 12),
        if (w.canWithdraw)
          PrimaryButton(
            key: const ValueKey('withdraw-open'),
            label: l10n.withdrawRequest,
            icon: CupertinoIcons.arrow_down_circle,
            onPressed: () async {
              final done = await Navigator.of(context, rootNavigator: true).push<bool>(CupertinoPageRoute(builder: (_) => WithdrawalScreen(wallet: w)));
              if (done == true) _refresh();
            },
          )
        else if (w.withdrawBlock != null)
          Text(withdrawBlockText(l10n, w), key: const ValueKey('withdraw-block'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
        const SizedBox(height: 6),
        Text(l10n.withdrawManualNote, style: AppText.caption1.tint(c.tertiaryLabel).copyWith(height: 1.4)),
        if (w.withdrawals.isNotEmpty) ...[
          const _Label2(),
          for (final x in w.withdrawals)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                key: ValueKey('withdrawal-${x.id}'),
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(formatAmount(x.amount, w.symbol), style: AppText.subheadlineEmphasized.tabular)),
                    Text(withdrawalStatusLabel(l10n, x.status), style: AppText.footnoteEmphasized.tint(c.accentText)),
                  ]),
                  const SizedBox(height: 2),
                  Text('${x.operator} · ${x.destination}', style: AppText.footnote.tint(c.secondaryLabel)),
                  if ((x.reason ?? '').isNotEmpty) Text(l10n.prayerReason(x.reason!), style: AppText.footnote.tint(c.secondaryLabel)),
                  if (x.canCancel)
                    CupertinoButton(
                      key: ValueKey('withdraw-cancel-${x.id}'),
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 40),
                      onPressed: _busy ? null : () => _cancel(x),
                      child: Text(l10n.withdrawCancel, style: AppText.subheadlineEmphasized.tint(c.danger)),
                    ),
                ]),
              ),
            ),
        ],
        _Label(l10n.walletOfferings),
        if (offerings.isEmpty)
          Text(l10n.walletNoOfferings, key: const ValueKey('wallet-no-offerings'), style: AppText.subheadline.tint(c.secondaryLabel))
        else
          for (final o in offerings)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                key: ValueKey('wallet-offering-${o.id}'),
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(o.from, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized)),
                    Text(formatAmount(o.amount, w.symbol), style: AppText.subheadlineEmphasized.tabular),
                  ]),
                  if (o.date != null) Text(prayerDate(context, o.date!), style: AppText.footnote.tint(c.secondaryLabel)),
                  if ((o.message ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('« ${o.message} »', style: AppText.subheadline.copyWith(height: 1.4, fontStyle: FontStyle.italic)),
                  ],
                ]),
              ),
            ),
        if (next != null)
          _loading ? const Padding(padding: EdgeInsets.all(12), child: AppSpinner()) : SecondaryButton(key: const ValueKey('wallet-more'), label: l10n.interPublicMore, onPressed: () => _loadMore(next)),
      ]),
    );
  }
}

class _Label2 extends StatelessWidget {
  const _Label2();
  @override
  Widget build(BuildContext context) => _Label(context.l10n.walletWithdrawals);
}

String withdrawalStatusLabel(AppLocalizations l10n, String s) => switch (s) {
      'REQUESTED' => l10n.withdrawStatusRequested,
      'APPROVED' => l10n.withdrawStatusApproved,
      'PAID' => l10n.withdrawStatusPaid,
      'REJECTED' => l10n.withdrawStatusRejected,
      'CANCELLED' => l10n.withdrawStatusCancelled,
      _ => l10n.withdrawStatusFailed,
    };

String withdrawBlockText(AppLocalizations l10n, IntercessorWallet w) => switch (w.withdrawBlock) {
      'NOT_VERIFIED' => l10n.withdrawBlockNotVerified,
      'KYC_REQUIRED' => l10n.withdrawBlockKycRequired,
      'KYC_PENDING' => l10n.withdrawBlockKycPending,
      'KYC_REJECTED' => l10n.withdrawBlockKycRejected,
      _ => w.hasActiveWithdrawal ? l10n.withdrawBlockActive : l10n.withdrawBlockOther,
    };

class _KycCard extends StatelessWidget {
  const _KycCard({required this.wallet});
  final IntercessorWallet wallet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final status = wallet.kycStatus;
    final (title, icon) = switch (status) {
      'VERIFIED' => (l10n.kycVerified, CupertinoIcons.checkmark_shield_fill),
      'PENDING' => (l10n.kycPending, CupertinoIcons.hourglass),
      'REJECTED' => (l10n.kycRejected, CupertinoIcons.info_circle_fill),
      _ => (l10n.kycNone, CupertinoIcons.person_crop_square),
    };
    return Container(
      key: const ValueKey('kyc-card'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 20, color: c.accentText),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppText.headline)),
        ]),
        if (status == 'REJECTED' && (wallet.kycNote ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(l10n.prayerReason(wallet.kycNote!), key: const ValueKey('kyc-note'), style: AppText.subheadline.copyWith(height: 1.4)),
        ],
        if (status != 'VERIFIED' && status != 'PENDING')
          CupertinoButton(
            key: const ValueKey('kyc-open'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () => context.push('/intercession/kyc'),
            child: Text(l10n.kycVerifyCta, style: AppText.subheadlineEmphasized.tint(c.accentText)),
          ),
      ]),
    );
  }
}

// ── Vérification d'identité ──

/// Nom et prénoms, pièce, selfie pris avec la caméra frontale (jamais depuis la galerie).
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _name = TextEditingController();
  final _type = TextEditingController();
  final _number = TextEditingController();
  String? _selfie;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final l10n = context.l10n;
    final path = await ref.read(pickSelfieProvider)();
    if (path == null || !mounted) return;
    var tooBig = false;
    try {
      tooBig = File(path).lengthSync() > kycSelfieMaxBytes;
    } catch (_) {}
    setState(() {
      _selfie = tooBig ? null : path;
      _error = tooBig ? l10n.kycErrSelfieSize : null;
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final name = _name.text.trim();
    final number = _number.text.trim();
    String? problem;
    if (name.length < 3 || name.length > 120) {
      problem = l10n.kycErrName;
    } else if (number.length < 4 || number.length > 60) {
      problem = l10n.kycErrNumber;
    } else if (_selfie == null) {
      problem = l10n.kycErrSelfie;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(intercessionRepositoryProvider).submitKyc(fullName: name, idType: _type.text, idNumber: number, selfiePath: _selfie!);
      ref.invalidate(walletProvider);
      ref.invalidate(kycProvider);
      if (!mounted) return;
      showToast(context, l10n.kycSent);
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = intercessionError(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.kycTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.kycLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      body: PinnedScrollBody(storageKey: 'inter-kyc', slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _Label(l10n.kycFullName),
              _field(context, _name, l10n.kycFullNameHint, key: const ValueKey('kyc-name'), maxLength: 120),
              _Label(l10n.kycIdType),
              IdTypeField(fieldKey: const ValueKey('kyc-type'), controller: _type),
              _Label(l10n.kycIdNumber),
              _field(context, _number, l10n.kycIdNumberHint, key: const ValueKey('kyc-number'), maxLength: 60),
              _Label(l10n.kycSelfie),
              Text(l10n.kycSelfieHint, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
              const SizedBox(height: 10),
              if (_selfie != null)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: Image.file(File(_selfie!), key: const ValueKey('kyc-preview'), width: 180, height: 180, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(width: 180, height: 180, color: c.fill)),
                  ),
                ),
              SecondaryButton(
                key: const ValueKey('kyc-take'),
                label: _selfie == null ? l10n.kycTakeSelfie : l10n.kycRetake,
                icon: CupertinoIcons.camera_fill,
                onPressed: _busy ? null : _take,
              ),
              const SizedBox(height: 16),
              Text(l10n.kycPrivacy, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.4)),
              const SizedBox(height: 14),
              if (_error != null)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, key: const ValueKey('kyc-error'), style: AppText.footnote.tint(c.label))),
              PrimaryButton(key: const ValueKey('kyc-submit'), label: l10n.kycSubmit, loading: _busy, onPressed: _submit),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ── Demande de retrait ──

const _operators = ['Orange Money', 'MTN MoMo', 'Moov Money', 'Wave'];

class WithdrawalScreen extends ConsumerStatefulWidget {
  const WithdrawalScreen({super.key, required this.wallet});
  final IntercessorWallet wallet;

  @override
  ConsumerState<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends ConsumerState<WithdrawalScreen> {
  final _amount = TextEditingController();
  late final _phone = TextEditingController(text: ref.read(meProvider)?.phone ?? '');
  String _operator = _operators.first;
  WithdrawalQuote? _quote;
  Timer? _timer;
  bool _busy = false;
  bool _confirming = false;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _amount.dispose();
    _phone.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), ''));

  void _onAmount(String _) {
    setState(() {
      _quote = null;
      _error = null;
    });
    _timer?.cancel();
    final v = _value;
    if (v == null || v <= 0) return;
    _timer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final q = await ref.read(intercessionRepositoryProvider).withdrawalQuote(v);
        if (mounted && _value == v) setState(() => _quote = q);
      } catch (_) {}
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final w = widget.wallet;
    final v = _value ?? 0;
    String? problem;
    if (v < w.minWithdrawal) {
      problem = l10n.withdrawErrMin(formatAmount(w.minWithdrawal, w.symbol));
    } else if (v > w.available) {
      problem = l10n.withdrawErrAvailable(formatAmount(w.available, w.symbol));
    } else if (!RegExp(r'^\+\d{8,15}$').hasMatch(_phone.text.trim())) {
      problem = l10n.withdrawErrPhone;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(intercessionRepositoryProvider).requestWithdrawal(amount: v, phone: _phone.text.trim(), operator: _operator);
      if (!mounted) return;
      showToast(context, l10n.withdrawSent);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _confirming = false;
        _error = intercessionError(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final w = widget.wallet;
    final q = _quote;
    return Container(
      color: c.background,
      child: FixedHeaderPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(l10n.withdrawRequest, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
            const SizedBox(height: 4),
            Text(l10n.withdrawAvailableLine(formatAmount(w.available, w.symbol)), style: AppText.subheadline.tint(c.secondaryLabel)),
          ]),
        ),
        body: PinnedScrollBody(storageKey: 'inter-withdraw', slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Label(l10n.withdrawAmount),
                _field(context, _amount, l10n.withdrawAmountHint(formatAmount(w.minWithdrawal, w.symbol)),
                    key: const ValueKey('withdraw-amount'), type: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: _onAmount, suffix: w.symbol),
                _Label(l10n.withdrawPhone),
                _field(context, _phone, '+225…', key: const ValueKey('withdraw-phone'), type: TextInputType.phone),
                _Label(l10n.withdrawOperator),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final o in _operators)
                    IntrinsicWidth(child: FilterPill(key: ValueKey('withdraw-op-$o'), label: o, selected: _operator == o, onTap: () => setState(() => _operator = o))),
                ]),
                if (q != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    key: const ValueKey('withdraw-quote'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Column(children: [
                      _line(l10n.withdrawQuoteAmount, formatAmount(q.amount, q.symbol)),
                      _line(l10n.withdrawQuoteFee, formatAmount(q.fee, q.symbol)),
                      _line(l10n.withdrawQuoteNet, formatAmount(q.net, q.symbol), bold: true),
                    ]),
                  ),
                ],
                const SizedBox(height: 14),
                Text(l10n.withdrawManualNote, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.4)),
                const SizedBox(height: 14),
                if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, key: const ValueKey('withdraw-error'), style: AppText.footnote.tint(c.label))),
                if (!_confirming)
                  PrimaryButton(
                    key: const ValueKey('withdraw-continue'),
                    label: l10n.withdrawContinue,
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      setState(() => _confirming = true);
                    },
                  )
                else ...[
                  Text(l10n.withdrawConfirmText(formatAmount(q?.net ?? _value ?? 0, w.symbol), _operator, _phone.text.trim()),
                      key: const ValueKey('withdraw-confirm-text'), style: AppText.subheadline.copyWith(height: 1.45)),
                  const SizedBox(height: 10),
                  PrimaryButton(key: const ValueKey('withdraw-confirm'), label: l10n.withdrawConfirm, loading: _busy, onPressed: _submit),
                  CupertinoButton(onPressed: _busy ? null : () => setState(() => _confirming = false), child: Text(l10n.commonCancel, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel))),
                ],
                CupertinoButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.commonClose, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _line(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tint(bold ? context.colors.label : context.colors.secondaryLabel))),
          Text(value, style: (bold ? AppText.subheadlineEmphasized : AppText.subheadline).tabular),
        ]),
      );
}
