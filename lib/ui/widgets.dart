import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../core/api/models.dart' show imageCacheKey;
import 'tokens.dart';

/// « 2580 s » → « 43 min », « 4100 s » → « 1 h 08 min ».
String formatDuration(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  if (seconds < 60) return '$seconds s';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '$h h ${m.toString().padLeft(2, '0')} min';
  return '$m min';
}

/// « 17:12 » pour la barre de lecture.
String formatClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Couverture carrée : image si disponible, sinon couleur + titre (comme la maquette).
class Cover extends StatelessWidget {
  const Cover({super.key, required this.seed, this.imageUrl, this.label, this.size = 140, this.radius = 6, this.fontSize = 16});
  final String seed;
  final String? imageUrl;
  final String? label;
  final double size;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.085),
      alignment: Alignment.bottomLeft,
      color: AppColors.coverFor(seed),
      child: label == null
          ? null
          : Text(
              label!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.headline.copyWith(fontSize: fontSize, height: 1.15, color: Colors.white),
            ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: imageUrl == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: imageUrl!,
              cacheKey: imageCacheKey(imageUrl),
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}

/// Pochette 16:9 (vidéos) : l'image 16:9 si disponible ; sinon l'image carrée (ex : logo du
/// ministère) posée au centre d'un fond coloré ; sinon la couverture générée (couleur + titre).
/// [width] fixe la largeur ; sans largeur, la pochette remplit l'espace disponible.
class WideCover extends StatelessWidget {
  const WideCover(
      {super.key, required this.seed, this.imageUrl, this.squareUrl, this.label, this.width, this.radius = 6, this.fontSize = 14});
  final String seed;

  /// Image 16:9 (coverWideUrl)
  final String? imageUrl;

  /// Image carrée de secours (coverUrl)
  final String? squareUrl;
  final String? label;
  final double? width;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.coverFor(seed);
    final generated = Container(
      color: color,
      padding: const EdgeInsets.all(10),
      alignment: Alignment.bottomLeft,
      child: label == null
          ? null
          // Taille fixe : le titre ne suit pas la taille du texte du téléphone (format imposé)
          : Text(label!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: AppText.headline.copyWith(fontSize: fontSize, height: 1.15, color: Colors.white)),
    );
    Widget image(String url, {BoxFit fit = BoxFit.cover}) => CachedNetworkImage(
          imageUrl: url,
          cacheKey: imageCacheKey(url),
          fit: fit,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, _) => generated,
          errorWidget: (_, _, _) => generated,
        );
    final Widget content;
    if (imageUrl != null) {
      content = image(imageUrl!);
    } else if (squareUrl != null) {
      content = ColoredBox(
        color: color,
        child: LayoutBuilder(builder: (context, box) {
          final side = box.maxHeight * 0.7;
          return Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: SizedBox(width: side, height: side, child: image(squareUrl!)),
            ),
          );
        }),
      );
    } else {
      content = generated;
    }
    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(aspectRatio: 16 / 9, child: content),
    );
    return width == null ? framed : SizedBox(width: width, child: framed);
  }
}

/// Avatar rond d'un ministère : son logo, sinon son sigle (ou ses initiales) sur couleur.
class OrgAvatar extends StatelessWidget {
  const OrgAvatar({super.key, required this.seed, required this.name, this.acronym, this.imageUrl, this.size = 48});
  final String seed;
  final String name;
  final String? acronym;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final label = (acronym != null && acronym!.isNotEmpty) ? acronym! : initialsOf(name);
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(color: AppColors.coverFor(seed), shape: BoxShape.circle),
      // Texte proportionnel à l'avatar : il ne suit pas la taille de texte du téléphone ; un sigle long est réduit.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: AppText.headline.copyWith(fontSize: size * 0.3, color: Colors.white)),
      ),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return Semantics(label: name, excludeSemantics: true, child: initials);
    return Semantics(
      label: 'Logo de $name',
      image: true,
      excludeSemantics: true,
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          // Lien signé : il change à chaque appel, mais l'image en cache reste valable.
          cacheKey: imageCacheKey(url),
          width: size,
          height: size,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, _) => initials,
          errorWidget: (_, _, _) => initials,
        ),
      ),
    );
  }
}

/// Nom d'un ministère sur une ligne : le nom complet s'il tient dans la largeur disponible,
/// sinon le sigle ; sans sigle, le nom tronqué avec « … ». [prefix] et [suffix] sont mesurés avec
/// (ex : « Vidéo · » et « · 43 min »). Tient compte de la taille de texte du téléphone.
class OrgName extends StatelessWidget {
  const OrgName(this.name, {super.key, this.acronym, this.style, this.prefix = '', this.suffix = '', this.textAlign});
  final String name;
  final String? acronym;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final TextAlign? textAlign;

