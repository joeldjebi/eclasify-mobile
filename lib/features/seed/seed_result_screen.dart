import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'seed_models.dart';
import 'seed_navigation.dart';

/// Résultat d'une semence : reçu si le paiement a réussi, sinon message doux avec « Réessayer ».
/// Reçoit la semence telle que l'API la renvoie (voir SeedPendingScreen).
class SeedResultScreen extends ConsumerStatefulWidget {
  const SeedResultScreen({super.key, required this.seed});
  final SeedInfo seed;
  @override
  ConsumerState<SeedResultScreen> createState() => _SeedResultScreenState();
}

class _SeedResultScreenState extends ConsumerState<SeedResultScreen> {
  @override
  void initState() {
    super.initState();
    // « Mes semences » : la copie locale se met à jour avec le reçu du serveur
    if (widget.seed.isSuccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(seedsProvider.notifier).syncFromApi());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: widget.seed.isSuccess ? _success(context) : _failure(context),
      );

  Widget _success(BuildContext context) {
    final l10n = context.l10n;
    final seed = widget.seed;
    final at = (seed.paidAt ?? seed.createdAt).toLocal();
    final paid = formatAmount(seed.paid, seed.symbol);
    final rows = [
      // Frais de service : détail semence + frais + total payé ; sinon (ancien paiement ou église qui les supporte) le montant seul
      if (seed.serviceFee > 0) ...[
        (l10n.seedPrice, formatAmount(seed.amount, seed.symbol)),
        (l10n.seedServiceFee, formatAmount(seed.serviceFee, seed.symbol)),
        (l10n.seedTotalPaid, paid),
      ] else
        (l10n.seedReceiptAmount, paid),
      (l10n.seedReceiptRecipient, seed.branchName == null ? seed.orgName : '${seed.orgName} · ${seed.branchName}'),
      (l10n.seedReceiptFor, seed.targetTitle),
      (l10n.seedReceiptDate, l10n.seedReceiptDateTime(DateFormat.yMMMd(context.intlLocale).format(at), DateFormat.jm(context.intlLocale).format(at))),
      (l10n.seedReceiptNumber, seed.receiptNumber ?? seed.reference),
    ];
    return Stack(children: [
      Container(
        height: 220,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [context.colors.secondaryBackground, context.colors.background]),
        ),
      ),
      SafeArea(
        child: FillScrollView(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
          children: [
            Center(
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: context.colors.accentText,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: context.colors.accentText.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Icon(CupertinoIcons.checkmark_alt, color: context.colors.onAccent, size: 46),
              ),
            ),
            const SizedBox(height: 24),
            Text(context.l10n.seedSuccessTitle,
                textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title1),
            const SizedBox(height: 8),
            Text(context.l10n.seedSuccessBlessing,
                textAlign: TextAlign.center, style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
            const SizedBox(height: 4),
            const SizedBox(height: AppSpace.xl),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.card)),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: i == rows.length - 1 ? null : Border(bottom: BorderSide(color: context.colors.separator)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: MediaQuery.textScalerOf(context).scale(100).clamp(100.0, 140.0),
                        child: Text(rows[i].$1, style: AppText.subheadline.tint(context.colors.secondaryLabel)),
                      ),
                      Expanded(
                          child: Text(rows[i].$2,
                              textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tabular)),
                    ]),
                  ),
              ]),
            ),
            const Spacer(),
            SecondaryButton(
              label: context.l10n.seedShareReceipt,
              icon: CupertinoIcons.share,
              onPressed: () => SharePlus.instance.share(ShareParams(
                text: context.l10n.seedShareReceiptText(rows.last.$2, paid, widget.seed.orgName, rows[rows.length - 2].$2),
              )),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: context.l10n.seedResumeListening,
              onPressed: () => resumeListeningAfterSeed(context, ref, widget.seed),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _failure(BuildContext context) {
    final seed = widget.seed;
    final expired = seed.status == 'EXPIRED';
    return SafeArea(
      child: FillScrollView(
        padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
        children: [
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: context.colors.accentSoft, shape: BoxShape.circle),
              child: Icon(CupertinoIcons.arrow_counterclockwise, color: context.colors.accentText, size: 40),
            ),
          ),
          const SizedBox(height: 24),
          Text(context.l10n.seedFailedTitle,
              textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title1),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: expired ? context.l10n.seedExpiredReason : context.l10n.seedFailedReason),
              TextSpan(text: context.l10n.seedFailedNoCharge, style: AppText.subheadlineEmphasized),
            ]),
            textAlign: TextAlign.center,
            style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.card)),
            child: Text(
              context.l10n.seedFailedAdvice,
              style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
            ),
          ),
          const Spacer(),
          // Un message : retour à son écran de semence ; un direct ou une église : retour à l'écran précédent
          PrimaryButton(
            label: context.l10n.commonRetry,
            onPressed: () => seed.targetType == 'TEACHING'
                ? context.pushReplacement('/seed/${seed.targetId}')
                : leaveSeedFlow(context, fallback: seedOriginRoute(seed)),
          ),
          const SizedBox(height: 10),
          CupertinoButton(
            onPressed: () => leaveSeedFlow(context, fallback: seedOriginRoute(seed)),
            child: Text(context.l10n.commonClose, style: AppText.subheadlineEmphasized.tint(context.colors.secondaryLabel)),
          ),
        ],
      ),
    );
  }
}
