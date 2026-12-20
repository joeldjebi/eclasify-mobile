import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart';
import 'servant_widgets.dart';

/// Champs du profil de serviteur (demande et modification) : nom public, présentation, ville, photo,
/// réseaux. Les contrôleurs sont gardés ici pour que l'écran lise et valide les valeurs.
class ServantFormController {
  ServantFormController([ServantProfile? p])
      : name = TextEditingController(text: p?.displayName ?? ''),
        bio = TextEditingController(text: p?.bio ?? ''),
        city = TextEditingController(text: p?.city ?? ''),
        photo = TextEditingController(text: p?.photoUrl ?? ''),
        links = {for (final k in servantLinkKeys) k: TextEditingController(text: p?.links[k] ?? '')};

  final TextEditingController name;
  final TextEditingController bio;
  final TextEditingController city;
  final TextEditingController photo;
  final Map<String, TextEditingController> links;

  void dispose() {
    name.dispose();
    bio.dispose();
    city.dispose();
    photo.dispose();
    for (final c in links.values) {
      c.dispose();
    }
  }

  /// Message d'erreur (déjà traduit) ou null si tout est bon.
  String? validate(BuildContext context) {
    final l10n = context.l10n;
    final n = name.text.trim();
    if (n.length < servantNameMin || n.length > servantNameMax) return l10n.servantErrName;
    if (bio.text.trim().isEmpty) return l10n.servantErrBio;
    final ph = photo.text.trim();
    if (ph.isNotEmpty && !isHttpsUrl(ph)) return l10n.servantErrPhoto;
    for (final e in links.entries) {
      final v = e.value.text.trim();
      if (v.isNotEmpty && !isHttpsUrl(v)) return l10n.servantErrLink(servantLinkLabel(context, e.key));
    }
    return null;
  }

  ServantDraft draft(String typeId) => ServantDraft(
        typeId: typeId,
        displayName: name.text,
        bio: bio.text,
        photoUrl: photo.text,
        city: city.text,
        links: {for (final e in links.entries) e.key: e.value.text},
      );
}

/// Les champs eux-mêmes, dans l'ordre : nom, présentation, ville, photo, réseaux.
class ServantFormFields extends StatelessWidget {
  const ServantFormFields({super.key, required this.form, this.onNameChanged});
  final ServantFormController form;
  final ValueChanged<String>? onNameChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ServantFieldLabel(l10n.servantFieldName),
      servantField(context, form.name, l10n.servantFieldNameHint, key: const ValueKey('servant-name'), maxLength: servantNameMax, onChanged: onNameChanged),
      ServantFieldLabel(l10n.servantFieldBio),
      PrayerTextField(key: const ValueKey('servant-bio'), controller: form.bio, placeholder: l10n.servantFieldBioHint, maxLength: servantBioMax, minLines: 5),
      ServantFieldLabel(l10n.servantFieldCity),
      servantField(context, form.city, l10n.servantFieldCityHint, key: const ValueKey('servant-city'), maxLength: servantCityMax),
      ServantFieldLabel(l10n.servantFieldPhoto),
      servantField(context, form.photo, 'https://…', key: const ValueKey('servant-photo'), type: TextInputType.url),
      ServantFieldLabel(l10n.servantFieldLinks),
      for (final k in servantLinkKeys) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: servantField(context, form.links[k]!, '${servantLinkLabel(context, k)} · https://…', key: ValueKey('servant-link-$k'), type: TextInputType.url),
        ),
      ],
    ]);
  }
}

/// Liste des types actifs : un choix, avec coche. Chargement, erreur et liste vide gérés.
class ServantTypePicker extends ConsumerWidget {
  const ServantTypePicker({super.key, required this.selectedId, required this.onSelect});
  final String? selectedId;
  final ValueChanged<ServantType> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final types = ref.watch(servantTypesProvider);
    return types.when(
      loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CupertinoActivityIndicator())),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantTypesProvider)),
      data: (list) => list.isEmpty
          ? EmptyState(icon: CupertinoIcons.person_crop_circle, title: l10n.servantTypesEmpty)
          : InsetGroup(margin: EdgeInsets.zero, children: [
              for (final t in list)
                InsetRow(
                  key: ValueKey('servant-type-${t.slug}'),
                  icon: servantIcon(t.iconKey),
                  title: t.name,
                  chevron: false,
                  trailing: selectedId == t.id ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : const SizedBox(width: 20),
                  onTap: () => onSelect(t),
                ),
            ]),
    );
  }
}
