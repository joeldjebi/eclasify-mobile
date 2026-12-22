import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Icons, Theme, ThemeExtension;

/// Couleurs sémantiques de l'app, résolues selon le mode clair ou sombre (comme les couleurs
/// système d'iOS : systemBackground, label, separator…). Aucune couleur ne doit être écrite en
/// dur dans un écran : on passe toujours par `context.colors` (ou [AppColors] pour les teintes
/// fixes posées sur une image).
///
/// Direction « A — Blanc épuré » : blanc pur, gris froids, un bleu franc pour les actions ; ce
/// sont les pochettes qui apportent la couleur (esprit YouTube / Apple). L'or n'est plus une
/// couleur d'interface (il reste seulement dans l'icône de l'app).
/// Clair : fond blanc, surfaces #F2F4F7, filets #E4E7EC, texte #0E1116, action #2563EB.
/// Sombre : fond #0F1115, surfaces #1B1F26, filets #2A2F38, texte #F3F5F8, action #8AB4FF.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.secondaryBackground,
    required this.tertiaryBackground,
    required this.sheetBackground,
    required this.label,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.separator,
    required this.opaqueSeparator,
    required this.fill,
    required this.track,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.accentSoft,
    required this.selectedFill,
    required this.onSelectedFill,
    required this.segmentThumb,
    required this.inverseBackground,
    required this.danger,
    required this.chrome,
    required this.shadow,
  });

  final Brightness brightness;

  /// Fond des écrans (blanc pur / presque noir froid).
  final Color background;

  /// Surface posée sur [background] : cartes, groupes de cellules, verset du jour, puces.
  final Color secondaryBackground;

  /// Élément posé sur une surface ou dans une feuille (champ, puce non sélectionnée d'une feuille).
  final Color tertiaryBackground;

  /// Fond des feuilles et fenêtres modales (blanc en clair, surface en sombre).
  final Color sheetBackground;

  /// Texte principal.
  final Color label;

  /// Texte secondaire (métadonnées, sous-titres).
  final Color secondaryLabel;

  /// Texte tertiaire (indications, compteurs discrets, icônes inactives).
  final Color tertiaryLabel;

  /// Filet fin (hairline) entre les lignes d'une liste.
  final Color separator;

  /// Filet opaque (bordures de contrôles, poignées de feuilles).
  final Color opaqueSeparator;

  /// Remplissage des contrôles (boutons secondaires, champ de recherche, boutons ronds).
  final Color fill;

  /// Piste d'une barre de progression ou d'un curseur.
  final Color track;

  /// Bleu d'action, pour les surfaces pleines (bouton principal, Semer, barre de progression).
  final Color accent;

  /// Bleu lisible pour le texte et les icônes (liens, « Tout voir », coche « vérifié »).
  final Color accentText;

  /// Texte et icônes posés sur [accent].
  final Color onAccent;

  /// Bleu très léger (fond d'icône, pastille, sélection de texte).
  final Color accentSoft;

  /// Puce sélectionnée : noir en clair, blanc en sombre (comme YouTube).
  final Color selectedFill;

  /// Texte posé sur [selectedFill].
  final Color onSelectedFill;

  /// Curseur du contrôle segmenté.
  final Color segmentThumb;

  /// Fond inversé (messages éphémères « snackbar »).
  final Color inverseBackground;

  final Color danger;

  /// Fond translucide des barres (onglets, navigation, mini-lecteur), sous un flou.
  final Color chrome;

  final Color shadow;

  bool get isDark => brightness == Brightness.dark;

  // Valeurs de la maquette (direction A — Blanc épuré)
  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    secondaryBackground: Color(0xFFF2F4F7),
    tertiaryBackground: Color(0xFFE4E7EC),
    sheetBackground: Color(0xFFFFFFFF),
    label: Color(0xFF0E1116),
    secondaryLabel: Color(0xFF596170),
    tertiaryLabel: Color(0xFF667085),
    separator: Color(0xFFE4E7EC),
    opaqueSeparator: Color(0xFFD0D5DD),
    fill: Color(0xFFF2F4F7),
    track: Color(0xFFD0D5DD),
    accent: Color(0xFF2563EB),
    accentText: Color(0xFF1D4ED8),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFEEF3FF),
    selectedFill: Color(0xFF0E1116),
    onSelectedFill: Color(0xFFFFFFFF),
    segmentThumb: Color(0xFFFFFFFF),
    inverseBackground: Color(0xFF1B1F26),
    danger: Color(0xFFB42318),
    chrome: Color(0xD9FFFFFF),
    shadow: Color(0x1A101828),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0F1115),
    secondaryBackground: Color(0xFF1B1F26),
    tertiaryBackground: Color(0xFF272C35),
    sheetBackground: Color(0xFF1B1F26),
    label: Color(0xFFF3F5F8),
    secondaryLabel: Color(0xFFA6ADBA),
    tertiaryLabel: Color(0xFF8A93A3),
    separator: Color(0xFF383E4A),
    opaqueSeparator: Color(0xFF5F6675),
    fill: Color(0xFF272C35),
    track: Color(0xFF6B7280),
    accent: Color(0xFF8AB4FF),
    accentText: Color(0xFF8AB4FF),
    onAccent: Color(0xFF0F1115),
    accentSoft: Color(0xFF1B2540),
    selectedFill: Color(0xFFF3F5F8),
    onSelectedFill: Color(0xFF0F1115),
    segmentThumb: Color(0xFF3A404B),
    inverseBackground: Color(0xFF2A2F38),
    danger: Color(0xFFF97066),
    chrome: Color(0xD90F1115),
    shadow: Color(0x66000000),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: l(background, other.background),
      secondaryBackground: l(secondaryBackground, other.secondaryBackground),
      tertiaryBackground: l(tertiaryBackground, other.tertiaryBackground),
      sheetBackground: l(sheetBackground, other.sheetBackground),
      label: l(label, other.label),
      secondaryLabel: l(secondaryLabel, other.secondaryLabel),
      tertiaryLabel: l(tertiaryLabel, other.tertiaryLabel),
      separator: l(separator, other.separator),
      opaqueSeparator: l(opaqueSeparator, other.opaqueSeparator),
      fill: l(fill, other.fill),
      track: l(track, other.track),
      accent: l(accent, other.accent),
      accentText: l(accentText, other.accentText),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      selectedFill: l(selectedFill, other.selectedFill),
      onSelectedFill: l(onSelectedFill, other.onSelectedFill),
      segmentThumb: l(segmentThumb, other.segmentThumb),
      inverseBackground: l(inverseBackground, other.inverseBackground),
      danger: l(danger, other.danger),
      chrome: l(chrome, other.chrome),
      shadow: l(shadow, other.shadow),
    );
  }
}

