import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/player_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'seed_models.dart';

/// Couleur d'un opérateur (pastille).
Color methodColor(String code) => switch (code) {
      'ORANGE_MONEY' => const Color(0xFFFF7900),
      'MTN_MOMO' => const Color(0xFFFFCC00),
      'MOOV_MONEY' => const Color(0xFF0066B3),
      'WAVE' => const Color(0xFF1DC8F2),
      _ => const Color(0xFF8E8E93),
    };

final _teachingProvider = FutureProvider.family<Teaching, String>((ref, id) async {
  final playing = ref.read(playerProvider).teaching;
  if (playing?.id == id) return playing!;
  return ref.read(catalogProvider).teaching(id);
});

class SeedScreen extends ConsumerStatefulWidget {
  const SeedScreen({super.key, required this.teachingId});
  final String teachingId;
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
    final teaching = ref.watch(_teachingProvider(widget.teachingId));
    final countries = ref.watch(countriesProvider);
    return Scaffold(
      backgroundColor: AppColors.surface,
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
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF4A4A4A), borderRadius: BorderRadius.circular(99))),
        ),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Semer pour ce message', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
              const SizedBox(height: 4),
              Text('${t.title}\n${t.org.name} · ${t.branchName}', style: AppText.subhead.copyWith(height: 1.4)),
            ]),
          ),
          RoundIconButton(
            icon: CupertinoIcons.xmark,
            label: 'Fermer',
            size: 32,
            iconSize: 16,
            background: const Color(0xFF2E2E2E),
            onPressed: () => context.pop(),
          ),
        ]),
        const SizedBox(height: 16),
        const _Label('Montant'),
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
                child: Text(formatAmount(a, c.currencySymbol),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: customValue == null && _amount == a ? AppColors.bg : AppColors.text,
                    )),
              ),
          ],
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _custom,
          placeholder: 'Autre montant',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: const TextStyle(color: AppColors.text, fontSize: 15),
          placeholderStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
          suffix: Padding(padding: const EdgeInsets.only(right: 14), child: Text(c.currencySymbol, style: AppText.subhead)),
          decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(12)),
        ),
        if (customValue != null && (customValue < c.minAmount || customValue > c.maxAmount))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Entre ${formatAmount(c.minAmount, c.currencySymbol)} et ${formatAmount(c.maxAmount, c.currencySymbol)}.',
                style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ),
        const SizedBox(height: 16),
        const _Label('Moyen de paiement'),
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
                  Container(width: 22, height: 22, decoration: BoxDecoration(color: methodColor(m.code), borderRadius: BorderRadius.circular(6))),
                  const SizedBox(width: 8),
                  Flexible(child: Text(m.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 16),
        CupertinoTextField(
          controller: _message,
          placeholder: 'Un mot pour le prédicateur (facultatif)',
          maxLength: 200,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          style: const TextStyle(color: AppColors.text, fontSize: 15),
          placeholderStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
          decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(12)),
        ),
        const SizedBox(height: 20),
        GoldButton(
          label: 'Semer ${formatAmount(total, c.currencySymbol)}',
          onPressed: !valid
              ? null
              : () async {
                  if (!await requireLogin(context, ref, reason: 'semer')) return;
                  if (!context.mounted) return;
                  final method = c.paymentMethods.firstWhere((m) => m.code == _method);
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
          'Paiement sécurisé par FineoPay. Un reçu vous est envoyé.\nVotre semence va à : ${t.org.name} · ${t.branchName}.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(height: 1.5),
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
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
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
          duration: const Duration(milliseconds: 150),
          alignment: filled ? Alignment.center : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: filled && selected ? AppColors.gold : AppColors.chip,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.gold : AppColors.chip, width: 2),
          ),
          child: child,
        ),
      );
}
