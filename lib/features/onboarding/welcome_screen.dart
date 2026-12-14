import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/lives/live_alerts.dart';
import '../../core/storage/local_store.dart';
import '../../ui/brand.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Premier lancement : choisir les églises à suivre.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late final Map<String, OrgSummary> _selected = {for (final o in ref.read(followsProvider)) o.id: o};
  String _search = '';

  void _finish({required bool follow}) {
    if (follow) {
      ref.read(followsProvider.notifier).setAll(_selected.values.toList());
      // Églises suivies : leurs directs seront annoncés (demande d'autorisation, une seule fois)
      if (_selected.isNotEmpty) ref.read(liveAlertsProvider).requestPermission();
    }
    ref.read(onboardedProvider.notifier).done();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final orgs = ref.watch(organizationsProvider(null));
    final n = _selected.length;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: Stack(children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => _finish(follow: false),
                  child: Text('Passer', style: AppText.bodyEmphasized.tint(context.colors.secondaryLabel)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 24),
                child: Center(child: BrandLogo.vertical(width: 104)),
              ),
              const Text('Quelles églises voulez-vous suivre ?', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
              const SizedBox(height: 8),
              Text('Vous recevrez leurs nouveaux messages sur votre accueil. Vous pourrez changer à tout moment.',
                  style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
              const SizedBox(height: 16),
              CupertinoSearchTextField(
                placeholder: 'Rechercher une église',
                backgroundColor: context.colors.fill,
                style: AppText.bodyEmphasized.copyWith(color: context.colors.label),
                itemColor: context.colors.secondaryLabel,
                placeholderStyle: AppText.body.copyWith(color: context.colors.secondaryLabel),
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 20),
              orgs.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
                data: (page) {
                  final list = page.items.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
                  if (list.isEmpty) return Text('Aucune église trouvée.', style: AppText.footnote.tint(context.colors.secondaryLabel));
                  // Le nom (2 lignes ≈ 34 px sur ~148 px de case) grandit avec la taille de texte du téléphone.
                  final nameGrowth = (MediaQuery.textScalerOf(context).scale(34) - 34).clamp(0.0, double.infinity);
                  return GridView.count(
          padding: EdgeInsets.zero,
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.7 * 148 / (148 + nameGrowth),
                    children: [
                      for (final o in list)
                        Semantics(
                          button: true,
                          selected: _selected.containsKey(o.id),
                          label: o.name,
                          child: GestureDetector(
                            onTap: () => setState(() => _selected.containsKey(o.id) ? _selected.remove(o.id) : _selected[o.id] = o),
                            child: Column(children: [
                              Stack(children: [
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _selected.containsKey(o.id) ? context.colors.accentText : Colors.transparent, width: 3),
                                  ),
                                  child: OrgAvatar(seed: o.id, name: o.name, acronym: o.acronym, imageUrl: o.logoUrl, size: 92),
                                ),
                                if (_selected.containsKey(o.id))
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: context.colors.accentText,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: context.colors.background, width: 3),
                                      ),
                                      child: Icon(CupertinoIcons.checkmark, size: 13, color: context.colors.onAccent),
                                    ),
                                  ),
                              ]),
                              const SizedBox(height: 8),
                              Text(o.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: AppText.footnoteEmphasized.copyWith(height: 1.3)),
                            ]),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [context.colors.background.withValues(alpha: 0), context.colors.background], stops: [0, 0.3]),
              ),
              child: PrimaryButton(
                label: n == 0 ? 'Choisissez au moins une église' : 'Suivre $n église${n > 1 ? 's' : ''} et continuer',
                onPressed: n == 0 ? null : () => _finish(follow: true),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
