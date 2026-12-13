import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';

class OrgScreen extends ConsumerWidget {
  const OrgScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(organizationProvider(slug));
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: detail.when(
        loading: () => const LoadingView(),
        error: (e, _) => SafeArea(child: ErrorView(error: e, onRetry: () => ref.invalidate(organizationProvider(slug)))),
        data: (d) {
          final org = d.org;
          final color = AppColors.coverFor(org.id);
          final following = ref.watch(followsProvider).any((o) => o.id == org.id);
          final localId = ref.watch(localChurchProvider)[org.id];
          final local = d.branches.where((b) => b.id == localId).firstOrNull;
          final teachings = ref.watch(orgTeachingsProvider(org.id));
          final top = MediaQuery.paddingOf(context).top;
          // Textes de l'en-tête (≈ 102 px : badge, nom sur 2 lignes, pays) : l'en-tête grandit avec eux.
          final headerGrowth = (MediaQuery.textScalerOf(context).scale(102) - 102).clamp(0.0, double.infinity);

          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
            children: [
              Container(
                height: 220 + top + headerGrowth,
                padding: EdgeInsets.fromLTRB(16, top + 8, 16, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color, Color.lerp(color, AppColors.bg, 0.6)!, AppColors.bg],
                    stops: const [0, 0.7, 1],
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RoundIconButton(icon: CupertinoIcons.chevron_back, label: 'Retour', onPressed: () => context.pop()),
                  const Spacer(),
                  // Logo (ou sigle / initiales) à gauche du nom : la hauteur de l'en-tête ne change pas.
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: 76),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const VerifiedBadge(size: 16),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text('Ministère vérifié',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.footnoteEmphasized.copyWith(color: const Color(0xFFF4DFB4))),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        Text(org.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
                        const SizedBox(height: 6),
                        Text(
                            [
                              if (org.acronym != null && org.acronym!.isNotEmpty) org.acronym!,
                              if (org.countryName != null) org.countryName!,
                              '${d.branches.length} ${d.branches.length > 1 ? 'églises' : 'église'}',
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.footnote.sand.tabular),
                      ]),
                    ),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(children: [
                  FollowButton(
                    following: following,
                    onPressed: () async {
                      if (!following && !await requireLogin(context, ref, reason: 'suivre ${org.name}')) return;
                      ref.read(followsProvider.notifier).toggle(org);
                    },
                  ),
                  const SizedBox(width: 12),
                  if (d.branches.length > 1)
                    Flexible(
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        minimumSize: const Size(0, 34),
                        color: AppColors.chip,
                        borderRadius: BorderRadius.circular(999),
                        onPressed: () => showChurchChoice(context, ref, d),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text('Mon église : ${local?.name ?? 'choisir'}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote),
                          ),
                          const SizedBox(width: 4),
                          const Icon(CupertinoIcons.chevron_down, size: 13, color: AppColors.text),
                        ]),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 12),
                  Semantics(
                    button: true,
                    label: 'Écouter',
                    child: GestureDetector(
                      onTap: () {
                        final first = teachings.value?.firstOrNull;
                        if (first != null) playAndOpen(context, ref, first);
                      },
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                        child: const Icon(CupertinoIcons.play_fill, color: AppColors.bg, size: 24),
                      ),
                    ),
                  ),
                ]),
              ),
              if (org.description != null && org.description!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Text(org.description!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.footnote.secondary.copyWith(height: 1.45)),
                ),
              const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 0), child: SectionTitle('Derniers messages', compact: true)),
              teachings.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e),
                data: (list) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: list.isEmpty
                      ? Text('Aucun message publié pour le moment.', style: AppText.footnote.secondary)
                      : Column(children: [
                          for (var i = 0; i < list.length && i < 5; i++)
                            TeachingRow(
                              teaching: list[i],
                              highlight: i == 0,
                              subtitle: '${list[i].preacher.fullName} · ${formatDuration(list[i].durationSec)}',
                              leading: Row(mainAxisSize: MainAxisSize.min, children: [
                                SizedBox(
                                  width: 16,
                                  child: Text('${i + 1}', textAlign: TextAlign.center, style: AppText.subheadline.secondary.tabular),
                                ),
                                const SizedBox(width: 12),
                                Cover(seed: list[i].id, imageUrl: list[i].coverUrl, size: 44, radius: 4, label: null),
                              ]),
                            ),
                        ]),
                ),
              ),
              if (d.series.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 0), child: SectionTitle('Séries et podcasts', compact: true)),
                Shelf(
                  height: 150,
                  textHeight: 16,
                  children: [
                    for (final s in d.series)
                      GestureDetector(
                        onTap: () => context.openSeries(s.id),
                        child: SizedBox(
                          width: 110,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Cover(seed: s.id, imageUrl: s.coverUrl, label: s.title, size: 110, fontSize: 14),
                            const SizedBox(height: 6),
                            Text(s.isPodcast ? 'Podcast' : 'Série', style: AppText.caption1.secondary),
                          ]),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
