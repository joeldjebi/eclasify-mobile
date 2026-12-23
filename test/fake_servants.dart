import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/servants/servant_channel_models.dart';
import 'package:eclesify/core/servants/servant_media_picker.dart';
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
    this.channelData = const ServantChannel(canPublish: true),
    List<ServantTeaching>? myTeachings,
    List<ServantSeries>? mySeriesList,
    this.themeList = const [],
  })  : myTeachingList = myTeachings ?? [],
        mySeriesData = mySeriesList ?? [],
         filterTypeList = filterTypes ?? const [pasteur, prophete],
        super(ApiClient(TokenStore()));

  ServantProfile? me;
  ServantEligibility eligibilityData;
  final List<ServantType> typeList;
  final List<ServantType> filterTypeList;
  final List<PublicServant> servants;
  final Map<String, PublicServant> pages;
  ServantProfile? applyResult;
  Object? applyError;

  ServantChannel channelData;
  final List<ServantTeaching> myTeachingList;
  final List<ServantSeries> mySeriesData;
  final List<ThemeInfo> themeList;

  /// Fichiers envoyés (type, chemin) et réponses successives de l'API : la première sert à l'envoi,
  /// les suivantes au suivi (`GET /me/servant/media/:id`).
  final uploads = <(ServantMediaKind, String)>[];
  List<ServantMedia> mediaReplies = [const ServantMedia(id: 'm-1', kind: ServantMediaKind.audio, status: ServantMediaStatus.ready, durationSec: 600)];
  Object? uploadError;
  int mediaPolls = 0;
  final created = <ServantTeachingInput>[];
  final patches = <Map<String, Object?>>[];
  final published = <String>[];
  final archived = <String>[];
  final deleted = <String>[];
  final createdSeries = <(String, String)>[];
  final createdSeriesInputs = <Map<String, String?>>[];
  final updatedSeries = <Map<String, String?>>[];
  final reorders = <(String, List<String>)>[];
  final seriesPublishes = <(String, List<String>?)>[];

  /// Épisodes renvoyés par `GET /me/servant/teachings?seriesId=…`, par série.
  final Map<String, List<ServantTeaching>> episodesBySeries = {};

  /// Réponses successives de `uploadMedia` pour les épisodes (sinon [mediaReplies]).
  final List<ServantMedia> uploadQueue = [];
  Object? createError;
  final renamedSeries = <(String, String)>[];
  final deletedSeries = <String>[];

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

  @override
  Future<ServantChannel> channel() async => channelData;

  @override
  Future<ServantMedia> uploadMedia(ServantMediaKind kind, String path, {required String contentType, void Function(double progress)? onProgress}) async {
    if (uploadError != null) throw uploadError!;
    uploads.add((kind, path));
    onProgress?.call(0.5);
    onProgress?.call(1);
    if (kind != ServantMediaKind.image && uploadQueue.isNotEmpty) return uploadQueue.removeAt(0);
    final first = mediaReplies.first;
    return ServantMedia(id: kind == ServantMediaKind.image ? 'img-1' : first.id, kind: kind, status: first.status, durationSec: first.durationSec, error: first.error);
  }

  @override
  Future<ServantMedia> media(String id) async {
    mediaPolls++;
    final i = mediaPolls.clamp(0, mediaReplies.length - 1);
    return mediaReplies[i];
  }

  @override
  Future<List<ThemeInfo>> themes() async => themeList;

  @override
  Future<({List<ServantTeaching> items, int total})> teachings({String? status, String? seriesId, int page = 1, int limit = 50}) async {
    final list = seriesId == null ? myTeachingList : (episodesBySeries[seriesId] ?? const <ServantTeaching>[]);
    return (items: [...list], total: list.length);
  }

  @override
  Future<ServantTeaching> createTeaching(ServantTeachingInput input) async {
    if (createError != null) throw createError!;
    created.add(input);
    final t = ServantTeaching(id: created.length == 1 ? 'new' : 'new-${created.length}', title: input.title);
    final sid = input.seriesId;
    if (sid != null) episodesBySeries[sid] = [...?episodesBySeries[sid], t];
    return t;
  }

  @override
  Future<ServantTeaching> updateTeaching(String id,
      {String? title, String? description, String? language, List<String>? themeIds, String? coverId, bool clearCover = false, String? seriesId, bool clearSeries = false, bool? commentsEnabled}) async {
    patches.add({'id': id, 'title': title, 'description': description, 'language': language, 'themeIds': themeIds, 'coverId': coverId, 'clearCover': clearCover, 'seriesId': seriesId, 'clearSeries': clearSeries, 'commentsEnabled': commentsEnabled});
    return ServantTeaching(id: id, title: title ?? '');
  }

  @override
  Future<ServantTeaching> publishTeaching(String id) async {
    published.add(id);
    return ServantTeaching(id: id, title: '');
  }

  @override
  Future<ServantTeaching> archiveTeaching(String id) async {
    archived.add(id);
    return ServantTeaching(id: id, title: '');
  }

  @override
  Future<void> deleteTeaching(String id) async => deleted.add(id);

  @override
  Future<List<ServantSeries>> mySeries({String? type}) async => [for (final s in mySeriesData) if (type == null || s.type == type) s];

  @override
  Future<ServantSeries> createSeries({required String type, required String title, String? description, String? language, String? coverId}) async {
    createdSeries.add((type, title));
    createdSeriesInputs.add({'type': type, 'title': title, 'description': description, 'language': language, 'coverId': coverId});
    return ServantSeries(id: 'sr-new', title: title, type: type, description: description ?? '', language: language);
  }

  @override
  Future<ServantSeries> updateSeries(String id, {String? title, String? description, String? language, String? coverId}) async {
    renamedSeries.add((id, title ?? ''));
    updatedSeries.add({'id': id, 'title': title, 'description': description, 'language': language, 'coverId': coverId});
    return ServantSeries(id: id, title: title ?? '', description: description ?? '', language: language);
  }

  @override
  Future<void> reorderEpisodes(String seriesId, List<String> teachingIds) async => reorders.add((seriesId, teachingIds));

  @override
  Future<int> publishSeries(String seriesId, {List<String>? teachingIds}) async {
    seriesPublishes.add((seriesId, teachingIds));
    return teachingIds?.length ?? 0;
  }

  @override
  Future<void> deleteSeries(String id) async => deletedSeries.add(id);
}

