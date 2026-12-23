import 'package:eclesify/core/api/catalog.dart';
import 'package:eclesify/core/api/impact.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/core/storage/my_needs.dart';
import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/home/for_you.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_impact.dart';

Teaching _msg(String id, {String org = 'org-1', DateTime? at, String? servant}) => Teaching(
      id: id,
      publishedAt: at,
      servant: servant == null ? null : ServantRef(id: servant, slug: servant, displayName: 'Serviteur $servant'),
      title: 'Message $id',
      bibleReferences: const [],
      preacher: Person(id: 'p-1', firstName: 'Grâce', lastName: 'Bamba'),
      branchId: 'b-1',
      branchName: 'Cocody',
      org: OrgSummary(id: org, name: 'Église $org', slug: org),
      durationSec: 1800,
      mediaKind: 'AUDIO',
    );

/// Catalogue simulé : messages par thème et par église.
class _Catalog implements CatalogRepository {
  _Catalog(this.byTheme, this.byOrg);
  final Map<String, List<Teaching>> byTheme;
  final Map<String, List<Teaching>> byOrg;

  @override
  Future<Paginated<Teaching>> teachings(
      {String? organizationId, String? seriesId, String? preacherId, String? servantId, String? theme, String? search, String? seed, String? language, String? genre, int page = 1, int limit = 20, void Function()? onFresh}) async {
    final list = theme != null ? byTheme[theme] ?? const <Teaching>[] : byOrg[organizationId] ?? const <Teaching>[];
    return Paginated(items: list, total: list.length);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ProviderContainer> _container({Map<String, Object> values = const {}, List<Override> extra = const []}) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    needsProvider.overrideWith((ref) async => sampleNeeds),
    ...extra,
  ]);
  addTearDown(c.dispose);
  return c;
}

HistoryEntry _entry(String id, {bool completed = false}) =>
    HistoryEntry(id: id, title: id, orgId: 'org', orgName: 'Église', lastPlayedAt: DateTime(2026, 12, 1), completed: completed);

