import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../../core/config.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import 'verse_of_the_day.dart';

/// Format de l'image de partage du verset du jour.
enum VerseCardFormat {
  /// Carré, pour une discussion (WhatsApp, Messenger, SMS…).
  chat(1080, 1080),

  /// Vertical 9:16, pour un statut WhatsApp ou une story.
  status(1080, 1920);

  const VerseCardFormat(this.width, this.height);

  /// Nom affiché dans la feuille (langue de l'app).
  String get label => labelIn(AppLanguage.l10n);

  /// Nom du format dans une langue donnée.
  String labelIn(AppLocalizations l10n) => switch (this) {
        chat => l10n.verseFormatChat,
        status => l10n.verseFormatStatus,
      };

  /// Dimensions de l'image, en pixels.
  final int width;
  final int height;

  Size get size => Size(width.toDouble(), height.toDouble());
  double get aspectRatio => width / height;
}

/// Mesures d'un format : marges, tailles de texte, zones sûres des statuts (la barre de
/// progression en haut, la zone de réponse en bas).
class _Metrics {
  const _Metrics({
    required this.pad,
    required this.top,
    required this.bottom,
    required this.logoWidth,
    required this.logoGap,
    required this.labelSize,
    required this.labelGap,
    required this.verseMax,
    required this.verseMin,
    required this.referenceSize,
    required this.referenceGap,
    required this.bandGap,
    required this.bandPad,
    required this.bandRadius,
    required this.iconSize,
    required this.taglineSize,
    required this.lineSize,
  });

  final double pad, top, bottom, logoWidth, logoGap, labelSize, labelGap;
  final double verseMax, verseMin, referenceSize, referenceGap;
  final double bandGap, bandPad, bandRadius, iconSize, taglineSize, lineSize;

  static const chat = _Metrics(
    pad: 76, top: 76, bottom: 60, logoWidth: 214, logoGap: 48, labelSize: 23, labelGap: 36,
    verseMax: 74, verseMin: 26, referenceSize: 27, referenceGap: 30,
    bandGap: 48, bandPad: 28, bandRadius: 40, iconSize: 112, taglineSize: 32, lineSize: 23,
  );

  static const status = _Metrics(
    pad: 84, top: 220, bottom: 210, logoWidth: 284, logoGap: 72, labelSize: 29, labelGap: 48,
    verseMax: 96, verseMin: 30, referenceSize: 33, referenceGap: 40,
    bandGap: 72, bandPad: 32, bandRadius: 46, iconSize: 128, taglineSize: 37, lineSize: 27,
  );

  static _Metrics of(VerseCardFormat f) => f == VerseCardFormat.chat ? chat : status;
}

/// Couleurs de l'image : celles du mode clair de l'app (« Blanc épuré »), quel que soit le
/// mode du téléphone. Contraste AA : encre, gris et bleus sur blanc, blanc sur bleu d'action.
const _p = AppPalette.light;

/// Bas du dégradé de fond : blanc à peine bleuté (≈ #F5F8FF).
final _paleBlue = Color.lerp(_p.background, _p.accentSoft, 0.62)!;

/// Plus petite taille du verset avant de déclarer l'image impossible à composer.
const _verseFloor = 14.0;

/// Proportions des images du logo (assets/brand, charte brand/nouveau-logo).
const _horizontalLogoRatio = 579 / 192;
const _symbolRatio = 482 / 512;

/// Mise en page calculée d'une image de verset (exposée pour les tests : rien ne déborde).
class VerseCardLayout {
  VerseCardLayout._({
    required this.format,
    required this.logo,
    required this.label,
    required this.verse,
    required this.reference,
    required this.band,
    required this.icon,
    required this.tagline,
    required this.line,
    required this.verseFontSize,
    required this.fits,
    required List<TextPainter> painters,
    required this.verseLineCount,
  }) : _painters = painters;

  final VerseCardFormat format;

  /// Zones de l'image, en pixels.
  final Rect logo, label, verse, reference, band, icon, tagline, line;

