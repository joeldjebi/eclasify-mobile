import 'package:flutter/cupertino.dart';

import 'tokens.dart';
import 'motion.dart';
import '../core/i18n/i18n.dart';

/// Squelettes de chargement (« shimmer ») : des boîtes arrondies aux dimensions des vrais
/// éléments, balayées par un reflet lumineux, à la place d'une roue qui tourne.
///
/// Un [Skeleton] enveloppe tout le squelette d'une page : il porte l'unique animation (un seul
/// reflet pour toutes les boîtes, appliqué par un masque de dégradé) et l'unique libellé
/// « Chargement » lu par VoiceOver / TalkBack. Les boîtes ([SkeletonBox], [SkeletonText]…) ne
/// sont que des formes pleines ; un [Skeleton] imbriqué dans un autre ne fait rien de plus.
///
/// Couleurs dérivées de [AppPalette] (surface + reflet plus clair), en clair comme en sombre.
/// « Réduire les animations » (MediaQuery.disableAnimations) : boîtes immobiles, sans reflet.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child, this.semanticLabel = loading});
  final Widget child;
  /// Annonce aux lecteurs d'écran ; null : rien (un autre squelette de la page l'annonce déjà).
  /// Par défaut [loading] : « Chargement », dans la langue de l'app.
  final String? semanticLabel;

  /// Libellé par défaut : « Chargement » traduit au moment de l'affichage.
  static const loading = '\u0000chargement';

  /// Durée d'un passage du reflet.
  static const period = AppMotion.shimmerPeriod;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(vsync: this, duration: Skeleton.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _shimmer.stop();
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Squelette dans un squelette : une seule animation et un seul libellé
    if (_SkeletonScope.of(context)) return widget.child;
    final colors = SkeletonColors.of(context);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final content = _SkeletonScope(child: widget.child);
    final label = widget.semanticLabel == Skeleton.loading ? context.l10n.uiLoading : widget.semanticLabel;
    return Semantics(
      key: const ValueKey('skeleton'),
      label: label,
      liveRegion: label != null,
      container: label != null,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: still
              ? content
              : AnimatedBuilder(
                  animation: _shimmer,
                  child: content,
                  builder: (context, child) => ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (bounds) => _gradient(colors, _shimmer.value).createShader(bounds),
                    child: child,
                  ),
                ),
        ),
      ),
    );
  }

  /// Bande claire inclinée qui traverse la zone de gauche à droite.
  static LinearGradient _gradient(SkeletonColors colors, double t) {
    // De -1 (bande hors champ à gauche) à +1 (hors champ à droite)
    final x = -1.0 + 2.0 * t;
    return LinearGradient(
      begin: Alignment(x - 1.2, -0.3),
      end: Alignment(x + 1.2, 0.3),
      colors: [colors.base, colors.highlight, colors.base],
      stops: const [0.35, 0.5, 0.65],
    );
  }
}

/// Marque la présence d'un [Skeleton] au-dessus (pour ne pas en empiler deux).
class _SkeletonScope extends InheritedWidget {
  const _SkeletonScope({required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_SkeletonScope>() != null;

  @override
  bool updateShouldNotify(_SkeletonScope oldWidget) => false;
}

/// Couleurs du squelette : la surface des cartes et un reflet un peu plus lumineux.
@immutable
class SkeletonColors {
  const SkeletonColors({required this.base, required this.highlight});
  final Color base;
  final Color highlight;

  factory SkeletonColors.fromPalette(AppPalette c) => SkeletonColors(
        base: c.secondaryBackground,
        // Clair : vers le blanc du fond ; sombre : vers la surface plus claire
        highlight: c.isDark
            ? Color.lerp(c.secondaryBackground, c.opaqueSeparator, 0.25)!
            : Color.lerp(c.secondaryBackground, c.background, 0.75)!,
      );

  static SkeletonColors of(BuildContext context) => SkeletonColors.fromPalette(context.colors);
}

/// Forme pleine du squelette : rectangle arrondi (ou cercle), aux dimensions de l'élément remplacé.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = AppRadius.sm, this.aspectRatio});

  /// Cercle de diamètre [size] (avatar, logo).
  const SkeletonBox.circle({super.key, required double size})
      : width = size,
        height = size,
        radius = double.infinity,
        aspectRatio = null;

  final double? width;
  final double? height;
  final double radius;

  /// Proportions (16:9…) quand seule la largeur est connue.
  final double? aspectRatio;

  @override
  Widget build(BuildContext context) {
    final color = SkeletonColors.of(context).base;
    final Widget box = radius == double.infinity
        ? DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle))
        : DecoratedBox(decoration: ShapeDecoration(color: color, shape: AppRadius.shape(radius)));
    final sized = SizedBox(width: width, height: height, child: box);
    return aspectRatio == null ? sized : SizedBox(width: width, child: AspectRatio(aspectRatio: aspectRatio!, child: box));
  }
}

