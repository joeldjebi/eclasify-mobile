import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/lives/lives_state.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../live/live_widgets.dart';
import '../servants/servant_widgets.dart' show ServantTag;
import 'history_widgets.dart';
import 'teaching_actions.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/language_badge.dart';

export 'teaching_actions.dart' show playAndOpen;

// Cartes et lignes de prédication. Anatomie commune : pochette avec durée et type, titre (2 lignes
// réservées), visage et nom du pasteur, sigle de l'église + badge vérifié, compteur de J'aime.
//
// Règle des rangées : toutes les cartes d'une rangée ont la même largeur et la même hauteur de
// pochette. Une rangée mélangeant audio et vidéo est carrée (pochette carrée de chaque message) ;
// le 16:9 est réservé aux rangées 100 % vidéo (voir [wideRow]).

/// Format d'une rangée de cartes : 16:9 seulement si tous les messages sont des vidéos.
bool wideRow(Iterable<Teaching> items) => items.isNotEmpty && items.every((t) => t.isVideo);

/// Largeur des cartes d'étagère : 140 px en carré, 156 px en 16:9 (comme la maquette).
double shelfCardWidth(bool wide) => wide ? 156 : 140;

/// Photo ronde d'un pasteur (initiales sans photo).
class PreacherAvatar extends StatelessWidget {
  const PreacherAvatar({super.key, required this.person, this.size = 20});
  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) => Avatar(
        seed: person.id.isEmpty ? person.fullName : person.id,
        name: person.fullName,
        imageUrl: person.avatarUrl,
        size: size,
        semanticPrefix: context.l10n.uiPhotoOfPrefix,
      );
}

/// « SIGLE ✓ » : église (sigle ou nom court) et badge vérifié.
class ChurchTag extends StatelessWidget {
  const ChurchTag({super.key, required this.org, this.style, this.badgeSize = 12});
  final OrgSummary org;
  final TextStyle? style;
  final double badgeSize;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(org.shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style ?? AppText.caption1.tint(context.colors.secondaryLabel)),
        ),
        if (org.verified) ...[const SizedBox(width: 3), VerifiedBadge(size: badgeSize)],
      ]);
}

/// « Pasteur · SIGLE ✓ » sur une ligne (le nom du pasteur se tronque en premier).
class PreacherChurchLine extends StatelessWidget {
  const PreacherChurchLine({super.key, required this.teaching, this.avatar = 0, this.style});
  final Teaching teaching;

  /// Taille de la photo du pasteur en tête de ligne (0 = sans photo).
  final double avatar;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final s = style ?? AppText.footnote.tint(context.colors.secondaryLabel);
    return Row(children: [
      if (avatar > 0) ...[PreacherAvatar(person: teaching.preacher, size: avatar), const SizedBox(width: 6)],
      Flexible(child: Text(teaching.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: s)),
      Text(' · ', style: s),
      // Un serviteur n'a pas d'église : son type (« Prophète ») remplace le sigle
      Flexible(
        child: teaching.servant != null
            ? ServantTag(servant: teaching.servant!, style: s, badgeSize: (s.fontSize ?? 13) - 1)
            : ChurchTag(org: teaching.org, style: s, badgeSize: (s.fontSize ?? 13) - 1),
      ),
    ]);
  }
}

/// Métadonnées : « 1,2 k écoutes · il y a 3 j » (écoutes connues) ou « il y a 3 j · 4 min ».
String teachingMeta(Teaching t) {
  final parts = <String>[
    if (t.listenCount != null && t.listenCount! > 0) AppLanguage.l10n.tileListens(t.listenCount!, formatCount(t.listenCount!)),
    formatAgo(t.publishedAt),
    if (t.listenCount == null) formatDuration(t.durationSec),
  ];
  return parts.where((p) => p.isNotEmpty).join(' · ');
}

/// Cœur + nombre de J'aime (lecture seule, sur les cartes).
class LikeCount extends ConsumerWidget {
  const LikeCount({super.key, required this.teaching, this.style});
  final Teaching teaching;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(likesProvider.select((m) => m[teaching.id]));
    final liked = state?.liked ?? teaching.likedByMe;
    final count = state?.count ?? teaching.likeCount;
    if (!liked && (count == null || count == 0)) return const SizedBox.shrink();
    final c = context.colors;
    final s = style ?? AppText.caption1.tint(c.tertiaryLabel);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
          size: (s.fontSize ?? 12) + 1, color: liked ? c.accentText : s.color, semanticLabel: liked ? context.l10n.teachingLiked : context.l10n.teachingLike),
      if (count != null && count > 0) ...[const SizedBox(width: 3), Text(formatCount(count), style: s.tabular)],
    ]);
  }
}

