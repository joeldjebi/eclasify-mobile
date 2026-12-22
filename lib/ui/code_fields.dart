import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/catalog.dart';
import '../core/api/models.dart';
import 'tokens.dart';
import '../core/i18n/i18n.dart';

/// Saisie du code à 4 ou 6 chiffres (cases séparées, remplissage automatique du SMS sur iOS).
/// [onChanged] : appelé à chaque saisie (ex : effacer une erreur).
class CodeInput extends StatefulWidget {
  const CodeInput({
    super.key,
    required this.onCompleted,
    this.length = 4,
    this.onChanged,
    this.autofocus = true,
    this.hasError = false,
  });
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final int length;
  final bool autofocus;

  /// Bordure d'erreur (code refusé) : couleur d'erreur du thème.
  final bool hasError;
  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Champ réel, invisible : clavier numérique, autofill du code SMS
        Opacity(
          opacity: 0,
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            autofocus: widget.autofocus,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(widget.length),
            ],
            onChanged: (v) {
              setState(() {});
              widget.onChanged?.call(v);
              if (v.length == widget.length) widget.onCompleted(v);
            },
          ),
        ),
        GestureDetector(
          onTap: () => _focus.requestFocus(),
          // Cases de 84 px au plus (64 px à 6 chiffres), plus étroites si 6 chiffres ne tiennent pas sur la largeur
          // (sans LayoutBuilder : la saisie peut se trouver dans une page dimensionnée par son contenu)
          child: Row(
            children: [
              for (var i = 0; i < widget.length; i++) ...[
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: widget.length > 4 ? 64 : 84,
                    ),
                    child: Container(
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.colors.fill,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: widget.hasError
                              ? context.colors.danger
                              : i ==
                                        _controller.text.length.clamp(
                                          0,
                                          widget.length - 1,
                                        ) &&
                                    _focus.hasFocus
                              ? context.colors.accentText
                              : i < _controller.text.length
                              ? context.colors.separator
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          i < _controller.text.length
                              ? _controller.text[i]
                              : '',
                          style: AppText.largeTitle.tabular,
                        ),
                      ),
                    ),
                  ),
                ),
                if (i < widget.length - 1)
                  SizedBox(width: widget.length > 4 ? 8.0 : 12.0),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Drapeau d'un pays en emoji, calculé depuis son code ISO2 (« CI » donne le drapeau ivoirien).
/// Chaîne vide si le code n'est pas formé de deux lettres.
String flagEmoji(String iso2) {
  final code = iso2.toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(code)) return '';
  return String.fromCharCodes(code.codeUnits.map((u) => 0x1F1E6 + u - 0x41));
}

/// Chiffres seuls d'un numéro saisi (espaces, tirets et parenthèses retirés).
String phoneDigits(String input) => input.replaceAll(RegExp(r'\D'), '');

/// Groupe les chiffres par paires pour l'affichage (« 0712345678 » donne « 07 12 34 56 78 »).
/// Longueur impaire : le premier groupe a trois chiffres (« 771234567 » donne « 771 23 45 67 »).
/// [length] : nombre de chiffres du pays (aussi la limite de saisie) ; null : pas de groupes.
/// Pays à préfixe national (longueur impaire, ex. France 9) : un « 0 » initial compte en plus
/// (« 0612345678 » donne « 06 12 34 56 78 »), le serveur le retire.
String formatPhoneDigits(String digits, int? length) {
  if (length == null) return digits;
  length = phoneInputLength(digits, length);
  final d = digits.length > length ? digits.substring(0, length) : digits;
  final first = length.isOdd ? 3 : 2;
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i == first || (i > first && (i - first).isEven)) b.write(' ');
    b.write(d[i]);
  }
  return b.toString();
}

/// Chiffres acceptés à la saisie : [length], plus le « 0 » du préfixe national quand le pays
/// a une longueur impaire (France : 9 chiffres utiles, saisis « 06 12 34 56 78 »).
int phoneInputLength(String digits, int length) =>
    length.isOdd && digits.startsWith('0') ? length + 1 : length;

/// Exemple de numéro de [length] chiffres pour le champ vide (« 07 00 00 00 00 ») ;
/// France : « 06 12 34 56 78 ».
String phonePlaceholder(int length, {String? country}) => country == 'FR'
    ? formatPhoneDigits('0612345678', length)
    : formatPhoneDigits(
        length.isOdd ? '7${'0' * (length - 1).clamp(0, 30)}' : '07${'0' * (length - 2).clamp(0, 30)}',
        length,
      );

