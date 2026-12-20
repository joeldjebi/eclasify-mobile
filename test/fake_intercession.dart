import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/payments.dart';
import 'package:eclesify/core/prayer/offering_models.dart';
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
    this.directoryPages = const [],
    this.publicDetail,
    this.moreTestimonies = const [],
    this.walletData = const IntercessorWallet(),
    this.createdOffering,
    this.offeringStatuses = const ['SUCCEEDED'],
    this.kycError,
    this.highlightsData = const PrayerHighlights(),
  })  : commitmentList = [...commitments],
        super(ApiClient(TokenStore()));

  Intercessor? me;
  final List<List<IntercessionSubject>> subjectPages;
  final List<IntercessionCommitment> commitmentList;
  Object? commitError;
  Object? reportError;
  final List<List<PublicIntercessor>> directoryPages;
  final PublicIntercessorDetail? publicDetail;
  final List<PublicTestimony> moreTestimonies;
  final directoryQueries = <String>[];

  IntercessorWallet walletData;
  final IntercessorOffering? createdOffering;
  final List<String> offeringStatuses;
  Object? kycError;
  PrayerHighlights highlightsData;
  final offeringQuotes = <String>[];
  final createdRequests = <(String, OfferingRequest)>[];
  final kycSubmissions = <Map<String, String?>>[];
  final withdrawalRequests = <(int, String, String)>[];
  final cancelledWithdrawals = <String>[];
  int _statusCalls = 0;

  @override
  Future<PrayerHighlights> highlights() async => highlightsData;

  /// Pages demandées à « Voir tout » ; [allTestimonies] remplace les témoignages de l'accueil.
  final answeredPages = <int>[];
  List<HighlightTestimony>? allTestimonies;
  @override
  Future<({List<HighlightTestimony> items, int total})> answeredTestimonies({int page = 1, int limit = 20}) async {
    answeredPages.add(page);
    final all = allTestimonies ?? highlightsData.testimonies;
    return (items: all.skip((page - 1) * limit).take(limit).toList(), total: all.length);
  }

  @override
  Future<OfferingQuote> offeringQuote(String requestId, {required String intercessorId, required int amount, String? channel}) async {
    offeringQuotes.add('$intercessorId|$amount|$channel');
    return OfferingQuote(
      quote: SeedQuote(price: amount, serviceFee: (amount * 0.05).ceil(), total: amount + (amount * 0.05).ceil(), net: amount, feeBearer: 'PAYER'),
      minAmount: 100,
      maxAmount: 1000000,
    );
  }

  @override
  Future<IntercessorOffering> createOffering(String requestId, OfferingRequest request) async {
    createdRequests.add((requestId, request));
    return createdOffering ??
        IntercessorOffering(id: 'of1', status: 'PENDING', amount: request.amount, total: request.amount + (request.amount * 0.05).ceil(), paymentUrl: 'https://pay.exemple.test/x', intercessor: OfferingIntercessor(id: request.intercessorId, displayName: 'Paul K.'));
  }

  @override
  Future<IntercessorOffering> offering(String id) async {
    final status = offeringStatuses[_statusCalls < offeringStatuses.length ? _statusCalls : offeringStatuses.length - 1];
    _statusCalls++;
    return IntercessorOffering(id: id, status: status, amount: 1000, total: 1050, intercessor: const OfferingIntercessor(id: 'i1', displayName: 'Paul K.'));
  }

  @override
  Future<CursorPage<IntercessorOffering>> myOfferings({String? cursor, int limit = 20}) async => CursorPage([
        IntercessorOffering(id: 'o1', status: 'SUCCEEDED', amount: 2000, paidAt: DateTime.now(), intercessor: const OfferingIntercessor(id: 'i1', displayName: 'Paul K.')),
      ], null);

  @override
  Future<IntercessorWallet> wallet({String? cursor}) async => walletData;

  @override
  Future<IntercessorKyc> submitKyc({required String fullName, String? idType, required String idNumber, required String selfiePath}) async {
    if (kycError != null) throw kycError!;
    kycSubmissions.add({'fullName': fullName, 'idType': idType, 'idNumber': idNumber, 'selfie': selfiePath});
    return const IntercessorKyc(status: 'PENDING');
  }

  @override
  Future<WithdrawalQuote> withdrawalQuote(int amount) async => WithdrawalQuote(amount: amount, feeRate: 2, fee: (amount * 0.02).ceil(), net: amount - (amount * 0.02).ceil(), available: walletData.available);

  @override
  Future<WalletWithdrawal> requestWithdrawal({required int amount, required String phone, required String operator}) async {
    withdrawalRequests.add((amount, phone, operator));
    return const WalletWithdrawal(id: 'w9');
  }

  @override
  Future<void> cancelWithdrawal(String id) async => cancelledWithdrawals.add(id);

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
  Future<({List<PublicIntercessor> items, int total})> directory({String? q, String sort = 'answered', int page = 1, int limit = 20}) async {
    directoryQueries.add('$q|$sort|$page');
    final total = directoryPages.fold<int>(0, (n, p) => n + p.length);
    return (items: page <= directoryPages.length ? directoryPages[page - 1] : const <PublicIntercessor>[], total: total);
  }

  @override
  Future<PublicIntercessorDetail> publicProfile(String id) async => publicDetail!;

  @override
  Future<CursorPage<PublicTestimony>> publicTestimonies(String id, {String? cursor, int limit = 10}) async => CursorPage(moreTestimonies, null);

  @override
  Future<void> report(String intercessorId, String reason) async {
    if (reportError != null) throw reportError!;
    reports.add((intercessorId, reason));
  }
}
