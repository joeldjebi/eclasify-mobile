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
  const CodeInput({super.key, required this.onCompleted, this.length = 4, this.onChanged, this.autofocus = true});
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final int length;
  final bool autofocus;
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
          autofocus: widget.autofocus,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(widget.length)],
          onChanged: (v) {
            setState(() {});
            widget.onChanged?.call(v);
            if (v.length == widget.length) widget.onCompleted(v);
          },
        ),
      ),
      GestureDetector(
        onTap: () => _focus.requestFocus(),
        // Cases de 64 px au plus, plus étroites si 6 chiffres ne tiennent pas sur la largeur
        child: LayoutBuilder(builder: (context, constraints) {
          final gap = widget.length > 4 ? 8.0 : 12.0;
          final width = ((constraints.maxWidth - gap * (widget.length - 1)) / widget.length).clamp(36.0, 64.0);
          return Row(children: [
            for (var i = 0; i < widget.length; i++) ...[
              Container(
                width: width,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.colors.fill,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: i == _controller.text.length.clamp(0, widget.length - 1) && _focus.hasFocus
                        ? context.colors.accentText
                        : context.colors.opaqueSeparator,
                    width: 2,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    i < _controller.text.length ? _controller.text[i] : '',
                    style: AppText.largeTitle.tabular,
                  ),
                ),
              ),
              if (i < widget.length - 1) SizedBox(width: gap),
            ],
          ]);
        }),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        onPressed: countries.length < 2
            ? null
            : () => showCupertinoModalPopup<void>(
                  context: context,
                  builder: (sheet) => CupertinoActionSheet(
                    title: Text(context.l10n.uiCountry),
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
                    cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(context.l10n.commonCancel)),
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
          placeholder: current == null ? context.l10n.uiPhoneNumber : context.l10n.uiPhoneDigits(current.phoneLength),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          style: AppText.bodyEmphasized.tabular,
          placeholderStyle: AppText.body.tint(context.colors.tertiaryLabel),
          decoration: BoxDecoration(
            color: context.colors.fill,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: context.colors.accentText, width: 2),
          ),
        ),
      ),
    ]);
  }
}
