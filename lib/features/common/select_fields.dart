import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/reference.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'sheets.dart';

/// Longueur maximale d'une ville saisie librement (« Autre ville… »).
const otherCityMax = 60;

/// Boîte de sélection au style des champs de formulaire : valeur (ou texte d'invite) et chevron.
class SelectBox extends StatelessWidget {
  const SelectBox({super.key, required this.value, required this.placeholder, required this.onTap, this.loading = false});
  final String value;
  final String placeholder;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final empty = value.isEmpty;
    return Semantics(
      button: true,
      label: empty ? placeholder : value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
          child: Row(children: [
            Expanded(child: Text(empty ? placeholder : value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.tint(empty ? c.tertiaryLabel : c.label))),
            const SizedBox(width: 8),
            if (loading)
              const CupertinoActivityIndicator(radius: 8)
            else
              Icon(CupertinoIcons.chevron_down, size: 16, color: c.tertiaryLabel),
          ]),
        ),
      ),
    );
  }
}

Widget _plainField(BuildContext context, TextEditingController ctrl, String placeholder, {Key? key, int? maxLength, bool words = false}) {
  final c = context.colors;
  return CupertinoTextField(
    key: key,
    controller: ctrl,
    placeholder: placeholder,
    maxLength: maxLength,
    textCapitalization: words ? TextCapitalization.words : TextCapitalization.sentences,
    padding: const EdgeInsets.all(12),
    style: AppText.body.tint(c.label),
    placeholderStyle: AppText.body.tint(c.tertiaryLabel),
    decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
  );
}

/// Ville : liste déroulante des villes du pays du fidèle (avec recherche et « Autre ville… »). Facultative.
/// La valeur vit dans [controller] (le NOM de la ville). Liste indisponible : champ texte, jamais bloquant.
class CityField extends ConsumerWidget {
  const CityField({super.key, required this.controller, this.fieldKey, this.placeholder});
  final TextEditingController controller;
  final Key? fieldKey;

  /// Texte d'invite de la boîte (« Choisir votre ville » par défaut) et du champ de repli.
  final String? placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hint = placeholder ?? l10n.cityChoose;
    final cities = ref.watch(citiesProvider);
    final list = cities.value;
    if (cities.hasError || (list != null && list.isEmpty)) {
      return _plainField(context, controller, hint, key: fieldKey, maxLength: otherCityMax, words: true);
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) => SelectBox(
        key: fieldKey,
        value: v.text.trim(),
        placeholder: hint,
        loading: list == null,
        onTap: list == null
            ? null
            : () async {
                final picked = await showCitySheet(context, cities: list, current: controller.text.trim());
                if (picked != null) controller.text = picked;
              },
      ),
    );
  }
}

/// Feuille de choix de ville. Renvoie le nom choisi, « » pour « Aucune », null si fermée sans choix.
Future<String?> showCitySheet(BuildContext context, {required List<CityOption> cities, required String current}) =>
    showAppSheet<String>(context, _CitySheet(cities: cities, current: current));

