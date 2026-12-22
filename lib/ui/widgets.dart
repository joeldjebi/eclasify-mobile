import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'spinner.dart';
import '../core/api/friendly_errors.dart';
import '../core/i18n/i18n.dart';
export 'banner.dart' show showToast, showBanner, hideBanner, BannerKind;
import 'adaptive_blur.dart';
import 'haptics.dart';
import 'net_image.dart';
import 'motion.dart';
import 'tokens.dart';

// ── Formats ──

/// « 2580 s » → « 43 min », « 4100 s » → « 1 h 08 min ».
String formatDuration(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final l10n = AppLanguage.l10n;
  if (seconds < 60) return l10n.formatSeconds(seconds);
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return l10n.formatHoursMinutes(h, m.toString().padLeft(2, '0'));
  return l10n.formatMinutes(m);
}

/// « 17:12 » pour la barre de lecture.
String formatClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Compteur compact selon la langue : 950 → « 950 », 1 234 → « 1,2 k » (« 1.2K » en anglais),
/// 2 500 000 → « 2,5 M » (« 2.5M »).
String formatCount(int n) {
  final l10n = AppLanguage.l10n;
  final decimal = AppLanguage.current == 'en' ? '.' : ',';
  String one(double v) {
    final s = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s).replaceAll('.', decimal);
  }

  if (n < 1000) return '$n';
  if (n < 1000000) return l10n.formatThousands(one(n / 1000));
  return l10n.formatMillions(one(n / 1000000));
}

/// Nom accessible d'un bouton sans libellé visible : « Partager, 12 partages » ; l'action seule
/// quand le compteur est nul ou inconnu. Le nombre est dit en entier (« 1 234 »), pas abrégé.
String actionCountLabel(String action, int? n, String one, String many) {
  if (n == null || n <= 0) return action;
  final separator = AppLanguage.current == 'en' ? ',' : '\u202f';
  final digits = n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => separator);
  return '$action, $digits ${n == 1 ? one : many}';
}

/// « à l'instant », « il y a 5 min », « il y a 3 h », « il y a 3 j », « il y a 2 sem. », « 12 mars 2026 ».
String formatAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final ref = now ?? DateTime.now();
  final d = ref.difference(at);
  final l10n = AppLanguage.l10n;
  if (d.isNegative || d.inMinutes < 1) return l10n.timeJustNow;
  if (d.inHours < 1) return l10n.timeMinutesAgo(d.inMinutes);
  if (d.inDays < 1) return l10n.timeHoursAgo(d.inHours);
  if (d.inDays < 7) return l10n.timeDaysAgo(d.inDays);
  if (d.inDays < 35) return l10n.timeWeeksAgo(d.inDays ~/ 7);
  return DateFormat('d MMM y', AppLanguage.intlLocale).format(at);
}

/// « 18 Mo », « 850 Ko », « 1,2 Go » (« 18 MB »… en anglais).
String formatBytes(int bytes) {
  final l10n = AppLanguage.l10n;
  if (bytes < 1024 * 1024) return l10n.formatKilobytes('${(bytes / 1024).ceil()}');
  if (bytes < 1024 * 1024 * 1024) return l10n.formatMegabytes('${(bytes / 1024 / 1024).round()}');
  final gb = (bytes / 1024 / 1024 / 1024).toStringAsFixed(1);
  return l10n.formatGigabytes(AppLanguage.current == 'en' ? gb : gb.replaceAll('.', ','));
}

// ── Pochettes et avatars ──

/// Pochette générée (en attendant les visuels des églises) : aplat coloré en léger dégradé tiré
/// de l'identifiant, grand disque translucide, titre en police système imprimé en bas à gauche.
class GeneratedCover extends StatelessWidget {
  const GeneratedCover(
      {super.key, required this.seed, this.label, this.fontSize = 16, this.width, this.height, this.bottomReserve = 0});
  final String seed;
  final String? label;
  final double fontSize;
  final double? width;
  final double? height;

  /// Largeur minimale pour imprimer le titre : en dessous, la pochette reste un aplat (le titre est
  /// déjà écrit sous la carte, et il se mélangerait au badge de durée).
  static const minTitleWidth = 120.0;

