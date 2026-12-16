import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/player_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'seed_models.dart';

/// Couleur d'un opérateur (pastille).
Color methodColor(String code) => switch (code) {
      'ORANGE_MONEY' => AppColors.orangeMoney,
      'MTN_MOMO' => AppColors.mtnMomo,
      'MOOV_MONEY' => AppColors.moovMoney,
      'WAVE' => AppColors.wave,
      _ => AppColors.otherOperator,
    };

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
  String? _method;
  final _custom = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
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
        child: teaching.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e),
          data: (t) => countries.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(error: e),
            data: (list) => _form(context, t, list.first),
          ),
        ),
      ),
    );
  }

  /// Ordre de la maquette : Orange Money, MTN, Moov, Wave, puis la carte.
  static const _methodOrder = ['ORANGE_MONEY', 'MTN_MOMO', 'MOOV_MONEY', 'WAVE'];
  List<PaymentMethodInfo> _sorted(List<PaymentMethodInfo> list) => [...list]..sort((a, b) {
      int rank(PaymentMethodInfo m) => m.type == 'CARD' ? 100 : (_methodOrder.indexOf(m.code) + 1).clamp(1, 99);
      return rank(a).compareTo(rank(b));
    });

  Widget _form(BuildContext context, Teaching t, Country c) {
    final methods = _sorted(c.paymentMethods);
    final amounts = c.suggestedAmounts.isEmpty ? [500, 1000, 2000, 5000] : c.suggestedAmounts;
    _amount ??= amounts.length > 2 ? amounts[2] : amounts.first;
    _method ??= methods.firstOrNull?.code;
    final customValue = int.tryParse(_custom.text.replaceAll(RegExp(r'\D'), ''));
    final total = customValue ?? _amount!;
    final valid = total >= c.minAmount && total <= c.maxAmount && _method != null;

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
        const SizedBox(height: 16),
        _Label(context.l10n.seedPaymentMethod),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 171 / 46,
          children: [
            for (final m in methods)
              _Choice(
                selected: _method == m.code,
                onTap: () => setState(() => _method = m.code),
                child: Row(children: [
                  const SizedBox(width: 12),
                  Container(width: 22, height: 22, decoration: BoxDecoration(color: methodColor(m.code), borderRadius: BorderRadius.circular(AppRadius.xs))),
                  const SizedBox(width: 8),
                  Flexible(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized)),
                ]),
              ),
          ],
        ),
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
        PrimaryButton(
          label: context.l10n.seedSowAmount(formatAmount(total, c.currencySymbol)),
          onPressed: !valid
              ? null
              : () async {
                  if (!await requireLogin(context, ref, reason: context.l10n.seedLoginReason)) return;
                  if (!context.mounted) return;
                  final method = c.paymentMethods.firstWhere((m) => m.code == _method);
                  // Page de paiement fournie par l'API : ouverte dans Safari (obligatoire sur iOS)
                  final checkout = await ref.read(paymentGatewayProvider).checkoutUrl(SeedRequest(
                        teachingId: t.id,
                        amount: total,
                        methodCode: method.code,
                        message: _message.text.trim().isEmpty ? null : _message.text.trim(),
                      ));
                  if (checkout != null) {
                    await launchUrl(checkout, mode: LaunchMode.inAppBrowserView);
                    return;
                  }
                  if (!context.mounted) return;
                  context.pushReplacement('/seed-pending',
                      extra: SeedArgs(
                        teaching: t,
                        amount: total,
                        methodName: method.name,
                        symbol: c.currencySymbol,
                        message: _message.text.trim().isEmpty ? null : _message.text.trim(),
                      ));
                },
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
