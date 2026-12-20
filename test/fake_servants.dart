import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/servants/servant_models.dart';
import 'package:eclesify/core/servants/servant_repository.dart';

const pasteur = ServantType(id: 'ty-1', slug: 'pasteur', name: 'Pasteur', namePlural: 'Pasteurs', iconKey: 'book', count: 3);
const prophete = ServantType(id: 'ty-2', slug: 'prophete', name: 'Prophète', namePlural: 'Prophètes', iconKey: 'flame', count: 2);

/// Profil au format de `/me/servant` (docs/16-serviteurs.md).
Map<String, dynamic> profileJson({
  String status = 'VERIFIED',
  String? note,
  String? suspensionReason,
  Map<String, dynamic>? church,
  bool canRequestReactivation = false,
  Map<String, dynamic>? identity,
  String? photoUrl,
  int followers = 12,
  String name = 'Prophète Jean K.',
}) =>
    {
      'id': 'sv-me',
      'slug': 'prophete-jean-k',
      'type': {'id': 'ty-2', 'slug': 'prophete', 'name': 'Prophète', 'namePlural': 'Prophètes', 'iconKey': 'flame'},
      'displayName': name,
      'bio': 'Un ministère de prière.',
      'photoUrl': photoUrl,
      'city': 'Abidjan',
      'links': {'facebook': 'https://facebook.com/jean'},
      'country': {'iso2': 'CI', 'name': 'Côte d’Ivoire'},
      'status': status,
      'verificationNote': note,
      'suspensionReason': suspensionReason,
      'church': church,
      'canRequestReactivation': canRequestReactivation,
      'reactivationRequestedAt': null,
      'identity': identity ?? {'status': 'VERIFIED', 'source': 'SERVANT', 'note': null},
      'stats': {'followers': followers},
    };

ServantProfile profile({String status = 'VERIFIED', String? note, String? suspensionReason, Map<String, dynamic>? church, bool canRequestReactivation = false, Map<String, dynamic>? identity, String? photoUrl, int followers = 12, String name = 'Prophète Jean K.'}) =>
    ServantProfile.fromJson(profileJson(
        status: status, note: note, suspensionReason: suspensionReason, church: church, canRequestReactivation: canRequestReactivation, identity: identity, photoUrl: photoUrl, followers: followers, name: name));

PublicServant publicServant(String id, {ServantType type = prophete, String? name, int followers = 5, bool following = false, bool isMine = false, String bio = '', Map<String, String> links = const {}}) => PublicServant(
      id: id,
      slug: 'slug-$id',
      displayName: name ?? 'Serviteur $id',
      type: type,
      city: 'Abidjan',
      countryName: 'Côte d’Ivoire',
      followers: followers,
      following: following,
      isMine: isMine,
      bio: bio,
      links: links,
    );

/// API des serviteurs factice : réponses du contrat simulées, appels enregistrés.
class FakeServantRepository extends ServantRepository {
  FakeServantRepository({
    this.me,
    this.eligibilityData = const ServantEligibility(),
    this.typeList = const [pasteur, prophete],
    List<ServantType>? filterTypes,
    this.servants = const [],
    this.pages = const {},
    this.applyResult,
    this.applyError,
  })  : filterTypeList = filterTypes ?? const [pasteur, prophete],
        super(ApiClient(TokenStore()));

  ServantProfile? me;
  ServantEligibility eligibilityData;
  final List<ServantType> typeList;
  final List<ServantType> filterTypeList;
  final List<PublicServant> servants;
  final Map<String, PublicServant> pages;
  ServantProfile? applyResult;
  Object? applyError;

  final applied = <ServantDraft>[];
  final updated = <ServantDraft>[];
  final directoryCalls = <String>[];
  final follows = <String>[];
  final unfollows = <String>[];
  final reports = <(String, String)>[];
  final kycSubmissions = <Map<String, String?>>[];
  int reactivations = 0;
  ServantProfile? afterUpdate;
  ServantProfile? afterReactivation;

  @override
  Future<ServantEligibility> eligibility() async => eligibilityData;

  @override
  Future<ServantProfile?> profile() async => me;

  @override
  Future<ServantProfile> apply(ServantDraft draft) async {
    if (applyError != null) throw applyError!;
    applied.add(draft);
    return me = applyResult ?? profile_(status: 'PENDING', identity: {'status': null, 'source': null, 'note': null});
  }

  ServantProfile profile_({String status = 'PENDING', Map<String, dynamic>? identity}) => ServantProfile.fromJson(profileJson(status: status, identity: identity));

  @override
  Future<ServantProfile> update(ServantDraft draft) async {
    updated.add(draft);
    return me = afterUpdate ?? me!;
  }

  @override
  Future<ServantProfile> requestReactivation() async {
    reactivations++;
    return me = afterReactivation ?? profile_(status: 'PENDING');
  }

  @override
  Future<ServantIdentity> submitKyc({required String fullName, String? idType, required String idNumber, required String selfiePath}) async {
    kycSubmissions.add({'fullName': fullName, 'idType': idType, 'idNumber': idNumber, 'selfie': selfiePath});
    return const ServantIdentity(status: 'PENDING', source: 'SERVANT');
  }

  @override
  Future<List<ServantType>> types({bool nonEmpty = false}) async => nonEmpty ? filterTypeList : typeList;

  @override
  Future<({List<PublicServant> items, int total})> directory({String? type, String? q, int page = 1, int limit = 20}) async {
    directoryCalls.add('${type ?? ''}|${q ?? ''}|$page');
    final all = [for (final s in servants) if (type == null || type.isEmpty || s.type.slug == type) if ((q ?? '').isEmpty || s.displayName.toLowerCase().contains(q!.toLowerCase())) s];
    return (items: all.skip((page - 1) * limit).take(limit).toList(), total: all.length);
  }

  @override
  Future<PublicServant> publicPage(String slugOrId) async => pages[slugOrId] ?? (throw ApiException('Introuvable', 404));

  @override
  Future<ServantFollowResult> follow(String id) async {
    follows.add(id);
    return ServantFollowResult(following: true, followers: 6);
  }

  @override
  Future<ServantFollowResult> unfollow(String id) async {
    unfollows.add(id);
    return ServantFollowResult(following: false, followers: 4);
  }

  @override
  Future<void> report(String id, String reason) async => reports.add((id, reason));
}
