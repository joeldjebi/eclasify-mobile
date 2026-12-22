import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../common/film_widgets.dart' show AgeBadge;

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/downloads.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/playback_history.dart';
import '../../router.dart';
import '../../ui/page.dart';
import '../../ui/async_fade.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_actions.dart' show shareSeries;
import '../common/teaching_tiles.dart';
import '../../core/api/impact.dart' show seriesTestimoniesProvider;
import '../impact/impact_widgets.dart' show openSeriesTestimony, TestimonyQuoteCard;
import '../impact/testify_prompt.dart' show testifyIcon;
import '../common/page_skeletons.dart';
import '../../ui/haptics.dart';
import '../../ui/language_badge.dart';

/// Série ou podcast : en-tête compact et fixe (pochette, type, titre, église, épisodes et durée ;
/// Lire / Reprendre, Suivre, Tout télécharger ; description sur 2 lignes avec « Plus »), puis le
/// titre « Épisodes » ; seule la liste des épisodes défile.
class SeriesScreen extends ConsumerWidget {
  const SeriesScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final series = ref.watch(seriesProvider(id));
    return series.whenFade(
      // Squelette : même disposition que la page chargée, sans défilement
      loading: () => const FixedHeaderPage(
        body: SingleChildScrollView(physics: NeverScrollableScrollPhysics(), primary: false, child: ChannelSkeleton(kind: ChannelKind.series)),
      ),
      error: (e, _) => FixedHeaderPage(
        body: PinnedScrollBody(
          storageKey: 'series-error',
          slivers: [SliverToBoxAdapter(child: ErrorView(error: e, onRetry: () => ref.invalidate(seriesProvider(id))))],
        ),
      ),
      data: (s) {
        final history = ref.watch(playbackHistoryProvider);
        HistoryEntry? entryOf(String id) => history.where((e) => e.id == id).firstOrNull;
        // Reprise : premier épisode commencé et non terminé, sinon le premier
        final resume = s.teachings.where((t) => entryOf(t.id)?.inProgress ?? false).firstOrNull;
        return FixedHeaderPage(
          header: _SeriesHeader(detail: s, resume: resume),
          tabs: _EpisodesTitle(
            count: s.teachings.length,
            // « Témoigner » : débloqué dès qu'un épisode est écouté à 80 % ; mentionne l'épisode
            onTestify: () => openSeriesTestimony(context, ref, seriesId: s.series.id, title: s.series.title),
          ),
          body: PinnedScrollBody(
            storageKey: 'series-$id',
            onRefresh: () async {
              ref.invalidate(seriesProvider(id));
              await ref.read(seriesProvider(id).future).catchError((_) => s);
            },
            slivers: [
              if (s.teachings.isEmpty)
                SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.music_note_list, title: l10n.seriesEpisodeCount(0)))
              else
                SliverList.list(children: [
                  for (final t in s.teachings)
                    Builder(builder: (_) {
                      final entry = entryOf(t.id);
                      final done = entry?.completed ?? false;
                      return TeachingRow(
                        teaching: t,
                        highlight: resume?.id == t.id,
                        subtitle: [
                          if (t.episodeNumber != null) l10n.seriesEpisodeShort(t.episodeNumber!),
                          formatAgo(t.publishedAt),
                          formatDuration(t.durationSec),
                          if (done) l10n.seriesEpisodeDone else if (entry != null && entry.inProgress) entry.statusLabel.toLowerCase(),
                        ].where((e) => e.isNotEmpty).join(' · '),
                      );
                    }),
                ]),
              // Témoignages publiés sur la série (écrits, notes vocales, vidéos)
              SliverToBoxAdapter(child: _SeriesTestimonies(seriesId: id)),
            ],
          ),
        );
      },
    );
  }
}

/// Taille de la pochette de l'en-tête (carrée, à gauche).
const seriesHeaderCoverSize = 104.0;