/// Message d'un serviteur tel que le renvoie `/me/servant/teachings`.
Map<String, dynamic> teachingJson(String id, {String title = 'Le chemin de la foi', String status = 'DRAFT', String visibility = 'DRAFT', String kind = 'AUDIO', String mediaStatus = 'READY', bool hidden = false, String? hiddenReason, String? mediaError, Map<String, dynamic>? series, int duration = 1203}) => {
      'id': id,
      'title': title,
      'description': 'Une description',
      'language': 'fr',
      'status': status,
      'visibility': visibility,
      'isPubliclyVisible': visibility == 'VISIBLE',
      'publishedAt': status == 'PUBLISHED' ? '2026-12-01T10:00:00.000Z' : null,
      'createdAt': '2026-12-01T09:00:00.000Z',
      'episodeNumber': series == null ? null : 2,
      'commentsEnabled': true,
      'hiddenByAdmin': hidden,
      'adminHiddenReason': hiddenReason,
      'series': series,
      'media': {'id': 'm-$id', 'kind': kind, 'status': mediaStatus, 'durationSec': duration, 'error': mediaError},
      'coverId': null,
      'coverUrl': null,
      'themes': ['Foi'],
      'counts': {'likes': 3, 'comments': 1, 'listens': 40},
    };

ServantTeaching teachingOf(String id, {String title = 'Le chemin de la foi', String status = 'DRAFT', String visibility = 'DRAFT', String kind = 'AUDIO', String mediaStatus = 'READY', bool hidden = false, String? hiddenReason, String? mediaError, Map<String, dynamic>? series}) =>
    ServantTeaching.fromJson(teachingJson(id, title: title, status: status, visibility: visibility, kind: kind, mediaStatus: mediaStatus, hidden: hidden, hiddenReason: hiddenReason, mediaError: mediaError, series: series));

/// Sélecteur de fichier factice : fichiers préparés, durées mesurées simulées.
class FakeMediaPicker implements ServantMediaPicker {
  FakeMediaPicker({this.files = const {}, this.durations = const {}, this.many = const {}});
  final Map<ServantMediaKind, PickedMedia> files;

  /// Fichiers rendus par le choix multiple (épisodes d'une série).
  final Map<ServantMediaKind, List<PickedMedia>> many;
  final Map<String, int?> durations;
  final picks = <ServantMediaKind>[];

  @override
  Future<PickedMedia?> pick(ServantMediaKind kind) async {
    picks.add(kind);
    return files[kind];
  }

  @override
  Future<List<PickedMedia>> pickMany(ServantMediaKind kind) async {
    picks.add(kind);
    return many[kind] ?? const [];
  }

  @override
  Future<int?> durationSec(String path) async => durations[path];
}

/// Catalogue factice : messages d'un serviteur et signalements.
class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository({this.byServant = const {}, this.reportError});
  final Map<String, List<Teaching>> byServant;
  Object? reportError;
  final servantCalls = <String>[];
  final reported = <(String, String)>[];

  @override
  Future<Paginated<Teaching>> teachings(
      {String? organizationId, String? seriesId, String? preacherId, String? servantId, String? theme, String? search, String? seed, String? language, String? genre, int page = 1, int limit = 20, void Function()? onFresh}) async {
    servantCalls.add(servantId ?? '');
    final list = byServant[servantId] ?? const <Teaching>[];
    return Paginated(items: list, total: list.length);
  }

  @override
  Future<void> reportTeaching(String id, String reason) async {
    if (reportError != null) throw reportError!;
    reported.add((id, reason));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Message de serviteur pour les cartes et le lecteur (le champ `servant` est renseigné).
Teaching servantTeaching(String id, {String title = 'La foi qui déplace les montagnes', ServantRef? servant}) => Teaching(
      id: id,
      title: title,
      bibleReferences: const [],
      publishedAt: DateTime(2026, 12, 1),
      preacher: Person(id: 'sv-9', name: 'Prophète Jean K.', title: 'Prophète'),
      servant: servant ?? const ServantRef(id: 'sv-9', slug: 'prophete-jean-k', displayName: 'Prophète Jean K.', typeName: 'Prophète'),
      branchId: 'b-1',
      branchName: 'Principale',
      org: OrgSummary(id: 'org-sv', name: 'Prophète Jean K.', slug: 'servant-sv-9'),
      durationSec: 1203,
      mediaKind: 'AUDIO',
      streamUrl: 'https://exemple.test/a.m4a',
    );