/// Ligne de texte factice : la hauteur de ligne du [style] (taille du texte du téléphone
/// comprise), avec une barre arrondie un peu plus basse que les lettres.
class SkeletonText extends StatelessWidget {
  const SkeletonText({super.key, required this.style, this.width, this.widthFactor, this.lines = 1, this.lastLineFactor = 0.6, this.alignment = Alignment.centerLeft});
  final TextStyle style;

  /// Largeur fixe, ou part de la largeur disponible ([widthFactor]) ; sinon toute la largeur.
  final double? width;
  final double? widthFactor;
  final int lines;

  /// Largeur de la dernière ligne (texte sur plusieurs lignes), en part de la première.
  final double lastLineFactor;

  /// Position de la barre dans la ligne (texte centré : Alignment.center).
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final font = scaler.scale(style.fontSize ?? 14);
    final lineHeight = font * (style.height ?? 1.25);
    final bar = (font * 0.78).clamp(6.0, lineHeight);
    Widget line(double factor) => SizedBox(
          height: lineHeight,
          child: Align(
            alignment: alignment,
            child: width != null
                ? SkeletonBox(width: width! * factor / (widthFactor ?? 1.0), height: bar, radius: bar / 2.5)
                : FractionallySizedBox(widthFactor: factor, child: SkeletonBox(height: bar, radius: bar / 2.5)),
          ),
        );
    final first = widthFactor ?? 1.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < lines; i++) line(i == lines - 1 && lines > 1 ? first * lastLineFactor : first),
    ]);
  }
}

// ── Éléments composés, aux mêmes dimensions que les vrais composants ──

/// Titre de section (SectionTitle compact) : barre de la hauteur d'un Headline.
class SkeletonSectionTitle extends StatelessWidget {
  const SkeletonSectionTitle({super.key, this.width = 170, this.compact = true});
  final double width;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: SkeletonText(style: compact ? AppText.headline : AppText.title3, width: width),
      );
}

/// Carte d'enseignement d'une rangée (TeachingCard) : pochette carrée ou 16:9, titre sur deux
/// lignes, pasteur avec avatar, métadonnées.
class SkeletonTeachingCard extends StatelessWidget {
  const SkeletonTeachingCard({super.key, this.width = 140, this.wide = false});
  final double width;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final title = AppText.footnoteEmphasized.copyWith(fontSize: 14, height: 1.25);
    return SizedBox(
      width: width,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SkeletonBox(width: width, height: wide ? width * 9 / 16 : width, radius: AppRadius.sm),
        const SizedBox(height: 7),
        SkeletonText(style: title, lines: 2, widthFactor: 0.95, lastLineFactor: 0.6),
        const SizedBox(height: 4),
        Row(children: [
          const SkeletonBox.circle(size: 18),
          const SizedBox(width: 5),
          Expanded(child: SkeletonText(style: AppText.caption1, widthFactor: 0.75)),
        ]),
        const SizedBox(height: 2),
        SkeletonText(style: AppText.caption1, widthFactor: 0.5),
      ]),
    );
  }
}

