import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart' show syncFollowedServants;
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/push/push_service.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/my_needs.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../home/needs_section.dart' show NeedTab;

/// Serviteurs proposés au démarrage : l'annuaire des serviteurs validés, dans un ordre aléatoire
/// tiré à chaque ouverture ; vide si l'API ne répond pas (l'onglet le dit simplement).
final welcomeServantsProvider = FutureProvider.autoDispose<List<ServantRef>>((ref) async {
  ref.watch(appLanguageProvider);
  try {
    final page = await ref.read(servantRepositoryProvider).directory(limit: 30);
    return [for (final s in page.items) s.toRef()]..shuffle(Random());
  } catch (_) {
    return const [];
  }
});

/// Premier lancement, en deux étapes facultatives :
/// 1. « Qui voulez-vous suivre ? » : églises et serviteurs (onglets) ;
/// 2. « Que vivez-vous en ce moment ? » : besoins, gardés sur le téléphone.
/// « Passer » est toujours visible et le bouton principal toujours actif, même sans choix : le
/// fidèle arrive à l'accueil sans effort. [startAtNeeds] : seulement l'étape 2 (« Modifier » ou
/// carte de l'accueil).
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, this.startAtNeeds = false});
  final bool startAtNeeds;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late int _step = widget.startAtNeeds ? 1 : 0;
  bool _servantsTab = false;
  late final Map<String, OrgSummary> _orgs = {for (final o in ref.read(followsProvider)) o.id: o};
  late final Map<String, ServantRef> _servants;

  /// Serviteurs déjà suivis à l'ouverture (pour savoir lesquels ajouter ou retirer).
  late final Set<String> _servantsBefore;
  late final List<String> _needs = [...ref.read(myNeedsProvider).slugs];
  String _search = '';
  final _searchCtrl = TextEditingController();

  int get _followCount => _orgs.length + _servants.length;

  @override
  void initState() {
    super.initState();
    _servants = {for (final s in ref.read(followedServantsProvider)) s.id: s};
    _servantsBefore = _servants.keys.toSet();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Enregistre les églises et serviteurs choisis. Sans compte, les serviteurs sont gardés sur le
  /// téléphone et envoyés à la connexion ; avec un compte, ils le sont tout de suite.
  void _saveFollows() {
    ref.read(followsProvider.notifier).setAll(_orgs.values.toList());
    final servants = ref.read(followedServantsProvider.notifier);
    final loggedIn = ref.read(meProvider) != null;
    final repo = ref.read(servantRepositoryProvider);
    for (final s in _servants.values) {
      if (!_servantsBefore.contains(s.id)) servants.set(s, true, local: true);
    }
    for (final id in _servantsBefore.where((id) => !_servants.containsKey(id))) {
      final s = ref.read(followedServantsProvider).where((x) => x.id == id).firstOrNull;
      final wasPending = servants.pending.contains(id);
      if (s != null) servants.set(s, false);
      if (loggedIn && !wasPending) unawaited(repo.unfollow(id).then((_) {}, onError: (_) {}));
    }
    if (loggedIn) unawaited(syncFollowedServants(ref.read));
    // Abonnements choisis : leurs directs seront annoncés (demande d'autorisation, une seule fois)
    if (_followCount > 0) ref.read(pushProvider).suggestPermission(delay: const Duration(milliseconds: 1500));
  }

  void _finish() {
    ref.read(onboardedProvider.notifier).done();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _skip() => _finish();

  void _next() {
    _saveFollows();
    _searchCtrl.clear();
    setState(() {
      _search = '';
      _step = 1;
    });
  }

  void _start() {
    ref.read(myNeedsProvider.notifier).set(_needs);
    _finish();
  }

  void _back() {
    if (widget.startAtNeeds) {
      context.pop();
    } else {
      setState(() => _step = 0);
    }
  }

  void _toggleOrg(OrgSummary o) => setState(() => _orgs.containsKey(o.id) ? _orgs.remove(o.id) : _orgs[o.id] = o);
  void _toggleServant(ServantRef s) => setState(() => _servants.containsKey(s.id) ? _servants.remove(s.id) : _servants[s.id] = s);

  void _toggleNeed(String slug) {
    Haptics.selection();
    setState(() => _needs.contains(slug) ? _needs.remove(slug) : _needs.add(slug));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final top = Row(children: [
      if (_step == 1)
        CupertinoButton(
          key: const ValueKey('welcome-back'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: _back,
          child: Semantics(label: l10n.commonBack, child: Icon(CupertinoIcons.chevron_back, color: c.label)),
        ),
      if (!widget.startAtNeeds) _StepDots(step: _step),
      const Spacer(),
      CupertinoButton(
        key: const ValueKey('welcome-skip'),
        padding: const EdgeInsets.only(left: 12),
        onPressed: widget.startAtNeeds ? () => context.pop() : _skip,
        child: Text(widget.startAtNeeds ? l10n.commonCancel : l10n.welcomeSkip, style: AppText.bodyEmphasized.tint(c.secondaryLabel)),
      ),
    ]);
    return Scaffold(
      backgroundColor: c.background,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 44, child: top),
            const SizedBox(height: 12),
            Expanded(child: _step == 0 ? _followStep(context) : _needsStep(context)),
          ]),
        ),
      ),
    );
  }

  // ── Étape 1 : qui suivre ──

  Widget _followStep(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final n = _followCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.welcomeFollowTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
      const SizedBox(height: 8),
      Text(l10n.welcomeSubtitle, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<bool>(
          key: const ValueKey('welcome-tabs'),
          groupValue: _servantsTab,
          onValueChanged: (v) {
            if (v == null) return;
            _searchCtrl.clear();
            setState(() {
              _servantsTab = v;
              _search = '';
            });
          },
          children: {
            false: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(l10n.welcomeTabChurches, style: AppText.subheadlineEmphasized)),
            true: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(l10n.welcomeTabServants, style: AppText.subheadlineEmphasized)),
          },
        ),
      ),
      const SizedBox(height: 12),
      CupertinoSearchTextField(
        controller: _searchCtrl,
        placeholder: _servantsTab ? l10n.welcomeSearchServant : l10n.welcomeSearch,
        backgroundColor: c.fill,
        style: AppText.bodyEmphasized.copyWith(color: c.label),
        itemColor: c.secondaryLabel,
        placeholderStyle: AppText.body.copyWith(color: c.secondaryLabel),
        onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
      ),
      const SizedBox(height: 20),
      Expanded(child: _servantsTab ? _servantGrid(context) : _churchGrid(context)),
      const SizedBox(height: 12),
      PrimaryButton(
        key: const ValueKey('welcome-continue'),
        label: n == 0 ? l10n.welcomeContinue : l10n.welcomeFollowCountAndContinue(n),
        onPressed: _next,
      ),
    ]);
  }

  Widget _churchGrid(BuildContext context) {
    final l10n = context.l10n;
    final orgs = ref.watch(organizationsProvider(null));
    return orgs.whenFade(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(organizationsProvider)),
      data: (page) {
        final list = page.items.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
        return _ChoiceGrid(
          empty: l10n.welcomeNoResult,
          choices: [for (final o in list) _choiceOfOrg(o)],
          onSeeAll: () => _showAll(l10n.welcomeAllChurches, l10n.welcomeSearch, [for (final o in page.items) _choiceOfOrg(o)]),
        );
      },
    );
  }

  Widget _servantGrid(BuildContext context) {
    final l10n = context.l10n;
    final servants = ref.watch(welcomeServantsProvider);
    return servants.whenFade(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(welcomeServantsProvider)),
      data: (all) {
        final list = all.where((s) => _search.isEmpty || s.displayName.toLowerCase().contains(_search)).toList();
        return _ChoiceGrid(
          empty: all.isEmpty ? l10n.welcomeNoServants : l10n.welcomeNoServantResult,
          choices: [for (final s in list) _choiceOfServant(s)],
          onSeeAll: () => _showAll(l10n.welcomeAllServants, l10n.welcomeSearchServant, [for (final s in all) _choiceOfServant(s)]),
        );
      },
    );
  }

  _Choice _choiceOfOrg(OrgSummary o) => _Choice(
        id: o.id,
        name: o.name,
        selected: () => _orgs.containsKey(o.id),
        toggle: () => _toggleOrg(o),
        avatar: (size) => OrgAvatar(seed: o.id, name: o.name, acronym: o.acronym, imageUrl: o.logoUrl, size: size),
      );

  _Choice _choiceOfServant(ServantRef s) => _Choice(
        id: s.id,
        name: s.displayName,
        subtitle: s.typeName,
        selected: () => _servants.containsKey(s.id),
        toggle: () => _toggleServant(s),
        avatar: (size) => Avatar(seed: s.id, name: s.displayName, imageUrl: s.photoUrl, size: size),
      );

  /// « Voir tout » : la liste complète, dans un ordre aléatoire tiré à chaque ouverture.
  Future<void> _showAll(String title, String search, List<_Choice> all) {
    final shuffled = [...all]..shuffle(Random());
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.colors.secondaryBackground,
      barrierColor: AppColors.barrierStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      builder: (_) => _AllChoicesSheet(title: title, searchHint: search, choices: shuffled),
    ).whenComplete(() {
      if (mounted) setState(() {});
    });
  }

  // ── Étape 2 : ce que vit le fidèle ──

  Widget _needsStep(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final needs = ref.watch(needsProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.welcomeNeedsTitle, style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(l10n.welcomeNeedsSubtitle, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
            const SizedBox(height: 24),
            needs.whenFade(
              loading: () => const Padding(padding: EdgeInsets.only(top: 24), child: LoadingView()),
              error: (_, _) => const SizedBox.shrink(),
              data: (list) => Wrap(
                key: const ValueKey('welcome-needs'),
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final n in list)
                    NeedTab(
                      key: ValueKey('welcome-need-${n.slug}'),
                      need: n,
                      selected: _needs.contains(n.slug),
                      onTap: () => _toggleNeed(n.slug),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(CupertinoIcons.lock, size: 15, color: c.secondaryLabel)),
        const SizedBox(width: 8),
        Expanded(child: Text(l10n.welcomeNeedsPrivate, style: AppText.footnote.tint(c.secondaryLabel))),
      ]),
      const SizedBox(height: 14),
      PrimaryButton(
        key: const ValueKey('welcome-start'),
        label: widget.startAtNeeds ? l10n.welcomeDone : l10n.welcomeStart,
        onPressed: _start,
      ),
    ]);
  }
}

