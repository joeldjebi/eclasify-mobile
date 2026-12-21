import 'package:eclesify/core/api/api_client.dart';
import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// « Ce message m'a aidé » sans réseau (l'API est développée en parallèle) : réponses du
/// contrat simulées, envois enregistrés.
class FakeImpactRepository extends ImpactRepository {
  FakeImpactRepository({
    this.summaryValue,
    this.pages = const [],
    this.featuredItems = const [],
    this.needsItems = const [],
    this.charterText,
    this.submitError,
    this.helpedAfter = 15,
    this.eligibilityValue = const TestimonyEligibility(eligible: true, listenedPercent: 100),
    this.seriesEligibilityValue = const TestimonyEligibility(eligible: true, listenedPercent: 100),
    this.uploadFailures = 0,
    this.uploadError,
    this.seriesItems = const [],
  }) : super(ApiClient(TokenStore()));

  /// Droit de témoigner simulé (GET /testimony-eligibility) ; null : l'API ne répond pas.
  final TestimonyEligibility? eligibilityValue;
  final TestimonyEligibility? seriesEligibilityValue;

  /// Nombre d'envois de fichier qui échouent (réseau faible) avant de réussir.
  int uploadFailures;
  final Object? uploadError;
  final List<TestimonyPublic> seriesItems;

  final uploads = <({TestimonyFormat format, String path, String contentType})>[];
  final eligibilityCalls = <String>[];
  final seriesSubmitted = <(String, Map<String, dynamic>)>[];
  var uploadAttempts = 0;

  /// null : GET /impact indisponible.
  final ImpactSummary? summaryValue;

  /// Pages de témoignages successives (curseurs « 1 », « 2 »…).
  final List<TestimonyPage> pages;
  final List<TestimonyPublic> featuredItems;
  final List<Need> needsItems;

  /// null : la charte ne répond pas (texte de repli).
  final String? charterText;
  final Object? submitError;
  final int helpedAfter;

  final submitted = <(String, Map<String, dynamic>)>[];
  final removed = <String>[];
  final reported = <(String, String?)>[];
  final cursors = <String?>[];

  @override
  Future<ImpactSummary> summary(String teachingId) async {
    final s = summaryValue;
    if (s == null) throw ApiException('indisponible', 404);
    return s;
  }

  @override
  Future<ImpactResult> submit(String teachingId, ImpactDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (submitError != null) throw submitError!;
    final body = draft.toJson();
    submitted.add((teachingId, body));
    return ImpactResult(
      helpedCount: helpedAfter,
      testimony: body['testimony'] != null || body['mediaId'] != null || body['keepMedia'] == true
          ? (id: 'tm-new', status: TestimonyStatus.pending)
          : null,
    );
  }

  @override
  Future<TestimonyEligibility> eligibility(String teachingId) async {
    eligibilityCalls.add(teachingId);
    final e = eligibilityValue;
    if (e == null) throw ApiException('indisponible', 503);
    return e;
  }

  @override
  Future<TestimonyEligibility> seriesEligibility(String seriesId) async {
    eligibilityCalls.add('series:$seriesId');
    final e = seriesEligibilityValue;
    if (e == null) throw ApiException('indisponible', 503);
    return e;
  }

