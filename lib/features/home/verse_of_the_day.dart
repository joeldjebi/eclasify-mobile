import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../ui/spinner.dart';
import '../../core/config.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'verse_share_card.dart';

/// Verset biblique, texte intégral : Louis Segond 1910 en français, World English Bible en
/// anglais (domaine public toutes les deux). Le même passage dans les deux langues.
@immutable
class Verse {
  const Verse(this.shortRef, this.reference, this.text, {this.en, this.language = 'fr'});

  /// Référence abrégée, pour la carte de l'accueil (« Ps 23.1 »).
  final String shortRef;

  /// Référence complète (« Psaume 23.1 »).
  final String reference;

  /// Texte complet du verset, sans troncature.
  final String text;

  /// Le même passage en anglais (World English Bible).
  final Verse? en;

  /// Langue du texte (« fr » : Louis Segond 1910, « en » : World English Bible).
  final String language;

  /// Version de la Bible citée (en français).
  static const version = 'Louis Segond 1910';
  static const versionShort = 'LSG';

  /// Version anglaise.
  static const versionEn = 'World English Bible';
  static const versionShortEn = 'WEB';

  /// Nom de la version de ce texte (« Louis Segond 1910 », « World English Bible »).
  String get versionName => language == 'en' ? versionEn : version;

  /// Abréviation de la version de ce texte (« LSG », « WEB »).
  String get versionAbbr => language == 'en' ? versionShortEn : versionShort;

  /// Le passage dans la langue demandée (« en » : World English Bible, sinon Louis Segond).
  Verse inLanguage(String lang) => lang == 'en' && en != null ? en! : this;
}

