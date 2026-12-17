import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../seed/seed_models.dart';

class MySeedsScreen extends ConsumerStatefulWidget {
  const MySeedsScreen({super.key});
  @override
  ConsumerState<MySeedsScreen> createState() => _MySeedsScreenState();
}

class _MySeedsScreenState extends ConsumerState<MySeedsScreen> {
  @override
  void initState() {
    super.initState();
    // Reçus du serveur : la copie du téléphone se met à jour (reste telle quelle hors connexion)
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(seedsProvider.notifier).syncFromApi());
  }

  @override
  Widget build(BuildContext context) {
    // Uniquement le mois en cours (solde et liste)
    final now = DateTime.now();
    final seeds = seedsOfMonth(ref.watch(seedsProvider), now);
    final month = DateFormat.yMMMM(context.intlLocale).format(now);
    final thisYear = seeds.where((s) => s.success).toList();
    final total = thisYear.fold<int>(0, (a, s) => a + s.amount);
    final churches = thisYear.map((s) => s.orgName.split(' · ').first).toSet().length;
    final top = MediaQuery.paddingOf(context).top;

    // Fond opaque : sans lui, la page est transparente pendant la transition et se superpose au profil
    return Scaffold(
      backgroundColor: context.colors.background,
      body: ListView(
      padding: EdgeInsets.fromLTRB(16, top + 8, 16, MediaQuery.paddingOf(context).bottom + 16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () => context.pop(),
            child: Icon(CupertinoIcons.chevron_back, color: context.colors.accentText, size: 26, semanticLabel: context.l10n.commonBack),
          ),
        ),
        Text(context.l10n.mySeedsTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.colors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.mySeedsTotalMonth(month), style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
            const SizedBox(height: 4),
            // Grand montant : réduit plutôt que renvoyé à la ligne si le texte est très grand
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(formatAmount(total), maxLines: 1, style: AppText.largeTitle.copyWith(fontSize: 32, letterSpacing: -0.8).tabular),
            ),
            const SizedBox(height: 4),
            Text('${context.l10n.mySeedsCount(thisYear.length)} · ${context.l10n.mySeedsChurches(churches)}',
                style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
          ]),
        ),
        const SizedBox(height: 16),
        if (seeds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(context.l10n.mySeedsEmpty, textAlign: TextAlign.center, style: AppText.footnote.tint(context.colors.secondaryLabel)),
          )
        else
          for (final s in seeds)
            Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.separator))),
              child: Row(children: [
                OrgAvatar(seed: s.seed, name: s.orgName, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                    const SizedBox(height: 2),
                    Text('${s.orgName.split(' · ').first} · ${DateFormat.MMMd(context.intlLocale).format(s.at)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(context.colors.secondaryLabel).tabular),
                    if (s.fee > 0)
                      Text(context.l10n.mySeedsFeeIncluded(formatAmount(s.fee, s.symbol)),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(context.colors.tertiaryLabel).tabular),
                  ]),
                ),
                const SizedBox(width: 8),
                // Montant jamais coupé : réduit si la place manque (très grande taille de texte)
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatAmount(s.amount, s.symbol), maxLines: 1, style: AppText.subheadlineEmphasized.tabular),
                    ),
                    const SizedBox(height: 2),
                    Text(s.success ? context.l10n.mySeedsReceived : context.l10n.mySeedsFailed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: s.success ? AppText.caption1Emphasized.tint(context.colors.accentText) : AppText.caption1Emphasized.tint(context.colors.secondaryLabel)),
                  ]),
                ),
              ]),
            ),
        const SizedBox(height: 12),
        Text(context.l10n.mySeedsDemo,
            textAlign: TextAlign.center, style: AppText.caption1.tint(context.colors.tertiaryLabel)),
      ],
    ),
    );
  }
}