  /// Hauteur laissée libre en bas (badge de durée posé sur la pochette) : le titre se place au-dessus.
  final double bottomReserve;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: AppColors.coverGradientFor(seed)),
          child: LayoutBuilder(builder: (context, box) {
            final side = box.maxHeight.isFinite ? box.maxHeight : (box.maxWidth.isFinite ? box.maxWidth : 100.0);
            final disc = side * 0.8;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                right: -disc * 0.28,
                bottom: -disc * 0.36,
                child: Container(width: disc, height: disc, decoration: BoxDecoration(color: AppColors.onMedia.withValues(alpha: 0.10), shape: BoxShape.circle)),
              ),
              if (label != null && box.maxWidth >= minTitleWidth)
                Positioned(
                  left: side * 0.08,
                  right: side * 0.08,
                  bottom: side * 0.07 + bottomReserve,
                  child: Text(label!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      // Format imposé : le titre suit la pochette, pas la taille de texte du téléphone
                      textScaler: TextScaler.noScaling,
                      style: AppText.coverTitle.copyWith(fontSize: fontSize, color: AppColors.onMedia)),
                ),
            ]);
          }),
        ),
      );
}

/// Couverture carrée : image si disponible, sinon pochette générée.
class Cover extends StatelessWidget {
  const Cover(
      {super.key,
      required this.seed,
      this.imageUrl,
      this.label,
      this.size = 140,
      this.radius = AppRadius.sm,
      this.fontSize = 16,
      this.bottomReserve = 0});
  final String seed;
  final String? imageUrl;
  final String? label;
  final double size;
  final double radius;
  final double fontSize;

  /// Place réservée en bas pour un badge (voir [GeneratedCover.bottomReserve]).
  final double bottomReserve;

  @override
  Widget build(BuildContext context) {
    final fallback =
        GeneratedCover(seed: seed, label: label, fontSize: fontSize, width: size, height: size, bottomReserve: bottomReserve);
    return ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: imageUrl == null
          ? fallback
          : NetImage(
              url: imageUrl!,
              width: size,
              height: size,
              placeholder: CoverPlaceholder(seed: seed),
              error: fallback,
            ),
    );
  }
}

/// Pochette 16:9 (vidéos) : l'image 16:9 si disponible ; sinon l'image carrée (ex : logo du
/// ministère) posée au centre d'un fond coloré ; sinon la couverture générée (couleur + titre).
/// [width] fixe la largeur ; sans largeur, la pochette remplit l'espace disponible.
class WideCover extends StatelessWidget {
  const WideCover(
      {super.key,
      required this.seed,
      this.imageUrl,
      this.squareUrl,
      this.label,
      this.width,
      this.radius = AppRadius.sm,
      this.fontSize = 14,
      this.bottomReserve = 0});
  final String seed;

  /// Image 16:9 (coverWideUrl)
  final String? imageUrl;

  /// Image carrée de secours (coverUrl)
  final String? squareUrl;
  final String? label;
  final double? width;
  final double radius;
  final double fontSize;
  final double bottomReserve;

  @override
  Widget build(BuildContext context) {
    final generated = GeneratedCover(seed: seed, label: label, fontSize: fontSize, bottomReserve: bottomReserve);
    Widget image(String url, {BoxFit fit = BoxFit.cover}) =>
        NetImage(url: url, fit: fit, placeholder: CoverPlaceholder(seed: seed), error: generated);
    final Widget content;
    if (imageUrl != null) {
      content = image(imageUrl!);
    } else if (squareUrl != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.coverGradientFor(seed)),
        child: LayoutBuilder(builder: (context, box) {
          final side = box.maxHeight * 0.7;
          return Center(
            child: ClipRSuperellipse(
              borderRadius: BorderRadius.circular(radius),
              child: SizedBox(width: side, height: side, child: image(squareUrl!)),
            ),
          );
        }),
      );
    } else {
      content = generated;
    }
    final framed = ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(aspectRatio: 16 / 9, child: content),
    );
    return width == null ? framed : SizedBox(width: width, child: framed);
  }
}

/// Avatar rond : image, sinon initiales (ou sigle) sur une couleur stable.
class Avatar extends StatelessWidget {
  const Avatar(
      {super.key, required this.seed, required this.name, this.label, this.imageUrl, this.size = 40, this.semanticPrefix = ''});
  final String seed;
  final String name;

