// Intercesseurs : des fidèles validés par le Super Admin prient pour les demandes d'autres fidèles.
// Modèles du contrat de l'API (eclasify-back/docs/intercesseurs.md).
//
// Discrétion : le texte complet d'un sujet n'est visible que d'un intercesseur validé ; il n'est
// ni journalisé ni mis dans une notification. Le numéro du fidèle n'est jamais partagé.

import 'prayer_models.dart';

const intercessorNameMin = 2;
const intercessorNameMax = 80;
const intercessorBioMax = 500;
const commitNoteMax = 280;
const commitDaysMax = 40;
const commitTimesMax = 3;
const reportReasonMin = 3;
const reportReasonMax = 500;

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
  });
  final String id;
  final String displayName;
  final String? photoUrl;
  final String? churchName;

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
  });
  final String id;
  final String text;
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
    );
  }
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