/// Accès aux couleurs sémantiques : `context.colors.label`, `context.colors.accentText`…
extension AppColorsContext on BuildContext {
  AppPalette get colors {
    final fromTheme = Theme.of(this).extension<AppPalette>();
    if (fromTheme != null) return fromTheme;
    return CupertinoTheme.brightnessOf(this) == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }
}

/// Couleurs fixes, indépendantes du mode : teintes posées sur une image, couvertures générées,
/// pastilles d'icônes des réglages.
abstract final class AppColors {
  /// Texte et icônes posés sur une image (badges de durée, pastilles vidéo).
  static const onMedia = Color(0xFFFFFFFF);

  /// Texte secondaire posé sur une image ou sur le fond noir des lecteurs vidéo.
  static const onMediaSecondary = Color(0xFFCFD4DC);

  /// Voile sombre sous un badge posé sur une image.
  static const mediaScrim = Color(0x99000000);

  /// Voile derrière une feuille modale (commentaires, choix).
  static const barrier = Color(0x73000000);

  /// Voile plus dense (feuilles qui demandent toute l'attention).
  static const barrierStrong = Color(0x99000000);

  /// Voile léger (bouton rond posé sur une vidéo).
  static const mediaScrimLight = Color(0x66000000);

  /// Fond des lecteurs vidéo (noir pur, comme YouTube).
  static const videoBackground = Color(0xFF000000);

  /// Bleu d'action posé sur une vidéo (barre de lecture, vitesse, verrou) : le bleu du mode sombre.
  static const mediaAccent = Color(0xFF8AB4FF);

  /// Voile en dégradé sous les commandes d'une vidéo (haut → bas).
  static const mediaGradient = [Color(0x99000000), Color(0x4D000000), Color(0x4D000000), Color(0xB3000000)];

  /// Ombre portée d'une icône blanche posée sur une vidéo.
  static const mediaIconShadow = Color(0x80000000);

  /// Vague de la double-touche (avancer / reculer).
  static const mediaRipple = Color(0x26FFFFFF);

  /// Piste et tampon de la barre de lecture vidéo (blanc translucide).
  static const mediaTrack = Color(0x40FFFFFF);
  static const mediaBuffer = Color(0x73FFFFFF);

  /// Piste discrète (fine barre au bas d'une vidéo, commandes masquées).
  static const mediaTrackFaint = Color(0x33FFFFFF);

  /// Rouge « LIVE » des directs (badge et anneau), texte blanc ; identique en clair et en sombre.
  static const live = Color(0xFFE5262B);

  /// Marques des opérateurs Mobile Money (couleurs officielles, uniquement pour leur pastille).
  static const orangeMoney = Color(0xFFFF7900);
  static const mtnMomo = Color(0xFFFFCC00);
  static const moovMoney = Color(0xFF0066B3);
  static const wave = Color(0xFF1DC8F2);
  static const otherOperator = Color(0xFF8E8E93);

