import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_repository.dart';
import '../../core/prayer/intercession_state.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'intercession_widgets.dart';
import 'prayer_widgets.dart';
import 'testimony_widgets.dart' show PrayerTestimonyMediaView;

/// Page publique d'un intercesseur validé : présentation, église, statistiques, témoignages
/// publiés (paginés), « Signaler » pour un fidèle connecté. Lisible sans compte.
class PublicIntercessorScreen extends ConsumerStatefulWidget {
  const PublicIntercessorScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PublicIntercessorScreen> createState() => _PublicIntercessorScreenState();
}

class _PublicIntercessorScreenState extends ConsumerState<PublicIntercessorScreen> {
  final _more = <PublicTestimony>[];
  String? _cursor;
  bool _cursorSet = false;
  bool _loadingMore = false;

  Future<void> _loadMore(String? first) async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(intercessionRepositoryProvider).publicTestimonies(widget.id, cursor: _cursorSet ? _cursor : first);
      if (!mounted) return;
      setState(() {
        _more.addAll(page.items);
        _cursor = page.nextCursor;
        _cursorSet = true;
      });
    } catch (_) {
      // « Voir plus » reste disponible pour réessayer
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(publicIntercessorProvider(widget.id));
    final me = ref.watch(meProvider);
    final detail = async.value;
    final c = context.colors;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(detail?.profile.displayName ?? l10n.interDirectoryTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: PinnedScrollBody(
        storageKey: 'public-intercessor-${widget.id}',
        slivers: [
          if (detail == null)
            SliverToBoxAdapter(
              child: async.hasError
                  ? ErrorView(error: async.error!, onRetry: () => ref.invalidate(publicIntercessorProvider(widget.id)))
                  : const PrayerListSkeleton(count: 2),
            )
          else
            SliverToBoxAdapter(child: _content(context, detail, me != null, c)),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, PublicIntercessorDetail d, bool signedIn, AppPalette c) {
    final l10n = context.l10n;
    final p = d.profile;
    final testimonies = [...d.testimonies, ..._more];
    final next = _cursorSet ? _cursor : d.nextCursor;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(seed: p.id, name: p.displayName, imageUrl: p.photoUrl, size: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (p.church != null)
                GestureDetector(
                  key: const ValueKey('public-church'),
                  behavior: HitTestBehavior.opaque,
                  onTap: p.church!.slug.isEmpty ? null : () => context.push('/home/org/${p.church!.slug}'),
                  child: Text(l10n.interPublicChurch(p.church!.name), style: AppText.subheadlineEmphasized.tint(p.church!.slug.isEmpty ? c.label : c.accentText)),
                ),
              if (p.since != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(l10n.interPublicSince(DateFormat.yMMMMd(context.intlLocale).format(p.since!)), key: const ValueKey('public-since'), style: AppText.footnote.tint(c.secondaryLabel)),
                ),
              if (p.countryName.isNotEmpty) Text(p.countryName, style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
        ]),
        if (p.bio.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(p.bio, key: const ValueKey('public-bio'), style: AppText.body.copyWith(height: 1.45)),
        ],
        const SizedBox(height: 16),
        Row(key: const ValueKey('public-stats'), children: [
          Expanded(child: _Stat(value: '${p.stats.requestsCarried}', label: l10n.interPublicCarried)),
          const SizedBox(width: 8),
          Expanded(child: _Stat(value: '${p.stats.answered}', label: l10n.interPublicAnswered)),
          const SizedBox(width: 8),
          Expanded(child: _Stat(value: p.stats.attendanceRate == null ? '–' : '${p.stats.attendanceRate} %', label: l10n.interPublicAttendance)),
        ]),
        const SizedBox(height: 20),
        Semantics(header: true, child: Text(l10n.interPublicTestimonies, style: AppText.headline)),
        const SizedBox(height: 8),
        if (testimonies.isEmpty)
          Text(l10n.interPublicNoTestimonies, key: const ValueKey('public-no-testimonies'), style: AppText.subheadline.tint(c.secondaryLabel))
        else
          for (final t in testimonies)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                key: ValueKey('public-testimony-${t.id}'),
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (t.format.isMedia) ...[
                    PrayerTestimonyMediaView(testimony: t),
                    if (t.text.isNotEmpty) const SizedBox(height: 8),
                  ],
                  if (t.text.isNotEmpty) Text(t.text, style: AppText.subheadline.copyWith(height: 1.45)),
                  const SizedBox(height: 6),
                  Text([t.displayName, ?t.city, if (t.createdAt != null) prayerDate(context, t.createdAt!)].where((e) => e.isNotEmpty).join(' · '), style: AppText.caption1.tint(c.secondaryLabel)),
                ]),
              ),
            ),
        if (next != null)
          _loadingMore
              ? const Padding(padding: EdgeInsets.all(12), child: AppSpinner())
              : SecondaryButton(key: const ValueKey('public-more'), label: l10n.interPublicMore, onPressed: () => _loadMore(next)),
        if (signedIn)
          Center(
            child: CupertinoButton(
              key: const ValueKey('public-report'),
              minimumSize: const Size(44, 44),
              onPressed: () => showReportSheet(context, id: p.id, name: p.displayName),
              child: Text(l10n.interReport, style: AppText.subheadline.tint(c.secondaryLabel)),
            ),
          ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
      child: Column(children: [
        Text(value, style: AppText.title2.tabular),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
      ]),
    );
  }
}

