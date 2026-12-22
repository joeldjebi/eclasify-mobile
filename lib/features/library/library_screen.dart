import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/downloads.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/history_widgets.dart';
import '../common/teaching_tiles.dart';
import '../live/live_widgets.dart';
import '../profile/avatar.dart';

/// Onglet de la bibliothèque affiché.
class LibraryTabNotifier extends Notifier<String> {
  @override
  String build() => 'recent';
  void set(String v) => state = v;
}

final libraryTabProvider = NotifierProvider<LibraryTabNotifier, String>(LibraryTabNotifier.new);

/// Bibliothèque : Récents (reprise), Favoris (♥), Téléchargés (tailles), Abonnements.
/// Le titre et les onglets restent fixes ; seul le contenu de l'onglet défile.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final tab = ref.watch(libraryTabProvider);
    final history = ref.watch(playbackHistoryProvider);
    final favorites = ref.watch(favoritesProvider);
    final downloads = ref.watch(downloadsProvider);
    final follows = ref.watch(followsProvider);
    final preachers = ref.watch(followedPreachersProvider);
    final series = ref.watch(followedSeriesProvider);
    final servants = ref.watch(followedServantsProvider);
    final totalBytes = downloads.values.fold<int>(0, (a, d) => a + d.sizeBytes);

    final List<Widget> body = switch (tab) {
      'favorites' => favorites.isEmpty
          ? [EmptyState(icon: CupertinoIcons.heart, title: l10n.libraryNoFavorites, message: l10n.libraryNoFavoritesMessage)]
          : [
              _Summary(l10n.libraryFavoritesCount(favorites.length)),
              for (final e in favorites)
                HistoryRow(
                  key: ValueKey('fav-${e.id}'),
                  entry: e,
                  removeLabel: l10n.libraryUnlike,
                  onRemove: () => ref.read(likesProvider.notifier).toggle(e.toTeaching()),
                ),
            ],
      'downloads' => downloads.isEmpty
          ? [
              EmptyState(
                icon: CupertinoIcons.arrow_down_circle,
                title: l10n.libraryNoDownloads,
                message: l10n.libraryNoDownloadsMessage,
              ),
            ]
          : [
              _Summary(l10n.libraryDownloadsSummary(downloads.length, formatBytes(totalBytes))),
              for (final d in downloads.values) _DownloadRow(download: d),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Text(
                  (ref.watch(settingsProvider)['wifiOnly'] ?? true)
                      ? l10n.libraryDownloadsWifiHint
                      : l10n.libraryDownloadsHint,
                  style: AppText.caption1.tint(c.tertiaryLabel),
                ),
              ),
            ],
      'subscriptions' => (follows.isEmpty && preachers.isEmpty && series.isEmpty && servants.isEmpty)
          ? [EmptyState(icon: CupertinoIcons.person_2, title: l10n.libraryNoSubscriptions, message: l10n.libraryNoSubscriptionsMessage)]
          : [
              if (servants.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: InsetGroup(key: const ValueKey('library-servants'), header: l10n.libraryServants, dividerIndent: 68, children: [
                    for (final sv in servants)
                      InsetRow(
                        key: ValueKey('library-servant-${sv.id}'),
                        leading: Avatar(seed: sv.id, name: sv.displayName, imageUrl: sv.photoUrl, size: 40),
                        title: sv.displayName,
                        subtitle: sv.typeName,
                        onTap: () => context.openServant(sv.pageKey),
                      ),
                  ]),
                ),
              if (preachers.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: InsetGroup(header: l10n.libraryPastors, dividerIndent: 68, children: [
                    for (final p in preachers)
                      InsetRow(
                        leading: PreacherAvatar(person: p, size: 40),
                        title: p.fullName,
                        subtitle: p.title,
                        onTap: () => context.openPreacher(p.id),
                      ),
                  ]),
                ),
              if (follows.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: InsetGroup(header: l10n.libraryChurches, dividerIndent: 68, children: [
                    for (final o in follows)
                      InsetRow(
                        leading: LiveOrgAvatar(orgId: o.id, name: o.name, acronym: o.acronym, imageUrl: o.logoUrl, size: 40, catalogFlag: o.isLive),
                        title: o.name,
                        subtitle: l10n.orgVerifiedMinistry,
                        onTap: () => context.openOrg(o.slug),
                      ),
                  ]),
                ),
              if (series.isNotEmpty)
                InsetGroup(header: l10n.libraryFollowedSeries, dividerIndent: 68, children: [
                  for (final s in series)
                    InsetRow(
                      leading: Cover(seed: s.seed ?? s.id, size: 40, radius: 6, label: null),
                      title: s.title,
                      subtitle: s.subtitle,
                      onTap: () => context.openSeries(s.id),
                    ),
                ]),
            ],
      _ => history.isEmpty
          ? [
              EmptyState(
                icon: CupertinoIcons.clock,
                title: l10n.libraryNoHistory,
                message: l10n.libraryNoHistoryMessage,
              ),
            ]
          : [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                child: Row(children: [
                  Expanded(
                    child: Text(l10n.libraryHistoryCount(history.length),
                        style: AppText.footnote.tint(c.secondaryLabel).tabular),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 36),
                    onPressed: () => confirmClearHistory(context, ref),
                    child: Text(l10n.libraryClear, style: AppText.footnote.tint(c.accentText)),
                  ),
                ]),
              ),
              for (final h in history) HistoryRow(key: ValueKey(h.id), entry: h),
            ],
    };

    // Titre et onglets fixes ; seul le contenu de l'onglet défile (position gardée par onglet)
    return FixedHeaderPage(
      largeTitle: l10n.libraryTitle,
      trailing: Semantics(
        button: true,
        label: l10n.libraryMyProfile,
        child: GestureDetector(onTap: context.openProfile, child: const MyAvatar(size: 32)),
      ),
      tabs: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
        child: Segmented<String>(
          value: tab,
          segments: {
            'recent': l10n.libraryTabRecent,
            'favorites': l10n.libraryTabFavorites,
            'downloads': l10n.libraryTabDownloads,
            'subscriptions': l10n.libraryTabSubscriptions,
          },
          onChanged: (v) => ref.read(libraryTabProvider.notifier).set(v),
        ),
      ),
      body: PinnedScrollBody(
        key: ValueKey('library-$tab'),
        storageKey: 'library-$tab',
        reselectTab: 3,
        onRefresh: () => refreshLibrary(ref),
        slivers: [SliverList.list(children: body)],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Text(text, style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
      );
}