/// Versets du jour (Louis Segond 1910 et World English Bible, texte complet), choisis selon le
/// jour de l'année. Numérotation des Psaumes : Ps 46.2 (LSG) = Psalm 46:1 (WEB).
const verses = [
  Verse('Ps 23.1', 'Psaume 23.1', 'L’Éternel est mon berger : je ne manquerai de rien.',
      en: Verse('Ps 23:1', 'Psalm 23:1',
          'Yahweh is my shepherd; I shall lack nothing.', language: 'en')),
  Verse('Jn 14.27', 'Jean 14.27',
      'Je vous laisse la paix, je vous donne ma paix. Je ne vous donne pas comme le monde donne. Que votre cœur ne se trouble point, et ne s’alarme point.',
      en: Verse('Jn 14:27', 'John 14:27',
          'Peace I leave with you. My peace I give to you; not as the world gives, I give to you. Don’t let your heart be troubled, neither let it be fearful.', language: 'en')),
  Verse('Ph 4.13', 'Philippiens 4.13', 'Je puis tout par celui qui me fortifie.',
      en: Verse('Phil 4:13', 'Philippians 4:13',
          'I can do all things through Christ who strengthens me.', language: 'en')),
  Verse('Es 40.31', 'Ésaïe 40.31',
      'Mais ceux qui se confient en l’Éternel renouvellent leur force. Ils prennent le vol comme les aigles ; Ils courent, et ne se lassent point, Ils marchent, et ne se fatiguent point.',
      en: Verse('Isa 40:31', 'Isaiah 40:31',
          'But those who wait for Yahweh will renew their strength. They will mount up with wings like eagles. They will run, and not be weary. They will walk, and not faint.', language: 'en')),
  Verse('Jos 1.9', 'Josué 1.9',
      'Ne t’ai-je pas donné cet ordre : Fortifie-toi et prends courage ? Ne t’effraie point et ne t’épouvante point, car l’Éternel, ton Dieu, est avec toi dans tout ce que tu entreprendras.',
      en: Verse('Josh 1:9', 'Joshua 1:9',
          'Haven’t I commanded you? Be strong and courageous. Don’t be afraid. Don’t be dismayed, for Yahweh your God is with you wherever you go.', language: 'en')),
  Verse('Rm 8.28', 'Romains 8.28',
      'Nous savons, du reste, que toutes choses concourent au bien de ceux qui aiment Dieu, de ceux qui sont appelés selon son dessein.',
      en: Verse('Rom 8:28', 'Romans 8:28',
          'We know that all things work together for good for those who love God, for those who are called according to his purpose.', language: 'en')),
  Verse('Ps 46.2', 'Psaume 46.2', 'Dieu est pour nous un refuge et un appui, Un secours qui ne manque jamais dans la détresse.',
      en: Verse('Ps 46:1', 'Psalm 46:1',
          'God is our refuge and strength, a very present help in trouble.', language: 'en')),
  Verse('Mt 11.28', 'Matthieu 11.28', 'Venez à moi, vous tous qui êtes fatigués et chargés, et je vous donnerai du repos.',
      en: Verse('Mt 11:28', 'Matthew 11:28',
          'Come to me, all you who labor and are heavily burdened, and I will give you rest.', language: 'en')),
  Verse('Jn 8.12', 'Jean 8.12',
      'Jésus leur parla de nouveau, et dit : Je suis la lumière du monde ; celui qui me suit ne marchera pas dans les ténèbres, mais il aura la lumière de la vie.',
      en: Verse('Jn 8:12', 'John 8:12',
          'Again, therefore, Jesus spoke to them, saying, “I am the light of the world. He who follows me will not walk in the darkness, but will have the light of life.”', language: 'en')),
  Verse('Pr 3.5-6', 'Proverbes 3.5-6',
      'Confie-toi en l’Éternel de tout ton cœur, Et ne t’appuie pas sur ta sagesse ; Reconnais-le dans toutes tes voies, Et il aplanira tes sentiers.',
      en: Verse('Prov 3:5-6', 'Proverbs 3:5-6',
          'Trust in Yahweh with all your heart, and don’t lean on your own understanding. In all your ways acknowledge him, and he will make your paths straight.', language: 'en')),
  Verse('Ps 119.105', 'Psaume 119.105', 'Ta parole est une lampe à mes pieds, Et une lumière sur mon sentier.',
      en: Verse('Ps 119:105', 'Psalm 119:105',
          'Your word is a lamp to my feet, and a light for my path.', language: 'en')),
  Verse('Lm 3.22-23', 'Lamentations 3.22-23',
      'Les bontés de l’Éternel ne sont pas épuisées, Ses compassions ne sont pas à leur terme ; Elles se renouvellent chaque matin. Oh ! que ta fidélité est grande !',
      en: Verse('Lam 3:22-23', 'Lamentations 3:22-23',
          'It is because of Yahweh’s loving kindnesses that we are not consumed, because his mercies don’t fail. They are new every morning. Great is your faithfulness.', language: 'en')),
  Verse('2 Co 12.9', '2 Corinthiens 12.9',
      'Et il m’a dit : Ma grâce te suffit, car ma puissance s’accomplit dans la faiblesse. Je me glorifierai donc bien plus volontiers de mes faiblesses, afin que la puissance de Christ repose sur moi.',
      en: Verse('2 Cor 12:9', '2 Corinthians 12:9',
          'He has said to me, “My grace is sufficient for you, for my power is made perfect in weakness.” Most gladly therefore I will rather glory in my weaknesses, that the power of Christ may rest on me.', language: 'en')),
  Verse('Hé 11.1', 'Hébreux 11.1',
      'Or la foi est une ferme assurance des choses qu’on espère, une démonstration de celles qu’on ne voit pas.',
      en: Verse('Heb 11:1', 'Hebrews 11:1',
          'Now faith is assurance of things hoped for, proof of things not seen.', language: 'en')),
];

/// Verset du jour : un par jour de l'année, dans l'ordre de [verses].
Verse verseOfTheDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final day = d.difference(DateTime(d.year)).inDays;
  return verses[day % verses.length];
}


