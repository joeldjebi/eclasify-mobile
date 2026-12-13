import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

const themes = [
  (label: 'Foi', color: Color(0xFF8A5A12)),
  (label: 'Prière', color: Color(0xFF1F4E5F)),
  (label: 'Famille', color: Color(0xFF6B2737)),
  (label: 'Louange', color: Color(0xFF2E2A6B)),
];

class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgs = ref.watch(organizationsProvider(null));
    // Nom du thème (2 lignes ≈ 44 px sur 92) : la case grandit avec la taille de texte du téléphone.
    final themeGrowth = (MediaQuery.textScalerOf(context).scale(44) - 44).clamp(0.0, double.infinity);
    return RefreshIndicator(
      color: AppColors.gold,
      // Tirer pour actualiser : nouvel ordre aléatoire des ministères
      onRefresh: () async {
        ref.read(catalogSeedProvider.notifier).reshuffle();
        await ref.read(organizationsProvider(null).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 16, 16, MediaQuery.paddingOf(context).bottom + 16),
        children: [
          const Text('Explorer', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => context.push('/explore/search'),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                const Icon(CupertinoIcons.search, color: AppColors.bg, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Église, prédicateur, enseignement…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subheadlineEmphasized.copyWith(color: const Color(0xFF535353))),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Ministères vérifiés', compact: true),
          orgs.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
            data: (page) => Column(children: [for (final o in page.items) OrgListTile(org: o)]),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Parcourir par thème', compact: true),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 171 / (92 + themeGrowth),
            children: [
              for (final t in themes)
                GestureDetector(
                  onTap: () => context.push('/explore/search', extra: t.label),
                  child: Container(
                    decoration: BoxDecoration(color: t.color, borderRadius: BorderRadius.circular(8)),
                    clipBehavior: Clip.antiAlias,
                    padding: const EdgeInsets.all(12),
                    child: Stack(children: [
                      Text(t.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
                      Positioned(
                        right: -22,
                        bottom: -20,
                        child: Transform.rotate(
                          angle: 0.42,
                          child: Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(6)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ligne « ministère » avec avatar, badge vérifié et bouton Suivre.
class OrgListTile extends ConsumerWidget {
  const OrgListTile({super.key, required this.org, this.subtitle});
  final OrgSummary org;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final following = ref.watch(followsProvider).any((o) => o.id == org.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.openOrg(org.slug),
            child: Row(children: [
              OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: OrgName(org.name, acronym: org.acronym, style: AppText.subheadlineEmphasized)),
                    const SizedBox(width: 5),
                    const VerifiedBadge(),
                  ]),
                  Text(subtitle ?? org.countryName ?? 'Ministère vérifié',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.secondary),
                ]),
              ),
            ]),
          ),
        ),
        // Espace net entre le nom et le bouton (le nom passe au sigle ou se tronque avant)
        const SizedBox(width: 12),
        FollowButton(
          following: following,
          onPressed: () async {
            if (!following && !await requireLogin(context, ref, reason: 'suivre ${org.name}')) return;
            ref.read(followsProvider.notifier).toggle(org);
          },
        ),
      ]),
    );
  }
}
