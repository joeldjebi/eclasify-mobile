import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/player/playback_sync.dart';
import '../../core/storage/playback_history.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'teaching_tiles.dart';

/// Relance un enseignement de l'historique (le lecteur reprend à la position mémorisée).
void openHistoryEntry(BuildContext context, WidgetRef ref, HistoryEntry e) => playAndOpen(context, ref, e.toTeaching());

/// Retire un enseignement de l'historique (téléphone et, si connecté, serveur).
void removeFromHistory(WidgetRef ref, String id) {
  ref.read(playbackHistoryProvider.notifier).remove(id);
  ref.read(playbackSyncProvider).removed(id);
}

/// Efface tout l'historique, après confirmation.
Future<void> confirmClearHistory(BuildContext context, WidgetRef ref) async {
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (dialog) => CupertinoAlertDialog(
      title: const Text('Effacer l’historique ?'),
      content: const Text('Vos écoutes récentes et les positions de reprise seront effacées de cet appareil et de votre compte.'),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(dialog, false), child: const Text('Annuler')),
        CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(dialog, true), child: const Text('Effacer')),
      ],
    ),
  );
  if (ok != true) return;
  ref.read(playbackHistoryProvider.notifier).clear();
  ref.read(playbackSyncProvider).cleared();
  if (context.mounted) showToast(context, 'Historique effacé.');
}

/// Fine barre dorée d'avancement d'un enseignement (rien s'il n'a jamais été écouté ou s'il est terminé).
class TeachingProgressBar extends ConsumerWidget {
  const TeachingProgressBar({super.key, required this.teachingId, this.width});
  final String teachingId;
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(historyEntryProvider(teachingId));
    if (e == null || e.completed || e.progress <= 0) return const SizedBox.shrink();
    return SizedBox(width: width, child: ThinProgress(value: e.progress));
  }
}

/// Coche « Terminé » ou temps restant, en petit (sous-titre des lignes).
class HistoryStatus extends StatelessWidget {
  const HistoryStatus({super.key, required this.entry, this.style});
  final HistoryEntry entry;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final label = entry.statusLabel;
    if (label.isEmpty) return const SizedBox.shrink();
    final s = style ?? AppText.caption1.secondary.tabular;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (entry.completed) ...[
        const Icon(CupertinoIcons.checkmark_circle_fill, size: 13, color: AppColors.gold),
        const SizedBox(width: 4),
      ],
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: entry.completed ? s.gold : s)),
    ]);
  }
}

/// Ligne de « Récents » : pochette, titre, ministère, état d'avancement ; glisser pour retirer.
class HistoryRow extends ConsumerWidget {
  const HistoryRow({super.key, required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final subtitle = [if (e.isVideo) 'Vidéo', e.orgName].where((s) => s.isNotEmpty).join(' · ');
    return Dismissible(
      key: ValueKey('history-${e.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.danger.withValues(alpha: 0.85),
        child: const Icon(CupertinoIcons.delete, color: Colors.white, semanticLabel: 'Retirer'),
      ),
      onDismissed: (_) {
        removeFromHistory(ref, e.id);
        showToast(context, 'Retiré de l’historique.');
      },
      child: Semantics(
        button: true,
        label: '${e.title}, ${e.statusLabel}',
        hint: 'Glisser vers la gauche pour retirer',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openHistoryEntry(context, ref, e),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              SizedBox(
                width: 54,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Cover(seed: e.id, imageUrl: e.coverUrl, size: 54, radius: 4, label: null),
                  if (!e.completed && e.progress > 0) ...[
                    const SizedBox(height: 3),
                    ThinProgress(value: e.progress, height: 2),
                  ],
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.secondary),
                  const SizedBox(height: 2),
                  HistoryStatus(entry: e),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Carte de « Reprendre la lecture » : pochette, barre d'avancement, titre, temps restant.
class ResumeCard extends ConsumerWidget {
  const ResumeCard({super.key, required this.entry, this.size = 128});
  final HistoryEntry entry;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    return Semantics(
      button: true,
      label: 'Reprendre ${e.title}, ${e.statusLabel}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => openHistoryEntry(context, ref, e),
        child: SizedBox(
          width: size,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              Cover(seed: e.id, imageUrl: e.coverUrl, label: e.seriesTitle ?? e.title, size: size),
              if (e.isVideo) const Positioned(top: 8, left: 8, child: VideoBadge()),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.play_fill, color: AppColors.bg, size: 16),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            ThinProgress(value: e.progress),
            const SizedBox(height: 6),
            Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 2),
            Text(e.statusLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.secondary.tabular),
          ]),
        ),
      ),
    );
  }
}

/// Étagère « Reprendre la lecture » (enseignements commencés, du plus récent au plus ancien).
/// Rien si la liste est vide.
class ResumeShelf extends ConsumerWidget {
  const ResumeShelf({super.key, this.max = 12});
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(continueListeningProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionTitle('Reprendre la lecture')),
      Shelf(
        height: 196,
        textHeight: 40,
        children: [for (final e in items.take(max)) ResumeCard(entry: e)],
      ),
      const SizedBox(height: 18),
    ]);
  }
}