  // Pastilles d'icônes (réglages, thèmes) : teintes franches et froides, texte blanc lisible.
  static const blue = Color(0xFF2563EB);
  static const indigo = Color(0xFF444CE7);
  static const violet = Color(0xFF7A5AF8);
  static const teal = Color(0xFF0E9384);
  static const green = Color(0xFF079455);
  static const sky = Color(0xFF0086C9);
  static const pink = Color(0xFFDD2590);
  static const slate = Color(0xFF475467);

  /// Teintes des couvertures générées : dégradé discret (haut → bas), choisi par identifiant.
  static const covers = [
    Color(0xFF2563EB), // bleu
    Color(0xFF0E9384), // sarcelle
    Color(0xFF7A5AF8), // violet
    Color(0xFF444CE7), // indigo
    Color(0xFF0086C9), // ciel
    Color(0xFF475467), // ardoise
    Color(0xFF079455), // vert
    Color(0xFFDD2590), // rose
  ];
  static const coverEnds = [
    Color(0xFF1E3A8A),
    Color(0xFF125D56),
    Color(0xFF4A1FB8),
    Color(0xFF2D3282),
    Color(0xFF065986),
    Color(0xFF1D2939),
    Color(0xFF074D31),
    Color(0xFF9E165F),
  ];

  /// Teintes des pastilles de thèmes (Explorer).
  static const themeTints = [blue, teal, violet, indigo, sky, slate, green, pink];

  static int _coverIndex(String id) => id.codeUnits.fold<int>(0, (a, b) => a + b) % covers.length;

  /// Couleur principale (haut du dégradé) d'une couverture générée.
  static Color coverFor(String id) => covers[_coverIndex(id)];

  /// Couleur du bas du dégradé d'une couverture générée.
  static Color coverEndFor(String id) => coverEnds[_coverIndex(id)];

  /// Dégradé discret d'une couverture générée (diagonale, du clair vers le foncé).
  static LinearGradient coverGradientFor(String id) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [coverFor(id), coverEndFor(id)],
      );
}

/// Rayons des coins continus (superellipse, comme les icônes et cartes iOS).
/// Ombres : légères en clair, absentes en sombre quand elles ne se voient pas (une ombre noire sur
/// fond presque noir ne fait qu'une dalle sombre autour de l'objet).
abstract final class AppShadow {
  /// Objet posé (pochette de série ou du lecteur) : ombre courte ; aucune en sombre.
  static List<BoxShadow> soft(AppPalette c) =>
      c.isDark ? const [] : [BoxShadow(color: c.shadow, blurRadius: 10, offset: const Offset(0, 3))];

  /// Élément flottant (bannière, mini-lecteur) : ombre plus large, atténuée en sombre.
  static List<BoxShadow> raised(AppPalette c) => [
        BoxShadow(
            color: c.isDark ? c.shadow.withValues(alpha: 0.28) : c.shadow,
            blurRadius: 16,
            offset: const Offset(0, 5)),
      ];
}

/// Échelle des espacements (pt) : marges, écarts entre blocs et sections. Toute nouvelle valeur
/// passe par ici ; 16 = marge de page, 24 = écart entre deux sections.
abstract final class AppSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Échelle des tailles d'icônes (pt). Les grandes icônes décoratives (états vides, reçus) gardent
/// leur taille propre.
abstract final class AppIconSize {
  static const double xs = 12;
  static const double sm = 14;
  static const double md = 16;
  static const double lg = 18;
  static const double xl = 20;
  static const double xxl = 22;
  static const double large = 24;

  /// Chevron retour et icônes de barre de navigation.
  static const double nav = 26;
}

abstract final class AppRadius {
  static const xs = 6.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 22.0;

  /// Carte ou groupe de formulaire (valeur historique entre [md] et [lg], à unifier : voir docs/audit-design.md).
  static const card = 14.0;

  /// Haut d'une feuille modale.
  static const sheet = 20.0;

  /// Pastille ou puce : rayon assez grand pour être toujours une capsule.
  static const pill = 999.0;

  /// Forme « coin continu » d'iOS pour un rayon donné.
  static RoundedSuperellipseBorder shape(double r, {BorderSide side = BorderSide.none}) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);
}

/// Échelle typographique dans l'esprit des styles de texte iOS (Large Title… Caption 2).
///
/// Police système uniquement : SF Pro sur iPhone, Roboto sur Android (aucune police embarquée).
/// Tailles, interlignage et espacement des lettres suivent les styles « Dynamic Type » d'Apple,
/// resserrés d'un cran pour l'app (grand titre à 28 au lieu de 34) ; le texte des grandes tailles
/// est légèrement serré (tracking négatif, comme SF Pro Display).
///
/// Les styles n'ont pas de couleur : le texte prend la couleur « label » du thème (clair ou
/// sombre). Une autre couleur se pose avec `.tint(context.colors.secondaryLabel)`, les chiffres
/// à chasse fixe avec `.tabular` (durées, compteurs, montants).
abstract final class AppText {
  static const _even = TextLeadingDistribution.even;

