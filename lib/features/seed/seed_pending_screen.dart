import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/i18n.dart';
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
    final l10n = context.l10n;
    final steps = [
      (l10n.seedStepRequestSent(a.methodName), 'done'),
      (l10n.seedStepConfirmCode, 'current'),
      (l10n.seedStepReceiptSms, 'todo'),
    ];
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: FillScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(children: [
                Expanded(child: Text(l10n.seedTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized)),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(l10n.seedStepOf(2, 2),
                      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
                ),
              ]),
            ),
            const _DemoBanner(),
            const SizedBox(height: 24),
            Center(
              child: Semantics(
                button: true,
                label: l10n.seedSimulateConfirm,
                child: GestureDetector(
                  onTap: () => _finish(true),
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(color: context.colors.accent.withValues(alpha: 0.08), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(color: context.colors.accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: context.colors.accent, shape: BoxShape.circle),
                        child: Icon(CupertinoIcons.device_phone_portrait, color: context.colors.onAccent, size: 34),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(l10n.seedValidateOnPhone,
                textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title1),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: l10n.seedPendingRequestBefore(a.methodName)),
                TextSpan(text: formatAmount(a.amount, a.symbol), style: AppText.subheadlineEmphasized.tabular),
                TextSpan(text: l10n.seedPendingRequestAfter),
              ]),
              textAlign: TextAlign.center,
              style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.card)),
              child: Column(children: [
                for (var i = 0; i < steps.length; i++)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: switch (steps[i].$2) { 'done' => context.colors.accent, 'current' => context.colors.accentSoft, _ => context.colors.fill },
                        ),
                        child: steps[i].$2 == 'done'
                            ? Icon(CupertinoIcons.checkmark, size: 14, color: context.colors.onAccent)
                            : Text('${i + 1}',
                                style: (steps[i].$2 == 'current' ? AppText.footnoteEmphasized.tint(context.colors.accentText) : AppText.footnoteEmphasized.tint(context.colors.tertiaryLabel)).tabular),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(steps[i].$1,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: steps[i].$2 == 'todo' ? AppText.subheadline.tint(context.colors.tertiaryLabel) : AppText.subheadline),
                      ),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: context.colors.accentText, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(l10n.seedWaiting('${_left.inMinutes}:${(_left.inSeconds % 60).toString().padLeft(2, '0')}'),
                    style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
              ),
            ]),
            const Spacer(),
            SecondaryButton(label: l10n.seedResend, onPressed: () => setState(() => _left = _limit)),
            CupertinoButton(
              onPressed: () => context.pop(),
              child: Text(l10n.commonCancel, style: AppText.subheadlineEmphasized.tint(context.colors.secondaryLabel)),
            ),
          ],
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
        decoration: BoxDecoration(color: context.colors.accentSoft, borderRadius: BorderRadius.circular(10)),
        child: Text(
          context.l10n.seedDemoBanner,
          textAlign: TextAlign.center,
          style: AppText.caption1.tint(context.colors.accentText),
        ),
      );
}
