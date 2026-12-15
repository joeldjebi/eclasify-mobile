// Impact des enseignements (« Ce message m'a aidé ») et témoignages des fidèles.
//
// Le but : mettre en avant ce qu'un message a fait dans une vie plutôt que sa popularité.
//
// Contrat de l'API (/api/v1) :
//   POST   /teachings/:id/impact {reasons[1..3], testimony? (20..500), anonymous?}   (connecté)
//          → {helped: true, helpedCount, testimony: {id, status} | null}
//   DELETE /teachings/:id/impact                → {helped: false, helpedCount}
//   GET    /teachings/:id/impact                → {helpedCount, reasons: {CONSOLED: n, …},
//          mine: {reasons, testimony: {id, text, status, anonymous, rejectionReason?} | null} | null}
//   GET    /teachings/:id/testimonies?cursor&limit → {items: TestimonyPublic[], nextCursor}
//   GET    /testimonies/featured?limit=10       → {items: TestimonyPublic[]}
//   POST   /testimonies/:id/report {reason?}    → {reported: true}   (reason : texte libre ≤ 500)
//   GET    /catalog/needs?nonEmpty=true         → {items: [{slug, label, shortLabel, icon, themeSlug,
//                                                   themeName, teachingCount}]} (besoins non vides)
//   GET    /testimonies/charter                 → {text}
// TestimonyPublic = {id, text, reasons, author: {displayName}, anonymous, createdAt, teaching}.
// Écarts de l'API réelle (eclasify-back/src/testimonies) pris en compte : `testimony: null`
// retire le témoignage (absent : conservé) ; `mine.testimony.hidden` (publié puis mis en
// retrait) ; motif de signalement en texte libre ; `themeName` en plus dans /catalog/needs.
// Erreurs : 401 → se connecter ; 403 → équipe de l'église ; 429 → trop d'envois.

import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import 'api_client.dart';
import 'catalog.dart';
import 'friendly_errors.dart';
import 'models.dart';

/// Ce qu'un message a fait pour le fidèle.
enum ImpactReason {
  consoled('CONSOLED', 'M’a consolé', 'Consolé', 'consolé', 'consolés'),
  strengthened('STRENGTHENED', 'M’a fortifié', 'Fortifié', 'fortifié', 'fortifiés'),
  freed('FREED', 'M’a libéré', 'Libéré', 'libéré', 'libérés'),
  movedForward('MOVED_FORWARD', 'M’a fait avancer', 'A avancé', 'a avancé', 'ont avancé'),
  answered('ANSWERED', 'A répondu à ma question', 'Réponse trouvée', 'réponse trouvée', 'réponses trouvées');

  const ImpactReason(this.api, this.label, this.short, this.one, this.many);

  /// Code de l'API.
  final String api;

  /// Pastille du formulaire : « M'a consolé ».
  final String label;

  /// Carte témoignage : « Consolé ».
  final String short;

  /// Répartition : « 1 consolé », « 12 consolés ».
  final String one;
  final String many;

  static ImpactReason? parse(Object? v) => values.where((r) => r.api == v).firstOrNull;

  static List<ImpactReason> parseList(Object? v) =>
      ((v as List?) ?? const []).map(parse).whereType<ImpactReason>().toList();
}

const impactMinReasons = 1;
const impactMaxReasons = 3;
const testimonyMinLength = 20;
const testimonyMaxLength = 500;

/// Statut de relecture d'un témoignage par l'église.
enum TestimonyStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const TestimonyStatus(this.api);
  final String api;

  static TestimonyStatus parse(Object? v) => values.where((s) => s.api == v).firstOrNull ?? TestimonyStatus.pending;
}

/// Mon témoignage sur un message.
class MyTestimony {
  const MyTestimony({required this.id, required this.text, required this.status, this.anonymous = false, this.rejectionReason, this.hidden = false});
  final String id;
  final String text;
  final TestimonyStatus status;
  final bool anonymous;
  final String? rejectionReason;

