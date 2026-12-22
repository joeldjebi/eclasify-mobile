import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'see_all.dart';

import '../../core/player/playback_sync.dart';
import '../../core/storage/playback_history.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'teaching_actions.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/hls_playback.dart' show networkKindProvider;
import '../../core/player/prefetch.dart';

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
      title: Text(context.l10n.historyClearTitle),
      content: Text(context.l10n.historyClearBody),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(dialog, false), child: Text(context.l10n.commonCancel)),
        CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(dialog, true), child: Text(context.l10n.historyClear)),
      ],
    ),
  );
  if (ok != true) return;
  ref.read(playbackHistoryProvider.notifier).clear();
  ref.read(playbackSyncProvider).cleared();
  if (context.mounted) showToast(context, context.l10n.historyCleared);
}

/// Fine barre bleue d'avancement d'un enseignement (rien s'il n'a jamais été écouté ou s'il est terminé).
/// [flat] : posée à plat en bas d'une pochette (sans coins arrondis, sur une piste sombre).
class TeachingProgressBar extends ConsumerWidget {
  const TeachingProgressBar({super.key, required this.teachingId, this.width, this.flat = false});
  final String teachingId;
  final double? width;
  final bool flat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(historyEntryProvider(teachingId));
    if (e == null || e.completed || e.progress <= 0) return const SizedBox.shrink();
    if (flat) {
      return SizedBox(
        width: width,
        height: 3,
        child: LinearProgressIndicator(value: e.progress, color: context.colors.accent, backgroundColor: AppColors.mediaScrimLight),
      );
    }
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
    final c = context.colors;
    final label = entry.statusLabel;
    if (label.isEmpty) return const SizedBox.shrink();
    final s = style ?? AppText.caption1.tint(c.secondaryLabel).tabular;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (entry.completed) ...[
        Icon(CupertinoIcons.checkmark_circle_fill, size: 14, color: c.accentText),
        const SizedBox(width: 4),
      ],
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: entry.completed ? s.tint(c.accentText) : s)),
    ]);
  }
}

/// Ligne de « Récents » / « Favoris » : pochette, titre, pasteur et église, état d'avancement ;
/// glisser pour retirer (si [onRemove]).
class HistoryRow extends ConsumerWidget {
  const HistoryRow({super.key, required this.entry, this.onRemove, this.removeLabel});
  final HistoryEntry entry;

  /// Action du glissement vers la gauche ; par défaut : retirer de l'historique.
  final VoidCallback? onRemove;
  /// Libellé du glissement (par défaut « Retirer »).
  final String? removeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final e = entry;
    final subtitle = [e.preacher ?? '', (e.orgAcronym?.isNotEmpty ?? false) ? e.orgAcronym! : e.orgName]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return Dismissible(
      key: ValueKey('history-${e.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: c.danger,
        child: Text(removeLabel ?? context.l10n.historyRemove, style: AppText.subheadlineEmphasized.tint(AppColors.onMedia)),
      ),
      onDismissed: (_) {
        if (onRemove != null) {
          onRemove!();
        } else {
          removeFromHistory(ref, e.id);
          showToast(context, context.l10n.historyRemoved);
        }
      },
      child: Semantics(
        button: true,
        label: '${e.title}, ${e.statusLabel}',
        hint: context.l10n.historySwipeHint,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.985,
          onTap: () => openHistoryEntry(context, ref, e),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              SizedBox(
                width: 56,
                child: Stack(children: [
                  Cover(seed: e.id, imageUrl: e.coverUrl, size: 56, radius: AppRadius.xs, label: null),
                  if (!e.completed && e.progress > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(value: e.progress, minHeight: 3, color: c.accent, backgroundColor: AppColors.mediaScrimLight),
                    ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(height: 1.25)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
                  HistoryStatus(entry: e),
                ]),
              ),
              if (e.isVideo) ...[
                const SizedBox(width: 8),
                Icon(CupertinoIcons.play_rectangle, size: 18, color: c.tertiaryLabel, semanticLabel: context.l10n.uiVideo),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Carte de « Reprendre la lecture » (maquette) : carte horizontale de 248 px, pochette carrée de
/// 64 px, titre, « Pasteur · Église », temps restant en bleu, barre d'avancement en bas.
/// Toutes les cartes de la rangée ont exactement la même taille (audio comme vidéo).
class ResumeCard extends ConsumerWidget {
  const ResumeCard({super.key, required this.entry, this.width = 248});
  final HistoryEntry entry;
  final double width;

  static const cover = 64.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final e = entry;
    final who = [e.preacher ?? '', (e.orgAcronym?.isNotEmpty ?? false) ? e.orgAcronym! : e.orgName].where((s) => s.isNotEmpty).join(' · ');
    return Semantics(
      button: true,
      label: '${context.l10n.historyResumeLabel(e.title, e.statusLabel)}${e.isVideo ? context.l10n.uiVideoSuffix : ''}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openHistoryEntry(context, ref, e),
        child: Container(
          width: width,
          constraints: const BoxConstraints(minHeight: cover),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(10)),
          // Liseré dessiné par-dessus : la barre d'avancement (en bas) s'arrête dessous, sans déborder
          foregroundDecoration: ShapeDecoration(shape: AppRadius.shape(10, side: BorderSide(color: c.separator))),
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(10),
            child: Stack(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Stack(children: [
                  Cover(seed: e.id, imageUrl: e.coverUrl, label: e.seriesTitle ?? e.title, size: cover, radius: 0, fontSize: 10),
                  if (e.isVideo)
                    Positioned(
                      left: 5,
                      top: 5,
                      child: Icon(CupertinoIcons.play_rectangle_fill, size: 14, color: AppColors.onMedia.withValues(alpha: 0.9)),
                    ),
                ]),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w600)),
                      Text(who.isEmpty ? ' ' : who, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
                      Text(e.statusLabel.isEmpty ? ' ' : e.statusLabel,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1Emphasized.tint(c.accentText).tabular),
                    ]),
                  ),
                ),
              ]),
              Positioned(
                left: cover,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(value: e.progress, minHeight: 3, color: c.accent, backgroundColor: c.track),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Étagère « Reprendre la lecture » (enseignements commencés, du plus récent au plus ancien).
/// Rien si la liste est vide.
class ResumeShelf extends ConsumerWidget {
  const ResumeShelf({super.key, this.max = kShelfMax});
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(continueListeningProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    final row = capShelf(items, max: max);
    // Les premiers messages à reprendre sont préparés à l'avance : au toucher, le son part sans attendre l'API
    final likely = [for (final e in row.shown.take(3)) e.id];
    ref.watch(networkKindProvider); // préparation relancée quand le type de réseau est connu
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      ref.read(nextEpisodePrefetcherProvider).warmLikely(likely).ignore();
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionTitle(context.l10n.historyContinueTitle, compact: true, onAction: () => openSeeAll(context, ref, const SeeAllRecents())),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          // Cartes de même hauteur (la plus haute fixe la rangée, si le texte est très grand)
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, e) in row.shown.indexed) ...[if (i > 0) const SizedBox(width: 10), ResumeCard(entry: e)],
              // 11e position : « Voir tout » vers Bibliothèque › Récents
              if (row.seeAll) ...[
                const SizedBox(width: 10),
                SeeAllCard(width: 120, total: items.length, onTap: () => openSeeAll(context, ref, const SeeAllRecents())),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