  /// Le texte à afficher pour une largeur donnée.
  static String label(
    BuildContext context, {
    required String name,
    String? acronym,
    TextStyle? style,
    String prefix = '',
    String suffix = '',
    required double maxWidth,
  }) {
    final full = '$prefix$name$suffix';
    if (acronym == null || acronym.isEmpty || !maxWidth.isFinite) return full;
    final painter = TextPainter(
      text: TextSpan(text: full, style: DefaultTextStyle.of(context).style.merge(style)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final fits = painter.width <= maxWidth;
    painter.dispose();
    return fits ? full : '$prefix$acronym$suffix';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Text(
          label(context,
              name: name, acronym: acronym, style: style, prefix: prefix, suffix: suffix, maxWidth: constraints.maxWidth),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          textAlign: textAlign,
          style: style,
          semanticsLabel: '$prefix$name$suffix',
        ),
      );
}

/// Pastille « vérifié » (cercle or + coche).
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 15});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(CupertinoIcons.checkmark_seal_fill, size: size, color: AppColors.gold, semanticLabel: 'Vérifié');
}

/// Bouton principal plein, or, en pilule (54 px au minimum : grandit avec la taille du texte).
class GoldButton extends StatelessWidget {
  const GoldButton({super.key, required this.label, this.onPressed, this.icon, this.loading = false, this.height = 54, this.color = AppColors.gold});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        minimumSize: Size(0, height),
        borderRadius: BorderRadius.circular(999),
        color: enabled ? color : color.withValues(alpha: 0.4),
        disabledColor: color.withValues(alpha: 0.4),
        onPressed: enabled ? onPressed : null,
        child: loading
            ? const CupertinoActivityIndicator(color: AppColors.bg)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20, color: AppColors.bg), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.headline.onGold),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Bouton secondaire gris foncé, en pilule.
class DarkButton extends StatelessWidget {
  const DarkButton({super.key, required this.label, this.onPressed, this.icon, this.height = 52});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          minimumSize: Size(0, height),
          borderRadius: BorderRadius.circular(999),
          color: AppColors.chip,
          onPressed: onPressed,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.text), const SizedBox(width: 8)],
            Flexible(
                child: Text(label,
                    maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppText.calloutEmphasized)),
          ]),
        ),
      );
}

/// Pilule « Suivre / Suivi » (contour).
class FollowButton extends StatelessWidget {
  const FollowButton({super.key, required this.following, required this.onPressed, this.labelOn = 'Suivi', this.labelOff = 'Suivre'});
  final bool following;
  final VoidCallback onPressed;
  final String labelOn;
  final String labelOff;

  @override
  Widget build(BuildContext context) {
    final color = following ? AppColors.gold : AppColors.text;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 34),
      onPressed: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: following ? AppColors.gold : AppColors.outline),
        ),
        child: Text(following ? labelOn : labelOff,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.copyWith(color: color)),
      ),
    );
  }
}

/// Puce de filtre (or si sélectionnée).
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 32),
        onPressed: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.gold : AppColors.chip,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: selected ? AppText.footnoteEmphasized.onGold : AppText.footnoteEmphasized),
        ),
      );
}

/// Fine barre de progression (or sur gris).
class ThinProgress extends StatelessWidget {
  const ThinProgress({super.key, required this.value, this.height = 3, this.color = AppColors.gold, this.track = const Color(0xFF3A3A3A)});
  final double value;
  final double height;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: value, minHeight: height, color: color, backgroundColor: track),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction, this.compact = false});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  /// Titre plus petit (Headline au lieu de Title 3), pour les sections secondaires.
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
                child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: compact ? AppText.headline : AppText.title3)),
            if (action != null)
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 0),
                onPressed: onAction,
                child: Text(action!, style: AppText.subheadlineEmphasized.gold),
              ),
          ],
        ),
      );
}

/// Bouton rond icône seule (retour, fermer…).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onPressed, required this.label, this.background = const Color(0x59000000), this.size = 36, this.iconSize = 20});
  final IconData icon;
  final VoidCallback onPressed;
  final String label;
  final Color background;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: Size(size, size),
          onPressed: onPressed,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: background, shape: BoxShape.circle),
            child: Icon(icon, size: iconSize, color: Colors.white),
          ),
        ),
      );
}

/// Colonne pleine hauteur qui défile si son contenu dépasse l'écran (grande taille de texte) :
/// les [Spacer] y restent utilisables pour pousser les boutons en bas.
class FillScrollView extends StatelessWidget {
  const FillScrollView({super.key, required this.padding, required this.children});
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: (constraints.maxHeight - padding.vertical).clamp(0.0, double.infinity)),
            child: IntrinsicHeight(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          ),
        ),
      );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator(radius: 14)));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(CupertinoIcons.wifi_exclamationmark, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(error.toString(), textAlign: TextAlign.center, style: AppText.footnote.secondary),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              CupertinoButton(onPressed: onRetry, child: Text('Réessayer', style: AppText.body.gold)),
            ],
          ]),
        ),
      );
}

/// Message bref en bas de l'écran.
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: AppText.subheadline),
      backgroundColor: const Color(0xFF2E2E2E),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
}
