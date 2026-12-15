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
  }) : super(ApiClient(TokenStore()));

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
      testimony: body['testimony'] != null
          ? (id: 'tm-new', status: TestimonyStatus.pending)
          : null,
    );
  }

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
  Future<List<TestimonyPublic>> featured({int limit = 10}) async =>
      featuredItems;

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
}) => [
  impactRepositoryProvider.overrideWithValue(impact ?? FakeImpactRepository()),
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
