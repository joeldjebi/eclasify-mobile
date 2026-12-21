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
//
// Témoignages V2 (voir eclasify-back/docs/testimonies-v2.md) : trois formats (écrit, note vocale
// 2 min, vidéo verticale 90 s), droit de témoigner à 80 % d'écoute réelle (ou « présent au culte ») :
//   GET  /teachings/:id/testimony-eligibility, GET /series/:id/testimony-eligibility
//   POST /testimonies/media (multipart : format + file) → {id, status…}, puis
//   POST /teachings/:id/impact {…, format, mediaId, consentMedia, attendedService}
//   POST /series/:id/testimonies (même corps, + episodeId)
// Voix et vidéo : consentement obligatoire, jamais anonymes ; l'écoute réelle part avec
// PUT /me/progress/:id (listenedSec, voir core/player/listen_meter.dart).

import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import 'api_client.dart';
import 'catalog.dart';
import 'friendly_errors.dart';
import 'models.dart';
import '../i18n/i18n.dart';

/// Ce qu'un message a fait pour le fidèle.
enum ImpactReason {
  consoled('CONSOLED'),
  strengthened('STRENGTHENED'),
  freed('FREED'),
  movedForward('MOVED_FORWARD'),
  answered('ANSWERED');

  const ImpactReason(this.api);

  /// Code de l'API.
  final String api;

  /// Pastille du formulaire : « M'a consolé ».
  String get label {
    final l = AppLanguage.l10n;
    return switch (this) {
      consoled => l.impactReasonConsoledLabel,
      strengthened => l.impactReasonStrengthenedLabel,
      freed => l.impactReasonFreedLabel,
      movedForward => l.impactReasonMovedForwardLabel,
      answered => l.impactReasonAnsweredLabel,
    };
  }

  /// Carte témoignage : « Consolé ».
  String get short {
    final l = AppLanguage.l10n;
    return switch (this) {
      consoled => l.impactReasonConsoledShort,
      strengthened => l.impactReasonStrengthenedShort,
      freed => l.impactReasonFreedShort,
      movedForward => l.impactReasonMovedForwardShort,
      answered => l.impactReasonAnsweredShort,
    };
  }

  /// Répartition : « 1 consolé », « 12 consolés ».
  String countText(int count) {
    final l = AppLanguage.l10n;
    return switch (this) {
      consoled => l.impactReasonConsoledCount(count),
      strengthened => l.impactReasonStrengthenedCount(count),
      freed => l.impactReasonFreedCount(count),
      movedForward => l.impactReasonMovedForwardCount(count),
      answered => l.impactReasonAnsweredCount(count),
    };
  }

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

/// Format d'un témoignage : écrit, note vocale (2 min) ou vidéo verticale (90 s).
enum TestimonyFormat {
  text('TEXT'),
  voice('VOICE'),
  video('VIDEO');

  const TestimonyFormat(this.api);
  final String api;

  bool get isMedia => this != text;

  /// Durée maximale d'un enregistrement, en secondes (0 pour l'écrit).
  int get maxSeconds => switch (this) {
        text => 0,
        voice => voiceMaxSeconds,
        video => videoMaxSeconds,
      };

  /// Courte durée en dessous de laquelle un enregistrement est refusé côté app (« un peu court »).
  static const minRecordingSeconds = 3;

  static TestimonyFormat parse(Object? v) => values.where((f) => f.api == v).firstOrNull ?? text;
}

/// Note vocale : 2 minutes au plus ; vidéo : 90 secondes au plus (le serveur mesure lui-même).
const voiceMaxSeconds = 120;
const videoMaxSeconds = 90;

/// Taille maximale d'un envoi (octets) : 10 Mo pour la voix, 100 Mo pour la vidéo.
const voiceMaxBytes = 10 * 1024 * 1024;
const videoMaxBytes = 100 * 1024 * 1024;

/// Fichier d'une note vocale ou d'une vidéo publiée (lien signé temporaire).
class TestimonyMedia {
  const TestimonyMedia({required this.id, required this.format, this.status = 'READY', this.durationSec, this.url});
  final String id;
  final TestimonyFormat format;
  final String status;
  final int? durationSec;
  final String? url;

