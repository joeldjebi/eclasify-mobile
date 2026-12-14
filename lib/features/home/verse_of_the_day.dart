import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Verset biblique, texte intégral de la Louis Segond 1910 (domaine public).
@immutable
class Verse {
  const Verse(this.shortRef, this.reference, this.text);

  /// Référence abrégée, pour la carte de l'accueil (« Ps 23.1 »).
  final String shortRef;

  /// Référence complète (« Psaume 23.1 »).
  final String reference;

  /// Texte complet du verset, sans troncature.
  final String text;

  /// Version de la Bible citée.
  static const version = 'Louis Segond 1910';
  static const versionShort = 'LSG';
}

/// Versets du jour (Louis Segond 1910, texte complet), choisis selon le jour de l'année.
const verses = [
  Verse('Ps 23.1', 'Psaume 23.1', 'L’Éternel est mon berger : je ne manquerai de rien.'),
  Verse('Jn 14.27', 'Jean 14.27',
      'Je vous laisse la paix, je vous donne ma paix. Je ne vous donne pas comme le monde donne. Que votre cœur ne se trouble point, et ne s’alarme point.'),
  Verse('Ph 4.13', 'Philippiens 4.13', 'Je puis tout par celui qui me fortifie.'),
  Verse('Es 40.31', 'Ésaïe 40.31',
      'Mais ceux qui se confient en l’Éternel renouvellent leur force. Ils prennent le vol comme les aigles ; Ils courent, et ne se lassent point, Ils marchent, et ne se fatiguent point.'),
  Verse('Jos 1.9', 'Josué 1.9',
      'Ne t’ai-je pas donné cet ordre : Fortifie-toi et prends courage ? Ne t’effraie point et ne t’épouvante point, car l’Éternel, ton Dieu, est avec toi dans tout ce que tu entreprendras.'),
  Verse('Rm 8.28', 'Romains 8.28',
      'Nous savons, du reste, que toutes choses concourent au bien de ceux qui aiment Dieu, de ceux qui sont appelés selon son dessein.'),
  Verse('Ps 46.2', 'Psaume 46.2', 'Dieu est pour nous un refuge et un appui, Un secours qui ne manque jamais dans la détresse.'),
  Verse('Mt 11.28', 'Matthieu 11.28', 'Venez à moi, vous tous qui êtes fatigués et chargés, et je vous donnerai du repos.'),
  Verse('Jn 8.12', 'Jean 8.12',
      'Jésus leur parla de nouveau, et dit : Je suis la lumière du monde ; celui qui me suit ne marchera pas dans les ténèbres, mais il aura la lumière de la vie.'),
  Verse('Pr 3.5-6', 'Proverbes 3.5-6',
      'Confie-toi en l’Éternel de tout ton cœur, Et ne t’appuie pas sur ta sagesse ; Reconnais-le dans toutes tes voies, Et il aplanira tes sentiers.'),
  Verse('Ps 119.105', 'Psaume 119.105', 'Ta parole est une lampe à mes pieds, Et une lumière sur mon sentier.'),
  Verse('Lm 3.22-23', 'Lamentations 3.22-23',
      'Les bontés de l’Éternel ne sont pas épuisées, Ses compassions ne sont pas à leur terme ; Elles se renouvellent chaque matin. Oh ! que ta fidélité est grande !'),
  Verse('2 Co 12.9', '2 Corinthiens 12.9',
      'Et il m’a dit : Ma grâce te suffit, car ma puissance s’accomplit dans la faiblesse. Je me glorifierai donc bien plus volontiers de mes faiblesses, afin que la puissance de Christ repose sur moi.'),
  Verse('Hé 11.1', 'Hébreux 11.1',
      'Or la foi est une ferme assurance des choses qu’on espère, une démonstration de celles qu’on ne voit pas.'),
];

/// Verset du jour : un par jour de l'année, dans l'ordre de [verses].
Verse verseOfTheDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final day = d.difference(DateTime(d.year)).inDays;
  return verses[day % verses.length];
}

/// Texte partagé : « « texte » — Référence (LSG) », puis la mention de l'app.
String verseShareText(Verse v) =>
    '« ${v.text} » — ${v.reference} (${Verse.versionShort})\nPartagé depuis Eclesify';

/// Ouvre le verset en entier dans une feuille plein écran (façon iOS : la page d'en dessous
/// recule et s'arrondit) ; glisser vers le bas ou « OK » la ferme.
Future<void> showVerseSheet(BuildContext context, Verse verse) {
  Haptics.light();
  return showCupertinoSheet<void>(
    context: context,
    builder: (_) => VerseSheet(verse: verse),
  );
}

/// Feuille du verset du jour : texte complet en grands caractères, référence, version,
/// Partager et Copier.
class VerseSheet extends StatelessWidget {
  const VerseSheet({super.key, required this.verse});
  final Verse verse;

  Future<void> _share(BuildContext context) async {
    Haptics.light();
    // iPad : la fenêtre de partage s'ancre sur le bouton
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    await SharePlus.instance.share(ShareParams(
      text: verseShareText(verse),
      subject: 'Verset du jour — ${verse.reference}',
      sharePositionOrigin: origin,
    ));
  }

  Future<void> _copy(BuildContext context) async {
    Haptics.light();
    await Clipboard.setData(ClipboardData(text: verseShareText(verse)));
    if (context.mounted) showToast(context, 'Verset copié.', kind: BannerKind.success);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
                decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(99)),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: Row(children: [
              const SizedBox(width: 72),
              Expanded(
                child: Text('Verset du jour',
                    maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.headline, semanticsLabel: 'Verset du jour'),
              ),
              SizedBox(
                width: 72,
                child: CupertinoButton(
                  key: const ValueKey('verse-close'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('OK', style: AppText.headline.tint(c.accentText)),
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
                  '« ${verse.text} »',
                  key: const ValueKey('verse-text'),
                  style: AppText.title2.copyWith(fontWeight: FontWeight.w600, height: 1.4, letterSpacing: -0.2, color: c.label),
                ),
                const SizedBox(height: 16),
                Text('${verse.reference} · ${Verse.version}', style: AppText.footnote.tint(c.secondaryLabel)),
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
                    label: 'Partager',
                    icon: CupertinoIcons.share,
                    height: 50,
                    onPressed: () => _share(button),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  key: const ValueKey('verse-copy'),
                  label: 'Copier',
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
