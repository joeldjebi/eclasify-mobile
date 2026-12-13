import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/auth/auth_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'seed_models.dart';

class SeedResultScreen extends ConsumerStatefulWidget {
  const SeedResultScreen({super.key, required this.args});
  final ({SeedArgs args, bool success}) args;
  @override
  ConsumerState<SeedResultScreen> createState() => _SeedResultScreenState();
}

class _SeedResultScreenState extends ConsumerState<SeedResultScreen> {
  late final SeedRecord _record;

  @override
  void initState() {
    super.initState();
    final a = widget.args.args;
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    String part() => List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    _record = SeedRecord(
      reference: 'ECL-${part()}-${part()}',
      title: a.teaching.title,
      orgName: '${a.teaching.org.name} · ${a.teaching.branchName}',
      seed: a.teaching.org.id,
      amount: a.amount,
      symbol: a.symbol,
      method: a.methodName,
      at: DateTime.now(),
      success: widget.args.success,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(seedsProvider.notifier).add(_record));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: widget.args.success ? _success(context) : _failure(context),
      );

  Widget _success(BuildContext context) {
    final phone = ref.watch(meProvider)?.phone;
    final masked = phone == null || phone.length < 6 ? '' : ' · ${phone.substring(0, phone.length - 8)} •• ${phone.substring(phone.length - 4)}';
    final rows = [
      ('Montant', formatAmount(_record.amount, _record.symbol)),
      ('Bénéficiaire', _record.orgName),
      ('Pour', _record.title),
      ('Moyen', '${_record.method}$masked'),
      ('Date', DateFormat("d MMM y 'à' HH:mm", 'fr_FR').format(_record.at)),
      ('Référence', _record.reference),
    ];
    return Stack(children: [
      Container(
        height: 220,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.miniPlayer, AppColors.bg]),
        ),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 10))],
                ),
                child: const Icon(CupertinoIcons.checkmark_alt, color: AppColors.bg, size: 46),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Merci, votre semence est reçue',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            const SizedBox(height: 8),
            const Text('Que Dieu vous bénisse. Un reçu vous a été envoyé par SMS.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5)),
            const SizedBox(height: 4),
            const Text('(Démonstration : aucun paiement réel.)', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.gold)),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: i == rows.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0xFF2E2E2E))),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 100, child: Text(rows[i].$1, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary))),
                      Expanded(child: Text(rows[i].$2, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                    ]),
                  ),
              ]),
            ),
            const Spacer(),
            DarkButton(
              label: 'Partager le reçu',
              icon: CupertinoIcons.share,
              onPressed: () => showToast(context, 'Le partage du reçu arrive avec les paiements réels.'),
            ),
            const SizedBox(height: 10),
            GoldButton(label: 'Reprendre l’écoute', onPressed: () => context.pop()),
          ]),
        ),
      ),
    ]);
  }

  Widget _failure(BuildContext context) {
    final a = widget.args.args;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(color: Color(0x29FF6B6B), shape: BoxShape.circle),
              child: const Icon(CupertinoIcons.xmark, color: AppColors.danger, size: 40),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Le paiement n’a pas abouti',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'La demande a expiré ou a été refusée par ${a.methodName}. '),
              const TextSpan(text: 'Aucun montant n’a été débité.', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
            ]),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'Vérifiez votre solde et que votre téléphone est allumé, puis réessayez. Vous pouvez aussi choisir un autre moyen de paiement.',
              style: TextStyle(fontSize: 14, color: Color(0xFFB3B3B3), height: 1.5),
            ),
          ),
          const Spacer(),
          DarkButton(label: 'Choisir un autre moyen', onPressed: () => context.pushReplacement('/seed/${a.teaching.id}')),
          const SizedBox(height: 10),
          GoldButton(label: 'Réessayer', onPressed: () => context.pushReplacement('/seed-pending', extra: a)),
        ]),
      ),
    );
  }
}
