import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';
import 'explore_screen.dart';
import '../common/page_skeletons.dart';

/// Recherche : résultats groupés Prédications / Pasteurs / Églises ; recherches récentes.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _tab = 'all';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initial = GoRouterState.of(context).extra;
    if (initial is String && _query.isEmpty) {
      _controller.text = initial;
      _query = initial;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v.trim()));
  }

  void _submit(String v) {
    setState(() => _query = v.trim());
    ref.read(recentSearchesProvider.notifier).add(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: c.background,
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 10, 4, 0),
          child: Row(children: [
            Expanded(
              child: CupertinoSearchTextField(
                controller: _controller,
                autofocus: _query.isEmpty,
                placeholder: l10n.searchPlaceholder,
                style: AppText.body.tint(c.label),
                placeholderStyle: AppText.body.tint(c.secondaryLabel),
                backgroundColor: c.fill,
                onChanged: _onChanged,
                onSubmitted: _submit,
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () => context.pop(),
              child: Text(l10n.commonCancel, style: AppText.body.tint(c.accentText)),
            ),
          ]),
        ),
        if (_query.length >= 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: SizedBox(
              width: double.infinity,
              child: Segmented<String>(
                value: _tab,
                segments: {
                  'all': l10n.searchTabAll,
                  'teachings': l10n.searchTabTeachings,
                  'preachers': l10n.searchTabPreachers,
                  'orgs': l10n.searchTabChurches,
                },
                onChanged: (v) => setState(() => _tab = v),
              ),
            ),
          ),
        // Langue des messages (filtre discret, seulement là où il agit : les prédications)
        if (_query.length >= 2 && (_tab == 'all' || _tab == 'teachings')) const _LanguageFilter(),
        Expanded(child: _query.length < 2 ? _recent() : _results()),
      ]),
    );
  }

  Widget _recent() {
    final c = context.colors;
    final recent = ref.watch(recentSearchesProvider);
    if (recent.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.search,
        title: context.l10n.searchEmptyTitle,
        message: context.l10n.searchEmptyMessage,
      );
    }
    return ListView(padding: const EdgeInsets.only(top: 16), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(child: Text(context.l10n.searchRecent, style: AppText.footnote.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.secondaryLabel))),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 32),
            onPressed: () => ref.read(recentSearchesProvider.notifier).clear(),
            child: Text(context.l10n.searchClear, style: AppText.footnote.tint(c.accentText)),
          ),
        ]),
      ),
      for (final q in recent)
        InsetRow(
          leading: Icon(CupertinoIcons.clock, size: 18, color: c.tertiaryLabel),
          title: q,
          chevron: false,
          onTap: () {
            _controller.text = q;
            _submit(q);
          },
        ),
    ]);
  }

  Widget _results() {
    final c = context.colors;
    final l10n = context.l10n;
    final orgs = ref.watch(organizationsProvider(_query));
    final teachings = ref.watch(searchTeachingsProvider(_query));
    final preachers = ref.watch(searchPreachersProvider(_query));
    if (teachings.isLoading && orgs.isLoading) return const SingleChildScrollView(physics: NeverScrollableScrollPhysics(), child: SearchResultsSkeleton());
    if (teachings.hasError && orgs.hasError) return ErrorView(error: teachings.error!);

    final orgList = orgs.value?.items ?? <OrgSummary>[];
    final teachList = teachings.value ?? <Teaching>[];
    final preacherList = preachers.value ?? <Preacher>[];
    final bottom = MediaQuery.paddingOf(context).bottom + 16;

    if (orgList.isEmpty && teachList.isEmpty && preacherList.isEmpty && !teachings.isLoading) {
      return EmptyState(icon: CupertinoIcons.search, title: l10n.searchNoResults, message: l10n.searchNoResultsMessage(_query));
    }

    Widget header(String title, int count) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline.copyWith(fontWeight: FontWeight.w700))),
            Text(l10n.searchResultCount(count), style: AppText.footnote.tint(c.secondaryLabel).tabular),
          ]),
        );

    final all = _tab == 'all';
    return ListView(padding: EdgeInsets.only(bottom: bottom), children: [
      if ((all || _tab == 'teachings') && teachList.isNotEmpty) ...[
        header(l10n.searchTabTeachings, teachList.length),
        for (final t in all ? teachList.take(5) : teachList) TeachingRow(teaching: t),
        if (all && teachList.length > 5)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              onPressed: () => setState(() => _tab = 'teachings'),
              child: Text(l10n.searchSeeAllTeachings(teachList.length), style: AppText.subheadline.tint(c.accentText)),
            ),
          ),
      ],
      if ((all || _tab == 'preachers') && preacherList.isNotEmpty) ...[
        header(l10n.searchTabPreachers, preacherList.length),
        InsetGroup(dividerIndent: 72, children: [for (final p in preacherList) PreacherTile(preacher: p)]),
      ],
      if ((all || _tab == 'orgs') && orgList.isNotEmpty) ...[
        header(l10n.searchTabChurches, orgList.length),
        InsetGroup(dividerIndent: 76, children: [for (final o in orgList) OrgListTile(org: o)]),
      ],
    ]);
  }
}