  /// Texte affiché sans image (sigle) ; par défaut les initiales du nom.
  final String? label;
  final String? imageUrl;
  final double size;
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    final text = (label != null && label!.isNotEmpty) ? label! : initialsOf(name);
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(color: AppColors.coverFor(seed), shape: BoxShape.circle),
      // Texte proportionnel à l'avatar : il ne suit pas la taille de texte du téléphone ; un sigle long est réduit.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: AppText.headline.copyWith(fontSize: size * 0.34, color: AppColors.onMedia)),
      ),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return Semantics(label: name, excludeSemantics: true, child: initials);
    return Semantics(
      label: '$semanticPrefix$name',
      image: true,
      excludeSemantics: true,
      child: ClipOval(
        child: NetImage(url: url, width: size, height: size, placeholder: initials),
      ),
    );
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
  Widget build(BuildContext context) => Avatar(
        seed: seed,
        name: name,
        label: acronym,
        imageUrl: imageUrl,
        size: size,
        semanticPrefix: context.l10n.uiLogoOfPrefix,
      );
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

/// Pastille « vérifié » (sceau bleu + coche).
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 15});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(CupertinoIcons.checkmark_seal_fill, size: size, color: context.colors.accent, semanticLabel: context.l10n.uiVerified);
}

/// Pastille posée sur une image (durée, vitesse…) : TOUJOURS texte et icônes blancs sur fond
/// sombre translucide, quel que soit le thème (en clair, le texte par défaut serait sombre
/// sur fond sombre, donc illisible).
class MediaBadge extends StatelessWidget {
  const MediaBadge({super.key, required this.child, this.radius = 5, this.padding = const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5)});
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: ShapeDecoration(color: AppColors.mediaScrim, shape: AppRadius.shape(radius)),
        child: IconTheme.merge(
          data: const IconThemeData(color: AppColors.onMedia),
          child: DefaultTextStyle.merge(style: const TextStyle(color: AppColors.onMedia), child: child),
        ),
      );
}

/// Badge posé sur une pochette : durée et type (♪ audio, ▶ vidéo), façon YouTube.
/// [showKind] : false pour la durée seule (liste « À suivre » du lecteur vidéo).
class DurationBadge extends StatelessWidget {
  const DurationBadge({super.key, required this.seconds, required this.isVideo, this.showKind = true});
  final int? seconds;
  final bool isVideo;
  final bool showKind;

  /// Hauteur à réserver en bas d'une pochette pour ce badge posé à 5 pt du bord (badge ≈ 20 pt).
  static const reserve = 28.0;

  @override
  Widget build(BuildContext context) {
    final s = seconds ?? 0;
    if (!showKind && s <= 0) return const SizedBox.shrink();
    // Pastille sur une pochette de taille fixe : elle grandit peu avec la taille du texte.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: MediaBadge(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (showKind)
            Icon(isVideo ? CupertinoIcons.play_fill : CupertinoIcons.headphones,
                size: 10, color: AppColors.onMedia, semanticLabel: isVideo ? context.l10n.uiVideo : context.l10n.uiAudio),
          if (s > 0) ...[
            if (showKind) const SizedBox(width: 3),
            Text(formatClock(Duration(seconds: s)),
                style: AppText.caption2Emphasized.tabular.tint(AppColors.onMedia)),
          ],
        ]),
      ),
    );
  }
}

// ── Boutons ──

/// Effet de pression d'iOS : léger enfoncement (ressort) et assombrissement au toucher.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97, this.haptic = false});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  /// Retour haptique léger au toucher.
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) Haptics.selection();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: AppMotion.move(context, _down ? AppMotion.press : AppMotion.normal),
          curve: _down ? AppMotion.enter : AppMotion.curve(context, AppMotion.spring),
          child: AnimatedOpacity(
            opacity: _down ? 0.82 : 1,
            duration: AppMotion.fade(context, AppMotion.fast),
            child: widget.child,
          ),
        ),
      );
}