/// Deux traits en haut : étape 1 ou 2.
class _StepDots extends StatelessWidget {
  const _StepDots({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: context.l10n.welcomeStepSemantics(step + 1, 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Container(
            width: 20,
            height: 4,
            decoration: BoxDecoration(color: i <= step ? c.accent : c.fill, borderRadius: BorderRadius.circular(2)),
          ),
        ],
      ]),
    );
  }
}

/// Une église ou un serviteur à choisir.
class _Choice {
  const _Choice({required this.id, required this.name, required this.selected, required this.toggle, required this.avatar, this.subtitle});
  final String id;
  final String name;
  final String? subtitle;
  final bool Function() selected;
  final VoidCallback toggle;
  final Widget Function(double size) avatar;
}

/// Grille fixe (sans défilement) : 5 choix et « Voir tout » à la 6e place s'il y en a davantage.
class _ChoiceGrid extends StatelessWidget {
  const _ChoiceGrid({required this.choices, required this.empty, required this.onSeeAll});
  final List<_Choice> choices;
  final String empty;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (choices.isEmpty) {
      return Align(alignment: Alignment.topLeft, child: Text(empty, style: AppText.footnote.tint(context.colors.secondaryLabel)));
    }
    final more = choices.length > 6;
    final shown = more ? choices.take(5).toList() : choices;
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
        for (final ch in shown) _ChoiceTile(choice: ch, size: size),
        if (more) _SeeAllTile(size: size, onTap: onSeeAll),
      ];
      return Column(children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: vGap),
          SizedBox(
            height: rowH,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var c = 0; c < cols; c++) ...[
                if (c > 0) const SizedBox(width: hGap),
                SizedBox(width: cellW, child: r * cols + c < tiles.length ? tiles[r * cols + c] : const SizedBox.shrink()),
              ],
            ]),
          ),
        ],
      ]);
    });
  }
}