  /// Publié mais retiré de l'affichage (signalements ou modération) — champ `hidden` de l'API.
  final bool hidden;

  factory MyTestimony.fromJson(Map<String, dynamic> j) => MyTestimony(
        id: (j['id'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        status: TestimonyStatus.parse(j['status']),
        anonymous: (j['anonymous'] as bool?) ?? false,
        rejectionReason: j['rejectionReason'] as String?,
        hidden: (j['hidden'] as bool?) ?? false,
      );
}

/// Mon « m'a aidé » : raisons choisies et témoignage éventuel.
class MyImpact {
  const MyImpact({required this.reasons, this.testimony});
  final List<ImpactReason> reasons;
  final MyTestimony? testimony;

  factory MyImpact.fromJson(Map<String, dynamic> j) => MyImpact(
        reasons: ImpactReason.parseList(j['reasons']),
        testimony: j['testimony'] is Map ? MyTestimony.fromJson(Map<String, dynamic>.from(j['testimony'] as Map)) : null,
      );
}

/// Résumé de l'impact d'un message (GET /teachings/:id/impact).
class ImpactSummary {
  const ImpactSummary({required this.helpedCount, this.reasons = const {}, this.mine});
  final int helpedCount;
  final Map<ImpactReason, int> reasons;

  /// null : pas encore aidé (ou invité).
  final MyImpact? mine;

  bool get helped => mine != null;

  factory ImpactSummary.fromJson(Map<String, dynamic> j) {
    final raw = (j['reasons'] as Map?) ?? const {};
    return ImpactSummary(
      helpedCount: (j['helpedCount'] as num?)?.toInt() ?? 0,
      reasons: {
        for (final e in raw.entries)
          if (ImpactReason.parse(e.key) != null && e.value is num) ImpactReason.parse(e.key)!: (e.value as num).toInt(),
      },
      mine: j['mine'] is Map ? MyImpact.fromJson(Map<String, dynamic>.from(j['mine'] as Map)) : null,
    );
  }

  Map<ImpactReason, int> _shift(List<ImpactReason> remove, List<ImpactReason> add) {
    final out = {...reasons};
    for (final r in remove) {
      out[r] = max(0, (out[r] ?? 0) - 1);
    }
    for (final r in add) {
      out[r] = (out[r] ?? 0) + 1;
    }
    return out;
  }

  /// Résumé après l'envoi (compteur de l'API, répartition et témoignage personnels).
  ImpactSummary saved(ImpactResult r, ImpactDraft d) {
    final text = d.testimony.trim();
    return ImpactSummary(
      helpedCount: r.helpedCount,
      reasons: _shift(mine?.reasons ?? const [], d.reasons),
      mine: MyImpact(
        reasons: d.reasons,
        testimony: r.testimony == null || text.isEmpty
            ? null
            : MyTestimony(id: r.testimony!.id, text: text, status: r.testimony!.status, anonymous: d.anonymous),
      ),
    );
  }

  /// Résumé après le retrait.
  ImpactSummary removed(int helpedCount) =>
      ImpactSummary(helpedCount: helpedCount, reasons: _shift(mine?.reasons ?? const [], const []));
}

/// Réponse de POST /teachings/:id/impact.
class ImpactResult {
  const ImpactResult({required this.helpedCount, this.testimony});
  final int helpedCount;
  final ({String id, TestimonyStatus status})? testimony;

  factory ImpactResult.fromJson(Map<String, dynamic> j) {
    final t = j['testimony'];
    return ImpactResult(
      helpedCount: (j['helpedCount'] as num?)?.toInt() ?? 0,
      testimony: t is Map ? (id: (t['id'] as String?) ?? '', status: TestimonyStatus.parse(t['status'])) : null,
    );
  }
}

/// Formulaire « Qu'est-ce que ce message a fait pour vous ? ».
class ImpactDraft {
  const ImpactDraft({this.reasons = const [], this.testimony = '', this.anonymous = false});
  final List<ImpactReason> reasons;
  final String testimony;
  final bool anonymous;

  /// Corps de la requête. Témoignage vide : `null` (l'API retire alors un témoignage existant ;
  /// absent, elle le conserverait).
  Map<String, dynamic> toJson() {
    final text = testimony.trim();
    return {
      'reasons': [for (final r in reasons) r.api],
      'testimony': text.isEmpty ? null : text,
      if (text.isNotEmpty) 'anonymous': anonymous,
    };
  }

  /// Phrase d'aide si le formulaire n'est pas prêt, sinon null.
  String? get problem {
    if (reasons.length < impactMinReasons) return 'Choisissez au moins une raison.';
    if (reasons.length > impactMaxReasons) return 'Choisissez $impactMaxReasons raisons au plus.';
    final n = testimony.trim().length;
    if (n > 0 && n < testimonyMinLength) {
      final left = testimonyMinLength - n;
      return 'Encore $left caractère${left > 1 ? 's' : ''} pour partager votre témoignage, ou laissez la zone vide.';
    }
    if (n > testimonyMaxLength) return '$testimonyMaxLength caractères au plus.';
    return null;
  }
}

/// Ajoute ou retire une raison (3 au plus : la sélection reste inchangée au-delà).
List<ImpactReason> toggleReason(List<ImpactReason> list, ImpactReason r) {
  if (list.contains(r)) return list.where((x) => x != r).toList();
  if (list.length >= impactMaxReasons) return list;
  return [...list, r];
}

/// Témoignage publié (cartes sous la prédication et à l'accueil).
class TestimonyPublic {
  const TestimonyPublic({required this.id, required this.text, required this.reasons, this.authorName, this.createdAt, this.teaching});
  final String id;
  final String text;
  final List<ImpactReason> reasons;

  /// Prénom ; null : anonyme (« Un fidèle »).
  final String? authorName;
  final DateTime? createdAt;
  final Teaching? teaching;

  String get displayName => (authorName ?? '').trim().isEmpty ? 'Un fidèle' : authorName!.trim();

  factory TestimonyPublic.fromJson(Map<String, dynamic> j) {
    Teaching? teaching;
    try {
      if (j['teaching'] is Map) teaching = Teaching.fromJson(Map<String, dynamic>.from(j['teaching'] as Map));
    } catch (_) {
      teaching = null; // prédication incomplète : la carte s'affiche sans elle
    }
    final author = j['author'];
    return TestimonyPublic(
      id: j['id'] as String,
      text: (j['text'] as String?) ?? '',
      reasons: ImpactReason.parseList(j['reasons']),
      authorName: author is Map ? author['displayName'] as String? : null,
      createdAt: j['createdAt'] is String ? DateTime.tryParse(j['createdAt'] as String)?.toLocal() : null,
      teaching: teaching,
    );
  }
}

/// Page de témoignages (pagination par curseur).
class TestimonyPage {
  const TestimonyPage({required this.items, this.nextCursor});
  final List<TestimonyPublic> items;
  final String? nextCursor;

  static List<TestimonyPublic> _items(Object? v) => ((v as List?) ?? const [])
      .whereType<Map>()
      .map((e) => TestimonyPublic.fromJson(Map<String, dynamic>.from(e)))
      .where((t) => t.text.trim().isNotEmpty)
      .toList();

  factory TestimonyPage.fromJson(Map<String, dynamic> j) =>
      TestimonyPage(items: _items(j['items']), nextCursor: j['nextCursor'] as String?);
}

/// Besoin (« Pour ce que vous vivez ») : onglet de l'accueil, ses messages sont ceux du thème
/// [themeSlug] (« Voir tout » ouvre la page du thème).
class Need {
  const Need({
    required this.slug,
    required this.label,
    required this.themeSlug,
    this.shortLabel,
    this.icon,
    this.themeName,
    this.teachingCount,
  });
  final String slug;
  final String label;
  final String? shortLabel;
  final String? icon;
  final String themeSlug;
  final String? themeName;

  /// Messages publiés et visibles du thème (null : inconnu, ancienne API).
  final int? teachingCount;

  /// Libellé court de l'onglet (« Deuil »), sinon le libellé complet.
  String get tabLabel => (shortLabel ?? '').trim().isEmpty ? label : shortLabel!.trim();

  factory Need.fromJson(Map<String, dynamic> j) => Need(
        slug: (j['slug'] as String?) ?? '',
        label: (j['label'] as String?) ?? '',
        shortLabel: j['shortLabel'] as String?,
        icon: j['icon'] as String?,
        themeSlug: (j['themeSlug'] as String?) ?? '',
        themeName: j['themeName'] as String?,
        teachingCount: (j['teachingCount'] as num?)?.toInt(),
      );
}

// ── Textes ─────────────────────────

/// Nom accessible du bouton : « Ce message m'a aidé, 14 personnes ».
String helpedLabel(int? n) {
  final v = n ?? 0;
  if (v <= 0) return 'Ce message m’a aidé';
  final digits = v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');
  return 'Ce message m’a aidé, $digits personne${v > 1 ? 's' : ''}';
}

/// Titre de la section : « Ce message a aidé 14 personnes ».
String helpedTitle(int n) => 'Ce message a aidé $n personne${n > 1 ? 's' : ''}';

/// Répartition, par nombre décroissant (raisons à 0 omises) : « 12 consolés », « 8 fortifiés ».
List<({ImpactReason reason, int count, String text})> reasonBreakdown(Map<ImpactReason, int> reasons) {
  final list = [
    for (final r in ImpactReason.values)
      if ((reasons[r] ?? 0) > 0) (reason: r, count: reasons[r]!),
  ]..sort((a, b) => b.count.compareTo(a.count));
  return [for (final x in list) (reason: x.reason, count: x.count, text: '${x.count} ${x.count > 1 ? x.reason.many : x.reason.one}')];
}

/// « Consolé · Fortifié ».
String reasonsShort(List<ImpactReason> reasons) => reasons.map((r) => r.short).join(' · ');

/// Statut de mon témoignage, en mots doux.
({String title, String detail}) testimonyStatusText(MyTestimony t) => switch (t.status) {
      TestimonyStatus.approved when t.hidden => (
          title: 'Mis en retrait',
          detail: 'Votre témoignage n’est plus affiché pour le moment. Vous pouvez le reformuler ou le retirer.',
        ),
      TestimonyStatus.approved => (title: 'Publié', detail: 'Votre témoignage est visible sous ce message. Merci de l’avoir partagé.'),
      TestimonyStatus.rejected => (
          title: 'Non retenu',
          detail: (t.rejectionReason ?? '').trim().isEmpty
              ? 'L’église ne l’a pas publié cette fois. Vous pouvez le reformuler.'
              : 'L’église ne l’a pas publié : ${_sentence(t.rejectionReason!)} Vous pouvez le reformuler.',
        ),
      TestimonyStatus.pending => (title: 'En relecture', detail: 'L’église relit votre témoignage avant de le publier.'),
    };

String _sentence(String s) {
  final v = s.trim();
  return RegExp(r'[.!?…]$').hasMatch(v) ? v : '$v.';
}

/// Remerciement après l'envoi.
String impactThanks(ImpactResult r) => r.testimony != null
    ? 'Merci ! Votre témoignage sera relu par l’église avant d’être publié.'
    : 'Merci ! Votre retour encourage l’église et ceux qui écouteront ce message.';

abstract final class ImpactMessages {
  static const login = 'Connectez-vous pour dire ce que ce message a fait pour vous.';
  static const staff =
      'Vous faites partie de l’équipe de cette église : ce sont les fidèles qui disent ici ce que le message a fait pour eux. Merci pour votre service !';
  static const rateLimited = 'Vous avez déjà beaucoup partagé aujourd’hui, merci ! Réessayez un peu plus tard.';
  static const reported = 'Merci, l’équipe de l’église va regarder ce témoignage.';
  static const removed = 'C’est retiré. Vous pourrez revenir quand vous voulez.';
}

/// Message bienveillant pour une erreur de l'impact (401, 403 équipe, 429, sinon le message habituel).
String impactErrorText(Object e) {
  if (e is ApiException) {
    switch (e.status) {
      case 401:
        return ImpactMessages.login;
      case 403:
        return ImpactMessages.staff;
      case 429:
        return ImpactMessages.rateLimited;
    }
  }
  return friendlyMessage(e);
}

/// Charte des témoignages, si l'API ne répond pas.
const testimonyCharterFallback = '''Les témoignages sont là pour encourager. Avant de publier, gardez en tête ces quelques repères :
• Parlez de ce que le message a fait pour vous, avec vos mots, simplement.
• Respectez la vie privée : pas de nom, de numéro ni de détail qui permettrait de reconnaître quelqu’un.
• Pas de publicité, de lien, ni de propos blessants envers qui que ce soit.
• L’église relit chaque témoignage avant de le publier ; elle peut ne pas le retenir et vous en dira la raison.
• Vous pouvez publier anonymement : seul « Un fidèle » apparaîtra.
• Vous gardez la main : modifiez ou retirez votre témoignage à tout moment.''';

/// Rappel court de la charte, au-dessus du bouton « Envoyer ».
const testimonyCharterReminder =
    'Parlez de ce que le message a fait pour vous, sans nom ni détail qui permettrait de reconnaître quelqu’un. L’église relit avant de publier.';

// ── Mélange du jour ─────────────────────────

/// Clé du jour (« 2026-12-15 »), heure locale.
String dayKey(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

/// Mélange stable dans la journée (« Découvrir une église ») : indépendant de la taille ou de la
/// popularité, le même toute la journée, différent le lendemain. [key] identifie chaque élément
/// (l'ordre reçu de l'API n'influe pas sur le résultat).
List<T> dailyShuffle<T>(Iterable<T> items, String seed, String Function(T) key) {
  int hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  final out = [...items]..sort((a, b) => key(a).compareTo(key(b)));
  final rand = Random(hash(seed));
  for (var i = out.length - 1; i > 0; i--) {
    final j = rand.nextInt(i + 1);
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

// ── Accès à l'API ─────────────────────────

class ImpactRepository {
  ImpactRepository(this.api);
  final ApiClient api;

  Future<ImpactSummary> summary(String teachingId) async =>
      ImpactSummary.fromJson(await api.get<Map<String, dynamic>>('/teachings/$teachingId/impact'));

  Future<ImpactResult> submit(String teachingId, ImpactDraft draft) async =>
      ImpactResult.fromJson(await api.post<Map<String, dynamic>>('/teachings/$teachingId/impact', draft.toJson()));

  /// Retire mon « m'a aidé » (et mon témoignage) ; renvoie le nouveau total.
  Future<int> remove(String teachingId) async {
    final data = await api.delete<dynamic>('/teachings/$teachingId/impact');
    return data is Map ? (data['helpedCount'] as num?)?.toInt() ?? 0 : 0;
  }

  Future<TestimonyPage> testimonies(String teachingId, {String? cursor, int limit = 10}) async => TestimonyPage.fromJson(
      await api.get<Map<String, dynamic>>('/teachings/$teachingId/testimonies', query: {'cursor': cursor, 'limit': limit}));

  Future<List<TestimonyPublic>> featured({int limit = 10}) async =>
      TestimonyPage._items((await api.get<Map<String, dynamic>>('/testimonies/featured', query: {'limit': limit}))['items']);

  Future<void> report(String testimonyId, {String? reason}) =>
      api.post<dynamic>('/testimonies/$testimonyId/report', {'reason': ?reason});

  /// Besoins qui ont au moins un message (filtré par l'API, et ici par sécurité).
  Future<List<Need>> needs() async {
    final data = await api.get<Map<String, dynamic>>('/catalog/needs', query: {'nonEmpty': 'true'});
    return ((data['items'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Need.fromJson(Map<String, dynamic>.from(e)))
        .where((n) => n.label.isNotEmpty && n.themeSlug.isNotEmpty && (n.teachingCount ?? 1) > 0)
        .toList();
  }

  Future<String> charter() async {
    final data = await api.get<Map<String, dynamic>>('/testimonies/charter');
    final text = (data['text'] as String?)?.trim() ?? '';
    return text.isEmpty ? testimonyCharterFallback : text;
  }
}

final impactRepositoryProvider = Provider<ImpactRepository>((ref) => ImpactRepository(ref.read(apiProvider)));

/// Résumé de l'impact d'un message, rechargé à la connexion / déconnexion.
/// null : indisponible (hors ligne, API pas encore en production) : on s'appuie alors sur
/// le `helpedCount` du catalogue.
final impactSummaryProvider = FutureProvider.autoDispose.family<ImpactSummary?, String>((ref, teachingId) async {
  ref.watch(meProvider.select((m) => m?.id));
  try {
    return await ref.read(impactRepositoryProvider).summary(teachingId);
  } catch (e) {
    debugPrint('Impact indisponible : $e');
    return null;
  }
});

/// Résumés modifiés sur ce téléphone (après un envoi ou un retrait), prioritaires.
class ImpactOverridesNotifier extends Notifier<Map<String, ImpactSummary>> {
  @override
  Map<String, ImpactSummary> build() {
    ref.watch(meProvider.select((m) => m?.id)); // autre compte : on repart de l'API
    return {};
  }

  void set(String teachingId, ImpactSummary s) => state = {...state, teachingId: s};
}

final impactOverridesProvider = NotifierProvider<ImpactOverridesNotifier, Map<String, ImpactSummary>>(ImpactOverridesNotifier.new);

/// Impact affiché pour un message : modification locale, sinon l'API, sinon le catalogue.
ImpactSummary watchImpact(WidgetRef ref, Teaching t) {
  final local = ref.watch(impactOverridesProvider.select((m) => m[t.id]));
  if (local != null) return local;
  final remote = ref.watch(impactSummaryProvider(t.id)).value;
  return remote ?? ImpactSummary(helpedCount: t.helpedCount ?? 0);
}

/// Premiers témoignages publiés d'un message (section sous la prédication).
final teachingTestimoniesProvider = FutureProvider.autoDispose.family<TestimonyPage, String>(
  (ref, teachingId) => ref.read(impactRepositoryProvider).testimonies(teachingId),
);

/// « Ce message a touché des vies » (accueil) ; vide si indisponible : la section se cache.
final featuredTestimoniesProvider = FutureProvider<List<TestimonyPublic>>((ref) async {
  try {
    return await ref.read(impactRepositoryProvider).featured();
  } catch (e) {
    debugPrint('Témoignages indisponibles : $e');
    return const [];
  }
});

/// « Pour ce que vous vivez » (accueil) ; vide si indisponible : la section se cache.
final needsProvider = FutureProvider<List<Need>>((ref) async {
  try {
    return await ref.read(impactRepositoryProvider).needs();
  } catch (e) {
    debugPrint('Besoins indisponibles : $e');
    return const [];
  }
});

/// Charte des témoignages (texte de repli si l'API ne répond pas).
final testimonyCharterProvider = FutureProvider<String>((ref) async {
  try {
    return await ref.read(impactRepositoryProvider).charter();
  } catch (_) {
    return testimonyCharterFallback;
  }
});

/// « Découvrir une église » : un large échantillon du catalogue, mélangé selon la date du jour
/// (indépendant de la taille des églises), 12 au plus.
final discoverChurchesProvider = FutureProvider<List<OrgSummary>>((ref) async {
  final page = await ref.read(catalogProvider).organizations(limit: 60);
  return dailyShuffle(page.items, 'eglises-${dayKey(DateTime.now())}', (o) => o.id).take(12).toList();
});
