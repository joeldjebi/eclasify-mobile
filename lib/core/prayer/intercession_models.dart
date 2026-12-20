// Intercesseurs : des fidèles validés par le Super Admin prient pour les demandes d'autres fidèles.
// Modèles du contrat de l'API (eclasify-back/docs/intercesseurs.md).
//
// Discrétion : le texte complet d'un sujet n'est visible que d'un intercesseur validé ; il n'est
// ni journalisé ni mis dans une notification. Le numéro du fidèle n'est jamais partagé.

import '../api/impact.dart' show TestimonyFormat, TestimonyMedia, TestimonyPublic;
import 'prayer_models.dart';

const intercessorNameMin = 2;
const intercessorNameMax = 80;
const intercessorBioMax = 500;
const commitNoteMax = 280;
const commitDaysMax = 40;
const commitTimesMax = 3;
const reportReasonMin = 3;
const reportReasonMax = 500;
const testimonyMin = 10;
const testimonyMax = 1000;
const thanksNoteMax = 280;

/// Ville facultative affichée sous le témoignage publié.
const testimonyCityMax = 60;

/// Témoignage d'exaucement en note vocale ou en vidéo : format et fichier (URL temporaire).
mixin PrayerTestimonyMedia {
  String get id;
  String get text;
  TestimonyFormat get format;
  TestimonyMedia? get media;

  /// Nom affiché sous la vidéo et lu par VoiceOver.
  String get mediaAuthor => '';

  /// Voix ou vidéo prête à être écoutée / regardée.
  bool get hasMedia => format.isMedia && media != null && (media!.url ?? '').isNotEmpty;

  /// Le même témoignage, dans le format des lecteurs voix / vidéo des témoignages.
  TestimonyPublic get asPlayable =>
      TestimonyPublic(id: id, text: text, reasons: const [], authorName: mediaAuthor, format: format, media: media);
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;

List<String> _times(Object? v) => [for (final t in (v as List?) ?? const []) if (t is String) t];

enum IntercessorStatus {
  pending('PENDING'),
  verified('VERIFIED'),
  rejected('REJECTED'),
  suspended('SUSPENDED');

  const IntercessorStatus(this.api);
  final String api;

  static IntercessorStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => pending);
}

enum CommitMode {
  once('ONCE'),
  daily('DAILY');

  const CommitMode(this.api);
  final String api;

  static CommitMode parse(Object? v) => v == 'DAILY' ? daily : once;
}

enum CommitStatus {
  active('ACTIVE'),
  completed('COMPLETED'),
  withdrawn('WITHDRAWN');

  const CommitStatus(this.api);
  final String api;

  static CommitStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => active);
}

enum SlotState {
  prayed('PRAYED'),
  missed('MISSED'),
  upcoming('UPCOMING');

  const SlotState(this.api);
  final String api;

  static SlotState parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => upcoming);
}

/// Un créneau de prière (heure « HH:mm » et son état).
class PrayerSlot {
  const PrayerSlot({required this.time, this.state = SlotState.upcoming, this.open = false});
  final String time;
  final SlotState state;

  /// Pointable maintenant (de 30 min avant l'heure jusqu'à 3 h après).
  final bool open;

  factory PrayerSlot.fromJson(Map<String, dynamic> j) => PrayerSlot(time: (j['time'] as String?) ?? '', state: SlotState.parse(j['state']), open: j['open'] == true);
}

List<PrayerSlot> _slots(Object? v) => [for (final e in (v as List?) ?? const []) if (e is Map) PrayerSlot.fromJson(Map<String, dynamic>.from(e))];

class AttendanceDay {
  const AttendanceDay({required this.date, this.slots = const []});
  final String date;
  final List<PrayerSlot> slots;
}

/// Assiduité d'un intercesseur : créneaux prévus, échus, priés, manqués, taux (%).
class Attendance {
  const Attendance({this.planned = 0, this.due = 0, this.prayed = 0, this.missed = 0, this.rate, this.days = const []});
  final int planned;
  final int due;
  final int prayed;
  final int missed;
  final int? rate;

  /// Jour par jour (absent dans la liste de mes demandes).
  final List<AttendanceDay> days;

  bool get isEmpty => planned == 0;

