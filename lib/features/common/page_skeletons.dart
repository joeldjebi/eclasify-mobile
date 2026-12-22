import 'package:flutter/cupertino.dart';

import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';
import '../home/needs_section.dart' show needTabsSkeleton;

/// Squelettes des pages qui chargent leurs données : ils reprennent la mise en page réelle
/// (mêmes marges, mêmes tailles de cartes, mêmes titres de section) pour que l'arrivée du
/// contenu ne fasse rien sauter. Chacun est un seul [Skeleton] : une animation, un libellé.

/// Fil de l'accueil sous l'en-tête et les puces : « Pour ce que vous vivez » (onglets et cartes),
/// « Ce message a touché des vies » (cartes témoignage), une rangée de cartes, puis
/// « Découvrir une église » (cercles).
class HomeFeedSkeleton extends StatelessWidget {
  const HomeFeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // « Pour ce que vous vivez » : onglets puis rangée de cartes
          const SkeletonSectionTitle(width: 190),
          needTabsSkeleton(),
          const SizedBox(height: 14),
          SkeletonShelf.teachings(),
          const SizedBox(height: 24),
          const SkeletonSectionTitle(width: 230),
          SkeletonShelf(count: 2, itemBuilder: (_) => const SkeletonBox(width: 292, height: 236, radius: AppRadius.lg)),
          const SizedBox(height: 24),
          const SkeletonSectionTitle(width: 130),
          SkeletonShelf.teachings(),
          const SizedBox(height: 24),
          const SkeletonSectionTitle(width: 170),
          SkeletonShelf.circles(),
          const SizedBox(height: 24),
        ]),
      );
}

/// Explorer › Par besoin : titre et tuiles de thème (deux par ligne, 64 px de haut).
class ThemeGridSkeleton extends StatelessWidget {
  const ThemeGridSkeleton({super.key, required this.tileWidth, this.count = 6});
  final double tileWidth;
  final int count;

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SkeletonSectionTitle(width: 120),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (var i = 0; i < count; i++) SkeletonBox(width: tileWidth, height: 64, radius: AppRadius.md),
            ]),
          ),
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
        semanticLabel: announce ? Skeleton.loading : null,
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
/// boutons), segments ou titre « Épisodes », puis la liste des messages. L'église et la série
/// reprennent leur en-tête compact (fixe sur la page chargée).
class ChannelSkeleton extends StatelessWidget {
  const ChannelSkeleton({super.key, required this.kind});
  final ChannelKind kind;

  @override
  Widget build(BuildContext context) {
    final header = switch (kind) {
      ChannelKind.series => _seriesHeader(),
      ChannelKind.org => _orgHeader(),
      ChannelKind.preacher => _personHeader(),
    };
    return Skeleton(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        if (kind == ChannelKind.series)
          // Titre « Épisodes »
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: SkeletonText(style: AppText.headline, width: 90),
          )
        else
          // Segments Messages / Séries / À propos
          Padding(
            padding: kind == ChannelKind.org ? const EdgeInsets.fromLTRB(16, 2, 16, 8) : const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: const SkeletonBox(height: 32, radius: 9),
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
                SkeletonText(style: AppText.title1, widthFactor: 0.8),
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

  /// Église : logo 64, nom sur 2 lignes et chiffres à droite, Suivre / Écouter.
  Widget _orgHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SkeletonBox.circle(size: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonText(style: AppText.title3, lines: 2, widthFactor: 0.95, lastLineFactor: 0.55),
                const SizedBox(height: 2),
                SkeletonText(style: AppText.footnote, widthFactor: 0.7),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          const Row(children: [
            Expanded(child: SkeletonBox(height: 44, radius: 999)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 44, radius: 999)),
          ]),
        ]),
      );

  /// Série : pochette 104 à gauche, type, titre, église, épisodes à droite ; actions ; description.
  Widget _seriesHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SkeletonBox(width: 104, height: 104, radius: AppRadius.md),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonText(style: AppText.caption1, width: 60),
                const SizedBox(height: 2),
                SkeletonText(style: AppText.title3, lines: 2, widthFactor: 0.95, lastLineFactor: 0.6),
                const SizedBox(height: 4),
                SkeletonText(style: AppText.footnote, widthFactor: 0.7),
                const SizedBox(height: 2),
                SkeletonText(style: AppText.footnote, widthFactor: 0.5),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          const Row(children: [
            Expanded(child: SkeletonBox(height: 44, radius: 999)),
            SizedBox(width: 8),
            SkeletonBox(width: 90, height: 44, radius: 999),
            SizedBox(width: 4),
            SkeletonBox.circle(size: 40),
          ]),
          const SizedBox(height: 10),
          SkeletonText(style: AppText.footnote.copyWith(height: 1.4), lines: 2, lastLineFactor: 0.7),
        ]),
      );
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
          const SizedBox(height: AppSpace.xl),
          SkeletonText(style: AppText.title3, lines: 2, widthFactor: 0.9, lastLineFactor: 0.5),
          const SizedBox(height: 6),
          SkeletonText(style: AppText.subheadline, widthFactor: 0.55),
          const SizedBox(height: 24),
          const SkeletonBox(height: 4, radius: 2),
          const SizedBox(height: AppSpace.xl),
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
