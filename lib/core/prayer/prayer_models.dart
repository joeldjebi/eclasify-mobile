// Demandes de prière et mur de prière : modèles du contrat de l'API
// (eclasify-back/docs/prayer-api.md).
//
// Discrétion : le texte d'une demande n'est jamais journalisé ni mis dans une notification ;
// il n'existe qu'en mémoire, dans « Mes demandes » (et sa version publique sur le mur).

import '../i18n/i18n.dart';
import 'intercession_models.dart';

const prayerTextMax = 500;
const prayerTextMin = 3;
const prayerWallMax = 280;

/// Qui peut lire la demande.
enum PrayerVisibility {
  pastorOnly('PASTOR_ONLY'),
  prayerTeam('PRAYER_TEAM');

  const PrayerVisibility(this.api);
  final String api;

  static PrayerVisibility parse(Object? v) => v == 'PRAYER_TEAM' ? prayerTeam : pastorOnly;
}

enum PrayerChannel {
  call('CALL'),
  whatsapp('WHATSAPP');

  const PrayerChannel(this.api);
  final String api;

  static PrayerChannel? parse(Object? v) => switch (v) {
        'CALL' => call,
        'WHATSAPP' => whatsapp,
        _ => null,
      };
}

enum PrayerStatus {
  received('RECEIVED'),
  prayed('PRAYED'),
  answered('ANSWERED'),
  closed('CLOSED');

  const PrayerStatus(this.api);
  final String api;

  static PrayerStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => received);

  /// Encore ouverte : on peut la marquer exaucée ou la clore.
  bool get isOpen => this == received || this == prayed;

  String get label {
    final l = AppLanguage.l10n;
    return switch (this) {
      received => l.prayerStatusReceived,
      prayed => l.prayerStatusPrayed,
      answered => l.prayerStatusAnswered,
      closed => l.prayerStatusClosed,
    };
  }
}

/// Statut d'une publication du mur.
enum WallStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const WallStatus(this.api);
  final String api;

  static WallStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => pending);
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// Église qui peut recevoir une demande (suivie et vérifiée).
class PrayerChurch {
  const PrayerChurch({required this.id, required this.name, this.slug = ''});
  final String id;
  final String name;
  final String slug;

  factory PrayerChurch.fromJson(Map<String, dynamic> j) =>
      PrayerChurch(id: j['id'] as String, name: (j['name'] as String?) ?? '', slug: (j['slug'] as String?) ?? '');
}

/// Sujet d'une demande (un besoin) ; absent : « Autre ».
class PrayerNeed {
  const PrayerNeed({required this.slug, required this.label});
  final String slug;
  final String label;
}

/// Publication du fidèle sur le mur, vue depuis sa demande.
class PrayerWallLink {
  const PrayerWallLink({
    required this.id,
    required this.text,
    required this.anonymous,
    required this.status,
    this.rejectionReason,
    this.hidden = false,
    this.prayCount = 0,
  });
  final String id;
  final String text;
  final bool anonymous;
  final WallStatus status;
  final String? rejectionReason;
  final bool hidden;
  final int prayCount;

  PrayerWallLink copyWith({int? prayCount}) => PrayerWallLink(
        id: id,
        text: text,
        anonymous: anonymous,
        status: status,
        rejectionReason: rejectionReason,
        hidden: hidden,
        prayCount: prayCount ?? this.prayCount,
      );

  factory PrayerWallLink.fromJson(Map<String, dynamic> j) => PrayerWallLink(
        id: j['id'] as String,
        text: (j['text'] as String?) ?? '',
        anonymous: j['anonymous'] == true,
        status: WallStatus.parse(j['status']),
        rejectionReason: j['rejectionReason'] as String?,
        hidden: j['hidden'] == true,
        prayCount: _int(j['prayCount']),
      );
}

/// Une de mes demandes (GET /me/prayer-requests).
class PrayerRequest {
  const PrayerRequest({
    required this.id,
    required this.church,
    this.need,
    required this.text,
    this.visibility = PrayerVisibility.pastorOnly,
    this.anonymous = false,
    this.contactMe = false,
    this.contactChannel,
    this.status = PrayerStatus.received,
    this.prayedCount = 0,
    this.lastPrayedAt,
    this.answeredAt,
    this.closedAt,
    this.createdAt,
    this.wallPost,
    this.toIntercessors = false,
    this.intercessors = const [],
    this.committedCount = 0,
    this.maxIntercessors = 0,
    this.testimony,
    this.notifyOnPrayer = true,
  });
  final String id;

  /// Notification à chaque prière d'un intercesseur.
  final bool notifyOnPrayer;

  /// Mon témoignage d'exaucement.
  final PrayerTestimony? testimony;