  static Attendance? fromJson(Object? j) {
    if (j is! Map) return null;
    return Attendance(
      planned: _int(j['plannedSlots']),
      due: _int(j['dueSlots']),
      prayed: _int(j['prayedSlots']),
      missed: _int(j['missedSlots']),
      rate: (j['rate'] as num?)?.round(),
      days: [
        for (final d in (j['days'] as List?) ?? const [])
          if (d is Map) AttendanceDay(date: (d['date'] as String?) ?? '', slots: _slots(d['slots'])),
      ],
    );
  }
}

class IntercessorStats {
  const IntercessorStats({this.activeCommitments = 0, this.completedCommitments = 0, this.checkIns = 0, this.attendanceRate});
  final int activeCommitments;
  final int completedCommitments;
  final int checkIns;
  final int? attendanceRate;

  factory IntercessorStats.fromJson(Object? j) {
    final m = j is Map ? j : const {};
    return IntercessorStats(
      activeCommitments: _int(m['activeCommitments']),
      completedCommitments: _int(m['completedCommitments']),
      checkIns: _int(m['checkIns']),
      attendanceRate: (m['attendanceRate'] as num?)?.round(),
    );
  }
}

/// Mon profil d'intercesseur (GET/POST/PATCH /me/intercessor).
class Intercessor {
  const Intercessor({
    required this.id,
    required this.displayName,
    this.bio = '',
    this.photoUrl,
    this.church,
    this.timezone = '',
    this.status = IntercessorStatus.pending,
    this.verificationNote,
    this.stats = const IntercessorStats(),
  });
  final String id;
  final String displayName;
  final String bio;
  final String? photoUrl;
  final PrayerChurch? church;
  final String timezone;
  final IntercessorStatus status;

  /// Motif donné par Eclesify (refus ou suspension).
  final String? verificationNote;
  final IntercessorStats stats;

  bool get verified => status == IntercessorStatus.verified;

  factory Intercessor.fromJson(Map<String, dynamic> j) {
    final org = j['organization'];
    return Intercessor(
      id: (j['id'] as String?) ?? '',
      displayName: (j['displayName'] as String?) ?? '',
      bio: (j['bio'] as String?) ?? '',
      photoUrl: j['photoUrl'] as String?,
      church: org is Map ? PrayerChurch.fromJson(Map<String, dynamic>.from(org)) : null,
      timezone: (j['timezone'] as String?) ?? '',
      status: IntercessorStatus.parse(j['status']),
      verificationNote: j['verificationNote'] as String?,
      stats: IntercessorStats.fromJson(j['stats']),
    );
  }
}

/// Candidature à envoyer (POST /me/intercessor).
class IntercessorDraft {
  const IntercessorDraft({required this.displayName, this.bio = '', this.photoUrl, this.organizationId});
  final String displayName;
  final String bio;
  final String? photoUrl;
  final String? organizationId;

  Map<String, dynamic> toJson() => {
        'displayName': displayName.trim(),
        'bio': bio.trim(),
        if ((photoUrl ?? '').trim().isNotEmpty) 'photoUrl': photoUrl!.trim(),
        'organizationId': ?organizationId,
      };
}

/// Un intercesseur qui prie pour une de mes demandes (`intercessors[]` d'une demande).
class PrayerIntercessor {
  const PrayerIntercessor({
    required this.id,
    required this.displayName,
    this.photoUrl,
    this.churchName,
    this.timezone = '',
    this.mode = CommitMode.once,
    this.days = 1,
    this.times = const [],
    this.note,
    this.status = CommitStatus.active,
    this.inactive = false,
    this.checkIns = 0,
    this.lastCheckInAt,
    this.endReason,
    this.attendance,
    this.canOffer = false,
    this.offeredTotal = 0,
    this.nextSlotAt,
  });
  final String id;
  final String displayName;
  final String? photoUrl;
  final String? churchName;

  /// Prochain créneau de prière (heure locale de l'appareil).
  final DateTime? nextSlotAt;

  /// Le fidèle peut remercier cet intercesseur par une offrande (exaucée + témoignage).
  final bool canOffer;

  /// Offrandes réussies de cette demande à cet intercesseur.
  final int offeredTotal;