class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.cities, required this.current});
  final List<CityOption> cities;
  final String current;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final _search = TextEditingController();
  late final _other = TextEditingController();
  bool _typing = false;

  bool _same(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

  /// Valeur existante absente de la liste : elle compte comme « Autre ville ».
  String get _custom => widget.current.isNotEmpty && !widget.cities.any((c) => _same(c.name, widget.current)) ? widget.current : '';

  @override
  void dispose() {
    _search.dispose();
    _other.dispose();
    super.dispose();
  }

  void _pick(String name) {
    Haptics.selection();
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final mq = MediaQuery.of(context);
    final height = (mq.size.height * 0.6).clamp(280.0, 560.0);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(height: height, child: _typing ? _otherView(context) : _listView(context, c, l10n)),
    );
  }

  Widget _otherView(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final name = _other.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => setState(() => _typing = false),
          child: Icon(CupertinoIcons.chevron_back, color: c.accentText),
        ),
        Expanded(child: Text(l10n.cityOther, style: AppText.headline)),
      ]),
      const SizedBox(height: 8),
      CupertinoTextField(
        key: const ValueKey('city-other-input'),
        controller: _other,
        autofocus: true,
        placeholder: l10n.cityOtherHint,
        maxLength: otherCityMax,
        inputFormatters: [LengthLimitingTextInputFormatter(otherCityMax)],
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (v) => v.trim().isEmpty ? null : _pick(v.trim()),
        padding: const EdgeInsets.all(12),
        style: AppText.body.tint(c.label),
        placeholderStyle: AppText.body.tint(c.tertiaryLabel),
        decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
      ),
      const SizedBox(height: 14),
      PrimaryButton(key: const ValueKey('city-other-ok'), label: l10n.cityOtherUse, onPressed: name.isEmpty ? null : () => _pick(name)),
    ]);
  }

  Widget _listView(BuildContext context, dynamic c, dynamic l10n) {
    final q = _search.text.trim().toLowerCase();
    final shown = [for (final x in widget.cities) if (q.isEmpty || x.name.toLowerCase().contains(q)) x];
    final custom = _custom;
    Widget row(Key key, String title, {bool checked = false, String? value, VoidCallback? onTap, bool chevron = false}) => InsetRow(
          key: key,
          title: title,
          value: value,
          chevron: chevron,
          trailing: checked ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : null,
          onTap: onTap,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.cityChooseTitle, style: AppText.headline),
      const SizedBox(height: 10),
      CupertinoSearchTextField(
        key: const ValueKey('city-search'),
        controller: _search,
        placeholder: l10n.citySearch,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: ListView(children: [
          if (q.isEmpty) row(const ValueKey('city-none'), l10n.cityNone, checked: widget.current.isEmpty, onTap: () => _pick('')),
          for (final x in shown)
            row(ValueKey('city-option-${x.name}'), x.name, checked: _same(x.name, widget.current), onTap: () => _pick(x.name)),
          if (shown.isEmpty && q.isNotEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(l10n.cityNoResult, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel))),
          row(
            const ValueKey('city-other'),
            l10n.cityOther,
            checked: custom.isNotEmpty,
            value: custom.isEmpty ? null : custom,
            chevron: custom.isEmpty,
            onTap: () => setState(() {
              _other.text = custom;
              _typing = true;
            }),
          ),
        ]),
      ),
    ]);
  }
}

/// Type de pièce d'identité : liste des types ; la valeur vit dans [controller] (le CODE, « PASSPORT »).
/// Une valeur qui n'est pas un code connu (ancienne version) est affichée telle quelle. Liste indisponible : champ texte.
class IdTypeField extends ConsumerWidget {
  const IdTypeField({super.key, required this.controller, this.fieldKey});
  final TextEditingController controller;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final types = ref.watch(idDocumentTypesProvider);
    final list = types.value;
    if (types.hasError || (list != null && list.isEmpty)) {
      return _plainField(context, controller, l10n.kycIdTypeHint, key: fieldKey, maxLength: 40);
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) {
        final code = v.text.trim();
        final match = list?.where((t) => t.code == code);
        final label = match != null && match.isNotEmpty ? match.first.label : code;
        return SelectBox(
          key: fieldKey,
          value: label,
          placeholder: l10n.idTypeChoose,
          loading: list == null,
          onTap: list == null
              ? null
              : () async {
                  final picked = await showAppSheet<String>(context, _IdTypeSheet(types: list, current: code));
                  if (picked != null) controller.text = picked;
                },
        );
      },
    );
  }
}

class _IdTypeSheet extends StatelessWidget {
  const _IdTypeSheet({required this.types, required this.current});
  final List<IdDocType> types;
  final String current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(context.l10n.idTypeTitle, style: AppText.headline),
      const SizedBox(height: 8),
      for (final t in types)
        InsetRow(
          key: ValueKey('idtype-option-${t.code}'),
          title: t.label,
          chevron: false,
          trailing: t.code == current ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : null,
          onTap: () {
            Haptics.selection();
            Navigator.pop(context, t.code);
          },
        ),
    ]);
  }
}
