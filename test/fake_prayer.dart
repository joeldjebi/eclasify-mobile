import 'dart:async';

import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/prayer/intercession_models.dart';
import 'package:eclesify/core/prayer/prayer_models.dart';
import 'package:eclesify/core/prayer/prayer_repository.dart';

/// API des demandes de prière factice : réponses du contrat simulées, appels enregistrés.
class FakePrayerRepository extends PrayerRepository {
  FakePrayerRepository({
    this.churchList = const [],
    this.needList = const [],
    List<PrayerRequest> mine = const [],
    this.wallPages = const [],
    List<WallPost> myPostList = const [],
    this.result = const PrayerSubmitResult(id: 'req-new'),
    this.submitError,
    this.mineError,
    this.wallError,
  })  : mineList = [...mine],
        myPostList = [...myPostList],
        super(ApiClient(TokenStore()));

  final List<PrayerChurch> churchList;
  final List<PrayerNeed> needList;
  final List<PrayerRequest> mineList;

  /// Pages successives du mur (curseurs « 1 », « 2 »…).
  final List<List<WallPost>> wallPages;
  final List<WallPost> myPostList;
  PrayerSubmitResult result;
  Object? submitError;
  Object? mineError;
  Object? wallError;

  /// Si défini, « Je prie » attend ce Completer (pour vérifier l'affichage optimiste).
  Completer<int>? prayGate;
  Object? prayError;

  final submitted = <PrayerDraft>[];
  final answeredIds = <String>[];
  final closedIds = <String>[];
  final deletedIds = <String>[];
  final prayedIds = <String>[];
  final reportedIds = <String>[];
  final removedPosts = <String>[];
  final wallOrgIds = <String?>[];
  final wallScopes = <String?>[];
  int mineCalls = 0;

  @override
  Future<List<PrayerChurch>> churches() async => churchList;

  @override
  Future<List<PrayerNeed>> needs() async => needList;

  @override
  Future<PrayerSubmitResult> submit(PrayerDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (submitError != null) throw submitError!;
    submitted.add(draft);
    return result;
  }

  @override
  Future<CursorPage<PrayerRequest>> mine({String? cursor, int limit = 20}) async {
    mineCalls++;
    if (mineError != null) throw mineError!;
    return CursorPage([...mineList], null);
  }

  @override
  Future<PrayerRequest> one(String id) async => mineList.firstWhere((r) => r.id == id, orElse: () => throw ApiException('Introuvable', 404));

  PrayerRequest _replace(String id, PrayerStatus status) {
    final i = mineList.indexWhere((r) => r.id == id);
    return mineList[i] = mineList[i].copyWith(status: status);
  }

  final answeredTestimonies = <TestimonyDraft?>[];
  final testimonyWrites = <String>[];

  @override
  Future<PrayerRequest> markAnswered(String id, {TestimonyDraft? testimony}) async {
    answeredIds.add(id);
    answeredTestimonies.add(testimony);
    final r = _replace(id, PrayerStatus.answered);
    if (testimony != null) _setTestimony(id, testimony);
    return mineList.firstWhere((x) => x.id == r.id);
  }

  void _setTestimony(String id, TestimonyDraft d) {
    final i = mineList.indexWhere((r) => r.id == id);
    final o = mineList[i];
    mineList[i] = PrayerRequest(
      id: o.id,
      church: o.church,
      text: o.text,
      status: o.status,
      createdAt: o.createdAt,
      toIntercessors: o.toIntercessors,
      intercessors: o.intercessors,
      testimony: PrayerTestimony(
        id: 't1',
        text: d.text.trim(),
        anonymous: d.anonymous,
        thanksNote: d.thanksNote,
        publicConsent: d.publicConsent,
        status: d.publicConsent ? TestimonyStatus.pending : null,
      ),
    );
  }

  /// Pages successives de l'historique (curseur « before » = index de la page suivante).
  List<List<PrayerLogEntry>> logPages = const [];
  Object? logError;
  Object? notifyError;
  final notifyCalls = <bool>[];

  @override
  Future<PrayerLogPage> prayerLog(String id, {String? before, int limit = 20}) async {
    if (logError != null) throw logError!;
    if (logPages.isEmpty) return const PrayerLogPage([], null);
    final i = before == null ? 0 : int.parse(before);
    return PrayerLogPage(logPages[i], i + 1 < logPages.length ? '${i + 1}' : null);
  }

  @override
  Future<PrayerRequest> setNotifyOnPrayer(String id, bool value) async {
    notifyCalls.add(value);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (notifyError != null) throw notifyError!;
    final i = mineList.indexWhere((r) => r.id == id);
    return mineList[i] = mineList[i].copyWith(notifyOnPrayer: value);
  }

  @override
  Future<void> createTestimony(String id, TestimonyDraft draft) async {
    testimonyWrites.add('create');
    _setTestimony(id, draft);
  }

  @override
  Future<void> updateTestimony(String id, TestimonyDraft draft) async {
    testimonyWrites.add('update');
    _setTestimony(id, draft);
  }

  @override
  Future<void> deleteTestimony(String id) async {
    testimonyWrites.add('delete');
    final i = mineList.indexWhere((r) => r.id == id);
    final o = mineList[i];
    mineList[i] = PrayerRequest(id: o.id, church: o.church, text: o.text, status: o.status, createdAt: o.createdAt);
  }

  @override
  Future<PrayerRequest> close(String id) async {
    closedIds.add(id);
    return _replace(id, PrayerStatus.closed);
  }

  /// Si défini, la suppression sans confirmation échoue (409 INTERCESSORS_ACTIVE).
  String? activeWarning;
  DateTime? deleteBlockedUntil;
  DateTime? eligibilityBlockedUntil;
  final deleteConfirms = <bool>[];

  @override
  Future<DateTime?> blockedUntil() async => eligibilityBlockedUntil;

  @override
  Future<DateTime?> delete(String id, {bool confirm = false}) async {
    deleteConfirms.add(confirm);
    if (activeWarning != null && !confirm) {
      throw ApiException(activeWarning!, 409, {'errorCode': 'INTERCESSORS_ACTIVE', 'activeCommitments': 2, 'penaltyDays': 5});
    }
    deletedIds.add(id);
    mineList.removeWhere((r) => r.id == id);
    return deleteBlockedUntil;
  }

  @override
  Future<CursorPage<WallPost>> wall({String? organizationId, String? scope, String? cursor, int limit = 20}) async {
    wallOrgIds.add(organizationId);
    wallScopes.add(scope);
    if (wallError != null) throw wallError!;
    if (wallPages.isEmpty) return const CursorPage([], null);
    final i = cursor == null ? 0 : int.parse(cursor);
    return CursorPage(wallPages[i], i + 1 < wallPages.length ? '${i + 1}' : null);
  }

  @override
  Future<List<WallPost>> myPosts() async => [...myPostList];

  @override
  Future<int> pray(String postId) async {
    prayedIds.add(postId);
    if (prayGate != null) return prayGate!.future;
    if (prayError != null) throw prayError!;
    return 8;
  }

  @override
  Future<void> reportPost(String postId, {String? reason}) async => reportedIds.add(postId);

  @override
  Future<void> removePost(String postId) async => removedPosts.add(postId);
}