/// Pochette d'une prédication : 16:9 pour la vidéo, carrée pour l'audio ; durée et progression.
class TeachingThumb extends StatelessWidget {
  const TeachingThumb({super.key, required this.teaching, required this.width, this.wide, this.radius = AppRadius.sm, this.badge = true, this.rank});
  final Teaching teaching;
  final double width;

  /// Rang dans un classement : petite pastille fondue dans le coin haut gauche de la pochette.
  final int? rank;

  /// Format 16:9 forcé (true) ou carré (false) ; par défaut selon le type de média.
  final bool? wide;
  final double radius;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final t = teaching;
    final isWide = wide ?? t.isVideo;
    final cover = isWide
        ? WideCover(seed: t.id, imageUrl: t.coverWideUrl, squareUrl: t.coverUrl, label: t.series?.title ?? t.title, width: width, radius: radius, fontSize: 12, bottomReserve: badge ? DurationBadge.reserve : 0)
        : Cover(seed: t.id, imageUrl: t.coverUrl, label: t.series?.title ?? t.title, size: width, radius: radius, fontSize: 13, bottomReserve: badge ? DurationBadge.reserve : 0);
    return SizedBox(
      width: width,
      child: Stack(children: [
        cover,
        if (badge) Positioned(right: 5, bottom: 5, child: DurationBadge(seconds: t.durationSec, isVideo: t.isVideo)),
        if (rank != null) Positioned(left: 0, top: 0, child: RankBadge(rank: rank!, radius: radius, compact: width < 120)),
        // Avancement d'écoute (fine barre bleue en bas de la pochette)
        Positioned(left: 0, right: 0, bottom: 0, child: TeachingProgressBar(teachingId: t.id, flat: true)),
      ]),
    );
  }
}

/// Petite carte d'étagère (≈ 140 px : deux cartes et demie visibles). Pochette carrée par
/// défaut, 16:9 si [wide] (rangée 100 % vidéo) : le format est celui de la rangée, pas du média.
class TeachingCard extends ConsumerWidget {
  const TeachingCard({super.key, required this.teaching, this.width = 140, this.showPreacher = true, this.wide = false, this.rank, this.reason});
  final Teaching teaching;
  final double width;
  final bool showPreacher;
  final bool wide;

  /// Pourquoi ce message est proposé (« Vous vivez : Deuil »), en petit au-dessus du titre.
  final String? reason;

  /// Rang (tendances) affiché sur la pochette.
  final int? rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final c = context.colors;
    final card = Pressable(
      onTap: () => playAndOpen(context, ref, t),
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          TeachingThumb(teaching: t, width: width, wide: wide, rank: rank),
          const SizedBox(height: 7),
          if (reason != null) ...[
            Text(reason!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.copyWith(fontWeight: FontWeight.w600, color: context.colors.accentText)),
            const SizedBox(height: 2),
          ],
          ReservedLinesText(t.title, style: AppText.footnoteEmphasized.copyWith(fontSize: 14, height: 1.25)),
          const SizedBox(height: 4),
          if (showPreacher)
            Row(children: [
              PreacherAvatar(person: t.preacher, size: 18),
              const SizedBox(width: 5),
              Expanded(
                child: Text(t.preacher.fullName,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
              ),
            ]),
          const SizedBox(height: 2),
          Row(children: [
            ContentLanguageBadge(language: t.language),
            Flexible(child: ChurchTag(org: t.org, style: AppText.caption1.tint(c.tertiaryLabel), badgeSize: 11)),
            const SizedBox(width: 6),
            LikeCount(teaching: t),
          ]),
        ]),
      ),
    );
    return Semantics(
      button: true,
      label: '${rank == null ? '' : '${context.l10n.tileRankSemantics(rank!)}, '}${reason == null ? '' : '$reason, '}${t.title}, ${t.preacher.fullName}, ${t.org.shortName}${t.isVideo ? context.l10n.uiVideoSuffix : ''}',
      hint: context.l10n.tileLongPressHint,
      child: TeachingContextMenu(teaching: t, child: card),
    );
  }
}

/// Carte « À la une » : une seule, large, en 16:9, avec le visage du pasteur.
class FeaturedCard extends ConsumerWidget {
  const FeaturedCard({super.key, required this.teaching, this.label});
  final Teaching teaching;

