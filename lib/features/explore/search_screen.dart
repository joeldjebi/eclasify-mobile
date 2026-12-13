import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/teaching_tiles.dart';
import 'explore_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _tab = 'Tous';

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

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 12, 8, 0),
          child: Row(children: [
            Expanded(
              child: CupertinoSearchTextField(
                controller: _controller,
                autofocus: _query.isEmpty,
                placeholder: 'Rechercher',
                style: AppText.body,
                backgroundColor: AppColors.chip,
                onChanged: _onChanged,
                onSubmitted: (v) => setState(() => _query = v.trim()),
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              onPressed: () => context.pop(),
              child: Text('Annuler', style: AppText.bodyEmphasized),
            ),
          ]),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            children: [
              for (final t in ['Tous', 'Messages', 'Églises', 'Prédicateurs']) ...[
                FilterPill(label: t, selected: _tab == t, onTap: () => setState(() => _tab = t)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(child: _query.length < 2 ? _hint() : _results()),
      ]),
    );
  }

  Widget _hint() => Padding(
        padding: const EdgeInsets.all(32),
        child: Text('Cherchez une église, un prédicateur ou un message.', textAlign: TextAlign.center, style: AppText.footnote.secondary),
      );

  Widget _results() {
    final orgs = ref.watch(organizationsProvider(_query));
    final teachings = ref.watch(searchTeachingsProvider(_query));
    if (orgs.isLoading || teachings.isLoading) return const LoadingView();
    if (teachings.hasError) return ErrorView(error: teachings.error!);

    final orgList = orgs.value?.items ?? <OrgSummary>[];
    final teachList = teachings.value ?? <Teaching>[];
    final preachers = <String, Teaching>{for (final t in teachList) t.preacher.id: t};
    final bottom = MediaQuery.paddingOf(context).bottom + 16;

    if (orgList.isEmpty && teachList.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text('Aucun résultat pour « $_query ».', textAlign: TextAlign.center, style: AppText.footnote.secondary),
      );
    }

    final children = <Widget>[];
    if (_tab == 'Tous') {
      final best = teachList.firstOrNull;
      if (best != null) {
        children.addAll([
          const SectionTitle('Meilleur résultat', compact: true),
          GestureDetector(
            onTap: () => playAndOpen(context, ref, best),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Cover(seed: best.id, imageUrl: best.coverUrl, label: best.series?.title ?? best.title, size: 84, fontSize: 12),
                const SizedBox(height: 12),
                Text(best.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
                const SizedBox(height: 4),
                OrgName(best.org.name,
                    acronym: best.org.acronym,
                    prefix: 'Enseignement · ',
                    suffix: ' · ${formatDuration(best.durationSec)}',
                    style: AppText.footnote.secondary.tabular),
              ]),
            ),
          ),
          const SizedBox(height: 12),
        ]);
      }
    }
    if (_tab == 'Tous' || _tab == 'Églises') {
      children.addAll(orgList.map((o) => OrgListTile(org: o)));
    }
    if (_tab == 'Tous' || _tab == 'Messages') {
      children.addAll(teachList.skip(_tab == 'Tous' ? 1 : 0).map((t) => TeachingRow(
            teaching: t,
            leading: Cover(seed: t.id, imageUrl: t.coverUrl, size: 48, radius: 4, label: null),
            subtitlePrefix: 'Enseignement · ',
            trailing: const SizedBox.shrink(),
          )));
    }
    if (_tab == 'Prédicateurs') {
      children.addAll(preachers.values.map((t) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              OrgAvatar(seed: t.preacher.id, name: t.preacher.fullName, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                  OrgName(t.org.name, acronym: t.org.acronym, prefix: 'Prédicateur · ', style: AppText.footnote.secondary),
                ]),
              ),
            ]),
          )));
    }
    return ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, bottom), children: children);
  }
}
