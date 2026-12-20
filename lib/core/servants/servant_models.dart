// Serviteurs de Dieu : des personnes SANS église (pasteur, prophète…) avec une page publique et des
// abonnés. Modèles du contrat de l'API (docs/16-serviteurs.md).

import '../api/models.dart' show ServantRef;
import 'servant_channel_models.dart';

const servantNameMin = 2;
const servantNameMax = 80;
const servantBioMax = 1000;
const servantCityMax = 80;
const servantReportReasonMin = 3;
const servantReportReasonMax = 500;

/// Réseaux acceptés, dans l'ordre d'affichage.
const servantLinkKeys = ['facebook', 'youtube', 'instagram', 'tiktok', 'website'];

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

enum ServantStatus {
  pending('PENDING'),
  verified('VERIFIED'),
  rejected('REJECTED'),
  suspended('SUSPENDED');

  const ServantStatus(this.api);
  final String api;

  static ServantStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => pending);

  /// Le profil donne droit à l'onglet « Mon espace ».
  bool get hasSpace => this == verified || this == suspended;
}

/// Type de serviteur (Pasteur, Prophète…), géré par le Super Admin.
class ServantType {
  const ServantType({required this.id, required this.slug, required this.name, this.namePlural = '', this.iconKey = '', this.count});
  final String id;
  final String slug;
  final String name;
  final String namePlural;
  final String iconKey;

  /// Nombre de serviteurs validés (liste `/servant-types`).
  final int? count;