  /// Taille retenue pour le texte du verset.
  final double verseFontSize;

  /// Nombre de lignes du verset.
  final int verseLineCount;

  /// Le verset tient en entier entre l'en-tête et le bandeau.
  final bool fits;

  // label, verset, référence, accroche, ligne du bandeau
  final List<TextPainter> _painters;

  /// Toutes les zones de contenu, de haut en bas.
  List<Rect> get blocks => [logo, label, verse, reference, band];

  void dispose() {
    for (final p in _painters) {
      p.dispose();
    }
  }
}

TextPainter _painter(InlineSpan span, double maxWidth, {TextAlign align = TextAlign.center}) =>
    TextPainter(text: span, textAlign: align, textDirection: TextDirection.ltr)..layout(maxWidth: maxWidth);

/// Calcule la mise en page : le verset prend la plus grande taille (entre un maximum et un
/// minimum propres au format) qui le laisse tenir en entier entre l'en-tête et le bandeau.
/// Textes de l'image (« VERSET DU JOUR », bandeau) dans la langue du passage ([Verse.language]).
VerseCardLayout layoutVerseCard(Verse verse, VerseCardFormat format,
    {StoreLinks links = storeLinks, String? fontFamily}) {
  final m = _Metrics.of(format);
  final l10n = lookupAppLocalizations(Locale(verse.language));
  final w = format.width.toDouble(), h = format.height.toDouble();
  final contentWidth = w - 2 * m.pad;
  TextStyle style(double size, FontWeight weight, Color color, {double height = 1.25, double spacing = 0}) =>
      TextStyle(fontFamily: fontFamily, fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

  // En-tête : logo horizontal, puis « VERSET DU JOUR » entre deux filets
  final logoHeight = m.logoWidth / _horizontalLogoRatio;
  final logo = Rect.fromLTWH((w - m.logoWidth) / 2, m.top, m.logoWidth, logoHeight);
  final label = _painter(
      TextSpan(text: l10n.verseTitleUpper, style: style(m.labelSize, FontWeight.w600, _p.accent, spacing: m.labelSize * 0.22)),
      contentWidth);
  final labelRect = Rect.fromLTWH((w - label.width) / 2, logo.bottom + m.logoGap, label.width, label.height);

  // Bandeau d'appel à l'action, collé en bas
  final bandWidth = w - 2 * (m.pad - 12);
  final textWidth = bandWidth - 2 * m.bandPad - m.iconSize - m.bandPad * 0.85;
  final tagline = _painter(
      TextSpan(text: StoreLinks.taglineIn(l10n), style: style(m.taglineSize, FontWeight.w700, _p.onAccent, height: 1.18, spacing: -0.3)),
      textWidth,
      align: TextAlign.left);
  // Lignes du bandeau, l'adresse en gras (« Bientôt sur l'App Store… », « En attendant : … »)
  final lineStyle = style(m.lineSize, FontWeight.w500, _p.onAccent, height: 1.3);
  final lines = links.imageLinesIn(l10n).join('\n');
  final urlAt = lines.lastIndexOf(links.imageUrl);
  final line = _painter(
      TextSpan(style: lineStyle, children: [
        TextSpan(text: lines.substring(0, urlAt)),
        TextSpan(text: links.imageUrl, style: lineStyle.copyWith(fontWeight: FontWeight.w700, color: _p.onAccent)),
        TextSpan(text: lines.substring(urlAt + links.imageUrl.length)),
      ]),
      textWidth,
      align: TextAlign.left);
  final lineGap = m.lineSize * 0.45;
  final bandTextHeight = tagline.height + lineGap + line.height;
  final bandHeight = math.max(m.iconSize, bandTextHeight) + 2 * m.bandPad;
  final band = Rect.fromLTWH((w - bandWidth) / 2, h - m.bottom - bandHeight, bandWidth, bandHeight);
  final icon = Rect.fromLTWH(band.left + m.bandPad, band.center.dy - m.iconSize / 2, m.iconSize, m.iconSize);
  final textLeft = icon.right + m.bandPad * 0.85;
  final textTop = band.center.dy - bandTextHeight / 2;
  final taglineRect = Rect.fromLTWH(textLeft, textTop, tagline.width, tagline.height);
  final lineRect = Rect.fromLTWH(textLeft, taglineRect.bottom + lineGap, line.width, line.height);

  // Référence : « Lamentations 3.22-23 · Louis Segond 1910 »
  final reference = _painter(
      TextSpan(children: [
        TextSpan(text: verse.reference, style: style(m.referenceSize, FontWeight.w600, _p.accentText)),
        TextSpan(text: ' · ${verse.versionName}', style: style(m.referenceSize, FontWeight.w400, _p.secondaryLabel)),
      ]),
      contentWidth);

  // Verset : la plus grande taille qui tient
  final areaTop = labelRect.bottom + m.labelGap;
  final areaBottom = band.top - m.bandGap;
  final maxVerseHeight = areaBottom - areaTop - m.referenceGap - reference.height;
  TextPainter verseAt(double size) {
    final quote = style(size, FontWeight.w500, _p.accent, height: 1.32, spacing: -0.01 * size);
    return _painter(
        TextSpan(children: [
          TextSpan(text: l10n.verseQuoteOpen, style: quote),
          TextSpan(text: verse.text, style: quote.copyWith(color: _p.label)),
          TextSpan(text: l10n.verseQuoteClose, style: quote),
        ]),
        contentWidth);
  }

  var size = m.verseMax;
  var versePainter = verseAt(size);
  while (versePainter.height > maxVerseHeight && size > _verseFloor) {
    versePainter.dispose();
    size = size > m.verseMin ? size - 1 : size - 0.5;
    versePainter = verseAt(size);
  }
  final fits = versePainter.height <= maxVerseHeight;

  // Verset et référence centrés dans l'espace libre
  final blockHeight = versePainter.height + m.referenceGap + reference.height;
  final blockTop = areaTop + math.max(0.0, (areaBottom - areaTop - blockHeight) / 2);
  final verseRect = Rect.fromLTWH((w - versePainter.width) / 2, blockTop, versePainter.width, versePainter.height);
  final referenceRect =
      Rect.fromLTWH((w - reference.width) / 2, verseRect.bottom + m.referenceGap, reference.width, reference.height);

  return VerseCardLayout._(
    format: format,
    logo: logo,
    label: labelRect,
    verse: verseRect,
    reference: referenceRect,
    band: band,
    icon: icon,
    tagline: taglineRect,
    line: lineRect,
    verseFontSize: size,
    fits: fits,
    verseLineCount: versePainter.computeLineMetrics().length,
    painters: [label, versePainter, reference, tagline, line],
  );
}

/// Images de la charte (PNG des assets), décodées une fois.
Future<ui.Image>? _horizontalLogo;
Future<ui.Image>? _symbol;

Future<ui.Image> _loadImage(String asset) async {
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

void _drawImage(Canvas canvas, ui.Image image, Rect rect) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    rect,
    Paint()..filterQuality = FilterQuality.high);

/// Dessine l'image du verset dans [canvas] (mêmes couleurs quel que soit le mode du téléphone).
void paintVerseCard(Canvas canvas, VerseCardLayout l, {required ui.Image logo, required ui.Image symbol}) {
  final size = l.format.size;
  final w = size.width, h = size.height;
  final full = Offset.zero & size;

  // Fond : blanc, à peine bleuté vers le bas (« Blanc épuré »)
  canvas.drawRect(
      full, Paint()..shader = ui.Gradient.linear(Offset(w * 0.2, 0), Offset(w * 0.8, h), [_p.background, _paleBlue]));

  // Halo bleu très pâle derrière le logo, puis ondes concentriques discrètes
  // (« la Parole qui résonne »)
  final origin = l.logo.center;
  canvas.drawCircle(
      origin,
      w * 0.75,
      Paint()
        ..shader = ui.Gradient.radial(
            origin, w * 0.75, [_p.accent.withValues(alpha: 0.07), _p.accent.withValues(alpha: 0)]));
  final ringStep = w * 0.105;
  for (var i = 1; i <= 14; i++) {
    final alpha = 0.075 * (1 - i / 15);
    canvas.drawCircle(
        origin,
        l.logo.width * 0.42 + i * ringStep,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w / 540
          ..color = _p.accent.withValues(alpha: alpha));
  }

  // En-tête
  _drawImage(canvas, logo, l.logo);
  final rule = Paint()
    ..color = _p.accent.withValues(alpha: 0.5)
    ..strokeWidth = w / 540;
  final ruleLength = l.label.height * 1.6;
  final ruleGap = l.label.height * 0.6;
  final ruleY = l.label.center.dy;
  canvas.drawLine(Offset(l.label.left - ruleGap - ruleLength, ruleY), Offset(l.label.left - ruleGap, ruleY), rule);
  canvas.drawLine(Offset(l.label.right + ruleGap, ruleY), Offset(l.label.right + ruleGap + ruleLength, ruleY), rule);
  final p = l._painters;
  p[0].paint(canvas, l.label.topLeft);

  // Verset et référence
  p[1].paint(canvas, l.verse.topLeft);
  p[2].paint(canvas, l.reference.topLeft);

  // Bandeau publicitaire : bleu d'action plein, icône de l'app sur pastille blanche,
  // accroche et lien en blanc
  final bandRadius = Radius.circular(l.band.height * 0.22);
  canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(l.band, bandRadius),
      Paint()..shader = ui.Gradient.linear(l.band.topLeft, l.band.bottomRight, [_p.accent, _p.accentText]));
  canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(l.icon, Radius.circular(l.icon.width * 0.225)), Paint()..color = _p.background);
  final symbolWidth = l.icon.width * 0.66;
  final symbolHeight = symbolWidth / _symbolRatio;
  _drawImage(canvas, symbol,
      Rect.fromCenter(center: l.icon.center, width: symbolWidth, height: symbolHeight));
  p[3].paint(canvas, l.tagline.topLeft);
  p[4].paint(canvas, l.line.topLeft);
}