/// Un choix : avatar rond, coche s'il est choisi, nom sur deux lignes.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.choice, required this.size, this.onChanged});
  final _Choice choice;
  final double size;

  /// Rafraîchit la feuille « Voir tout » après un toucher.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = choice.selected();
    final c = context.colors;
    final label = choice.subtitle == null ? choice.name : '${choice.name}, ${choice.subtitle}';
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('welcome-choice-${choice.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.selection();
          choice.toggle();
          onChanged?.call();
        },
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? c.accentText : Colors.transparent, width: 3),
              ),
              child: choice.avatar(size),
            ),
            if (selected)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: c.accentText, shape: BoxShape.circle, border: Border.all(color: c.background, width: 3)),
                  child: Icon(CupertinoIcons.checkmark, size: 13, color: c.onAccent),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Text(choice.name, textAlign: TextAlign.center, maxLines: choice.subtitle == null ? 2 : 1, overflow: TextOverflow.ellipsis,
              style: AppText.footnoteEmphasized.copyWith(height: 1.3)),
          if (choice.subtitle != null)
            Text(choice.subtitle!, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.3)),
        ]),
      ),
    );
  }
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

/// Feuille « Voir tout » (églises ou serviteurs) : recherche, choix partagé avec la page.
class _AllChoicesSheet extends StatefulWidget {
  const _AllChoicesSheet({required this.title, required this.searchHint, required this.choices});
  final String title;
  final String searchHint;
  final List<_Choice> choices;

  @override
  State<_AllChoicesSheet> createState() => _AllChoicesSheetState();
}

class _AllChoicesSheetState extends State<_AllChoicesSheet> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = widget.choices.where((o) => _search.isEmpty || o.name.toLowerCase().contains(_search)).toList();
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
            Text(widget.title, style: AppText.title2),
            const SizedBox(height: 12),
            CupertinoSearchTextField(
              placeholder: widget.searchHint,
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
                      children: [for (final ch in list) _ChoiceTile(choice: ch, size: 80, onChanged: () => setState(() {}))],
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