/// En-tête compact : pochette à gauche ; à droite le type, le titre (2 lignes), l'église ✓,
/// les épisodes et la durée ; dessous, une ligne d'actions ; puis la description (2 lignes, « Plus »).
class _SeriesHeader extends ConsumerWidget {
  const _SeriesHeader({required this.detail, this.resume});
  final SeriesDetail detail;
  final Teaching? resume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final s = detail;
    final followed = ref.watch(followedSeriesProvider).any((e) => e.id == s.series.id);
    final totalSec = s.teachings.fold<int>(0, (a, t) => a + (t.durationSec ?? 0));
    final first = resume ?? s.teachings.firstOrNull;
    final kind = s.series.isDrama
        ? l10n.filmGenre('DRAMA')
        : s.series.isPodcast
            ? l10n.seriesKindPodcast
            : l10n.seriesKindSeries;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              shape: AppRadius.shape(AppRadius.md),
              shadows: AppShadow.soft(c),
            ),
            child: Cover(
              seed: s.series.id,
              imageUrl: s.coverUrl,
              label: s.series.title,
              size: seriesHeaderCoverSize,
              radius: AppRadius.md,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(kind.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.accentText)),
                ),
                // Langue de la série, si elle diffère de celle de l'interface
                ContentLanguageBadge(language: s.series.language, leadingGap: 6, trailingGap: 0),
                // Drama : âge conseillé (rien pour un drama tout public)
                if (s.series.isDrama && s.series.ageRating != null && s.series.ageRating != 'ALL') ...[
                  const SizedBox(width: 6),
                  AgeBadge(rating: s.series.ageRating, onImage: false),
                ],
              ]),
              const SizedBox(height: 2),
              Text(s.series.title,
                  key: const ValueKey('series-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Pressable(
                onTap: () => s.servant != null ? context.openServant(s.servant!.pageKey) : context.openOrg(s.org.slug),
                child: Row(children: [
                  OrgAvatar(seed: s.org.id, name: s.org.name, acronym: s.org.acronym, imageUrl: s.org.logoUrl, size: 18),
                  const SizedBox(width: 5),
                  Flexible(child: OrgName(s.org.name, acronym: s.org.acronym, style: AppText.footnote.copyWith(fontWeight: FontWeight.w600, color: c.accentText))),
                  const SizedBox(width: 3),
                  const VerifiedBadge(size: 12),
                ]),
              ),
              const SizedBox(height: 2),
              Text(
                [l10n.seriesEpisodeCount(s.teachings.length), if (totalSec > 0) formatDuration(totalSec)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.footnote.tint(c.secondaryLabel).tabular,
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _PlayButton(
              label: resume != null ? l10n.seriesResume : l10n.seriesPlayFromStart,
              onPressed: first == null ? null : () => playAndOpen(context, ref, first),
            ),
          ),
          const SizedBox(width: 8),
          FollowButton(
            following: followed,
            labelOn: l10n.seriesFollowing,
            labelOff: l10n.seriesFollow,
            onPressed: () async {
              if (!followed && !await requireLogin(context, ref, reason: l10n.seriesFollowLoginReason)) return;
              ref.read(followedSeriesProvider.notifier).toggle(StoredItem(
                    id: s.series.id,
                    title: s.series.title,
                    subtitle: '$kind · ${s.org.name}',
                    seed: s.series.id,
                  ));
            },
          ),
          const SizedBox(width: 4),
          RoundIconButton(
            key: const ValueKey('series-share'),
            icon: CupertinoIcons.share,
            label: l10n.commonShare,
            size: 40,
            iconSize: 22,
            onPressed: () => shareSeries(context, ref, s),
          ),
          // Vidéos YouTube : pas de hors ligne
          if (s.teachings.any((t) => !t.isYoutube))
            RoundIconButton(
              icon: CupertinoIcons.arrow_down_circle,
              label: l10n.seriesDownloadAll,
              size: 40,
              iconSize: 22,
              onPressed: () async {
                if (!await requireLogin(context, ref, reason: l10n.seriesDownloadLoginReason)) return;
                if (context.mounted) showToast(context, l10n.seriesDownloading(s.teachings.where((t) => !t.isYoutube).length));
                for (final t in s.teachings.where((t) => !t.isYoutube)) {
                  await ref.read(downloadsProvider.notifier).download(t);
                }
                if (context.mounted) showToast(context, l10n.seriesAvailableOffline, kind: BannerKind.success);
              },
            ),
        ]),
        if (s.description != null && s.description!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _ShortDescription(title: s.series.title, text: s.description!.trim()),
        ],
      ]),
    );
  }
}