  /// Église destinataire ; sans identifiant si la demande n'est adressée qu'aux intercesseurs.
  final PrayerChurch church;
  final PrayerNeed? need;
  final String text;
  final PrayerVisibility visibility;
  final bool anonymous;
  final bool contactMe;
  final PrayerChannel? contactChannel;
  final PrayerStatus status;
  final int prayedCount;
  final DateTime? lastPrayedAt;
  final DateTime? answeredAt;
  final DateTime? closedAt;
  final DateTime? createdAt;
  final PrayerWallLink? wallPost;

  /// Soumise aux intercesseurs (et ceux qui prient pour elle).
  final bool toIntercessors;
  final List<PrayerIntercessor> intercessors;

  /// Intercesseurs engagés / maximum autorisé.
  final int committedCount;
  final int maxIntercessors;

  bool get hasChurch => church.id.isNotEmpty;

  PrayerRequest copyWith({bool? notifyOnPrayer, PrayerStatus? status, int? prayedCount, DateTime? lastPrayedAt, PrayerWallLink? wallPost, bool dropWallPost = false}) =>
      PrayerRequest(
        id: id,
        church: church,
        need: need,
        text: text,
        visibility: visibility,
        anonymous: anonymous,
        contactMe: contactMe,
        contactChannel: contactChannel,
        status: status ?? this.status,
        prayedCount: prayedCount ?? this.prayedCount,
        lastPrayedAt: lastPrayedAt ?? this.lastPrayedAt,
        answeredAt: answeredAt,
        closedAt: closedAt,
        createdAt: createdAt,
        wallPost: dropWallPost ? null : (wallPost ?? this.wallPost),
        toIntercessors: toIntercessors,
        intercessors: intercessors,
        committedCount: committedCount,
        maxIntercessors: maxIntercessors,
        testimony: testimony,
        notifyOnPrayer: notifyOnPrayer ?? this.notifyOnPrayer,
      );

  factory PrayerRequest.fromJson(Map<String, dynamic> j) {
    final org = Map<String, dynamic>.from((j['organization'] as Map?) ?? const {});
    final need = j['need'];
    final wall = j['wallPost'];
    return PrayerRequest(
      id: j['id'] as String,
      church: PrayerChurch(id: (org['id'] as String?) ?? '', name: (org['name'] as String?) ?? '', slug: (org['slug'] as String?) ?? ''),
      need: need is Map ? PrayerNeed(slug: (need['slug'] as String?) ?? '', label: (need['label'] as String?) ?? '') : null,
      text: (j['text'] as String?) ?? '',
      visibility: PrayerVisibility.parse(j['visibility']),
      anonymous: j['anonymous'] == true,
      contactMe: j['contactMe'] == true,
      contactChannel: PrayerChannel.parse(j['contactChannel']),
      status: PrayerStatus.parse(j['status']),
      prayedCount: _int(j['prayedCount']),
      lastPrayedAt: _date(j['lastPrayedAt']),
      answeredAt: _date(j['answeredAt']),
      closedAt: _date(j['closedAt']),
      createdAt: _date(j['createdAt']),
      wallPost: wall is Map ? PrayerWallLink.fromJson(Map<String, dynamic>.from(wall)) : null,
      toIntercessors: j['toIntercessors'] == true,
      intercessors: [
        for (final i in (j['intercessors'] as List?) ?? const [])
          if (i is Map) PrayerIntercessor.fromJson(Map<String, dynamic>.from(i)),
      ],
      committedCount: _int(j['committedCount'] ?? j['prayedCount']),
      maxIntercessors: _int(j['maxIntercessors']),
      notifyOnPrayer: j['notifyOnPrayer'] != false,
      testimony: j['testimony'] is Map ? PrayerTestimony.fromJson(Map<String, dynamic>.from(j['testimony'] as Map)) : null,
    );
  }
}

/// Publication du mur (GET /prayer-wall, GET /prayer-wall/mine).
class WallPost {
  const WallPost({
    required this.id,
    required this.text,
    required this.displayName,
    required this.church,
    this.prayCount = 0,
    this.prayedByMe = false,
    this.mine = false,
    this.createdAt,
    this.status,
    this.rejectionReason,
    this.hidden = false,
    this.toIntercessors = false,
    this.intercessorsCount,
  });
  final String id;
  final String text;

  /// Demande aussi (ou seulement) confiée aux intercesseurs ; leur nombre quand il est connu.
  final bool toIntercessors;
  final int? intercessorsCount;

  /// Confiée aux intercesseurs seuls : pas d'église.
  bool get hasChurch => church.id.isNotEmpty;

  /// Prénom de l'auteur ou « Anonyme ».
  final String displayName;
  final PrayerChurch church;
  final int prayCount;
  final bool prayedByMe;
  final bool mine;
  final DateTime? createdAt;

  /// Seulement dans « mes publications ».
  final WallStatus? status;
  final String? rejectionReason;
  final bool hidden;