/// Ligne « pasteur » : photo, nom, église ✓ et abonnés, bouton Suivre.
class PreacherTile extends ConsumerWidget {
  const PreacherTile({super.key, required this.preacher});
  final Preacher preacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final p = preacher;
    final following = ref.watch(followedPreachersProvider).any((x) => x.id == p.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Expanded(
          child: Pressable(
            scale: 0.98,
            onTap: () => context.openPreacher(p.id),
            child: Row(children: [
              PreacherAvatar(person: p.asPerson, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                  Text(
                    [
                      if (p.church != null) '${p.church!.shortName} ✓',
                      if (p.followerCount != null) context.l10n.preacherTileFollowers(formatCount(p.followerCount!)),
                      if (p.teachingCount != null) context.l10n.preacherTileMessages(p.teachingCount!),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote.tint(c.secondaryLabel),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        FollowButton(
          compact: true,
          following: following,
          onPressed: () async {
            if (!following && !await requireLogin(context, ref, reason: context.l10n.orgFollowLoginReason(p.name))) return;
            togglePreacherFollow(ref, p.asPerson);
          },
        ),
      ]),
    );
  }
}

/// Filtre discret de la langue des messages : « Langue des messages : Toutes ▾ », qui ouvre
/// un choix Toutes les langues / Français / English ([contentLanguageFilterProvider]).
class _LanguageFilter extends ConsumerWidget {
  const _LanguageFilter();

  static String _label(AppLocalizations l10n, String? language, {bool short = false}) => switch (language) {
        'fr' => l10n.languageFrench,
        'en' => l10n.languageEnglish,
        _ => short ? l10n.searchLanguageAll : l10n.contentLanguageFilterAll,
      };

  Future<void> _choose(BuildContext context, WidgetRef ref, String? current) async {
    final l10n = context.l10n;
    final picked = await showCupertinoModalPopup<String>(
      context: context,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(l10n.contentLanguageFilterLabel),
        actions: [
          for (final v in const ['all', 'fr', 'en'])
            CupertinoActionSheetAction(
              isDefaultAction: (current ?? 'all') == v,
              onPressed: () => Navigator.of(sheet).pop(v),
              child: Text(_label(l10n, v == 'all' ? null : v)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheet).pop(),
          child: Text(l10n.commonCancel),
        ),
      ),
    );
    if (picked == null) return;
    ref.read(contentLanguageFilterProvider.notifier).set(picked == 'all' ? null : picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final language = ref.watch(contentLanguageFilterProvider);
    final value = _label(l10n, language, short: true);
    final active = language != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Align(
        alignment: Alignment.centerRight,
        child: Semantics(
          button: true,
          label: l10n.searchLanguageSemantics(l10n.contentLanguageFilterLabel, _label(l10n, language)),
          excludeSemantics: true,
          child: CupertinoButton(
            key: const ValueKey('search-language-filter'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 32),
            onPressed: () => _choose(context, ref, language),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(CupertinoIcons.globe, size: 15, color: active ? c.accentText : c.secondaryLabel),
              const SizedBox(width: 4),
              Text(value, style: AppText.footnote.tint(active ? c.accentText : c.secondaryLabel)),
              Icon(CupertinoIcons.chevron_down, size: 11, color: active ? c.accentText : c.secondaryLabel),
            ]),
          ),
        ),
      ),
    );
  }
}