/// Témoignages publiés sur la série, sous les épisodes (rien tant qu'il n'y en a pas).
class _SeriesTestimonies extends ConsumerWidget {
  const _SeriesTestimonies({required this.seriesId});
  final String seriesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(seriesTestimoniesProvider(seriesId)).value ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('series-testimonies'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(context.l10n.testimoniesTitle, style: AppText.headline.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 10),
        for (final t in items)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: TestimonyQuoteCard(testimony: t)),
      ]),
    );
  }
}

/// « Témoigner » sur une série ou un podcast : pastille douce à droite du titre « Épisodes ».
class _TestifyChip extends StatelessWidget {
  const _TestifyChip({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: context.l10n.testifyActionLabel,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.96,
        onTap: onPressed,
        child: Container(
          key: const ValueKey('series-testify'),
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(testifyIcon, size: 16, color: c.accentText),
            const SizedBox(width: 6),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(context.l10n.testifyAction, maxLines: 1, style: AppText.footnoteEmphasized.tint(c.accentText)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// « Lire depuis le début » / « Reprendre » : bouton plein, une ligne (le texte se réduit
/// plutôt que de passer à la ligne aux grandes tailles de texte).
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CupertinoButton(
      key: const ValueKey('series-play'),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      minimumSize: const Size(0, 44),
      borderRadius: BorderRadius.circular(AppRadius.pill),
      color: c.accent,
      disabledColor: c.accent.withValues(alpha: 0.4),
      onPressed: onPressed == null
          ? null
          : () {
              Haptics.light();
              onPressed!();
            },
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.play_fill, size: 16, color: c.onAccent),
          const SizedBox(width: 6),
          Text(label, maxLines: 1, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.onAccent)),
        ]),
      ),
    );
  }
}

/// Description sur 2 lignes ; « Plus » (seulement si elle est coupée) ouvre le texte complet
/// dans une feuille.
class _ShortDescription extends StatelessWidget {
  const _ShortDescription({required this.title, required this.text});
  final String title;
  final String text;

  void _open(BuildContext context) {
    final c = context.colors;
    showAppSheet<void>(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(context.l10n.seriesAboutTitle, style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, color: c.secondaryLabel)),
        const SizedBox(height: 4),
        Text(title, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: SingleChildScrollView(child: Text(text, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5))),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4);
    return LayoutBuilder(builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 2,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final cut = painter.didExceedMaxLines;
      painter.dispose();
      final body = Text(text, key: const ValueKey('series-description'), maxLines: 2, overflow: TextOverflow.ellipsis, style: style);
      if (!cut) return body;
      return Semantics(
        button: true,
        hint: context.l10n.seriesDescriptionMore,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(context),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: body),
            const SizedBox(width: 8),
            Text(context.l10n.seriesDescriptionMore,
                key: const ValueKey('series-description-more'), style: AppText.footnoteEmphasized.tint(c.accentText)),
          ]),
        ),
      );
    });
  }
}

/// Titre « Épisodes » (fixe, au-dessus de la liste qui défile) et leur nombre.
class _EpisodesTitle extends StatelessWidget {
  const _EpisodesTitle({required this.count, required this.onTestify});
  final int count;
  final VoidCallback onTestify;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(context.l10n.seriesEpisodesTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline),
            ),
          ),
          Text('$count', style: AppText.footnote.tint(context.colors.secondaryLabel).tabular),
          const SizedBox(width: 10),
          _TestifyChip(onPressed: onTestify),
        ]),
      );
}