  /// Étiquette (par défaut « À LA UNE »).
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final c = context.colors;
    return Pressable(
      scale: 0.98,
      onTap: () => playAndOpen(context, ref, t),
      onLongPress: () => showTeachingActions(context, ref, t),
      child: Container(
        decoration: ShapeDecoration(
          color: c.secondaryBackground,
          shape: AppRadius.shape(AppRadius.lg),
        ),
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              WideCover(seed: t.id, imageUrl: t.coverWideUrl, squareUrl: t.coverUrl, label: t.title, radius: 0, fontSize: 20, bottomReserve: DurationBadge.reserve + 6),
              Positioned(right: 10, bottom: 10, child: DurationBadge(seconds: t.durationSec, isVideo: t.isVideo)),
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: ShapeDecoration(color: c.accent, shape: AppRadius.shape(6)),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(label ?? context.l10n.tileFeatured, style: AppText.caption2.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.5, color: c.onAccent)),
                  ),
                ),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PreacherAvatar(person: t.preacher, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
                    const SizedBox(height: 2),
                    PreacherChurchLine(teaching: t),
                    const SizedBox(height: 1),
                    Row(children: [
                      ContentLanguageBadge(language: t.language),
                      Flexible(
                        child: Text(teachingMeta(t),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.tertiaryLabel).tabular),
                      ),
                      const SizedBox(width: 8),
                      LikeCount(teaching: t),
                    ]),
                  ]),
                ),
                MoreButton(teaching: t),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Bouton « … » d'une ligne : feuille d'actions.
class MoreButton extends ConsumerWidget {
  const MoreButton({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(36, 36),
        onPressed: () => showTeachingActions(context, ref, teaching),
        child: Icon(CupertinoIcons.ellipsis, size: 20, color: context.colors.tertiaryLabel, semanticLabel: context.l10n.tileMoreActions),
      );
}

/// Rangée horizontale défilante. Hauteur naturelle (la plus haute carte) : elle suit la taille
/// du texte du téléphone sans débordement.
class Shelf extends StatelessWidget {
  const Shelf({super.key, required this.children, this.spacing = 12, this.seeAll});
  final List<Widget> children;
  final double spacing;

  /// Carte « Voir tout » ajoutée après les éléments (seulement si la section en a plus que
  /// ceux affichés : voir capShelf).
  final Widget? seeAll;

  @override
  Widget build(BuildContext context) {
    final all = [...children, ?seeAll];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < all.length; i++) ...[if (i > 0) SizedBox(width: spacing), all[i]],
      ]),
    );
  }
}

/// Ligne compacte (façon YouTube) : pochette 96 px, titre sur 2 lignes, « Pasteur · SIGLE ✓ »,
/// « 1,2 k écoutes · il y a 3 j », bouton « … ».
class TeachingRow extends ConsumerWidget {
  const TeachingRow({
    super.key,
    required this.teaching,
    this.leading,
    this.subtitle,
    this.trailing,
    this.highlight = false,
    this.thumbWidth = 96,
    this.wide = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    this.rank,
  });
  final Teaching teaching;

  /// Rang (classements) affiché sur la pochette.
  final int? rank;

  /// Élément avant la pochette (numéro d'épisode, rang).
  final Widget? leading;

  /// Ligne de métadonnées libre (par défaut : écoutes, date, durée).
  final String? subtitle;
  final Widget? trailing;
  final bool highlight;
  final double thumbWidth;

  /// Pochette 16:9 (par défaut) ou carrée.
  final bool wide;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final c = context.colors;
    return Semantics(
      button: true,
      label: '${rank == null ? '' : '${context.l10n.tileRankSemantics(rank!)}, '}${t.title}, ${t.preacher.fullName}, ${t.org.shortName}',
      child: Pressable(
        scale: 0.985,
        onTap: () => playAndOpen(context, ref, t),
        onLongPress: () => showTeachingActions(context, ref, t),
        child: Padding(
          padding: padding,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            TeachingThumb(teaching: t, width: wide ? thumbWidth : thumbWidth * 0.66, wide: wide, radius: AppRadius.xs, rank: rank),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subheadlineEmphasized.copyWith(color: highlight ? c.accentText : c.label, height: 1.25)),
                const SizedBox(height: 2),
                PreacherChurchLine(teaching: t, style: AppText.footnote.tint(c.secondaryLabel)),
                Row(children: [
                  ContentLanguageBadge(language: t.language),
                  Flexible(
                    child: Text(subtitle ?? teachingMeta(t),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.tertiaryLabel).tabular),
                  ),
                  const SizedBox(width: 6),
                  LikeCount(teaching: t),
                ]),
              ]),
            ),
            trailing ?? MoreButton(teaching: t),
          ]),
        ),
      ),
    );
  }
}

/// Ligne de classement : la ligne compacte, rang posé sur la pochette.
class RankRow extends StatelessWidget {
  const RankRow({super.key, required this.teaching, required this.rank, this.metric});
  final Teaching teaching;
  final int rank;

  /// Mesure du classement (« 120 auditeurs », « 45 J'aime »…).
  final String? metric;

  @override
  Widget build(BuildContext context) => TeachingRow(teaching: teaching, subtitle: metric, rank: rank);
}

