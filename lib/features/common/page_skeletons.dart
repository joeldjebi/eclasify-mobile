import 'package:flutter/cupertino.dart';

import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';

/// Squelettes des pages qui chargent leurs données : ils reprennent la mise en page réelle
/// (mêmes marges, mêmes tailles de cartes, mêmes titres de section) pour que l'arrivée du
/// contenu ne fasse rien sauter. Chacun est un seul [Skeleton] : une animation, un libellé.

/// Fil de l'accueil sous l'en-tête et les puces : « À la une », Tendances (cartes classées),
/// Pasteurs à découvrir (cercles), puis une rangée de cartes.
class HomeFeedSkeleton extends StatelessWidget {
  const HomeFeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // À la une : pochette 16:9 et ligne pasteur / titre (FeaturedCard)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SkeletonBox(aspectRatio: 16 / 9, radius: AppRadius.lg),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SkeletonBox.circle(size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SkeletonText(style: AppText.headline, lines: 2, widthFactor: 0.9, lastLineFactor: 0.5),
                      const SizedBox(height: 2),
                      SkeletonText(style: AppText.footnote, widthFactor: 0.55),
                      const SizedBox(height: 1),
                      SkeletonText(style: AppText.caption1, widthFactor: 0.4),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          const SkeletonSectionTitle(width: 190),
          SkeletonShelf.teachings(ranked: true),
          const SizedBox(height: 24),
          const SkeletonSectionTitle(width: 170),
          SkeletonShelf.circles(),
          const SizedBox(height: 24),
          const SkeletonSectionTitle(width: 130),
          SkeletonShelf.teachings(),
          const SizedBox(height: 24),
        ]),
      );
}

/// Liste de messages (thème, format, classement, onglet d'une église…).
class TeachingListSkeleton extends StatelessWidget {
  const TeachingListSkeleton({super.key, this.count = 6, this.ranked = false, this.top = 0});
  final int count;

  /// Numéro de classement devant chaque ligne.
  final bool ranked;
  final double top;

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: SkeletonTeachingList(count: count, leadingWidth: ranked ? 30 : null),
        ),
      );
}

/// Liste d'églises (Explorer › Églises vérifiées).
class OrgListSkeleton extends StatelessWidget {
  const OrgListSkeleton({super.key, this.count = 4, this.announce = true});
  final int count;

  /// false : le squelette des pasteurs, plus haut, annonce déjà le chargement.
  final bool announce;

  @override
  Widget build(BuildContext context) => Skeleton(
        semanticLabel: announce ? 'Chargement' : null,
        child: Column(children: [for (var i = 0; i < count; i++) const SkeletonListTile(trailing: true)]),
      );
}

/// Rangée de pasteurs en cercles, avec son titre (Explorer).
class PreacherShelfSkeleton extends StatelessWidget {
  const PreacherShelfSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SkeletonSectionTitle(width: 90),
            SkeletonShelf.circles(),
          ]),
        ),
      );
}

/// Résultats de recherche : messages puis églises.
class SearchResultsSkeleton extends StatelessWidget {
  const SearchResultsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: SkeletonText(style: AppText.headline, width: 110),
          ),
          const SkeletonTeachingList(count: 4),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: SkeletonText(style: AppText.headline, width: 90),
          ),
          for (var i = 0; i < 2; i++) const SkeletonListTile(trailing: true),
        ]),
      );
}

/// Forme de l'en-tête d'une page « chaîne ».
enum ChannelKind { preacher, org, series }

/// Page « chaîne » (pasteur, église, série) : en-tête (photo ou pochette, nom, chiffres,
/// boutons), segments, puis la liste des messages.
class ChannelSkeleton extends StatelessWidget {
  const ChannelSkeleton({super.key, required this.kind});
  final ChannelKind kind;

  @override
  Widget build(BuildContext context) {
    final header = kind == ChannelKind.series ? _seriesHeader(context) : _personHeader();
    return Skeleton(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        if (kind != ChannelKind.series)
          // Segments Messages / Séries / À propos
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SkeletonBox(height: 32, radius: 9),
          ),
        const SkeletonTeachingList(count: 5),
      ]),
    );
  }

  Widget _personHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SkeletonBox.circle(size: 84),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonText(style: kind == ChannelKind.org ? AppText.title2 : AppText.title1, widthFactor: 0.8),
                const SizedBox(height: 4),
                SkeletonText(style: AppText.subheadline, widthFactor: 0.5),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          SkeletonText(style: AppText.footnote, widthFactor: 0.65),
          const SizedBox(height: 12),
          const Row(children: [
            Expanded(child: SkeletonBox(height: 44, radius: 999)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 44, radius: 999)),
          ]),
        ]),
      );

  Widget _seriesHeader(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * 0.52).clamp(140.0, 220.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(children: [
        SkeletonBox(width: size, height: size, radius: AppRadius.md),
        const SizedBox(height: 16),
        SkeletonText(style: AppText.title2, width: size * 1.1, alignment: Alignment.center),
        const SizedBox(height: 4),
        SkeletonText(style: AppText.subheadline, width: size * 0.7, alignment: Alignment.center),
        const SizedBox(height: 4),
        SkeletonText(style: AppText.footnote, width: size * 0.8, alignment: Alignment.center),
        const SizedBox(height: 14),
        const Row(children: [
          Expanded(child: SkeletonBox(height: 44, radius: 999)),
          SizedBox(width: 10),
          SkeletonBox(width: 96, height: 44, radius: 999),
          SizedBox(width: 10),
          SkeletonBox.circle(size: 44),
        ]),
        const SizedBox(height: 12),
      ]),
    );
  }
}

/// Lecteur en cours d'ouverture (lien partagé) : pochette, titre, pasteur, barre et commandes.
class PlayerSkeleton extends StatelessWidget {
  const PlayerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cover = (MediaQuery.sizeOf(context).width - 64).clamp(160.0, 360.0);
    return Skeleton(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SkeletonBox(width: cover, height: cover, radius: AppRadius.lg),
          const SizedBox(height: 28),
          SkeletonText(style: AppText.title3, lines: 2, widthFactor: 0.9, lastLineFactor: 0.5),
          const SizedBox(height: 6),
          SkeletonText(style: AppText.subheadline, widthFactor: 0.55),
          const SizedBox(height: 24),
          const SkeletonBox(height: 4, radius: 2),
          const SizedBox(height: 28),
          const Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            SkeletonBox.circle(size: 44),
            SkeletonBox.circle(size: 72),
            SkeletonBox.circle(size: 44),
          ]),
        ]),
      ),
    );
  }
}
