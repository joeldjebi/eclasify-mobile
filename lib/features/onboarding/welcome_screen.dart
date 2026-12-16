import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/push/push_service.dart';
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
      if (_selected.isNotEmpty) ref.read(pushProvider).suggestPermission(delay: const Duration(milliseconds: 1500));
    }
    ref.read(onboardedProvider.notifier).done();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _toggle(OrgSummary o) =>
      setState(() => _selected.containsKey(o.id) ? _selected.remove(o.id) : _selected[o.id] = o);

  /// « Voir tout » : toutes les églises, dans un ordre aléatoire tiré à chaque ouverture.
  Future<void> _showAll(List<OrgSummary> all) {
    final shuffled = [...all]..shuffle(Random());
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.colors.secondaryBackground,
      barrierColor: AppColors.barrierStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      builder: (sheetContext) => _AllChurchesSheet(
        orgs: shuffled,
        isSelected: (o) => _selected.containsKey(o.id),
        onToggle: _toggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orgs = ref.watch(organizationsProvider(null));
    final n = _selected.length;
    final l10n = context.l10n;
    // Page fixe (sans défilement) : 5 églises et « Voir tout » à la 6e place.
    // Petit écran ou grand texte : le logo s'efface pour laisser la place aux églises.
    final compact = MediaQuery.sizeOf(context).height < 720 || MediaQuery.textScalerOf(context).scale(10) > 11.5;
    return Scaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _finish(follow: false),
                child: Text(l10n.welcomeSkip, style: AppText.bodyEmphasized.tint(context.colors.secondaryLabel)),
              ),
            ),
            if (!compact)
              const Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: Center(child: BrandLogo.vertical(width: 96)),
              ),
            Text(l10n.welcomeTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(l10n.welcomeSubtitle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
            const SizedBox(height: 16),
            CupertinoSearchTextField(
              placeholder: l10n.welcomeSearch,
              backgroundColor: context.colors.fill,
              style: AppText.bodyEmphasized.copyWith(color: context.colors.label),
              itemColor: context.colors.secondaryLabel,
              placeholderStyle: AppText.body.copyWith(color: context.colors.secondaryLabel),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: orgs.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
                data: (page) {
                  final list = page.items.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
                  if (list.isEmpty) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Text(l10n.welcomeNoResult, style: AppText.footnote.tint(context.colors.secondaryLabel)),
                    );
                  }
                  final more = list.length > 6;
                  final shown = more ? list.take(5).toList() : list;
                  return LayoutBuilder(builder: (context, box) {
                    const cols = 3, rows = 2, hGap = 12.0, vGap = 20.0;
                    final cellW = (box.maxWidth - hGap * (cols - 1)) / cols;
                    final cellH = (box.maxHeight - vGap * (rows - 1)) / rows;
                    // Nom sur 2 lignes (grandit avec la taille de texte du téléphone) sous l'avatar
                    final nameH = MediaQuery.textScalerOf(context).scale(34) + 8;
                    // Avatar = case moins le nom et la bordure de sélection (3 px de chaque côté)
                    final size = (cellH - nameH - 6).clamp(32.0, (cellW - 14).clamp(32.0, 92.0)).toDouble();
                    // Rangées serrées sous la recherche : hauteur du contenu, pas la moitié de l'espace libre
                    final rowH = (size + 6 + nameH).clamp(0.0, cellH).toDouble();
                    final tiles = <Widget>[
                      for (final o in shown)
                        _OrgTile(org: o, size: size, selected: _selected.containsKey(o.id), onTap: () => _toggle(o)),
                      if (more) _SeeAllTile(size: size, onTap: () => _showAll(page.items)),
                    ];
                    return Column(children: [
                      for (var r = 0; r < rows; r++) ...[
                        if (r > 0) const SizedBox(height: vGap),
                        SizedBox(
                          height: rowH,
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            for (var c = 0; c < cols; c++) ...[
                              if (c > 0) const SizedBox(width: hGap),
                              SizedBox(
                                width: cellW,
                                child: r * cols + c < tiles.length ? tiles[r * cols + c] : const SizedBox.shrink(),
                              ),
                            ],
                          ]),
                        ),
                      ],
                    ]);
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: n == 0 ? l10n.welcomeChooseOne : l10n.welcomeFollowAndContinue(n),
              onPressed: n == 0 ? null : () => _finish(follow: true),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Une église : avatar rond, coche si elle est choisie, nom sur deux lignes.
class _OrgTile extends StatelessWidget {
  const _OrgTile({required this.org, required this.size, required this.selected, required this.onTap});
  final OrgSummary org;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: org.name,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? context.colors.accentText : Colors.transparent, width: 3),
                ),
                child: OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: size),
              ),
              if (selected)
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
            Text(org.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppText.footnoteEmphasized.copyWith(height: 1.3)),
          ]),
        ),
      );
}

/// 6e case : ouvre la liste complète.
class _SeeAllTile extends StatelessWidget {
  const _SeeAllTile({required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: context.l10n.welcomeSeeAll,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: size + 6,
              height: size + 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: context.colors.fill),
              child: Icon(CupertinoIcons.square_grid_2x2, size: size * 0.34, color: context.colors.accentText),
            ),
            const SizedBox(height: 8),
            Text(context.l10n.welcomeSeeAll, textAlign: TextAlign.center, maxLines: 2,
                style: AppText.footnoteEmphasized.copyWith(height: 1.3, color: context.colors.accentText)),
          ]),
        ),
      );
}

/// Feuille « Toutes les églises » : ordre aléatoire, recherche, choix partagé avec la page.
class _AllChurchesSheet extends StatefulWidget {
  const _AllChurchesSheet({required this.orgs, required this.isSelected, required this.onToggle});
  final List<OrgSummary> orgs;
  final bool Function(OrgSummary) isSelected;
  final void Function(OrgSummary) onToggle;

  @override
  State<_AllChurchesSheet> createState() => _AllChurchesSheetState();
}

class _AllChurchesSheetState extends State<_AllChurchesSheet> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = widget.orgs.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
    final nameGrowth = (MediaQuery.textScalerOf(context).scale(34) - 34).clamp(0.0, double.infinity);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: context.colors.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.welcomeAllChurches, style: AppText.title2),
            const SizedBox(height: 12),
            CupertinoSearchTextField(
              placeholder: l10n.welcomeSearch,
              backgroundColor: context.colors.fill,
              style: AppText.bodyEmphasized.copyWith(color: context.colors.label),
              itemColor: context.colors.secondaryLabel,
              placeholderStyle: AppText.body.copyWith(color: context.colors.secondaryLabel),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: list.isEmpty
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: Text(l10n.welcomeNoResult, style: AppText.footnote.tint(context.colors.secondaryLabel)),
                    )
                  : GridView.count(
                      padding: EdgeInsets.zero,
                      crossAxisCount: 3,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.72 * 136 / (136 + nameGrowth),
                      children: [
                        for (final o in list)
                          _OrgTile(
                            org: o,
                            size: 80,
                            selected: widget.isSelected(o),
                            onTap: () => setState(() => widget.onToggle(o)),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(label: l10n.welcomeDone, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
