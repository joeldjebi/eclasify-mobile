import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/pay_channels.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../payments/pay_widgets.dart';
import 'seed_models.dart';
import 'seed_navigation.dart';

/// Attente de la confirmation du paiement FineoPay.
///
/// Le fidèle paie sur la page FineoPay (Safari sur iOS, navigateur intégré ailleurs). Cet écran interroge le statut de la
/// semence toutes les 3 secondes (et dès le retour dans l'app), puis ouvre l'écran de résultat.
/// Ouvert par le lien profond `eclesify://app/seed-return/<id>` (retour de la page de paiement),
/// il n'a que l'identifiant : [seed] est alors chargé depuis l'API.
class SeedPendingScreen extends ConsumerStatefulWidget {
  const SeedPendingScreen({
    super.key,
    required this.seedId,
    this.seed,
    this.pollInterval = const Duration(seconds: 3),
  });
  final String seedId;
  final SeedInfo? seed;
  final Duration pollInterval;
  @override
  ConsumerState<SeedPendingScreen> createState() => _SeedPendingScreenState();
}

class _SeedPendingScreenState extends ConsumerState<SeedPendingScreen>
    with WidgetsBindingObserver {
  /// Au-delà (3 minutes), on arrête d'interroger : le fidèle peut vérifier à la main.
  static const _maxPolls = 60;
  Timer? _timer;
  SeedInfo? _seed;
  List<ValidationItem> _validation = const [];
  bool _instructionsMode = false; // créée sans page de paiement : on suit les instructions
  int _polls = 0;
  bool _checking = false;
  bool _gaveUp = false;

  @override
  void initState() {
    super.initState();
    _seed = widget.seed;
    _validation = widget.seed?.validationData ?? const [];
    _instructionsMode = widget.seed != null && widget.seed!.paymentUrl == null && _validation.isNotEmpty;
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
    // Retour de la page de paiement (navigateur fermé) : on vérifie tout de suite
    if (state == AppLifecycleState.resumed) _check(force: true);
  }

  Future<void> _check({bool force = false}) async {
    if (_checking || (_gaveUp && !force)) return;
    _checking = true;
    try {
      final s = await ref.read(paymentGatewayProvider).status(widget.seedId);
      if (!mounted) return;
      if (!s.isPending) {
        _timer?.cancel();
        context.pushReplacement('/seed-result', extra: s);
        return;
      }
      setState(() {
        _seed = s;
        if (s.validationData.isNotEmpty) _validation = s.validationData;
      });
    } catch (_) {
      // Réseau coupé ou erreur passagère : on réessaiera au prochain passage
    } finally {
      _checking = false;
    }
    if (mounted && ++_polls >= _maxPolls && !_gaveUp) {
      _timer?.cancel();
      setState(() => _gaveUp = true);
    }
  }

  void _checkAgain() {
    setState(() {
      _gaveUp = false;
      _polls = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(widget.pollInterval, (_) => _check());
    _check(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final seed = _seed;
    final l10n = context.l10n;
    // FineoPay PSP sans page de paiement : instructions à suivre au lieu des étapes de la page
    final instructions = _instructionsMode && _validation.isNotEmpty;
    final steps = [
      (l10n.seedStepPageOpened, 'done'),
      (l10n.seedStepPayOnPage, 'current'),
      (l10n.seedStepReceipt, 'todo'),
    ];
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: FillScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.seedTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subheadlineEmphasized,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  color: context.colors.accent.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    color: context.colors.accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: context.colors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.creditcard,
                      color: context.colors.onAccent,
                      size: 34,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Text(
              _gaveUp
                  ? l10n.seedStillWaitingTitle
                  : instructions
                  ? l10n.payInstructionsTitle
                  : l10n.seedPayTitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.title1,
            ),
            const SizedBox(height: 10),
            if (seed != null && instructions)
              Text(l10n.payInstructionsRequest(formatAmount(seed.paid, seed.symbol), seed.orgName),
                  textAlign: TextAlign.center, style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5))
            else if (seed != null)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: l10n.seedPayRequestBefore),
                    TextSpan(
                      text: formatAmount(seed.paid, seed.symbol),
                      style: AppText.subheadlineEmphasized.tabular,
                    ),
                    TextSpan(text: l10n.seedPayRequestAfter(seed.orgName)),
                  ],
                ),
                textAlign: TextAlign.center,
                style: AppText.subheadline
                    .tint(context.colors.secondaryLabel)
                    .copyWith(height: 1.5),
              ),
            const SizedBox(height: 24),
            if (instructions)
              PaymentInstructions(items: _validation)
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.colors.secondaryBackground,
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
                                  'done' => context.colors.accent,
                                  'current' => context.colors.accentSoft,
                                  _ => context.colors.fill,
                                },
                              ),
                              child: steps[i].$2 == 'done'
                                  ? Icon(
                                      CupertinoIcons.checkmark,
                                      size: 14,
                                      color: context.colors.onAccent,
                                    )
                                  : Text(
                                      '${i + 1}',
                                      style:
                                          (steps[i].$2 == 'current'
                                                  ? AppText.footnoteEmphasized
                                                        .tint(
                                                          context
                                                              .colors
                                                              .accentText,
                                                        )
                                                  : AppText.footnoteEmphasized
                                                        .tint(
                                                          context
                                                              .colors
                                                              .tertiaryLabel,
                                                        ))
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
                                    ? AppText.subheadline.tint(
                                        context.colors.tertiaryLabel,
                                      )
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
                    color: context.colors.accentText,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _gaveUp
                        ? l10n.seedStillWaitingText
                        : instructions
                        ? l10n.payWaitingValidation
                        : l10n.seedWaitingConfirmation,
                    textAlign: TextAlign.center,
                    style: AppText.footnote.tint(context.colors.secondaryLabel),
                  ),
                ),
              ],
            ),
            const Spacer(),
            if (_gaveUp)
              PrimaryButton(label: l10n.seedCheckAgain, onPressed: _checkAgain),
            if (seed?.paymentUrl != null)
              SecondaryButton(
                label: l10n.seedReopenPayment,
                onPressed: () => launchUrl(
                  Uri.parse(seed!.paymentUrl!),
                  mode: seedPaymentLaunchMode,
                ),
              ),
            CupertinoButton(
              onPressed: () => leaveSeedFlow(
                context,
                fallback: seed == null ? '/home' : seedOriginRoute(seed),
              ),
              child: Text(
                l10n.commonClose,
                style: AppText.subheadlineEmphasized.tint(
                  context.colors.secondaryLabel,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