  /// ANSWERED, CLOSED, REQUEST_DELETED, EXPIRED, WITHDRAWN ou SUSPENDED pour un engagement terminé.
  final String? endReason;
  final Attendance? attendance;
  final String timezone;
  final CommitMode mode;
  final int days;
  final List<String> times;
  final String? note;
  final CommitStatus status;
  final bool inactive;
  final int checkIns;
  final DateTime? lastCheckInAt;

  factory PrayerIntercessor.fromJson(Map<String, dynamic> j) => PrayerIntercessor(
        id: (j['id'] as String?) ?? '',
        displayName: (j['displayName'] as String?) ?? '',
        photoUrl: j['photoUrl'] as String?,
        churchName: j['organizationName'] as String?,
        timezone: (j['timezone'] as String?) ?? '',
        mode: CommitMode.parse(j['mode']),
        days: _int(j['days']) == 0 ? 1 : _int(j['days']),
        times: _times(j['times']),
        note: j['note'] as String?,
        status: CommitStatus.parse(j['status']),
        inactive: j['inactive'] == true,
        checkIns: _int(j['checkIns']),
        lastCheckInAt: _date(j['lastCheckInAt']),
        endReason: j['endReason'] as String?,
        attendance: Attendance.fromJson(j['attendance']),
        canOffer: j['canOffer'] == true,
        offeredTotal: _int(j['offeredTotal']),
        nextSlotAt: _date(j['nextSlotAt']),
      );
}

/// Sujet de prière vu par un intercesseur validé.
class IntercessionSubject {
  const IntercessionSubject({
    required this.id,
    required this.text,
    this.need,
    this.anonymous = false,
    this.displayName = '',
    this.prayed = false,
    this.committedCount = 0,
    this.maxIntercessors = 0,
    this.full = false,
    this.answered = false,
    this.createdAt,
    this.testimony,
  });
  final String id;
  final String text;

  /// Témoignage d'exaucement du fidèle (sur un sujet exaucé).
  final SubjectTestimony? testimony;
  final PrayerNeed? need;
  final bool anonymous;
  final String displayName;

  /// Statut « PRAYED » (déjà portée en prière par l'église).
  final bool prayed;
  final int committedCount;
  final int maxIntercessors;
  final bool full;
  final bool answered;
  final DateTime? createdAt;

  factory IntercessionSubject.fromJson(Map<String, dynamic> j) {
    final need = j['need'];
    return IntercessionSubject(
      id: (j['id'] as String?) ?? '',
      text: (j['text'] as String?) ?? '',
      need: need is Map ? PrayerNeed(slug: (need['slug'] as String?) ?? '', label: (need['label'] as String?) ?? '') : null,
      anonymous: j['anonymous'] == true,
      displayName: (j['displayName'] as String?) ?? '',
      prayed: j['status'] == 'PRAYED',
      committedCount: _int(j['committedCount']),
      maxIntercessors: _int(j['maxIntercessors']),
      full: j['full'] == true,
      answered: j['answered'] == true,
      createdAt: _date(j['createdAt']),
      testimony: j['testimony'] is Map ? SubjectTestimony.fromJson(Map<String, dynamic>.from(j['testimony'] as Map)) : null,
    );
  }
}

/// Témoignage d'exaucement, vu par l'intercesseur.
class SubjectTestimony with PrayerTestimonyMedia {
  const SubjectTestimony(
      {required this.text, this.anonymous = false, this.displayName = '', this.thanksNote, this.city, this.format = TestimonyFormat.text, this.media});
  @override
  final String text;
  final bool anonymous;
  final String displayName;
  final String? thanksNote;
  final String? city;
  @override
  final TestimonyFormat format;
  @override
  final TestimonyMedia? media;
  @override
  String get id => media?.id ?? '';
  @override
  String get mediaAuthor => displayName;

  factory SubjectTestimony.fromJson(Map<String, dynamic> j) => SubjectTestimony(
        text: (j['text'] as String?) ?? '',
        anonymous: j['anonymous'] == true,
        displayName: (j['displayName'] as String?) ?? '',
        thanksNote: j['thanksNote'] as String?,
        city: _city(j['city']),
        format: TestimonyFormat.parse(j['format']),
        media: TestimonyMedia.parse(j['media']),
      );
}