/// Bouton principal plein, bleu d'action, en pilule (54 px au minimum : grandit avec la taille du texte).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
      {super.key, required this.label, this.onPressed, this.icon, this.loading = false, this.height = 54, this.color});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = color ?? c.accent;
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        minimumSize: Size(0, height),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: enabled ? fill : fill.withValues(alpha: 0.4),
        disabledColor: fill.withValues(alpha: 0.4),
        onPressed: enabled
            ? () {
                Haptics.light();
                onPressed!();
              }
            : null,
        child: loading
            ? AppSpinner(color: c.onAccent)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20, color: c.onAccent), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.headline.tint(c.onAccent)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Bouton secondaire (remplissage gris du thème), en pilule.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, this.onPressed, this.icon, this.height = 52});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        minimumSize: Size(0, height),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: c.fill,
        onPressed: onPressed,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: c.label), const SizedBox(width: 8)],
          Flexible(
              child: Text(label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.calloutEmphasized.tint(c.label))),
        ]),
      ),
    );
  }
}

/// Pilule « Suivre » (pleine, noire en clair / blanche en sombre) / « Abonné ✓ » (contour),
/// comme la maquette.
class FollowButton extends StatelessWidget {
  const FollowButton(
      {super.key,
      required this.following,
      required this.onPressed,
      this.labelOn,
      this.labelOff,
      this.compact = false});
  final bool following;
  final VoidCallback onPressed;
  /// Libellés (par défaut « Abonné » / « Suivre », dans la langue de l'app).
  final String? labelOn;
  final String? labelOff;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = following ? Colors.transparent : c.selectedFill;
    final fg = following ? c.label : c.onSelectedFill;
    return Semantics(
      button: true,
      toggled: following,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size(0, compact ? 32 : 44),
        onPressed: () {
          Haptics.light();
          onPressed();
        },
        child: AnimatedContainer(
          duration: AppMotion.fade(context, AppMotion.normal),
          curve: AppMotion.enter,
          constraints: BoxConstraints(minHeight: compact ? 32 : 40),
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: bg,
            shape: StadiumBorder(side: following ? BorderSide(color: c.separator) : BorderSide.none),
          ),
          child: Text(following ? '${labelOn ?? context.l10n.uiFollowing} ✓' : labelOff ?? context.l10n.uiFollow,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (compact ? AppText.footnote : AppText.subheadline).copyWith(fontWeight: FontWeight.w700, color: fg)),
        ),
      ),
    );
  }
}

/// Largeur d'un [FollowButton] compact, pour le plus long de ses deux libellés (texte plafonné à 1,2×).
double compactFollowWidth(BuildContext context) {
  final l10n = context.l10n;
  var w = 0.0;
  for (final label in ['${l10n.uiFollowing} ✓', l10n.uiFollow]) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: AppText.footnote.copyWith(fontWeight: FontWeight.w700)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
    )..layout();
    if (painter.width > w) w = painter.width;
    painter.dispose();
  }
  return 12 + w + 12 + 1;
}

/// Puce de filtre : noire (blanche en sombre) si sélectionnée, grise sinon, avec retour haptique.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onSelectedFill : c.label;
    return Semantics(
      button: true,
      selected: selected,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 32),
        onPressed: () {
          Haptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: AppMotion.fade(context, AppMotion.fast),
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: selected ? c.selectedFill : c.secondaryBackground,
            shape: AppRadius.shape(AppRadius.sm),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.copyWith(fontSize: 14, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: fg)),
          ]),
        ),
      ),
    );
  }
}

/// Rangée horizontale de puces (Tout · Audio · Vidéo · thèmes…).
class ChipsRow extends StatelessWidget {
  const ChipsRow({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 16), this.controller});
  final List<Widget> children;
  final EdgeInsets padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), children[i]],
        ]),
      );
}

/// Contrôle segmenté iOS (glissant), avec retour haptique à chaque changement.
class Segmented<T extends Object> extends StatelessWidget {
  const Segmented({super.key, required this.value, required this.segments, required this.onChanged});
  final T value;
  final Map<T, String> segments;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MediaQuery.withClampedTextScaling(
      // Segments de largeur fixe : le texte grandit un peu, puis se réduit pour tenir
      maxScaleFactor: 1.3,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: value,
        backgroundColor: c.fill,
        thumbColor: c.segmentThumb,
        onValueChanged: (v) {
          if (v == null || v == value) return;
          Haptics.selection();
          onChanged(v);
        },
        children: {
          for (final e in segments.entries)
            e.key: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(e.value,
                    maxLines: 1,
                    style: (e.key == value ? AppText.footnote.copyWith(fontWeight: FontWeight.w600) : AppText.footnote)
                        .tint(c.label)),
              ),
            ),
        },
      ),
    );
  }
}

