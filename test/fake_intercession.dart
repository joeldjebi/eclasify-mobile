import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/prayer/intercession_models.dart';
import 'package:eclesify/core/prayer/intercession_repository.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';

/// API des intercesseurs factice : réponses du contrat simulées, appels enregistrés.
class FakeIntercessionRepository extends IntercessionRepository {
  FakeIntercessionRepository({
    this.me,
    this.subjectPages = const [],
    List<IntercessionCommitment> commitments = const [],
    this.commitError,
    this.reportError,
  })  : commitmentList = [...commitments],
        super(ApiClient(TokenStore()));

  Intercessor? me;
  final List<List<IntercessionSubject>> subjectPages;
  final List<IntercessionCommitment> commitmentList;
  Object? commitError;
  Object? reportError;

  final applied = <IntercessorDraft>[];
  final committed = <(String, CommitDraft)>[];
  final changed = <(String, CommitDraft)>[];
  final withdrawnIds = <String>[];
  final checkedIn = <String>[];
  final reports = <(String, String)>[];
  final needFilters = <String?>[];

  @override
  Future<Intercessor?> profile() async => me;

  @override
  Future<Intercessor> apply(IntercessorDraft draft) async {
    applied.add(draft);
    return me = Intercessor(id: 'ic-me', displayName: draft.displayName, bio: draft.bio, photoUrl: draft.photoUrl, status: IntercessorStatus.pending);
  }

  @override
  Future<CursorPage<IntercessionSubject>> subjects({String? need, String? cursor, int limit = 20}) async {
    needFilters.add(need);
    if (subjectPages.isEmpty) return const CursorPage([], null);
    final i = cursor == null ? 0 : int.parse(cursor);
    return CursorPage(subjectPages[i], i + 1 < subjectPages.length ? '${i + 1}' : null);
  }

  @override
  Future<IntercessionCommitment> commit(String requestId, CommitDraft draft) async {
    if (commitError != null) throw commitError!;
    committed.add((requestId, draft));
    final c = IntercessionCommitment(
      id: 'cm-${committed.length}',
      subject: subjectPages.expand((p) => p).firstWhere((s) => s.id == requestId),
      mode: draft.mode,
      days: draft.days,
      times: draft.times,
      note: draft.note,
    );
    commitmentList.insert(0, c);
    return c;
  }

  @override
  Future<List<IntercessionCommitment>> commitments() async => [...commitmentList];

  @override
  Future<IntercessionCommitment> updateCommitment(String id, CommitDraft draft) async {
    changed.add((id, draft));
    final i = commitmentList.indexWhere((c) => c.id == id);
    final o = commitmentList[i];
    return commitmentList[i] = IntercessionCommitment(id: id, subject: o.subject, mode: draft.mode, days: draft.days, times: draft.times, note: draft.note);
  }

  @override
  Future<void> withdraw(String id) async {
    withdrawnIds.add(id);
    commitmentList.removeWhere((c) => c.id == id);
  }

  @override
  Future<IntercessionCommitment> checkIn(String id, {String? time}) async {
    checkedIn.add(time == null ? id : '$id@$time');
    final i = commitmentList.indexWhere((c) => c.id == id);
    final o = commitmentList[i];
    return commitmentList[i] = IntercessionCommitment(
      id: id,
      subject: o.subject,
      mode: o.mode,
      days: o.days,
      times: o.times,
      checkInsCount: o.checkInsCount + 1,
      checkedInToday: true,
      todaySlots: [for (final s in o.todaySlots) s.time == time || (time == null && s == o.todaySlots.first) ? PrayerSlot(time: s.time, state: SlotState.prayed) : s],
    );
  }

  @override
  Future<void> report(String intercessorId, String reason) async {
    if (reportError != null) throw reportError!;
    reports.add((intercessorId, reason));
  }
}
