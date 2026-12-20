import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/reference.dart';

const idTypesFr = [
  IdDocType(code: 'CNI', label: 'Carte nationale d’identité'),
  IdDocType(code: 'PASSPORT', label: 'Passeport'),
  IdDocType(code: 'DRIVING_LICENSE', label: 'Permis de conduire'),
  IdDocType(code: 'CONSULAR_CARD', label: 'Carte consulaire'),
  IdDocType(code: 'ID_ATTESTATION', label: 'Attestation d’identité'),
];

List<CityOption> cityList([List<String> names = const ['Abidjan', 'Bouaké', 'Yamoussoukro', 'Korhogo']]) => [for (final n in names) CityOption(id: 'c-$n', name: n)];

/// Listes de référence factices : aucun appel réseau, appels enregistrés.
class FakeReferenceRepository extends ReferenceRepository {
  FakeReferenceRepository({List<CityOption>? cities, this.types = idTypesFr, this.citiesFail = false, this.typesFail = false})
      : cityItems = cities ?? cityList(),
        super(ApiClient(TokenStore()));

  final List<CityOption> cityItems;
  final List<IdDocType> types;
  final bool citiesFail;
  final bool typesFail;
  final cityCalls = <String>[];
  int typeCalls = 0;

  @override
  Future<List<CityOption>> cities(String iso2) async {
    cityCalls.add(iso2);
    if (citiesFail) throw ApiException('Erreur', 500);
    return cityItems;
  }

  @override
  Future<List<IdDocType>> idDocumentTypes() async {
    typeCalls++;
    if (typesFail) throw ApiException('Erreur', 500);
    return types;
  }
}