/// Fine barre de progression (bleu d'action sur piste grise).
class ThinProgress extends StatelessWidget {
  const ThinProgress({super.key, required this.value, this.height = 3, this.color, this.track});
  final double value;
  final double height;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: LinearProgressIndicator(
          value: value,
          minHeight: height,
          color: color ?? context.colors.accent,
          backgroundColor: track ?? context.colors.track,
        ),
      );
}

/// Texte sur [lines] lignes **réservées** : la hauteur ne dépend pas de la longueur du texte,
/// pour que les cartes d'une même rangée gardent leurs métadonnées alignées (titre court ou long).
class ReservedLinesText extends StatelessWidget {
  const ReservedLinesText(this.text, {super.key, required this.style, this.lines = 2});
  final String text;
  final TextStyle style;
  final int lines;

  @override
  Widget build(BuildContext context) => Stack(children: [
        // Gabarit invisible de [lines] lignes (même style, même taille de texte)
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text(List.filled(lines, ' ').join('\n'), maxLines: lines, style: style)),
        ),
        Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, style: style),
      ]);
}

/// Titre de section : « Tendances cette semaine » + action « Tout voir » (chevron).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction, this.compact = false, this.subtitle});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final String? subtitle;

  /// Titre plus petit (Headline au lieu de Title 3), pour les sections secondaires.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: (compact ? AppText.headline : AppText.title3).copyWith(fontWeight: FontWeight.w700)),
        ),
        if (onAction != null && action == null) ...[
          const SizedBox(width: 2),
          Icon(CupertinoIcons.chevron_forward, size: compact ? 16 : 18, color: c.tertiaryLabel),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (onAction != null && action == null)
                // Titre-lien « Tendances cette semaine › » : tout le titre est cliquable
                Semantics(
                  button: true,
                  child: GestureDetector(
                    key: ValueKey('section-link-$text'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.selection();
                      onAction!();
                    },
                    child: title,
                  ),
                )
              else
                title,
              if (subtitle != null)
                Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
          if (action != null)
            CupertinoButton(
              padding: const EdgeInsets.only(left: 8),
              minimumSize: const Size(0, 0),
              onPressed: onAction,
              child: Text(action!, style: AppText.subheadline.tint(c.accentText)),
            ),
        ],
      ),
    );
  }
}

/// Bouton rond icône seule (retour, fermer…), sur fond flouté.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton(
      {super.key, required this.icon, required this.onPressed, required this.label, this.background, this.color, this.size = 36, this.iconSize = 20});
  final IconData icon;
  final VoidCallback onPressed;
  final String label;
  final Color? background;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size(size, size),
        onPressed: onPressed,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background ?? c.fill, shape: BoxShape.circle),
          child: Icon(icon, size: iconSize, color: color ?? c.label),
        ),
      ),
    );
  }
}

// ── Surfaces iOS ──

/// Fond translucide flouté (barres d'onglets, mini-lecteur, barres flottantes).
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.shape, this.color, this.border = true});
  final Widget child;
  final ShapeBorder? shape;
  final Color? color;

  /// Filet fin en haut (barre d'onglets) ou contour (formes arrondies).
  final bool border;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = shape;
    final body = AdaptiveBlur(
      color: color,
      decoration: (fill) => s == null
          ? BoxDecoration(color: fill, border: border ? Border(top: BorderSide(color: c.separator, width: 0.5)) : null)
          : ShapeDecoration(
              color: fill,
              shape: s is OutlinedBorder && border ? s.copyWith(side: BorderSide(color: c.separator, width: 0.5)) : s,
            ),
      child: child,
    );
    return s == null ? ClipRect(child: body) : ClipPath(clipper: ShapeBorderClipper(shape: s), child: body);
  }
}

/// Filet fin (hairline) iOS.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.indent = 0});
  final double indent;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(left: indent),
        child: Container(height: 0.5, color: context.colors.separator),
      );
}