  static TestimonyMedia? parse(Object? v) {
    if (v is! Map) return null;
    final j = Map<String, dynamic>.from(v);
    return TestimonyMedia(
      id: (j['id'] as String?) ?? '',
      format: TestimonyFormat.parse(j['format']),
      status: (j['status'] as String?) ?? 'READY',
      durationSec: (j['durationSec'] as num?)?.toInt(),
      url: j['url'] as String?,
    );
  }
}

/// Réponse de POST /testimonies/media.
class UploadedMedia {
  const UploadedMedia({required this.id, required this.format, this.status = 'PROCESSING', this.durationSec});
  final String id;
  final TestimonyFormat format;
  final String status;
  final int? durationSec;

  factory UploadedMedia.fromJson(Map<String, dynamic> j) => UploadedMedia(
        id: (j['id'] as String?) ?? '',
        format: TestimonyFormat.parse(j['format']),
        status: (j['status'] as String?) ?? 'PROCESSING',
        durationSec: (j['durationSec'] as num?)?.toInt(),
      );
}

/// Droit de témoigner (GET /teachings/:id/testimony-eligibility, GET /series/:id/testimony-eligibility).
class TestimonyEligibility {
  const TestimonyEligibility({
    required this.eligible,
    this.listenedPercent = 0,
    this.requiredPercent = 80,
    this.reason = 'NOT_ENOUGH_LISTENED',
    this.hasTestimony = false,
    this.canClaimAttendance = false,
    this.episode,
  });
  final bool eligible;
  final int listenedPercent;
  final int requiredPercent;

  /// `ELIGIBLE`, `NOT_ENOUGH_LISTENED` ou `STAFF`.
  final String reason;
  final bool hasTestimony;
  final bool canClaimAttendance;

  /// Série : épisode retenu (le plus écouté en proportion).
  final ({String id, String title, int? episodeNumber, int listenedPercent})? episode;

  bool get isStaff => reason == 'STAFF';

  /// « Encore X % à écouter » : de 1 à 100.
  int get remainingPercent => (requiredPercent - listenedPercent).clamp(1, 100);

  factory TestimonyEligibility.fromJson(Map<String, dynamic> j) {
    final e = j['episode'];
    return TestimonyEligibility(
      eligible: (j['eligible'] as bool?) ?? false,
      listenedPercent: ((j['listenedPercent'] as num?)?.toInt() ?? 0).clamp(0, 100),
      requiredPercent: (j['requiredPercent'] as num?)?.toInt() ?? 80,
      reason: (j['reason'] as String?) ?? 'NOT_ENOUGH_LISTENED',
      hasTestimony: (j['hasTestimony'] as bool?) ?? false,
      canClaimAttendance: (j['canClaimAttendance'] as bool?) ?? false,
      episode: e is Map
          ? (
              id: (e['id'] as String?) ?? '',
              title: (e['title'] as String?) ?? '',
              episodeNumber: (e['episodeNumber'] as num?)?.toInt(),
              listenedPercent: (e['listenedPercent'] as num?)?.toInt() ?? 0,
            )
          : null,
    );
  }
}

/// Ce que le fidèle témoigne : un message, ou une série / un podcast (épisode le plus écouté).
class TestimonyTarget {
  const TestimonyTarget.teaching(Teaching this.teaching)
      : seriesId = null,
        seriesTitle = null;
  const TestimonyTarget.series({required String this.seriesId, this.seriesTitle}) : teaching = null;

  final Teaching? teaching;
  final String? seriesId;
  final String? seriesTitle;

  bool get isSeries => seriesId != null;
  String get id => seriesId ?? teaching!.id;
}

/// Mon témoignage sur un message.
class MyTestimony {
  const MyTestimony({
    required this.id,
    required this.text,
    required this.status,
    this.anonymous = false,
    this.rejectionReason,
    this.hidden = false,
    this.format = TestimonyFormat.text,
    this.media,
    this.attendedService = false,
  });
  final String id;

  /// Écrit, note vocale ou vidéo (`text` : légende facultative d'une voix / vidéo).
  final TestimonyFormat format;
  final TestimonyMedia? media;
  final bool attendedService;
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
        format: TestimonyFormat.parse(j['format']),
        media: TestimonyMedia.parse(j['media']),
        attendedService: (j['attendedService'] as bool?) ?? false,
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
        testimony: r.testimony == null || (text.isEmpty && !(d.format?.isMedia ?? false))
            ? null
            : MyTestimony(
                id: r.testimony!.id,
                text: text,
                status: r.testimony!.status,
                anonymous: d.anonymous && !(d.format?.isMedia ?? false),
                format: d.format ?? TestimonyFormat.text,
                media: d.media,
                attendedService: d.attendedService,
              ),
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
  const ImpactDraft({
    this.reasons = const [],
    this.testimony = '',
    this.anonymous = false,
    this.format,
    this.mediaId,
    this.media,
    this.consentMedia = false,
    this.keepMedia = false,
    this.attendedService = false,
    this.reactionOnly = false,
    this.episodeId,
  });
  final List<ImpactReason> reasons;
  final String testimony;
  final bool anonymous;