/// Image (PNG) du verset du jour aux couleurs d'Eclesify, composée hors écran (sans réseau ni
/// capture d'écran), à la taille exacte du format.
Future<Uint8List> renderVerseCardPng(Verse verse, VerseCardFormat format,
    {StoreLinks links = storeLinks, String? fontFamily}) async {
  final logo = await (_horizontalLogo ??= _loadImage('assets/brand/eclesify-horizontal-clair.png'));
  final symbol = await (_symbol ??= _loadImage('assets/brand/eclesify-symbole.png'));
  final layout = layoutVerseCard(verse, format, links: links, fontFamily: fontFamily);
  final recorder = ui.PictureRecorder();
  try {
    paintVerseCard(Canvas(recorder), layout, logo: logo, symbol: symbol);
  } finally {
    layout.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(format.width, format.height);
  picture.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('Image du verset : encodage PNG impossible');
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Nom du fichier partagé (« eclesify-verset-lm-3-22-23-discussion.png », en anglais
/// « eclesify-verse-lam-3-22-23-chat.png »).
String verseCardFileName(Verse verse, VerseCardFormat format) {
  String slug(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final en = verse.language == 'en';
  final kind = format == VerseCardFormat.chat ? (en ? 'chat' : 'discussion') : (en ? 'status' : 'statut');
  return 'eclesify-${en ? 'verse' : 'verset'}-${slug(verse.shortRef)}-$kind.png';
}

/// Écrit l'image dans le dossier temporaire de l'app et renvoie le fichier.
Future<File> writeVerseCardFile(Uint8List png, Verse verse, VerseCardFormat format) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${verseCardFileName(verse, format)}');
  return file.writeAsBytes(png, flush: true);
}
