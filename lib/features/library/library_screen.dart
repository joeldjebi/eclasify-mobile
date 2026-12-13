import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/player/downloads.dart';
import '../../core/player/player_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/teaching_tiles.dart';
import '../profile/avatar.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});
  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _filter = 'Téléchargés';

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(downloadsProvider);
    final series = ref.watch(followedSeriesProvider);
    final follows = ref.watch(followsProvider);
    final history = ref.watch(historyProvider);
    final player = ref.read(playerProvider.notifier);
    final totalMb = (ref.read(downloadsProvider.notifier).totalBytes / 1024 / 1024).round();

    final (String summary, List<Widget> rows) = switch (_filter) {
      'Séries' => (
          '${series.length} série${series.length > 1 ? 's' : ''} suivie${series.length > 1 ? 's' : ''}',
          [
            for (final s in series)
              _Row(
                cover: Cover(seed: s.seed ?? s.id, size: 54, radius: 4, label: null),
                title: s.title,
                subtitle: s.subtitle,
                onTap: () => context.openSeries(s.id),
              ),
          ],
        ),
      'Églises' => (
          '${follows.length} église${follows.length > 1 ? 's' : ''} suivie${follows.length > 1 ? 's' : ''}',
          [
            for (final o in follows)
              _Row(
                cover: OrgAvatar(seed: o.id, name: o.name, acronym: o.acronym, imageUrl: o.logoUrl, size: 54),
                title: o.name,
                titleAcronym: o.acronym,
                subtitle: 'Ministère',
                onTap: () => context.openOrg(o.slug),
              ),
          ],
        ),
      'Historique' => (
          'Écoutés récemment',
          [
            for (final h in history)
              Builder(builder: (_) {
                final saved = player.savedSeconds(h.id);
                final progress = (h.durationSec ?? 0) > 0 ? (saved / h.durationSec!).clamp(0.0, 1.0) : 0.0;
                return _Row(
                  cover: Cover(seed: h.seed ?? h.id, size: 54, radius: 4, label: null),
                  title: h.title,
                  subtitle: saved > 0 ? '${h.subtitle} · reprise à ${formatClock(Duration(seconds: saved))}' : h.subtitle,
                  progress: progress > 0 ? progress : null,
                  onTap: () async {
                    final t = await ref.read(catalogProvider).teaching(h.id);
                    if (context.mounted) playAndOpen(context, ref, t);
                  },
                );
              }),
          ],
        ),
      _ => (
          '${downloads.length} enseignement${downloads.length > 1 ? 's' : ''} · $totalMb Mo sur le téléphone',
          [
            for (final d in downloads.values)
              _Row(
                cover: Cover(seed: d.id, size: 54, radius: 4, label: null),
                title: d.title,
                subtitle: '${d.orgName} · ${formatDuration(d.durationSec)}',
                offline: true,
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
                onLongPress: () => _confirmRemove(context, d),
              ),
          ],
        ),
    };

    return ListView(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 16, 16, MediaQuery.paddingOf(context).bottom + 16),
      children: [
        Row(children: [
          GestureDetector(
            onTap: () => context.go('/profile'),
            child: Semantics(label: 'Mon profil', child: const MyAvatar(size: 34)),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Text('Bibliothèque', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title1)),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(40, 40),
            onPressed: () => context.go('/explore'),
            child: const Icon(CupertinoIcons.search, color: Colors.white, semanticLabel: 'Rechercher'),
          ),
        ]),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in ['Téléchargés', 'Séries', 'Églises', 'Historique']) ...[
              FilterPill(label: f, selected: _filter == f, onTap: () => setState(() => _filter = f)),
              const SizedBox(width: 8),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        Text(summary, style: AppText.footnote.secondary.tabular),
        const SizedBox(height: 6),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
              switch (_filter) {
                'Téléchargés' => 'Téléchargez un message depuis le lecteur pour l’écouter sans connexion.',
                'Séries' => 'Suivez une série pour la retrouver ici.',
                'Églises' => 'Suivez des églises depuis Explorer.',
                _ => 'Vos écoutes récentes apparaîtront ici.',
              },
              textAlign: TextAlign.center,
              style: AppText.footnote.secondary,
            ),
          )
        else
          ...rows,
      ],
    );
  }

  void _confirmRemove(BuildContext context, Download d) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(d.title),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              ref.read(downloadsProvider.notifier).remove(d.id);
              Navigator.pop(sheet);
            },
            child: const Text('Retirer du téléphone'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: const Text('Annuler')),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
      {required this.cover,
      required this.title,
      this.titleAcronym,
      required this.subtitle,
      required this.onTap,
      this.offline = false,
      this.progress,
      this.onLongPress});
  final Widget cover;
  final String title;

  /// Sigle d'un ministère : remplace le titre s'il ne tient pas.
  final String? titleAcronym;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool offline;
  final double? progress;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Row(children: [
            cover,
            const SizedBox(width: 12),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (titleAcronym != null)
                  OrgName(title, acronym: titleAcronym, style: AppText.subheadlineEmphasized)
                else
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                const SizedBox(height: 3),
                Row(children: [
                  if (offline) ...[
                    const Icon(CupertinoIcons.arrow_down_circle_fill, size: 14, color: AppColors.gold, semanticLabel: 'Disponible hors ligne'),
                    const SizedBox(width: 5),
                  ],
                  Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.secondary.tabular)),
                ]),
                if (progress != null) ...[
                  const SizedBox(height: 6),
                  SizedBox(width: 120, child: ThinProgress(value: progress!)),
                ],
              ]),
            ),
          ]),
        ),
      );
}