  factory ServantType.fromJson(Map<String, dynamic> j) => ServantType(
        id: (j['id'] ?? '') as String,
        slug: (j['slug'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        namePlural: (j['namePlural'] ?? j['name'] ?? '') as String,
        iconKey: (j['iconKey'] ?? '') as String,
        count: (j['count'] as num?)?.toInt(),
      );
}

/// Réseaux sociaux d'un serviteur (liens https).
Map<String, String> parseServantLinks(Object? raw) => {
      if (raw is Map)
        for (final k in servantLinkKeys)
          if (_str(raw[k]) != null) k: raw[k] as String,
    };

class ServantChurch {
  const ServantChurch({required this.id, required this.name});
  final String id;
  final String name;

  static ServantChurch? from(Object? v) => v is Map ? ServantChurch(id: (v['id'] ?? '') as String, name: (v['name'] ?? '') as String) : null;
}

/// Réponse de `GET /me/servant/eligibility`.
class ServantEligibility {
  const ServantEligibility({this.hasProfile = false, this.status, this.church, this.canApply = true});
  final bool hasProfile;
  final ServantStatus? status;

  /// Église où la personne dirige ou prêche : son ministère passe par cette église (web).
  final ServantChurch? church;
  final bool canApply;

  factory ServantEligibility.fromJson(Map<String, dynamic> j) => ServantEligibility(
        hasProfile: j['hasProfile'] == true,
        status: j['status'] == null ? null : ServantStatus.parse(j['status']),
        church: ServantChurch.from(j['church']),
        canApply: j['canApply'] != false,
      );
}

/// Identité (pièce + selfie) du serviteur.
class ServantIdentity {
  const ServantIdentity({this.status, this.source, this.note});

  /// `PENDING`, `VERIFIED`, `REJECTED` ; null : rien envoyé.
  final String? status;

  /// `SERVANT` ou `INTERCESSOR` (identité d'intercesseur reprise).
  final String? source;
  final String? note;

  bool get verified => status == 'VERIFIED';
  bool get pending => status == 'PENDING';
  bool get rejected => status == 'REJECTED';
  bool get fromIntercessor => source == 'INTERCESSOR';

  /// L'étape « identité » est inutile : déjà vérifiée (ici ou comme intercesseur).
  bool get canSkip => verified || fromIntercessor;

  /// Il reste à envoyer ou renvoyer l'identité.
  bool get needsSending => !canSkip && !pending;

  factory ServantIdentity.fromJson(Object? v) =>
      v is Map ? ServantIdentity(status: _str(v['status']), source: _str(v['source']), note: _str(v['note'])) : const ServantIdentity();
}

/// Mon profil de serviteur (`/me/servant`).
class ServantProfile {
  const ServantProfile({
    required this.id,
    required this.slug,
    required this.type,
    required this.displayName,
    this.bio = '',
    this.photoUrl,
    this.city,
    this.links = const {},
    this.countryName = '',
    this.status = ServantStatus.pending,
    this.verificationNote,
    this.suspensionReason,
    this.church,
    this.canRequestReactivation = false,
    this.reactivationRequestedAt,
    this.identity = const ServantIdentity(),
    this.followers = 0,
  });
  final String id;
  final String slug;
  final ServantType type;
  final String displayName;
  final String bio;
  final String? photoUrl;
  final String? city;
  final Map<String, String> links;
  final String countryName;
  final ServantStatus status;
  final String? verificationNote;

  /// `ADMIN` ou `CHURCH_ROLE`.
  final String? suspensionReason;
  final ServantChurch? church;
  final bool canRequestReactivation;
  final DateTime? reactivationRequestedAt;
  final ServantIdentity identity;
  final int followers;

  bool get verified => status == ServantStatus.verified;
  bool get suspended => status == ServantStatus.suspended;
  bool get suspendedForChurch => suspensionReason == 'CHURCH_ROLE';

  factory ServantProfile.fromJson(Map<String, dynamic> j) {
    final country = j['country'];
    final stats = j['stats'];
    return ServantProfile(
      id: (j['id'] ?? '') as String,
      slug: (j['slug'] ?? '') as String,
      type: j['type'] is Map ? ServantType.fromJson(Map<String, dynamic>.from(j['type'] as Map)) : const ServantType(id: '', slug: '', name: ''),
      displayName: (j['displayName'] ?? '') as String,
      bio: (j['bio'] ?? '') as String,
      photoUrl: _str(j['photoUrl']),
      city: _str(j['city']),
      links: parseServantLinks(j['links']),
      countryName: country is Map ? (country['name'] ?? '') as String : '',
      status: ServantStatus.parse(j['status']),
      verificationNote: _str(j['verificationNote']),
      suspensionReason: _str(j['suspensionReason']),
      church: ServantChurch.from(j['church']),
      canRequestReactivation: j['canRequestReactivation'] == true,
      reactivationRequestedAt: _date(j['reactivationRequestedAt']),
      identity: ServantIdentity.fromJson(j['identity']),
      followers: stats is Map ? _int(stats['followers']) : 0,
    );
  }
}

/// Demande de profil (`POST /me/servant`) ou modification (`PATCH`).
class ServantDraft {
  const ServantDraft({required this.typeId, required this.displayName, required this.bio, this.city, this.links = const {}});
  final String typeId;
  final String displayName;
  final String bio;
  final String? city;
  final Map<String, String> links;

  Map<String, dynamic> _fields() => {
        'typeId': typeId,
        'displayName': displayName.trim(),
        'bio': bio.trim(),
        'city': (city ?? '').trim().isEmpty ? null : city!.trim(),
        'links': {for (final e in links.entries) if (e.value.trim().isNotEmpty) e.key: e.value.trim()},
      };

  /// Corps de la demande : déclaration sur l'honneur comprise.
  Map<String, dynamic> toApplyJson() => {..._fields(), 'noChurch': true};

  Map<String, dynamic> toPatchJson() => _fields();
}

/// Carte d'un serviteur (annuaire) ; la page publique ajoute présentation et réseaux.
class PublicServant {
  const PublicServant({
    required this.id,
    required this.slug,
    required this.displayName,
    required this.type,
    this.photoUrl,
    this.city,
    this.countryName = '',
    this.verified = true,
    this.followers = 0,
    this.bio = '',
    this.links = const {},
    this.following = false,
    this.isMine = false,
    this.series = const [],
    this.podcasts = const [],
    this.teachingCount = 0,
  });
  final String id;
  final String slug;
  final String displayName;
  final ServantType type;
  final String? photoUrl;
  final String? city;
  final String countryName;
  final bool verified;
  final int followers;

  /// Ses séries et ses podcasts (au moins un message visible), page publique seulement.
  final List<ServantShelf> series;
  final List<ServantShelf> podcasts;

  /// Nombre de messages en ligne (`stats.teachings`).
  final int teachingCount;
  final String bio;
  final Map<String, String> links;
  final bool following;
  final bool isMine;

  /// Référence légère (nom, photo, type) : ce que le téléphone retient d'un serviteur suivi.
  ServantRef toRef() => ServantRef(id: id, slug: slug, displayName: displayName, photoUrl: photoUrl, typeName: type.name, verified: verified);

  /// « Abidjan, Côte d'Ivoire » (ce qui est connu).
  String get place => [?city, if (countryName.isNotEmpty) countryName].join(', ');

  PublicServant copyWith({bool? following, int? followers}) => PublicServant(
        id: id,
        slug: slug,
        displayName: displayName,
        type: type,
        photoUrl: photoUrl,
        city: city,
        countryName: countryName,
        verified: verified,
        followers: followers ?? this.followers,
        bio: bio,
        links: links,
        following: following ?? this.following,
        isMine: isMine,
        series: series,
        podcasts: podcasts,
        teachingCount: teachingCount,
      );

  factory PublicServant.fromJson(Map<String, dynamic> j) {
    final country = j['country'];
    return PublicServant(
      id: (j['id'] ?? '') as String,
      slug: (j['slug'] ?? '') as String,
      displayName: (j['displayName'] ?? '') as String,
      type: j['type'] is Map ? ServantType.fromJson(Map<String, dynamic>.from(j['type'] as Map)) : const ServantType(id: '', slug: '', name: ''),
      photoUrl: _str(j['photoUrl']),
      city: _str(j['city']),
      countryName: country is Map ? (country['name'] ?? '') as String : '',
      verified: j['verified'] != false,
      followers: _int(j['followers']),
      bio: (j['bio'] ?? '') as String,
      links: parseServantLinks(j['links']),
      following: j['following'] == true,
      isMine: j['isMine'] == true,
      series: _shelves(j['series']),
      podcasts: _shelves(j['podcasts']),
      teachingCount: j['stats'] is Map ? _int((j['stats'] as Map)['teachings']) : 0,
    );
  }
}

List<ServantShelf> _shelves(Object? v) => [
      if (v is List)
        for (final e in v)
          if (e is Map) ServantShelf.fromJson(Map<String, dynamic>.from(e)),
    ];

/// Résultat de follow / unfollow.
class ServantFollowResult {
  const ServantFollowResult({required this.following, required this.followers});
  final bool following;
  final int followers;
}