  WallPost copyWith({int? prayCount, bool? prayedByMe}) => WallPost(
        id: id,
        text: text,
        displayName: displayName,
        church: church,
        prayCount: prayCount ?? this.prayCount,
        prayedByMe: prayedByMe ?? this.prayedByMe,
        mine: mine,
        createdAt: createdAt,
        status: status,
        rejectionReason: rejectionReason,
        hidden: hidden,
        toIntercessors: toIntercessors,
        intercessorsCount: intercessorsCount,
      );

  factory WallPost.fromJson(Map<String, dynamic> j, {bool mine = false}) {
    final org = Map<String, dynamic>.from((j['organization'] as Map?) ?? const {});
    return WallPost(
      id: j['id'] as String,
      text: (j['text'] as String?) ?? '',
      displayName: (j['displayName'] as String?) ?? '',
      church: PrayerChurch(id: (org['id'] as String?) ?? '', name: (org['name'] as String?) ?? '', slug: (org['slug'] as String?) ?? ''),
      prayCount: _int(j['prayCount']),
      prayedByMe: j['prayedByMe'] == true,
      mine: mine || j['mine'] == true,
      createdAt: _date(j['createdAt']),
      status: j['status'] == null ? null : WallStatus.parse(j['status']),
      rejectionReason: j['rejectionReason'] as String?,
      hidden: j['hidden'] == true,
      toIntercessors: j['toIntercessors'] == true,
      intercessorsCount: (j['intercessorsCount'] as num?)?.toInt(),
    );
  }
}

/// Numéro d'aide saisi par le Super Admin pour le pays du fidèle (jamais inventé par l'app).
class HelpLine {
  const HelpLine({required this.label, required this.phone});
  final String label;
  final String phone;

  factory HelpLine.fromJson(Map<String, dynamic> j) => HelpLine(label: (j['label'] as String?) ?? '', phone: (j['phone'] as String?) ?? '');
}

/// Demande à envoyer.
class PrayerDraft {
  const PrayerDraft({
    this.organizationId,
    this.needSlug,
    required this.text,
    this.visibility = PrayerVisibility.pastorOnly,
    this.anonymous = false,
    this.contactMe = false,
    this.contactChannel,
    this.shareOnWall = false,
    this.wallText,
    this.wallAnonymous,
    this.toIntercessors = false,
    this.intercessorConsent = false,
  });

  /// Facultatif si la demande n'est adressée qu'aux intercesseurs.
  final String? organizationId;
  final String? needSlug;
  final String text;
  final PrayerVisibility visibility;
  final bool anonymous;
  final bool contactMe;
  final PrayerChannel? contactChannel;
  final bool shareOnWall;
  final String? wallText;
  final bool? wallAnonymous;
  final bool toIntercessors;

  /// Consentement du fidèle à ce que des intercesseurs lisent le texte complet.
  final bool intercessorConsent;

  Map<String, dynamic> toJson() => {
        'organizationId': ?organizationId,
        'needSlug': needSlug,
        'text': text.trim(),
        'visibility': visibility.api,
        'anonymous': anonymous,
        // Le recontact est impossible en anonyme (400 côté API)
        'contactMe': contactMe && !anonymous,
        if (contactMe && !anonymous) 'contactChannel': (contactChannel ?? PrayerChannel.call).api,
        'shareOnWall': shareOnWall,
        if (shareOnWall) 'wallText': (wallText ?? '').trim(),
        if (shareOnWall) 'wallAnonymous': wallAnonymous ?? anonymous,
        'toIntercessors': toIntercessors,
        if (toIntercessors) 'intercessorConsent': intercessorConsent,
      };
}

/// Réponse à l'envoi d'une demande.
class PrayerSubmitResult {
  const PrayerSubmitResult({required this.id, this.wallPostId, this.wallPublished = false, this.distress = false, this.helpLines = const [], this.toIntercessors = false});
  final String id;

  /// Publication du mur déjà visible (publication automatique) ; sinon en attente de validation.
  final bool wallPublished;
  final bool toIntercessors;
  final String? wallPostId;

  /// Le texte évoque une grande détresse : l'app affiche un message d'aide.
  final bool distress;
  final List<HelpLine> helpLines;

  factory PrayerSubmitResult.fromJson(Map<String, dynamic> j) {
    final wall = j['wallPost'];
    return PrayerSubmitResult(
      id: (j['id'] as String?) ?? '',
      wallPostId: wall is Map ? wall['id'] as String? : null,
      wallPublished: wall is Map && wall['status'] == 'APPROVED',
      distress: j['distress'] == true,
      toIntercessors: j['toIntercessors'] == true,
      helpLines: [
        for (final l in (j['helpLines'] as List?) ?? const [])
          if (l is Map && (l['phone'] as String?)?.trim().isNotEmpty == true) HelpLine.fromJson(Map<String, dynamic>.from(l)),
      ],
    );
  }
}

/// Page d'une liste paginée par curseur.
class CursorPage<T> {
  const CursorPage(this.items, this.nextCursor);
  final List<T> items;
  final String? nextCursor;
}