/// Texte partagé : « « texte » — Référence (LSG) », puis l'appel à télécharger l'app.
/// [language] : langue du passage et du texte (par défaut, celle de l'app) ; en anglais
/// « “text” — Reference (WEB) ».
String verseShareText(Verse v, {StoreLinks links = storeLinks, String? language}) {
  final lang = language ?? AppLanguage.current;
  final verse = v.inLanguage(lang);
  final l10n = lookupAppLocalizations(Locale(lang));
  return '${l10n.verseShareText(verse.text, verse.reference, verse.versionAbbr)}\n${links.shareLineIn(l10n)}';
}

/// Compose l'image de partage d'un verset (remplaçable dans les tests).
typedef VerseCardRenderer = Future<Uint8List> Function(Verse verse, VerseCardFormat format);

/// Ouvre le verset en entier dans une feuille plein écran (façon iOS : la page d'en dessous
/// recule et s'arrondit) ; glisser vers le bas ou « OK » la ferme.
Future<void> showVerseSheet(BuildContext context, Verse verse) {
  Haptics.light();
  return showCupertinoSheet<void>(
    context: context,
    builder: (_) => VerseSheet(verse: verse),
  );
}

/// Feuille du verset du jour : texte complet en grands caractères, référence, version, aperçu
/// de l'image à partager (Discussion ou Statut WhatsApp), Partager (image + texte) et Copier
/// (texte seul).
class VerseSheet extends StatefulWidget {
  const VerseSheet({super.key, required this.verse, this.renderer = renderVerseCardPng});
  final Verse verse;
  final VerseCardRenderer renderer;

  @override
  State<VerseSheet> createState() => _VerseSheetState();
}

class _VerseSheetState extends State<VerseSheet> {
  var _format = VerseCardFormat.chat;
  final _images = <VerseCardFormat, Future<Uint8List>>{};
  var _sharing = false;

  /// Passage dans la langue de l'interface (Louis Segond en français, World English Bible en anglais).
  Verse get verse => widget.verse.inLanguage(context.l10n.localeName);

  /// Image d'un format, composée une seule fois (un échec sera retenté au prochain appel).
  Future<Uint8List> _image(VerseCardFormat f) {
    final cached = _images[f];
    if (cached != null) return cached;
    final image = widget.renderer(verse, f);
    image.then<void>((_) {}, onError: (Object _) {
      if (identical(_images[f], image)) _images.remove(f);
    });
    return _images[f] = image;
  }

  /// Ancrage de la fenêtre de partage sur iPad : le bouton touché, sinon le bas de l'écran.
  Rect _origin(BuildContext button) {
    final box = button.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    final screen = MediaQuery.sizeOf(context);
    return Rect.fromCenter(center: Offset(screen.width / 2, screen.height - 1), width: 2, height: 2);
  }