/// Met le numéro en forme pendant la saisie : chiffres seuls, limités à [length], groupés par
/// paires ; le curseur reste après le même chiffre, et effacer une espace efface le chiffre
/// qui la précède.
class PhoneNumberFormatter extends TextInputFormatter {
  const PhoneNumberFormatter(this.length);
  final int? length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text;
    var cursor = newValue.selection.isValid
        ? newValue.selection.extentOffset.clamp(0, text.length)
        : text.length;
    // Une espace effacée : le chiffre qui la précède part avec elle
    if (text.length == oldValue.text.length - 1 &&
        phoneDigits(text) == phoneDigits(oldValue.text) &&
        cursor > 0) {
      text = text.substring(0, cursor - 1) + text.substring(cursor);
      cursor -= 1;
    }
    var digitsBefore = phoneDigits(text.substring(0, cursor)).length;
    var digits = phoneDigits(text);
    final max = length == null ? null : phoneInputLength(digits, length!);
    if (max != null && digits.length > max) {
      digits = digits.substring(0, max);
    }
    if (digitsBefore > digits.length) digitsBefore = digits.length;
    final out = formatPhoneDigits(digits, length);
    var offset = 0;
    var seen = 0;
    while (offset < out.length && seen < digitsBefore) {
      if (out[offset] != ' ') seen++;
      offset++;
    }
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Pays (indicatif) + numéro de téléphone : un seul champ, bordure d'accent quand il a le focus.
class PhoneField extends ConsumerStatefulWidget {
  const PhoneField({
    super.key,
    required this.country,
    required this.onCountry,
    required this.controller,
    this.autofocus = true,
    this.hasError = false,
  });
  final String country;
  final ValueChanged<String> onCountry;
  final TextEditingController controller;
  final bool autofocus;
  final bool hasError;

  @override
  ConsumerState<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends ConsumerState<PhoneField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(PhoneField old) {
    super.didUpdateWidget(old);
    if (old.country != widget.country) _reformat();
  }

  /// Longueur du numéro du pays choisi (null tant que la liste des pays n'est pas chargée).
  int? _length(List<Country> countries) =>
      countries.where((c) => c.iso2 == widget.country).firstOrNull?.phoneLength;

  /// Remet le numéro déjà saisi au format du pays.
  void _reformat() {
    final len = _length(ref.read(countriesProvider).value ?? <Country>[]);
    final text = formatPhoneDigits(phoneDigits(widget.controller.text), len);
    if (text != widget.controller.text) {
      widget.controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final countries = ref.watch(countriesProvider).value ?? <Country>[];
    final current = countries
        .where((c) => c.iso2 == widget.country)
        .firstOrNull;
    final c = context.colors;
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: widget.hasError
              ? c.danger
              : (_focus.hasFocus ? c.accentText : c.opaqueSeparator),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            minimumSize: const Size(0, 60),
            onPressed: countries.length < 2
                ? null
                : () => showCupertinoModalPopup<void>(
                    context: context,
                    builder: (sheet) => CupertinoActionSheet(
                      title: Text(context.l10n.uiCountry),
                      actions: [
                        for (final k in countries)
                          CupertinoActionSheetAction(
                            onPressed: () {
                              widget.onCountry(k.iso2);
                              Navigator.pop(sheet);
                            },
                            child: Text(
                              '${flagEmoji(k.iso2)} ${k.name} (${k.phoneCode})'
                                  .trim(),
                            ),
                          ),
                      ],
                      cancelButton: CupertinoActionSheetAction(
                        onPressed: () => Navigator.pop(sheet),
                        child: Text(context.l10n.commonCancel),
                      ),
                    ),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${flagEmoji(widget.country)} ${current?.phoneCode ?? widget.country}'
                      .trim(),
                  style: AppText.calloutEmphasized.tabular.tint(c.label),
                ),
                if (countries.length > 1) ...[
                  const SizedBox(width: 6),
                  Icon(
                    CupertinoIcons.chevron_down,
                    size: 13,
                    color: c.secondaryLabel,
                  ),
                ],
              ],
            ),
          ),
          Container(width: 1, height: 28, color: c.opaqueSeparator),
          Expanded(
            child: CupertinoTextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: widget.autofocus,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [PhoneNumberFormatter(current?.phoneLength)],
              placeholder: current == null
                  ? context.l10n.uiPhoneNumber
                  : phonePlaceholder(current.phoneLength, country: current.iso2),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              style: AppText.bodyEmphasized.tabular,
              placeholderStyle: AppText.body.tint(c.tertiaryLabel),
              decoration: null,
            ),
          ),
        ],
      ),
    );
  }
}