/// Ligne d'un message téléchargé : taille, glisser pour retirer du téléphone.
class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({required this.download});
  final Download download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final d = download;
    final entry = ref.watch(historyEntryProvider(d.id));
    return Dismissible(
      key: ValueKey('dl-${d.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: c.danger,
        child: Text(context.l10n.libraryDelete, style: AppText.subheadlineEmphasized.tint(AppColors.onMedia)),
      ),
      onDismissed: (_) {
        ref.read(downloadsProvider.notifier).remove(d.id);
        showToast(context, context.l10n.libraryRemovedFromPhone, kind: BannerKind.success);
      },
      child: Pressable(
        scale: 0.985,
        onTap: () async {
          Teaching t;
          try {
            t = await ref.read(catalogProvider).teaching(d.id);
          } catch (_) {
            // Hors ligne : on lit le fichier téléchargé avec les informations gardées sur le téléphone
            t = Teaching(
              id: d.id,
              title: d.title,
              bibleReferences: const [],
              preacher: Person(id: '', firstName: d.preacher),
              branchId: '',
              branchName: d.orgName,
              org: OrgSummary(id: d.id, name: d.orgName, slug: ''),
              durationSec: d.durationSec,
            );
          }
          if (context.mounted) playAndOpen(context, ref, t);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Cover(seed: d.id, imageUrl: entry?.coverUrl, size: 56, radius: AppRadius.xs, label: null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(height: 1.25)),
                Text('${d.preacher} · ${d.orgName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
                Row(children: [
                  Icon(CupertinoIcons.arrow_down_circle_fill, size: 14, color: c.accentText, semanticLabel: context.l10n.libraryAvailableOffline),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('${formatBytes(d.sizeBytes)} · ${formatDuration(d.durationSec)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.tertiaryLabel).tabular),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