/// Ville facultative du témoignage : null si absente ou vide.
String? _city(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

/// Mon engagement de prière pour un sujet.
class IntercessionCommitment {
  const IntercessionCommitment({
    required this.id,
    required this.subject,
    this.mode = CommitMode.once,
    this.days = 1,
    this.times = const [],
    this.note,
    this.startsAt,
    this.endsAt,
    this.status = CommitStatus.active,
    this.checkInsCount = 0,
    this.lastCheckInAt,
    this.checkedInToday = false,
    this.endReason,
    this.todaySlots = const [],
    this.attendance,
    this.requestRemoved = false,
  });
  final String id;
  final IntercessionSubject subject;
  final String? endReason;

  /// Créneaux du jour (prié, manqué, à venir).
  final List<PrayerSlot> todaySlots;
  final Attendance? attendance;

  /// Le fidèle a supprimé sa demande : « Sujet retiré par le fidèle ».
  final bool requestRemoved;
  final CommitMode mode;
  final int days;
  final List<String> times;
  final String? note;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final CommitStatus status;
  final int checkInsCount;
  final DateTime? lastCheckInAt;
  final bool checkedInToday;

  bool get active => status == CommitStatus.active;

  factory IntercessionCommitment.fromJson(Map<String, dynamic> j) {
    final req = j['request'];
    return IntercessionCommitment(
      id: (j['id'] as String?) ?? '',
      subject: IntercessionSubject.fromJson(req is Map ? Map<String, dynamic>.from(req) : const {}),
      mode: CommitMode.parse(j['mode']),
      days: _int(j['days']) == 0 ? 1 : _int(j['days']),
      times: _times(j['times']),
      note: j['note'] as String?,
      startsAt: _date(j['startsAt']),
      endsAt: _date(j['endsAt']),
      status: CommitStatus.parse(j['status']),
      checkInsCount: _int(j['checkInsCount']),
      lastCheckInAt: _date(j['lastCheckInAt']),
      checkedInToday: j['checkedInToday'] == true,
      endReason: j['endReason'] as String?,
      todaySlots: _slots(j['todaySlots']),
      attendance: Attendance.fromJson(j['attendance']),
      requestRemoved: j['requestRemoved'] == true || (req == null && j['endReason'] == 'REQUEST_DELETED'),
    );
  }
}

/// Créneaux choisis (création ou modification d'un engagement).
class CommitDraft {
  const CommitDraft({required this.mode, this.days = 1, required this.times, this.note});
  final CommitMode mode;
  final int days;
  final List<String> times;
  final String? note;

  Map<String, dynamic> toJson({bool patch = false}) {
    final n = (note ?? '').trim();
    return {
      'mode': mode.api,
      if (mode == CommitMode.daily) 'days': days,
      'times': times,
      if (patch) 'note': n.isEmpty ? null : n else if (n.isNotEmpty) 'note': n,
    };
  }
}

// ── Témoignage du fidèle (sur sa demande exaucée) ──

enum TestimonyStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const TestimonyStatus(this.api);
  final String api;

  static TestimonyStatus? parse(Object? v) => values.where((s) => s.api == v).firstOrNull;
}

class PrayerTestimony with PrayerTestimonyMedia {
  const PrayerTestimony({
    required this.id,
    required this.text,
    this.format = TestimonyFormat.text,
    this.media,
    this.anonymous = false,
    this.thanksNote,
    this.city,
    this.publicConsent = false,
    this.status,
    this.rejectionReason,
    this.hidden = false,
  });
  @override
  final String id;
  @override
  final String text;
  @override
  final TestimonyFormat format;
  @override
  final TestimonyMedia? media;
  final bool anonymous;
  final String? thanksNote;
  final String? city;
  final bool publicConsent;

  /// Null sans consentement de publication (témoignage privé).
  final TestimonyStatus? status;
  final String? rejectionReason;
  final bool hidden;

  /// Approuvé et publié : plus modifiable.
  bool get locked => publicConsent && status == TestimonyStatus.approved;

