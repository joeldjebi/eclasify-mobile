import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/catalog.dart';
import '../core/api/models.dart';
import 'tokens.dart';

/// Saisie du code à 4 chiffres (cases séparées, remplissage automatique du SMS sur iOS).
class CodeInput extends StatefulWidget {
  const CodeInput({super.key, required this.onCompleted, this.length = 4});
  final ValueChanged<String> onCompleted;
  final int length;
  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      // Champ réel, invisible : clavier numérique, autofill du code SMS
      Opacity(
        opacity: 0,
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(widget.length)],
          onChanged: (v) {
            setState(() {});
            if (v.length == widget.length) widget.onCompleted(v);
          },
        ),
      ),
      GestureDetector(
        onTap: () => _focus.requestFocus(),
        child: Row(children: [
          for (var i = 0; i < widget.length; i++) ...[
            Container(
              width: 64,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.colors.fill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: i == _controller.text.length.clamp(0, widget.length - 1) && _focus.hasFocus ? context.colors.accentText : context.colors.opaqueSeparator,
                  width: 2,
                ),
              ),
              child: Text(
                i < _controller.text.length ? _controller.text[i] : '',
                style: AppText.largeTitle.tabular,
              ),
            ),
            if (i < widget.length - 1) const SizedBox(width: 12),
          ],
        ]),
      ),
    ]);
  }
}

/// Pays (indicatif) + numéro de téléphone.
class PhoneField extends ConsumerWidget {
  const PhoneField({super.key, required this.country, required this.onCountry, required this.controller, this.autofocus = true});
  final String country;
  final ValueChanged<String> onCountry;
  final TextEditingController controller;
  final bool autofocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countries = ref.watch(countriesProvider).value ?? <Country>[];
    final current = countries.where((c) => c.iso2 == country).firstOrNull;
    return Row(children: [
      CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 52),
        color: context.colors.fill,
        borderRadius: BorderRadius.circular(12),
        onPressed: countries.length < 2
            ? null
            : () => showCupertinoModalPopup<void>(
                  context: context,
                  builder: (sheet) => CupertinoActionSheet(
                    title: const Text('Pays'),
                    actions: [
                      for (final c in countries)
                        CupertinoActionSheetAction(
                          onPressed: () {
                            onCountry(c.iso2);
                            Navigator.pop(sheet);
                          },
                          child: Text('${c.name} (${c.phoneCode})'),
                        ),
                    ],
                    cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: const Text('Annuler')),
                  ),
                ),
        disabledColor: context.colors.fill,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$country ${current?.phoneCode ?? ''}', style: AppText.calloutEmphasized.tabular),
          if (countries.length > 1) ...[
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_down, size: 14, color: context.colors.label),
          ],
        ]),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: CupertinoTextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          placeholder: current == null ? 'Numéro' : '${current.phoneLength} chiffres',
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          style: AppText.bodyEmphasized.tabular,
          placeholderStyle: AppText.body.tint(context.colors.tertiaryLabel),
          decoration: BoxDecoration(
            color: context.colors.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.accentText, width: 2),
          ),
        ),
      ),
    ]);
  }
}
