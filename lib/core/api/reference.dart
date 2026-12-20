import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import 'api_client.dart';

/// Ville proposée dans les listes (le profil garde le NOM en texte).
class CityOption {
  const CityOption({required this.id, required this.name});
  final String id;
  final String name;

  static CityOption? tryParse(Object? j) {
    if (j is! Map) return null;
    final name = (j['name'] as String?)?.trim() ?? '';
    return name.isEmpty ? null : CityOption(id: '${j['id'] ?? name}', name: name);
  }
}

/// Type de pièce d'identité : [code] envoyé à l'API (« PASSPORT »), [label] déjà traduit par le serveur.
class IdDocType {
  const IdDocType({required this.code, required this.label});
  final String code;
  final String label;

  static IdDocType? tryParse(Object? j) {
    if (j is! Map) return null;
    final code = (j['code'] as String?)?.trim() ?? '';
    if (code.isEmpty) return null;
    final label = (j['label'] as String?)?.trim() ?? '';
    return IdDocType(code: code, label: label.isEmpty ? code : label);
  }
}

/// Listes de référence publiques (aucune connexion requise).
class ReferenceRepository {
  ReferenceRepository(this.api);
  final ApiClient api;

  /// Villes actives d'un pays, déjà dans l'ordre d'affichage.
  Future<List<CityOption>> cities(String iso2) async {
    final data = await api.get<List<dynamic>>('/countries/${iso2.toUpperCase()}/cities');
    return [for (final e in data) ?CityOption.tryParse(e)];
  }

  /// Types de pièce, traduits selon la langue de l'app.
  Future<List<IdDocType>> idDocumentTypes() async {
    final data = await api.get<List<dynamic>>('/id-document-types');
    return [for (final e in data) ?IdDocType.tryParse(e)];
  }
}

final referenceRepositoryProvider = Provider<ReferenceRepository>((ref) => ReferenceRepository(ref.read(apiProvider)));

/// Villes du pays du fidèle connecté. Gardées pour la session (pas d'autoDispose) ; une erreur ou un pays
/// inconnu laisse l'écran se rabattre sur la saisie libre.
final citiesProvider = FutureProvider<List<CityOption>>((ref) async {
  final iso2 = ref.watch(meProvider.select((m) => m?.countryIso2));
  if (iso2 == null || iso2.isEmpty) return const [];
  return ref.read(referenceRepositoryProvider).cities(iso2);
});

/// Types de pièce, rechargés quand la langue de l'app change.
final idDocumentTypesProvider = FutureProvider<List<IdDocType>>((ref) async {
  ref.watch(appLanguageProvider);
  return ref.read(referenceRepositoryProvider).idDocumentTypes();
});