/// Groupe de cellules iOS « inset grouped » : coins continus, filets entre les lignes.
class InsetGroup extends StatelessWidget {
  const InsetGroup({super.key, required this.children, this.header, this.footer, this.dividerIndent = 16, this.margin});
  final List<Widget> children;
  final String? header;
  final String? footer;
  final double dividerIndent;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: margin ?? const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(header!.toUpperCase(),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
          ),
        DecoratedBox(
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Column(children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Hairline(indent: dividerIndent),
                children[i],
              ],
            ]),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(footer!, style: AppText.footnote.tint(c.secondaryLabel)),
          ),
      ]),
    );
  }
}

/// Cellule d'un [InsetGroup] : icône dans un carré coloré, titre, valeur, chevron.
class InsetRow extends StatelessWidget {
  const InsetRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.destructive = false,
  });
  final String title;
  final String? subtitle;
  final String? value;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: LayoutBuilder(builder: (context, box) => Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          if (icon != null) ...[
            Container(
              width: 29,
              height: 29,
              decoration: ShapeDecoration(color: iconColor ?? c.accent, shape: AppRadius.shape(7)),
              child: Icon(icon, size: 18, color: iconColor == null ? c.onAccent : AppColors.onMedia),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: destructive ? c.danger : c.label)),
              if (subtitle != null)
                Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
          // Valeur collée à droite (avant le chevron), comme une cellule iOS ; trop longue, elle est
          // tronquée à la moitié de la ligne et le titre garde sa place
          if (value != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
              child: Text(value!,
                  maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppText.body.tint(c.secondaryLabel)),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          if (chevron && onTap != null && trailing == null) ...[
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_forward, size: 18, color: c.tertiaryLabel),
          ],
        ])),
      ),
    );
    if (onTap == null) return row;
    return _HighlightTap(onTap: onTap!, child: row);
  }
}

/// Surbrillance grise au toucher d'une cellule (comme UITableView).
class _HighlightTap extends StatefulWidget {
  const _HighlightTap({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_HighlightTap> createState() => _HighlightTapState();
}

class _HighlightTapState extends State<_HighlightTap> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: ColoredBox(color: _down ? context.colors.fill : Colors.transparent, child: widget.child),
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
      const Center(child: Padding(padding: EdgeInsets.all(32), child: AppSpinner(radius: 14)));
}

/// État « oups » plein écran : illustration douce, message rassurant, « Réessayer ».
///
/// Règle d'Eclesify : jamais de message technique ni de rouge. [error] peut être une
/// exception (convertie par [friendlyMessage]) ou un texte déjà rédigé pour les fidèles.
/// Hors connexion, propose les messages téléchargés (Bibliothèque).
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kind = troubleKind(error);
    final message = friendlyMessage(error);
    final l10n = context.l10n;
    final (icon, title) = switch (kind) {
      TroubleKind.offline => (CupertinoIcons.wifi_slash, l10n.errorTitleOffline),
      TroubleKind.notFound => (CupertinoIcons.book, l10n.errorTitleNotFound),
      TroubleKind.session => (CupertinoIcons.person_crop_circle, l10n.errorTitleSession),
      TroubleKind.rateLimited => (CupertinoIcons.hourglass, l10n.errorTitleWait),
      _ => (CupertinoIcons.sparkles, l10n.errorTitleWait),
    };
    final router = GoRouter.maybeOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
            child: Icon(icon, size: 34, color: c.accentText),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: AppText.headline),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel)),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              minimumSize: const Size(0, 40),
              color: c.fill,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onPressed: onRetry,
              child: Text(l10n.commonRetry, style: AppText.subheadlineEmphasized.tint(c.accentText)),
            ),
          ],
          if (kind == TroubleKind.offline && router != null)
            CupertinoButton(
              onPressed: () => router.go('/library'),
              child: Text(l10n.uiListenToDownloads, style: AppText.subheadline.tint(c.accentText)),
            ),
        ]),
      ),
    );
  }
}

/// État vide : icône, titre, explication (liste vide, aucun résultat).
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 44, color: c.tertiaryLabel),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: AppText.headline),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(message!, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel)),
        ],
        if (action != null && onAction != null) ...[
          const SizedBox(height: 14),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            minimumSize: const Size(0, 38),
            color: c.fill,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onPressed: onAction,
            child: Text(action!, style: AppText.subheadlineEmphasized.tint(c.accentText)),
          ),
        ],
      ]),
    );
  }
}