/// Rangée horizontale de cartes (Shelf) : mêmes marges et espacements, sans défilement.
class SkeletonShelf extends StatelessWidget {
  const SkeletonShelf({super.key, required this.itemBuilder, this.count = 4, this.spacing = 12});
  final Widget Function(int index) itemBuilder;
  final int count;
  final double spacing;

  /// Rangée de cartes d'enseignement (140 px carrées, 156 px en 16:9).
  factory SkeletonShelf.teachings({Key? key, bool wide = false, int count = 4, bool ranked = false}) => SkeletonShelf(
        key: key,
        count: count,
        itemBuilder: (_) {
          final card = SkeletonTeachingCard(width: wide ? 156 : 140, wide: wide);
          if (!ranked) return card;
          // Carte de classement : numéro à gauche (22 px)
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(width: 22),
            card,
          ]);
        },
      );

  /// Rangée de cercles (pasteurs) : avatar de [size] px, nom et église.
  factory SkeletonShelf.circles({Key? key, double size = 72, int count = 5}) => SkeletonShelf(
        key: key,
        count: count,
        spacing: 8,
        itemBuilder: (_) => SizedBox(
          width: size + 18,
          child: Column(children: [
            SkeletonBox.circle(size: size),
            const SizedBox(height: 6),
            SkeletonText(style: AppText.caption1Emphasized, widthFactor: 0.85),
            SkeletonText(style: AppText.caption2, widthFactor: 0.55),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < count; i++) ...[if (i > 0) SizedBox(width: spacing), itemBuilder(i)],
        ]),
      );
}

/// Ligne compacte (TeachingRow) : pochette 16:9 de 96 px, titre sur deux lignes, métadonnées.
class SkeletonTeachingRow extends StatelessWidget {
  const SkeletonTeachingRow({super.key, this.thumbWidth = 96, this.wide = true, this.leadingWidth});
  final double thumbWidth;
  final bool wide;

  /// Place d'un numéro (rang, épisode) avant la pochette.
  final double? leadingWidth;

  @override
  Widget build(BuildContext context) {
    final w = wide ? thumbWidth : thumbWidth * 0.66;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (leadingWidth != null) ...[
          SizedBox(width: leadingWidth, child: Center(child: SkeletonText(style: AppText.headline, width: leadingWidth! * 0.5))),
          const SizedBox(width: 10),
        ],
        SkeletonBox(width: w, height: wide ? w * 9 / 16 : w, radius: AppRadius.xs),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkeletonText(style: AppText.subheadlineEmphasized.copyWith(height: 1.25), lines: 2, widthFactor: 0.95, lastLineFactor: 0.55),
            const SizedBox(height: 2),
            SkeletonText(style: AppText.caption1, widthFactor: 0.6),
          ]),
        ),
        const SizedBox(width: 36),
      ]),
    );
  }
}

/// Liste de lignes compactes.
class SkeletonTeachingList extends StatelessWidget {
  const SkeletonTeachingList({super.key, this.count = 6, this.leadingWidth});
  final int count;
  final double? leadingWidth;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < count; i++) SkeletonTeachingRow(leadingWidth: leadingWidth),
      ]);
}

/// Ligne avec avatar rond et deux lignes de texte (église, pasteur, réglage).
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key, this.avatar = 48, this.trailing = false});
  final double avatar;

  /// Bouton en fin de ligne (Suivre).
  final bool trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          SkeletonBox.circle(size: avatar),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SkeletonText(style: AppText.subheadlineEmphasized, widthFactor: 0.7),
              SkeletonText(style: AppText.footnote, widthFactor: 0.45),
            ]),
          ),
          if (trailing) ...[const SizedBox(width: 12), const SkeletonBox(width: 76, height: 32, radius: 999)],
        ]),
      );
}
