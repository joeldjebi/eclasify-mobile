import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../seed/seed_models.dart';

class MySeedsScreen extends ConsumerWidget {
  const MySeedsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seeds = ref.watch(seedsProvider);
    final year = DateTime.now().year;
    final thisYear = seeds.where((s) => s.success && s.at.year == year).toList();
    final total = thisYear.fold<int>(0, (a, s) => a + s.amount);
    final churches = thisYear.map((s) => s.orgName.split(' · ').first).toSet().length;
    final top = MediaQuery.paddingOf(context).top;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, top + 8, 16, MediaQuery.paddingOf(context).bottom + 16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () => context.pop(),
            child: const Icon(CupertinoIcons.chevron_back, color: Colors.white, semanticLabel: 'Retour'),
          ),
        ),
        const Text('Mes semences', style: AppText.largeTitle),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFF2A1F0C), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Total semé en $year', style: const TextStyle(fontSize: 13, color: AppColors.sand)),
            const SizedBox(height: 4),
            Text(formatAmount(total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
            const SizedBox(height: 4),
            Text('${thisYear.length} semence${thisYear.length > 1 ? 's' : ''} · $churches église${churches > 1 ? 's' : ''}',
                style: const TextStyle(fontSize: 13, color: AppColors.sand)),
          ]),
        ),
        const SizedBox(height: 16),
        if (seeds.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Text('Vos semences et leurs reçus apparaîtront ici.', textAlign: TextAlign.center, style: AppText.subhead),
          )
        else
          for (final s in seeds)
            Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.divider))),
              child: Row(children: [
                OrgAvatar(seed: s.seed, name: s.orgName, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline),
                    const SizedBox(height: 2),
                    Text('${s.orgName.split(' · ').first} · ${DateFormat('d MMM', 'fr_FR').format(s.at)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 12.5)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(formatAmount(s.amount, s.symbol), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(s.success ? 'Reçue' : 'Échouée',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: s.success ? AppColors.gold : AppColors.danger)),
                ]),
              ]),
            ),
        const SizedBox(height: 12),
        const Text('Démonstration : ces semences sont enregistrées sur ce téléphone, sans paiement réel.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
      ],
    );
  }
}
