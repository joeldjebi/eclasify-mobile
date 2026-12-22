import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../router.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'see_all.dart' show kShelfMax;
import 'teaching_tiles.dart' show Shelf;

// Films, documentaires et dramas des ministères : affiches verticales (2:3), badge d'âge,
// rangée « Films et séries » (accueil, Explorer) et grille d'une puce de genre.

/// Largeur des affiches d'une rangée.
const kPosterWidth = 120.0;

/// Badge d'âge posé sur une affiche (« 12+ », « 16+ ») ; rien pour un contenu tout public.
class AgeBadge extends StatelessWidget {
  const AgeBadge({super.key, required this.rating, this.onImage = true});

  /// ALL, AGE_12, AGE_16 (null : inconnu).
  final String? rating;

  /// Sur l'image (fond sombre) ou dans une ligne de texte (contour).
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final r = rating;
    if (r == null || r == 'ALL') return const SizedBox.shrink();
    final l10n = context.l10n;
    final c = context.colors;
    return Semantics(
      label: l10n.filmAgeLong(r),
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Container(
          key: const ValueKey('film-age-badge'),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: ShapeDecoration(
            color: onImage ? const Color(0xCC000000) : null,
            shape: AppRadius.shape(4, side: onImage ? BorderSide.none : BorderSide(color: c.secondaryLabel, width: 0.8)),
          ),
          child: Text(l10n.filmAgeBadge(r),
              style: AppText.caption2.copyWith(
                  fontWeight: FontWeight.w700, height: 1.2, color: onImage ? const Color(0xFFFFFFFF) : c.secondaryLabel)),
        ),
      ),
    );
  }
}

/// Image d'affiche 2:3 : l'affiche si elle existe, sinon la pochette (16:9 ou carrée) recadrée,
/// sinon la couverture générée.
class PosterImage extends StatelessWidget {
  const PosterImage({super.key, required this.seed, required this.label, required this.urls, required this.width, this.ageRating});
  final String seed;
  final String label;

  /// Images candidates, dans l'ordre de préférence (les null sont ignorées).
  final List<String?> urls;
  final double width;
  final String? ageRating;

  @override
  Widget build(BuildContext context) {
    final height = width * 1.5;
    final url = urls.whereType<String>().firstOrNull;
    final fallback = GeneratedCover(seed: seed, label: label, width: width, height: height, fontSize: 15);
    return ClipRSuperellipse(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(fit: StackFit.expand, children: [
          if (url == null)
            fallback
          else
            NetImage(url: url, width: width, height: height, placeholder: CoverPlaceholder(seed: seed), error: fallback),
          if (ageRating != null && ageRating != 'ALL') Positioned(top: 6, right: 6, child: AgeBadge(rating: ageRating)),
        ]),
      ),
    );
  }
}

/// Affiche d'un film ou d'un documentaire (ouvre le lecteur).
class FilmPosterCard extends ConsumerWidget {
  const FilmPosterCard({super.key, required this.teaching, this.width = kPosterWidth});
  final Teaching teaching;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final l10n = context.l10n;
    return _PosterCard(
      width: width,
      image: PosterImage(
          seed: t.id, label: t.title, urls: [t.posterUrl, t.coverWideUrl, t.coverUrl], width: width, ageRating: t.ageRating),
      title: t.title,
      subtitle: '${l10n.filmGenre(t.genre)} · ${t.org.acronym ?? t.org.name}',
      onTap: () => context.openTeaching(ref, t),
    );
  }
}

/// Affiche d'un drama (ouvre la page de la série).
class DramaPosterCard extends StatelessWidget {
  const DramaPosterCard({super.key, required this.series, this.width = kPosterWidth});
  final SeriesSummary series;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = series;
    final l10n = context.l10n;
    return _PosterCard(
      width: width,
      image: PosterImage(
          seed: s.id, label: s.title, urls: [s.posterUrl, s.coverWideUrl, s.coverUrl], width: width, ageRating: s.ageRating),
      title: s.title,
      subtitle: [
        l10n.filmGenre('DRAMA'),
        if (s.episodeCount != null) l10n.filmEpisodes(s.episodeCount!) else ?s.orgName,
      ].join(' · '),
      onTap: () => context.openSeries(s.id),
    );
  }
}

class _PosterCard extends StatelessWidget {
  const _PosterCard({required this.width, required this.image, required this.title, required this.subtitle, required this.onTap});
  final double width;
  final Widget image;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            image,
            const SizedBox(height: 7),
            ReservedLinesText(title, style: AppText.footnoteEmphasized.copyWith(fontSize: 14, height: 1.25)),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
          ]),
        ),
      ),
    );
  }
}

/// Élément d'une rangée « Films et séries » : un film / documentaire, ou un drama.
typedef FilmItem = ({Teaching? teaching, SeriesSummary? drama});

/// Films, documentaires et dramas mélangés (un de chaque à tour de rôle), sans doublon.
List<FilmItem> mixFilms(List<Teaching> films, List<Teaching> documentaries, List<SeriesSummary> dramas) {
  final lists = <List<FilmItem>>[
    [for (final d in dramas) (teaching: null, drama: d)],
    [for (final t in films) (teaching: t, drama: null)],
    [for (final t in documentaries) (teaching: t, drama: null)],
  ];
  final out = <FilmItem>[];
  final seen = <String>{};
  for (var i = 0; lists.any((l) => i < l.length); i++) {
    for (final l in lists) {
      if (i >= l.length) continue;
      final item = l[i];
      final id = item.teaching?.id ?? item.drama!.id;
      if (seen.add(id)) out.add(item);
    }
  }
  return out;
}

Widget filmCard(FilmItem item, {double width = kPosterWidth}) => item.teaching != null
    ? FilmPosterCard(key: ValueKey('film-${item.teaching!.id}'), teaching: item.teaching!, width: width)
    : DramaPosterCard(key: ValueKey('drama-${item.drama!.id}'), series: item.drama!, width: width);

/// Films, documentaires et dramas disponibles (vide tant que rien n'est chargé ou en cas d'erreur).
final filmItemsProvider = Provider<List<FilmItem>>((ref) {
  List<T> ok<T>(AsyncValue<List<T>> v) => v.hasError ? const [] : v.value ?? const [];
  return mixFilms(
    ok(ref.watch(genreTeachingsProvider('FILM'))),
    ok(ref.watch(genreTeachingsProvider('DOCUMENTARY'))),
    ok(ref.watch(dramasProvider)),
  );
});

/// Rangée d'affiches « Films et séries » (rien tant qu'aucun ministère n'en a publié).
class FilmsShelf extends ConsumerWidget {
  const FilmsShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(filmItemsProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    return Shelf(
      key: const ValueKey('films-shelf'),
      children: [for (final item in items.take(kShelfMax)) filmCard(item)],
    );
  }
}

/// Grille d'affiches (3 par ligne) : résultats d'une puce Films, Documentaires ou Dramas.
class PosterGrid extends StatelessWidget {
  const PosterGrid({super.key, required this.items});
  final List<FilmItem> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 12.0;
        final columns = box.maxWidth >= 600 ? 5 : 3;
        final width = ((box.maxWidth - 32 - gap * (columns - 1)) / columns).floorToDouble();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Wrap(spacing: gap, runSpacing: 18, children: [for (final item in items) filmCard(item, width: width)]),
        );
      });
}
