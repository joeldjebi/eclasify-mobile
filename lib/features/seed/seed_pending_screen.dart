import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'seed_models.dart';

/// Attente de la validation Mobile Money sur le téléphone du fidèle.
/// Démonstration : le vrai paiement arrivera avec FineoPay ; ici, toucher le téléphone simule la validation.
class SeedPendingScreen extends StatefulWidget {
  const SeedPendingScreen({super.key, required this.args});
  final SeedArgs args;
  @override
  State<SeedPendingScreen> createState() => _SeedPendingScreenState();
}

class _SeedPendingScreenState extends State<SeedPendingScreen> {
  static const _limit = Duration(minutes: 2);
  late final Timer _timer;
  Duration _left = _limit;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _left -= const Duration(seconds: 1));
      if (_left <= Duration.zero) _finish(false);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _finish(bool success) {
    _timer.cancel();
    context.pushReplacement('/seed-result', extra: (args: widget.args, success: success));
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    final steps = [
      ('Demande envoyée à ${a.methodName}', 'done'),
      ('Confirmez avec votre code secret', 'current'),
      ('Reçu envoyé par SMS', 'todo'),
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(
              height: 40,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Semence', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text('Étape 2 sur 2', style: AppText.subhead),
              ]),
            ),
            const _DemoBanner(),
            const SizedBox(height: 24),
            Center(
              child: Semantics(
                button: true,
                label: 'Simuler la confirmation du paiement',
                child: GestureDetector(
                  onTap: () => _finish(true),
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: const BoxDecoration(color: Color(0x14F2B544), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: const BoxDecoration(color: Color(0x29F2B544), shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                        child: const Icon(CupertinoIcons.device_phone_portrait, color: AppColors.bg, size: 34),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Text('Validez le paiement sur votre téléphone',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.2)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${a.methodName} vous envoie une demande de '),
                TextSpan(text: formatAmount(a.amount, a.symbol), style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                const TextSpan(text: '. Saisissez votre code secret pour confirmer.'),
              ]),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                for (var i = 0; i < steps.length; i++)
                  SizedBox(
                    height: 48,
                    child: Row(children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: switch (steps[i].$2) { 'done' => AppColors.gold, 'current' => const Color(0x2EF2B544), _ => AppColors.chip },
                        ),
                        child: steps[i].$2 == 'done'
                            ? const Icon(CupertinoIcons.checkmark, size: 14, color: AppColors.bg)
                            : Text('${i + 1}',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                                    color: steps[i].$2 == 'current' ? AppColors.gold : AppColors.textMuted)),
                      ),
                      const SizedBox(width: 12),
                      Text(steps[i].$1, style: TextStyle(fontSize: 14, color: steps[i].$2 == 'todo' ? AppColors.textMuted : AppColors.text)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text('En attente de votre confirmation · ${_left.inMinutes}:${(_left.inSeconds % 60).toString().padLeft(2, '0')}',
                  style: AppText.subhead),
            ]),
            const Spacer(),
            DarkButton(label: 'Je n’ai rien reçu : renvoyer la demande', onPressed: () => setState(() => _left = _limit)),
            CupertinoButton(
              onPressed: () => context.pop(),
              child: const Text('Annuler', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x1FF2B544), borderRadius: BorderRadius.circular(10)),
        child: const Text(
          'Démonstration : aucun paiement réel. Touchez le téléphone pour simuler la validation.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: AppColors.gold),
        ),
      );
}