/// Annuaire public des intercesseurs : recherche, tri, pagination.
class IntercessorDirectoryScreen extends ConsumerStatefulWidget {
  const IntercessorDirectoryScreen({super.key});

  @override
  ConsumerState<IntercessorDirectoryScreen> createState() => _IntercessorDirectoryScreenState();
}

class _IntercessorDirectoryScreenState extends ConsumerState<IntercessorDirectoryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(directoryProvider);
    final notifier = ref.read(directoryProvider.notifier);
    final query = ref.watch(directoryQueryProvider);
    final queryNotifier = ref.read(directoryQueryProvider.notifier);
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.interDirectoryTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.interDirectoryLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      tabs: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(children: [
          CupertinoSearchTextField(
            key: const ValueKey('directory-search'),
            controller: _search,
            placeholder: l10n.interDirectorySearch,
            onSubmitted: (v) => queryNotifier.set(query.copyWith(q: v)),
            onSuffixTap: () {
              _search.clear();
              queryNotifier.set(query.copyWith(q: ''));
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Segmented<String>(
              value: query.sort,
              segments: {'answered': l10n.interSortAnswered, 'recent': l10n.interSortRecent},
              onChanged: (v) => queryNotifier.set(query.copyWith(sort: v)),
            ),
          ),
        ]),
      ),
      body: PinnedScrollBody(
        storageKey: 'intercessor-directory',
        onRefresh: () => notifier.refresh(),
        slivers: [
          if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(child: ErrorView(error: state.error!, onRetry: notifier.refresh))
          else if (state.items.isEmpty)
            SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.person_2, title: l10n.interDirectoryEmpty))
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _DirectoryCard(item: state.items[i]));
              },
            ),
            if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
          ],
        ],
      ),
    );
  }
}

class _DirectoryCard extends StatelessWidget {
  const _DirectoryCard({required this.item});
  final PublicIntercessor item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Pressable(
      scale: 0.985,
      onTap: () => context.push('/intercessors/${item.id}'),
      child: Container(
        key: ValueKey('directory-${item.id}'),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
        child: Row(children: [
          Avatar(seed: item.id, name: item.displayName, imageUrl: item.photoUrl, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
              if (item.church != null) Text(item.church!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
              Text(l10n.interPublicStats(item.stats.requestsCarried, item.stats.answered), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.accentText)),
            ]),
          ),
          Icon(CupertinoIcons.chevron_forward, size: 15, color: c.tertiaryLabel),
        ]),
      ),
    );
  }
}