void main() {
  tearDown(() => MyNeedsNotifier.now = DateTime.now);

  group('Nouveautés des abonnements', () {
    final now = DateTime(2026, 12, 20);
    DateTime ago(int days) => now.subtract(Duration(days: days));
    // Fil chronologique reçu : l'église A publie beaucoup, B et le serviteur S un peu
    final feed = [
      _msg('a1', org: 'A', at: ago(1)),
      _msg('a2', org: 'A', at: ago(2)),
      _msg('a3', org: 'A', at: ago(3)),
      _msg('s1', org: 'X', servant: 'S', at: ago(4)),
      _msg('a4', org: 'A', at: ago(5)),
      _msg('b1', org: 'B', at: ago(6)),
      _msg('s2', org: 'X', servant: 'S', at: ago(9)),
      _msg('c1', org: 'C', at: ago(90)),
    ];
    String source(String id) => id.substring(0, 1);

    test('un message de chaque abonnement avant un deuxième, le plus récent de chacun', () {
      final out = followedShelf(feed, seed: 'graine', now: now).map((t) => t.id).toList();
      expect(out.length, feed.length);
      // Premier tour : a1, b1, s1 (récents) dans un ordre tiré au hasard, puis c1 (plus de 30 jours)
      expect(out.take(3).toSet(), {'a1', 'b1', 's1'});
      expect(out[3], 'c1');
      // Deuxième tour : a2 et s2 ; puis seule l'église A a encore des messages
      expect(out.sublist(4, 6).toSet(), {'a2', 's2'});
      expect(out.sublist(6), ['a3', 'a4']);
      // Le serviteur est un abonnement à part, même s'il publie dans l'église X
      expect(out.take(3).map(source).toSet(), {'a', 'b', 's'});
    });

    test('ordre stable pour une même visite, différent d’une visite à l’autre', () {
      List<String> run(String seed) => followedShelf(feed, seed: seed, now: now).take(3).map((t) => t.id).toList();
      expect(run('visite-1'), run('visite-1'));
      final orders = {for (var i = 0; i < 20; i++) run('visite-$i').join()};
      expect(orders.length, greaterThan(1));
    });

    test('messages écoutés jusqu’au bout à la fin ; pas de doublon', () {
      final out = followedShelf([...feed, feed.first], seed: 'g', now: now, history: [_entry('a1', completed: true), _entry('b1')])
          .map((t) => t.id)
          .toList();
      expect(out.last, 'a1');
      expect(out.where((id) => id == 'a1').length, 1);
      // L'église A reste au premier tour avec son message suivant ; b1 commencé seulement reste en place
      expect(out.take(3).toSet(), {'a2', 'b1', 's1'});
    });
  });

  test('besoins du fidèle en premier, dans l’ordre de son choix ; les autres ensuite', () {
    final ordered = myNeedsFirst(sampleNeeds, ['famille', 'deuil']);
    expect(ordered.map((n) => n.slug), ['famille', 'deuil', 'finances', 'autre']);
    expect(myNeedsFirst(sampleNeeds, const []), sampleNeeds);
  });

  test('puces du haut : thèmes des besoins du fidèle d’abord', () {
    final themes = [
      ThemeInfo(slug: 'foi', name: 'Foi'),
      ThemeInfo(slug: 'esperance', name: 'Espérance'),
      ThemeInfo(slug: 'famille-couple', name: 'Famille'),
    ];
    final mine = [sampleNeeds[2], sampleNeeds[0]]; // famille, deuil (→ espérance)
    expect(myThemesFirst(themes, mine).map((t) => t.slug), ['famille-couple', 'esperance', 'foi']);
  });

  test('messages déjà écoutés jusqu’au bout : après les autres, ordre gardé sinon', () {
    Teaching t(String id) => Teaching.fromJson({
          'id': id,
          'title': id,
          'mediaType': 'AUDIO',
          'preacher': {'id': 'p', 'firstName': 'Jean', 'lastName': 'K'},
          'branch': {'id': 'b', 'name': 'Centre', 'organization': {'id': 'o', 'name': 'Église', 'slug': 'eglise'}},
        });
    final list = [t('a'), t('b'), t('c')];
    final out = listenedLast(list, [_entry('a', completed: true), _entry('b')]);
    expect(out.map((x) => x.id), ['b', 'c', 'a']);
  });

  test('« Vivez-vous toujours ceci ? » 30 jours après le choix, puis 30 jours après la réponse', () async {
    final c = await _container();
    var now = DateTime(2026, 12, 1);
    MyNeedsNotifier.now = () => now;
    final n = c.read(myNeedsProvider.notifier);
    n.set(['deuil', 'deuil', 'finances']);
    expect(c.read(myNeedsProvider).slugs, ['deuil', 'finances']); // pas de doublon
    expect(c.read(myNeedsProvider).needsReview(now.add(const Duration(days: 29))), isFalse);
    now = now.add(const Duration(days: 30));
    expect(c.read(myNeedsProvider).needsReview(now), isTrue);
    n.dismissReview(); // croix : la question revient dans 30 jours
    expect(c.read(myNeedsProvider).needsReview(now.add(const Duration(days: 10))), isFalse);
    expect(c.read(myNeedsProvider).needsReview(now.add(const Duration(days: 30))), isTrue);
    n.confirm(); // « Oui, toujours »
    expect(c.read(myNeedsProvider).needsReview(now.add(const Duration(days: 29))), isFalse);
  });

  test('choix gardé sur le téléphone, et relu au prochain lancement', () async {
    final c = await _container();
    c.read(myNeedsProvider.notifier).add('deuil');
    final prefs = c.read(prefsProvider);
    final again = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(again.dispose);
    expect(again.read(myNeedsProvider).slugs, ['deuil']);
  });

  test('besoins choisis : ceux que l’API ne propose plus disparaissent', () async {
    final c = await _container();
    c.read(myNeedsProvider.notifier).set(['retire', 'famille']);
    await c.read(needsProvider.future);
    expect(c.read(myNeedListProvider).map((n) => n.slug), ['famille']);
  });

  test('cartes de l’accueil fermées : elles ne reviennent plus', () async {
    final c = await _container();
    c.read(dismissedHomeCardsProvider.notifier).dismiss(DismissedHomeCardsNotifier.follow);
    final again = ProviderContainer(overrides: [prefsProvider.overrideWithValue(c.read(prefsProvider))]);
    addTearDown(again.dispose);
    expect(again.read(dismissedHomeCardsProvider), {'follow'});
  });

  test('serviteur suivi sans compte : en attente, puis retiré proprement', () async {
    final c = await _container();
    const s = ServantRef(id: 'sv-1', slug: 'aime', displayName: 'Aimé Konan');
    final n = c.read(followedServantsProvider.notifier);
    n.set(s, true, local: true);
    expect(n.pending, ['sv-1']);
    // La liste du compte (sans lui) ne l'efface pas tant qu'il n'est pas envoyé
    n.replaceAll(const []);
    expect(c.read(followedServantsProvider).map((x) => x.id), ['sv-1']);
    n.set(s, false);
    expect(n.pending, isEmpty);
    expect(c.read(followedServantsProvider), isEmpty);
  });

  test('« Pour vous » : besoins et église écoutée mêlés, sans les messages déjà écoutés, avec leur raison', () async {
    final history = [
      HistoryEntry(id: 'e-1', title: 'e-1', orgId: 'org-2', orgName: 'Église Béthel', lastPlayedAt: DateTime(2026, 12, 2), completed: true),
    ];
    final c = await _container(
      values: {'eclesify.myNeeds': '{"slugs":["deuil"],"chosenAt":"2026-12-01T00:00:00.000"}'},
      extra: [
        playbackHistoryProvider.overrideWith(() => _History(history)),
        catalogProvider.overrideWithValue(_Catalog(
          {'esperance': [_msg('d-1'), _msg('d-2')]},
          {'org-2': [_msg('e-1', org: 'org-2'), _msg('e-2', org: 'org-2')]},
        )),
      ],
    );
    await c.read(needsProvider.future);
    final items = await c.read(forYouProvider.future);
    // À tour de rôle (d-1, e-1, d-2, e-2), puis e-1 retiré : déjà écouté
    expect(items.map((x) => x.teaching.id), ['d-1', 'd-2', 'e-2']);
    expect(items.first.reason, 'Vous vivez : Deuil');
    expect(items.last.reason, 'Vous avez écouté Église Béthel');
  });

  test('« Églises et serviteurs pour vous » : ceux qui publient sur les besoins, jamais ceux déjà suivis', () async {
    final c = await _container(
      values: {'eclesify.myNeeds': '{"slugs":["deuil"],"chosenAt":"2026-12-01T00:00:00.000"}'},
      extra: [
        catalogProvider.overrideWithValue(_Catalog({'esperance': [_msg('d-1', org: 'org-a'), _msg('d-2', org: 'org-b')]}, const {})),
        discoverChurchesProvider.overrideWith((ref) async => [OrgSummary(id: 'org-c', name: 'Église C', slug: 'c')]),
      ],
    );
    c.read(followsProvider.notifier).setAll([OrgSummary(id: 'org-b', name: 'Église B', slug: 'b')]);
    await c.read(needsProvider.future);
    final items = await c.read(discoverForYouProvider.future);
    expect(items.map((d) => d.org?.id), ['org-a', 'org-c']);
    expect(items.first.tag, 'Deuil');
    expect(items.last.tag, isNull);
  });
}

class _History extends PlaybackHistoryNotifier {
  _History(this.initial);
  final List<HistoryEntry> initial;
  @override
  List<HistoryEntry> build() => initial;
}