  Future<void> _share(BuildContext button) async {
    if (_sharing) return;
    final origin = _origin(button);
    final format = _format;
    final l10n = context.l10n;
    final text = verseShareText(verse, language: verse.language);
    final subject = l10n.verseShareSubject(verse.reference);
    setState(() => _sharing = true);
    try {
      XFile? image;
      try {
        final png = await _image(format);
        final file = await writeVerseCardFile(png, verse, format);
        image = XFile(file.path, mimeType: 'image/png', name: verseCardFileName(verse, format));
      } catch (_) {
        // Repli : le verset part en texte
        if (mounted) {
          showToast(context, l10n.verseImageFailed);
        }
      }
      if (image != null) {
        try {
          await SharePlus.instance.share(
              ShareParams(text: text, subject: subject, files: [image], sharePositionOrigin: origin));
          return;
        } catch (_) {
          if (mounted) {
            showToast(context, l10n.verseImageShareFailed);
          }
        }
      }
      await SharePlus.instance.share(ShareParams(text: text, subject: subject, sharePositionOrigin: origin));
    } catch (_) {
      if (mounted) showToast(context, l10n.verseShareFailed);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copy(BuildContext context) async {
    Haptics.light();
    final copied = context.l10n.verseCopied;
    await Clipboard.setData(ClipboardData(text: verseShareText(verse, language: verse.language)));
    if (context.mounted) showToast(context, copied, kind: BannerKind.success);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: c.sheetBackground,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Poignée, titre et « OK »
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: Row(children: [
              const SizedBox(width: 72),
              Expanded(
                child: Text(l10n.verseTitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.headline, semanticsLabel: l10n.verseTitle),
              ),
              SizedBox(
                width: 72,
                child: CupertinoButton(
                  key: const ValueKey('verse-close'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonOk, style: AppText.headline.tint(c.accentText)),
                ),
              ),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(CupertinoIcons.book, size: 18, color: c.accentText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(verse.reference,
                        key: const ValueKey('verse-reference'),
                        style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.accentText)),
                  ),
                ]),
                const SizedBox(height: 16),
                // Texte intégral, en grand, jamais tronqué
                Text(
                  l10n.verseQuoted(verse.text),
                  key: const ValueKey('verse-text'),
                  style: AppText.title2.copyWith(fontWeight: FontWeight.w600, height: 1.4, letterSpacing: -0.2, color: c.label),
                ),
                const SizedBox(height: 16),
                Text('${verse.reference} · ${verse.versionName}', style: AppText.footnote.tint(c.secondaryLabel)),
                const SizedBox(height: AppSpace.xl),
                // Image à partager : format et aperçu
                Text(l10n.verseImageToShare, style: AppText.footnote.copyWith(fontWeight: FontWeight.w600).tint(c.secondaryLabel)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: Segmented<VerseCardFormat>(
                    key: const ValueKey('verse-format'),
                    value: _format,
                    segments: {for (final f in VerseCardFormat.values) f: f.label},
                    onChanged: (f) => setState(() => _format = f),
                  ),
                ),
                const SizedBox(height: 14),
                _Preview(format: _format, image: _image(_format)),
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 16),
            child: Row(children: [
              Expanded(
                child: Builder(
                  builder: (button) => PrimaryButton(
                    key: const ValueKey('verse-share'),
                    label: l10n.commonShare,
                    icon: CupertinoIcons.share,
                    height: 50,
                    loading: _sharing,
                    onPressed: () => _share(button),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  key: const ValueKey('verse-copy'),
                  label: l10n.commonCopy,
                  icon: CupertinoIcons.doc_on_doc,
                  height: 50,
                  onPressed: () => _copy(context),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Aperçu de l'image à partager, aux proportions du format (hauteur limitée pour le 9:16).
class _Preview extends StatelessWidget {
  const _Preview({required this.format, required this.image});
  final VerseCardFormat format;
  final Future<Uint8List> image;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, constraints) {
      final height = math.min(constraints.maxWidth / format.aspectRatio, 440.0);
      final width = height * format.aspectRatio;
      return Center(
        child: Semantics(
          label: context.l10n.versePreviewSemantics(format.label),
          image: true,
          excludeSemantics: true,
          child: Container(
            key: const ValueKey('verse-preview'),
            width: width,
            height: height,
            clipBehavior: Clip.antiAlias,
            decoration: ShapeDecoration(
              color: AppPalette.light.background,
              shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator)),
            ),
            child: FutureBuilder<Uint8List>(
              future: image,
              builder: (context, snap) {
                if (snap.hasData) {
                  return Image.memory(snap.data!,
                      key: ValueKey('verse-preview-${format.name}'),
                      width: width,
                      height: height,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true);
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(context.l10n.versePreviewUnavailable,
                          textAlign: TextAlign.center, style: AppText.footnote.tint(AppPalette.light.secondaryLabel)),
                    ),
                  );
                }
                return Center(child: AppSpinner(color: AppPalette.light.secondaryLabel));
              },
            ),
          ),
        ),
      );
    });
  }
}