  @override
  Future<UploadedMedia> uploadMedia(
    TestimonyFormat format,
    String filePath, {
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    uploadAttempts++;
    onProgress?.call(0.4);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (uploadError != null) throw uploadError!;
    if (uploadFailures > 0) {
      uploadFailures--;
      throw ApiException('Connexion perdue', 0);
    }
    onProgress?.call(1);
    uploads.add((format: format, path: filePath, contentType: contentType));
    return UploadedMedia(id: 'media-${uploads.length}', format: format);
  }

  @override
  Future<ImpactResult> submitSeries(String seriesId, ImpactDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (submitError != null) throw submitError!;
    seriesSubmitted.add((seriesId, draft.toJson()));
    return const ImpactResult(helpedCount: 1, testimony: (id: 'tm-series', status: TestimonyStatus.pending));
  }

  @override
  Future<TestimonyPage> seriesTestimonies(String seriesId, {String? cursor, int limit = 10}) async =>
      TestimonyPage(items: seriesItems);

  @override
  Future<int> remove(String teachingId) async {
    removed.add(teachingId);
    return helpedAfter - 1;
  }

  @override
  Future<TestimonyPage> testimonies(
    String teachingId, {
    String? cursor,
    int limit = 10,
  }) async {
    cursors.add(cursor);
    if (pages.isEmpty) return const TestimonyPage(items: []);
    final i = cursor == null ? 0 : int.parse(cursor);
    return pages[i.clamp(0, pages.length - 1)];
  }

  @override
  Future<List<TestimonyPublic>> featured({int limit = 11}) async =>
      featuredItems.take(limit).toList();

  /// « Voir tout » (GET /testimonies) : pages successives ; curseur = numéro de la page suivante.
  List<List<TestimonyPublic>> allPages = const [];
  final allCursors = <String?>[];

  @override
  Future<TestimonyPage> all({String? cursor, int limit = 20}) async {
    allCursors.add(cursor);
    if (allPages.isEmpty) return const TestimonyPage(items: []);
    final i = cursor == null ? 0 : int.parse(cursor);
    return TestimonyPage(items: allPages[i], nextCursor: i + 1 < allPages.length ? '${i + 1}' : null);
  }

  @override
  Future<void> report(String testimonyId, {String? reason}) async =>
      reported.add((testimonyId, reason));

  @override
  Future<List<Need>> needs() async => needsItems;

  @override
  Future<String> charter() async {
    final t = charterText;
    if (t == null) throw ApiException('indisponible', 503);
    return t;
  }
}

/// Surcharges de l'accueil réorganisé (impact, besoins, églises du jour, nouveautés) : aucun
/// appel réseau.
List<Override> impactOverrides({
  FakeImpactRepository? impact,
  List<OrgSummary> churches = const [],
  List<Teaching> recent = const [],
  List<Need> Function(List<Need>)? needsOrder,
}) => [
  impactRepositoryProvider.overrideWithValue(impact ?? FakeImpactRepository()),
  // Ordre des thèmes tel que reçu : tests reproductibles (l'app les mélange)
  needsOrderProvider.overrideWithValue(needsOrder ?? (needs) => needs),
  discoverChurchesProvider.overrideWith((ref) async => churches),
  recentTeachingsProvider.overrideWith((ref) async => recent),
];

/// Besoins de démonstration.
const sampleNeeds = [
  Need(
    slug: 'deuil',
    label: 'Je traverse un deuil',
    shortLabel: 'Deuil',
    icon: 'cloud',
    themeSlug: 'esperance',
  ),
  Need(
    slug: 'finances',
    label: 'Mes finances',
    icon: 'wallet',
    themeSlug: 'finances',
  ),
  Need(
    slug: 'famille',
    label: 'Ma famille',
    icon: 'users',
    themeSlug: 'famille-couple',
  ),
  Need(
    slug: 'autre',
    label: 'Autre chose',
    icon: 'inconnue',
    themeSlug: 'vie-chretienne',
  ),
];

/// Témoignage publié de démonstration.
TestimonyPublic sampleTestimony(
  String id, {
  Teaching? teaching,
  String? name = 'Aya',
  String? text,
  DateTime? at,
}) => TestimonyPublic(
  id: id,
  text:
      text ??
      'J’étais à bout après la perte de mon emploi. Ce message m’a redonné la paix et le courage de continuer.',
  reasons: const [ImpactReason.consoled, ImpactReason.strengthened],
  authorName: name,
  createdAt: at ?? DateTime.now().subtract(const Duration(days: 2)),
  teaching: teaching,
);