  /// null : écrit, sans préciser (comme avant la V2). `text` explicite : repasse un témoignage
  /// voix / vidéo en écrit.
  final TestimonyFormat? format;

  /// Fichier déjà envoyé par POST /testimonies/media (voix / vidéo).
  final String? mediaId;
  final TestimonyMedia? media;

  /// Consentement : « Ma voix / mon visage pourra être vu(e)… » (obligatoire avec un nouveau fichier).
  final bool consentMedia;

  /// Garde le fichier déjà joint au témoignage (rien de nouveau à envoyer).
  final bool keepMedia;

  /// « J'étais présent au culte » : débloque sans les 80 %.
  final bool attendedService;

  /// Droit de témoigner pas encore acquis : seule la réaction « m'a aidé » est envoyée.
  final bool reactionOnly;

  /// Série : épisode concerné (facultatif ; sinon le plus écouté).
  final String? episodeId;

  bool get isMedia => format?.isMedia ?? false;

  ImpactDraft copyWith({String? mediaId, TestimonyMedia? media}) => ImpactDraft(
        reasons: reasons,
        testimony: testimony,
        anonymous: anonymous,
        format: format,
        mediaId: mediaId ?? this.mediaId,
        media: media ?? this.media,
        consentMedia: consentMedia,
        keepMedia: keepMedia,
        attendedService: attendedService,
        reactionOnly: reactionOnly,
        episodeId: episodeId,
      );

  /// Corps de la requête. Témoignage vide : `null` (l'API retire alors un témoignage existant ;
  /// absent, elle le conserverait). Voix et vidéo : jamais anonyme, `consentMedia` obligatoire avec
  /// un nouveau fichier, légende facultative.
  Map<String, dynamic> toJson() {
    final reasonCodes = [for (final r in reasons) r.api];
    if (isMedia) {
      final caption = testimony.trim();
      return {
        'reasons': reasonCodes,
        'format': format!.api,
        if (!keepMedia) 'mediaId': mediaId,
        if (!keepMedia) 'consentMedia': true,
        if (caption.isNotEmpty) 'testimony': caption,
        if (attendedService) 'attendedService': true,
        'episodeId': ?episodeId,
      };
    }
    final text = reactionOnly ? '' : testimony.trim();
    return {
      'reasons': reasonCodes,
      'testimony': text.isEmpty ? null : text,
      if (text.isNotEmpty) 'anonymous': anonymous,
      if (text.isNotEmpty && format != null) 'format': format!.api,
      if (attendedService && !reactionOnly) 'attendedService': true,
      'episodeId': ?episodeId,
    };
  }