  /// Large Title : titre de page (34/41 sur iOS ; 28 ici pour laisser respirer).
  static const largeTitle =
      TextStyle(fontSize: 28, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: -0.6, leadingDistribution: _even);

  /// Title 1 : grand titre d'écran secondaire (montant, reçu, nom d'une chaîne).
  static const title1 =
      TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -0.5, leadingDistribution: _even);

  /// Title 2 : titre de feuille, titre d'un message dans le lecteur.
  static const title2 =
      TextStyle(fontSize: 22, height: 1.24, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even);

  /// Title 3 : titre de section.
  static const title3 =
      TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -0.35, leadingDistribution: _even);

  /// Headline : intitulé court mis en avant, boutons pleins.
  static const headline =
      TextStyle(fontSize: 17, height: 1.29, fontWeight: FontWeight.w600, letterSpacing: -0.4, leadingDistribution: _even);

  /// Body : texte courant d'un paragraphe.
  static const body =
      TextStyle(fontSize: 17, height: 1.29, fontWeight: FontWeight.w400, letterSpacing: -0.4, leadingDistribution: _even);

  /// Callout : texte d'appoint d'un bloc, boutons secondaires.
  static const callout =
      TextStyle(fontSize: 16, height: 1.31, fontWeight: FontWeight.w400, letterSpacing: -0.3, leadingDistribution: _even);

  /// Subheadline : texte des listes et des descriptions (taille courante de l'app).
  static const subheadline =
      TextStyle(fontSize: 15, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: -0.2, leadingDistribution: _even);

  /// Footnote : sous-titres, métadonnées.
  static const footnote =
      TextStyle(fontSize: 13, height: 1.38, fontWeight: FontWeight.w400, letterSpacing: -0.08, leadingDistribution: _even);

  /// Caption 1 : légendes, durées.
  static const caption1 =
      TextStyle(fontSize: 12, height: 1.33, fontWeight: FontWeight.w400, letterSpacing: 0, leadingDistribution: _even);

  /// Caption 2 : plus petit texte (onglets, surtitres).
  static const caption2 =
      TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w400, letterSpacing: 0.06, leadingDistribution: _even);

  // Variantes « Emphasized » (graisse moyenne ou semi-grasse)
  static final bodyEmphasized = body.copyWith(fontWeight: FontWeight.w500);
  static final calloutEmphasized = callout.copyWith(fontWeight: FontWeight.w500);

  /// Titre d'un élément de liste.
  static final subheadlineEmphasized = subheadline.copyWith(fontWeight: FontWeight.w500);
  static final footnoteEmphasized = footnote.copyWith(fontWeight: FontWeight.w500);
  static final caption1Emphasized = caption1.copyWith(fontWeight: FontWeight.w500);
  static final caption2Emphasized = caption2.copyWith(fontWeight: FontWeight.w500);

  /// Titre imprimé sur une pochette générée : police système, grasse et serrée (style moderne).
  static const coverTitle = TextStyle(fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.3);

  /// Chiffre de classement (« 1 », « 2 », « 3 ») : grand, gras, serré.
  static const rank =
      TextStyle(fontSize: 34, height: 1.0, fontWeight: FontWeight.w800, letterSpacing: -1.2, leadingDistribution: _even);
}

/// Raccourcis de couleur et de chiffres pour les styles de [AppText].
extension AppTextStyleX on TextStyle {
  /// Même style, autre couleur : `AppText.footnote.tint(c.secondaryLabel)`.
  TextStyle tint(Color color) => copyWith(color: color);

  /// Chiffres à chasse fixe : les durées et montants ne « dansent » pas pendant la lecture.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Taille du texte choisie dans les réglages du téléphone : respectée, mais bornée pour que
/// les mises en page (lecteur, mini-lecteur, onglets) restent lisibles.
abstract final class AppTextScale {
  static const min = 0.85;
  static const max = 1.6;
}

/// Initiales d'un nom : « Ministère de la Grâce » → « MG ».
String initialsOf(String name) {
  const skip = {'de', 'la', 'le', 'les', 'du', 'des', 'd’', "d'"};
  final words =
      name.split(RegExp(r"\s+")).where((w) => w.isNotEmpty && !skip.contains(w.toLowerCase())).toList();
  if (words.isEmpty) return '?';
  final letters = words.take(2).map((w) => w.characters.first.toUpperCase());
  return letters.join();
}

/// « Faire un don » : une main qui offre un cœur (distincte du cœur « J'aime »).
const IconData donateIcon = Icons.volunteer_activism_outlined;
