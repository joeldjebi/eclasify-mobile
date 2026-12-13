import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/storage/local_store.dart';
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
    if (follow) ref.read(followsProvider.notifier).setAll(_selected.values.toList());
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
      backgroundColor: AppColors.bg,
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
                  child: const Text('Passer', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                ),
              ),
              const Text('Quelles églises voulez-vous suivre ?',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.15)),
              const SizedBox(height: 8),
              const Text('Vous recevrez leurs nouveaux messages sur votre accueil. Vous pourrez changer à tout moment.',
                  style: TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5)),
              const SizedBox(height: 16),
              CupertinoSearchTextField(
                placeholder: 'Rechercher une église',
                backgroundColor: Colors.white,
                style: const TextStyle(color: AppColors.bg, fontWeight: FontWeight.w500),
                itemColor: AppColors.bg,
                placeholderStyle: const TextStyle(color: Color(0xFF6E6E73), fontSize: 17),
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 20),
              orgs.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
                data: (page) {
                  final list = page.items.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
                  if (list.isEmpty) return const Text('Aucune église trouvée.', style: AppText.subhead);
                  return GridView.count(
          padding: EdgeInsets.zero,
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.7,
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
                                    border: Border.all(color: _selected.containsKey(o.id) ? AppColors.gold : Colors.transparent, width: 3),
                                  ),
                                  child: OrgAvatar(seed: o.id, name: o.name, imageUrl: o.logoUrl, size: 92),
                                ),
                                if (_selected.containsKey(o.id))
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: AppColors.gold,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: AppColors.bg, width: 3),
                                      ),
                                      child: const Icon(CupertinoIcons.checkmark, size: 13, color: AppColors.bg),
                                    ),
                                  ),
                              ]),
                              const SizedBox(height: 8),
                              Text(o.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3)),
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
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00121212), AppColors.bg], stops: [0, 0.3]),
              ),
              child: GoldButton(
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