  /// Phrase d'aide si le formulaire n'est pas prêt, sinon null (le texte ne compte pas pour une voix / vidéo).
  String? get problem {
    final l = AppLanguage.l10n;
    if (reasons.length < impactMinReasons) return l.impactProblemMinReasons;
    if (reasons.length > impactMaxReasons) return l.impactProblemMaxReasons(impactMaxReasons);
    if (isMedia || reactionOnly) return null;
    final n = testimony.trim().length;
    if (n > 0 && n < testimonyMinLength) return l.impactProblemTooShort(testimonyMinLength - n);
    if (n > testimonyMaxLength) return l.impactProblemTooLong(testimonyMaxLength);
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
  const TestimonyPublic({
    required this.id,
    required this.text,
    required this.reasons,
    this.authorName,
    this.createdAt,
    this.teaching,
    this.format = TestimonyFormat.text,
    this.media,
    this.series,
  });
  final String id;

  /// Écrit, note vocale ou vidéo ; `text` vaut « » pour une voix / vidéo sans légende.
  final TestimonyFormat format;
  final TestimonyMedia? media;

  /// Série à laquelle le témoignage est rattaché (`teaching` = l'épisode concerné).
  final ({String id, String title})? series;

  bool get hasMedia => format.isMedia && media != null && (media!.url ?? '').isNotEmpty;
  final String text;
  final List<ImpactReason> reasons;

  /// Prénom ; null : anonyme (« Un fidèle »).
  final String? authorName;
  final DateTime? createdAt;
  final Teaching? teaching;

  String get displayName => (authorName ?? '').trim().isEmpty ? AppLanguage.l10n.testimonyAnonymousName : authorName!.trim();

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
      format: TestimonyFormat.parse(j['format']),
      media: TestimonyMedia.parse(j['media']),
      series: j['series'] is Map ? (id: ((j['series'] as Map)['id'] as String?) ?? '', title: ((j['series'] as Map)['title'] as String?) ?? '') : null,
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
      .where((t) => t.format.isMedia ? t.hasMedia : t.text.trim().isNotEmpty)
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
  final l = AppLanguage.l10n;
  if (v <= 0) return l.impactHelpedLabelNone;
  final separator = AppLanguage.current == 'en' ? ',' : '\u202f';
  final digits = v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => separator);
  return l.impactHelpedLabelCount(v, digits);
}

/// Titre de la section : « Ce message a aidé 14 personnes ».
String helpedTitle(int n) => AppLanguage.l10n.impactHelpedTitle(n);

/// Répartition, par nombre décroissant (raisons à 0 omises) : « 12 consolés », « 8 fortifiés ».
List<({ImpactReason reason, int count, String text})> reasonBreakdown(Map<ImpactReason, int> reasons) {
  final list = [
    for (final r in ImpactReason.values)
      if ((reasons[r] ?? 0) > 0) (reason: r, count: reasons[r]!),
  ]..sort((a, b) => b.count.compareTo(a.count));
  return [for (final x in list) (reason: x.reason, count: x.count, text: x.reason.countText(x.count))];
}

/// « Consolé · Fortifié ».
String reasonsShort(List<ImpactReason> reasons) => reasons.map((r) => r.short).join(' · ');

/// Statut de mon témoignage, en mots doux.
({String title, String detail}) testimonyStatusText(MyTestimony t) {
  final l = AppLanguage.l10n;
  return switch (t.status) {
    TestimonyStatus.approved when t.hidden => (title: l.testimonyStatusHiddenTitle, detail: l.testimonyStatusHiddenDetail),
    TestimonyStatus.approved => (title: l.testimonyStatusApprovedTitle, detail: l.testimonyStatusApprovedDetail),
    TestimonyStatus.rejected => (
        title: l.testimonyStatusRejectedTitle,
        detail: (t.rejectionReason ?? '').trim().isEmpty
            ? l.testimonyStatusRejectedDetail
            : l.testimonyStatusRejectedDetailReason(_sentence(t.rejectionReason!)),
      ),
    TestimonyStatus.pending => (title: l.testimonyStatusPendingTitle, detail: l.testimonyStatusPendingDetail),
  };
}

String _sentence(String s) {
  final v = s.trim();
  return RegExp(r'[.!?…]$').hasMatch(v) ? v : '$v.';
}

/// Remerciement après l'envoi.
String impactThanks(ImpactResult r) =>
    r.testimony != null ? AppLanguage.l10n.impactThanksTestimony : AppLanguage.l10n.impactThanksNoTestimony;

/// Messages de l'impact, dans la langue de l'app.
abstract final class ImpactMessages {
  static String get login => AppLanguage.l10n.impactMessageLogin;
  static String get staff => AppLanguage.l10n.impactMessageStaff;
  static String get rateLimited => AppLanguage.l10n.impactMessageRateLimited;
  static String get reported => AppLanguage.l10n.impactMessageReported;
  static String get removed => AppLanguage.l10n.impactMessageRemoved;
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
String get testimonyCharterFallback => AppLanguage.l10n.testimonyCharterFallback;

/// Rappel court de la charte, au-dessus du bouton « Envoyer ».
String get testimonyCharterReminder => AppLanguage.l10n.testimonyCharterReminder;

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

  /// Témoignage sur une série ou un podcast (rattaché à la série, avec l'épisode).
  Future<ImpactResult> submitSeries(String seriesId, ImpactDraft draft) async =>
      ImpactResult.fromJson(await api.post<Map<String, dynamic>>('/series/$seriesId/testimonies', draft.toJson()));

  /// Droit de témoigner sur un message (80 % réellement écoutés, vérifiés par le serveur).
  Future<TestimonyEligibility> eligibility(String teachingId) async =>
      TestimonyEligibility.fromJson(await api.get<Map<String, dynamic>>('/teachings/$teachingId/testimony-eligibility'));

  /// Droit de témoigner sur une série (un épisode écouté à 80 %).
  Future<TestimonyEligibility> seriesEligibility(String seriesId) async =>
      TestimonyEligibility.fromJson(await api.get<Map<String, dynamic>>('/series/$seriesId/testimony-eligibility'));