/// Carte de tendance : la carte d'étagère, rang posé sur la pochette.
class RankCard extends StatelessWidget {
  const RankCard({super.key, required this.teaching, required this.rank, this.width = 140, this.wide = false});
  final Teaching teaching;
  final int rank;
  final double width;
  final bool wide;

  @override
  Widget build(BuildContext context) => TeachingCard(teaching: teaching, width: width, wide: wide, rank: rank);
}

/// Rang fondu dans le coin haut gauche d'une pochette : même arrondi que la pochette dans le coin,
/// petit chiffre gras. Podium (1 à 3) en bleu d'action, les suivants sur le voile sombre des badges.
class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.radius = AppRadius.sm, this.compact = false});
  final int rank;
  final double radius;

  /// Petite pochette (lignes de classement) : chiffre plus petit.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final podium = rank <= 3;
    return ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Container(
          key: ValueKey('rank-badge-$rank'),
          constraints: BoxConstraints(minWidth: compact ? 20 : 26),
          padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 7, vertical: compact ? 1.5 : 2.5),
          decoration: BoxDecoration(
            color: podium ? c.accent : AppColors.mediaScrim,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(radius), bottomRight: Radius.circular(radius + 2)),
          ),
          child: Text(
            '$rank',
            textAlign: TextAlign.center,
            style: AppText.rank.copyWith(fontSize: compact ? 12 : 15, letterSpacing: -0.3, color: podium ? c.onAccent : AppColors.onMedia).tabular,
          ),
        ),
      ),
    );
  }
}

/// Ministère en cercle, avec badge vérifié.
class OrgCircle extends ConsumerWidget {
  const OrgCircle({super.key, required this.org, this.size = 88});
  final OrgSummary org;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    button: true,
    label: orgIsLive(ref, org.id, catalogFlag: org.isLive) ? context.l10n.liveOrgOnAirSemantics(org.name) : org.name,
    excludeSemantics: true,
    child: Pressable(
      onTap: () => context.openOrg(org.slug),
      child: SizedBox(
        width: size + 20,
        child: Column(
          children: [
            LiveOrgAvatar(
              orgId: org.id,
              name: org.name,
              acronym: org.acronym,
              imageUrl: org.logoUrl,
              size: size,
              catalogFlag: org.isLive,
              semantics: false,
            ),
            const SizedBox(height: 8),
            // Nom complet sur deux lignes, badge « vérifié » collé au dernier mot
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: org.name),
                  if (org.verified)
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: EdgeInsets.only(left: 3),
                        child: VerifiedBadge(size: 12),
                      ),
                    ),
                ],
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption1Emphasized.copyWith(height: 1.25),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pasteur en cercle (« Pasteurs à découvrir ») : photo, nom, église.
class PreacherCircle extends ConsumerWidget {
  const PreacherCircle({super.key, required this.preacher, this.size = 72});
  final Preacher preacher;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final following = ref.watch(followedPreachersProvider).any((p) => p.id == preacher.id);
    return Semantics(
      button: true,
      label: '${preacher.name}${preacher.church == null ? '' : ', ${preacher.church!.shortName}'}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => context.openPreacher(preacher.id),
        child: SizedBox(
          width: size + 18,
          child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              PreacherAvatar(person: preacher.asPerson, size: size),
              if (following)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(color: c.background, shape: BoxShape.circle),
                    child: Icon(CupertinoIcons.checkmark_circle_fill, size: 18, color: c.accentText),
                  ),
                ),
            ]),
            const SizedBox(height: 6),
            Text(preacher.name, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppText.caption1Emphasized),
            // Ligne de l'église toujours réservée : les cercles d'une rangée restent alignés
            if (preacher.church != null)
              ChurchTag(org: preacher.church!, style: AppText.caption2.tint(c.secondaryLabel), badgeSize: 10)
            else
              Text(' ', style: AppText.caption2),
          ]),
        ),
      ),
    );
  }
}

/// Petite carte de série (« Séries & podcasts »).
class SeriesCard extends StatelessWidget {
  const SeriesCard({super.key, required this.series, this.subtitle, this.width = 140});
  final SeriesSummary series;
  final String? subtitle;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: () => context.openSeries(series.id),
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(seed: series.id, imageUrl: series.coverUrl, label: series.title, size: width, fontSize: 15),
          const SizedBox(height: 7),
          ReservedLinesText(series.title, style: AppText.footnoteEmphasized.copyWith(fontSize: 14, height: 1.25)),
          Row(children: [
            ContentLanguageBadge(language: series.language),
            Flexible(
              child: Text(subtitle ?? (series.isPodcast ? context.l10n.uiPodcast : context.l10n.uiSeries),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
            ),
          ]),
        ]),
      ),
    );
  }
}