  factory PrayerTestimony.fromJson(Map<String, dynamic> j) => PrayerTestimony(
        id: (j['id'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        format: TestimonyFormat.parse(j['format']),
        media: TestimonyMedia.parse(j['media']),
        anonymous: j['anonymous'] == true,
        thanksNote: j['thanksNote'] as String?,
        city: _city(j['city']),
        publicConsent: j['publicConsent'] == true,
        status: TestimonyStatus.parse(j['status']),
        rejectionReason: j['rejectionReason'] as String?,
        hidden: j['hidden'] == true,
      );
}

class TestimonyDraft {
  const TestimonyDraft({
    required this.text,
    this.anonymous = false,
    this.thanksNote,
    this.city,
    this.publicConsent = false,
    this.format = TestimonyFormat.text,
    this.mediaId,
    this.consentMedia = false,
  });
  final String text;
  final bool anonymous;
  final String? thanksNote;

  /// Ville facultative, affichée sous le témoignage publié (« Marie · Abidjan »).
  final String? city;
  final bool publicConsent;

  /// Écrit, note vocale ou vidéo. Voix / vidéo : jamais anonyme ; [mediaId] (fichier envoyé par
  /// /testimonies/media) avec [consentMedia] ; sans [mediaId], le fichier déjà joint est gardé.
  final TestimonyFormat format;
  final String? mediaId;
  final bool consentMedia;

  Map<String, dynamic> toJson({bool patch = false}) {
    final t = (thanksNote ?? '').trim();
    final town = (city ?? '').trim();
    final media = format.isMedia;
    return {
      if (!media) 'text': text.trim(),
      'anonymous': media ? false : anonymous,
      'publicConsent': publicConsent,
      if (patch) 'thanksNote': t.isEmpty ? null : t else if (t.isNotEmpty) 'thanksNote': t,
      if (patch) 'city': town.isEmpty ? null : town else if (town.isNotEmpty) 'city': town,
      'format': format.api,
      if (media && mediaId != null) ...{'mediaId': mediaId, 'consentMedia': consentMedia},
    };
  }
}

// ── Pages publiques des intercesseurs ──

class PublicStats {
  const PublicStats({this.requestsCarried = 0, this.answered = 0, this.attendanceRate});
  final int requestsCarried;
  final int answered;
  final int? attendanceRate;

  factory PublicStats.fromJson(Object? j) {
    final m = j is Map ? j : const {};
    return PublicStats(requestsCarried: _int(m['requestsCarried']), answered: _int(m['answered']), attendanceRate: (m['attendanceRate'] as num?)?.round());
  }
}

class PublicTestimony with PrayerTestimonyMedia {
  const PublicTestimony(
      {required this.id, required this.text, this.displayName = '', this.city, this.createdAt, this.format = TestimonyFormat.text, this.media});
  @override
  final String id;
  @override
  final String text;
  final String displayName;
  final String? city;
  final DateTime? createdAt;
  @override
  final TestimonyFormat format;
  @override
  final TestimonyMedia? media;
  @override
  String get mediaAuthor => displayName;

  factory PublicTestimony.fromJson(Map<String, dynamic> j) => PublicTestimony(
        id: (j['id'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        format: TestimonyFormat.parse(j['format']),
        media: TestimonyMedia.parse(j['media']),
        displayName: (j['displayName'] as String?) ?? '',
        city: _city(j['city']),
        createdAt: _date(j['createdAt']),
      );
}

/// Bloc « Prière » de l'accueil : intercesseurs validés (nombre et quelques visages) et derniers
/// témoignages d'exaucement publics, tous intercesseurs confondus.
class PrayerHighlights {
  const PrayerHighlights({this.intercessorsTotal = 0, this.faces = const [], this.testimonies = const []});
  final int intercessorsTotal;
  final List<IntercessorFace> faces;
  final List<HighlightTestimony> testimonies;

  factory PrayerHighlights.fromJson(Map<String, dynamic> j) {
    final inter = j['intercessors'] is Map ? Map<String, dynamic>.from(j['intercessors'] as Map) : const <String, dynamic>{};
    List<Map<String, dynamic>> items(Object? raw) =>
        [for (final e in (raw as List?) ?? const []) if (e is Map) Map<String, dynamic>.from(e)];
    return PrayerHighlights(
      intercessorsTotal: _int(inter['total']),
      faces: items(inter['items']).map(IntercessorFace.fromJson).toList(),
      testimonies: items(j['testimonies']).map(HighlightTestimony.fromJson).where((t) => t.text.isNotEmpty).toList(),
    );
  }
}

class IntercessorFace {
  const IntercessorFace({required this.id, required this.displayName, this.photoUrl});
  final String id;
  final String displayName;
  final String? photoUrl;

  factory IntercessorFace.fromJson(Map<String, dynamic> j) => IntercessorFace(
        id: (j['id'] as String?) ?? '',
        displayName: (j['displayName'] as String?) ?? '',
        photoUrl: j['photoUrl'] as String?,
      );
}

class HighlightTestimony with PrayerTestimonyMedia {
  const HighlightTestimony(
      {required this.id,
      required this.text,
      this.displayName = '',
      this.city,
      this.createdAt,
      this.intercessorsCount = 0,
      this.format = TestimonyFormat.text,
      this.media});
  @override
  final String id;
  @override
  final String text;
  final String displayName;
  final String? city;
  final DateTime? createdAt;
  final int intercessorsCount;
  @override
  final TestimonyFormat format;
  @override
  final TestimonyMedia? media;
  @override
  String get mediaAuthor => displayName;

  factory HighlightTestimony.fromJson(Map<String, dynamic> j) => HighlightTestimony(
        id: (j['id'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        format: TestimonyFormat.parse(j['format']),
        media: TestimonyMedia.parse(j['media']),
        displayName: (j['displayName'] as String?) ?? '',
        city: _city(j['city']),
        createdAt: _date(j['createdAt']),
        intercessorsCount: _int(j['intercessorsCount']),
      );
}

/// Un intercesseur validé, tel que montré publiquement (annuaire et page publique).
class PublicIntercessor {
  const PublicIntercessor({
    required this.id,
    required this.displayName,
    this.photoUrl,
    this.bio = '',
    this.church,
    this.countryName = '',
    this.since,
    this.stats = const PublicStats(),
  });
  final String id;
  final String displayName;
  final String? photoUrl;
  final String bio;
  final PrayerChurch? church;
  final String countryName;
  final DateTime? since;
  final PublicStats stats;

  factory PublicIntercessor.fromJson(Map<String, dynamic> j) {
    final org = j['organization'];
    final country = j['country'];
    return PublicIntercessor(
      id: (j['id'] as String?) ?? '',
      displayName: (j['displayName'] as String?) ?? '',
      photoUrl: j['photoUrl'] as String?,
      bio: (j['bio'] as String?) ?? '',
      church: org is Map ? PrayerChurch.fromJson(Map<String, dynamic>.from(org)) : null,
      countryName: country is Map ? ((country['name'] as String?) ?? '') : '',
      since: _date(j['since']),
      stats: PublicStats.fromJson(j['stats']),
    );
  }
}

class PublicIntercessorDetail {
  const PublicIntercessorDetail({required this.profile, this.testimonies = const [], this.nextCursor});
  final PublicIntercessor profile;
  final List<PublicTestimony> testimonies;
  final String? nextCursor;
}

// ── Historique des prières d'une demande ──

enum PrayerLogType { committed, prayed, ended }

class PrayerLogEntry {
  const PrayerLogEntry({required this.id, required this.type, this.at, required this.intercessor, this.slotTime, this.endReason});
  final String id;
  final PrayerLogType type;
  final DateTime? at;
  final OfferingLogWho intercessor;

  /// Heure du créneau prié (« 21:00 »).
  final String? slotTime;
  final String? endReason;

  factory PrayerLogEntry.fromJson(Map<String, dynamic> j) {
    final i = j['intercessor'];
    final slot = j['slot'];
    return PrayerLogEntry(
      id: (j['id'] as String?) ?? '',
      type: switch (j['type']) { 'PRAYED' => PrayerLogType.prayed, 'ENDED' => PrayerLogType.ended, _ => PrayerLogType.committed },
      at: _date(j['at']),
      intercessor: i is Map ? OfferingLogWho(id: (i['id'] as String?) ?? '', displayName: (i['displayName'] as String?) ?? '', photoUrl: i['photoUrl'] as String?) : const OfferingLogWho(id: ''),
      slotTime: slot is Map ? slot['time'] as String? : null,
      endReason: j['endReason'] as String?,
    );
  }
}

class OfferingLogWho {
  const OfferingLogWho({required this.id, this.displayName = '', this.photoUrl});
  final String id;
  final String displayName;
  final String? photoUrl;
}

class PrayerLogPage {
  const PrayerLogPage(this.items, this.nextBefore);
  final List<PrayerLogEntry> items;
  final String? nextBefore;
}