  /// Envoie la note vocale ou la vidéo (multipart) ; [onProgress] : part envoyée, de 0 à 1.
  Future<UploadedMedia> uploadMedia(TestimonyFormat format, String filePath,
      {required String contentType, void Function(double progress)? onProgress}) async {
    final data = await api.upload<Map<String, dynamic>>('/testimonies/media', filePath,
        contentType: contentType, fields: {'format': format.api}, onProgress: onProgress);
    return UploadedMedia.fromJson(data);
  }

  /// Retire mon « m'a aidé » (et mon témoignage) ; renvoie le nouveau total.
  Future<int> remove(String teachingId) async {
    final data = await api.delete<dynamic>('/teachings/$teachingId/impact');
    return data is Map ? (data['helpedCount'] as num?)?.toInt() ?? 0 : 0;
  }

  Future<TestimonyPage> testimonies(String teachingId, {String? cursor, int limit = 10}) async => TestimonyPage.fromJson(
      await api.get<Map<String, dynamic>>('/teachings/$teachingId/testimonies', query: {'cursor': cursor, 'limit': limit}));

  /// Témoignages publiés d'une série ou d'un podcast (tous ses épisodes).
  Future<TestimonyPage> seriesTestimonies(String seriesId, {String? cursor, int limit = 10}) async => TestimonyPage.fromJson(
      await api.get<Map<String, dynamic>>('/series/$seriesId/testimonies', query: {'cursor': cursor, 'limit': limit}));

  /// « Voir tout » de « Ce message a touché des vies » : tous les témoignages publiés, du plus récent au plus ancien.
  Future<TestimonyPage> all({String? cursor, int limit = 20}) async =>
      TestimonyPage.fromJson(await api.get<Map<String, dynamic>>('/testimonies', query: {'cursor': cursor, 'limit': limit}));

  /// Vitrine de l'accueil ; 11 demandés : le 11e, s'il existe, fait apparaître « Voir tout ».
  Future<List<TestimonyPublic>> featured({int limit = 11}) async =>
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

/// Premiers témoignages publiés d'une série ; vide si indisponible (la section se cache).
final seriesTestimoniesProvider = FutureProvider.autoDispose.family<List<TestimonyPublic>, String>((ref, seriesId) async {
  ref.watch(appLanguageProvider);
  try {
    return (await ref.read(impactRepositoryProvider).seriesTestimonies(seriesId, limit: 5)).items;
  } catch (e) {
    debugPrint('Témoignages de la série indisponibles : $e');
    return const [];
  }
});

/// « Ce message a touché des vies » (accueil) ; vide si indisponible : la section se cache.
final featuredTestimoniesProvider = FutureProvider<List<TestimonyPublic>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  try {
    return await ref.read(impactRepositoryProvider).featured();
  } catch (e) {
    debugPrint('Témoignages indisponibles : $e');
    return const [];
  }
});

/// Ordre des thèmes de « Pour ce que vous vivez » : aléatoire (surchargé par les tests).
final needsOrderProvider = Provider<List<Need> Function(List<Need>)>((ref) => (needs) => [...needs]..shuffle());

/// « Pour ce que vous vivez » (accueil) ; vide si indisponible : la section se cache.
final needsProvider = FutureProvider<List<Need>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  try {
    // « Pour ce que vous vivez » : thèmes dans un ordre aléatoire, tiré une fois par chargement
    // (lancement, changement de langue) puis stable : les onglets ne bougent pas sous le doigt
    return ref.read(needsOrderProvider)(await ref.read(impactRepositoryProvider).needs());
  } catch (e) {
    debugPrint('Besoins indisponibles : $e');
    return const [];
  }
});

/// Charte des témoignages (texte de repli si l'API ne répond pas).
final testimonyCharterProvider = FutureProvider<String>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  try {
    return await ref.read(impactRepositoryProvider).charter();
  } catch (_) {
    return testimonyCharterFallback;
  }
});

/// « Découvrir une église » : 12 églises tirées dans tout le catalogue, dans l'ordre aléatoire de
/// la visite (indépendant de la taille des églises ; nouveau à chaque ouverture de l'app).
final discoverChurchesProvider = FutureProvider<List<OrgSummary>>((ref) async {
  ref.watch(appLanguageProvider); // données traduites par l'API : rechargées au changement de langue
  final page = await ref.read(catalogProvider).organizations(limit: 12, seed: subSeed(ref.watch(catalogSeedProvider), 'eglises'));
  return page.items;
});
