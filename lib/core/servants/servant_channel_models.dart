// Phase 2 des serviteurs de Dieu : la chaîne (publier depuis l'app). Modèles du contrat
// `/me/servant/…` (docs/16-serviteurs.md, section « Serviteur : publier »).

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Longueurs acceptées par l'API.
const servantTitleMin = 2;
const servantTitleMax = 200;
const servantThemesMax = 3;

/// Nature du fichier envoyé.
enum ServantMediaKind {
  audio('AUDIO'),
  video('VIDEO'),
  image('IMAGE');

  const ServantMediaKind(this.api);
  final String api;

  static ServantMediaKind parse(Object? v) => values.firstWhere((k) => k.api == v, orElse: () => audio);
}

/// Limites de l'envoi, réglées par pays (`limits` de `GET /me/servant/channel`).
class ServantLimits {
  const ServantLimits({this.audioMaxSec = 5400, this.videoMaxSec = 1800, this.audioMaxBytes = 314572800, this.videoMaxBytes = 1073741824, this.imageMaxBytes = 5242880});
  final int audioMaxSec;
  final int videoMaxSec;
  final int audioMaxBytes;
  final int videoMaxBytes;
  final int imageMaxBytes;

  int maxSec(ServantMediaKind k) => k == ServantMediaKind.video ? videoMaxSec : audioMaxSec;
  int maxBytes(ServantMediaKind k) => switch (k) {
        ServantMediaKind.audio => audioMaxBytes,
        ServantMediaKind.video => videoMaxBytes,
        ServantMediaKind.image => imageMaxBytes,
      };

  /// Minutes entières (« 90 », « 30 ») pour les messages.
  int get audioMaxMinutes => (audioMaxSec / 60).round();
  int get videoMaxMinutes => (videoMaxSec / 60).round();

  factory ServantLimits.fromJson(Object? v) {
    if (v is! Map) return const ServantLimits();
    final b = v['maxBytes'];
    const d = ServantLimits();
    int pick(Object? x, int fallback) => x is num && x > 0 ? x.toInt() : fallback;
    return ServantLimits(
      audioMaxSec: pick(v['audioMaxSec'], d.audioMaxSec),
      videoMaxSec: pick(v['videoMaxSec'], d.videoMaxSec),
      audioMaxBytes: b is Map ? pick(b['audio'], d.audioMaxBytes) : d.audioMaxBytes,
      videoMaxBytes: b is Map ? pick(b['video'], d.videoMaxBytes) : d.videoMaxBytes,
      imageMaxBytes: b is Map ? pick(b['image'], d.imageMaxBytes) : d.imageMaxBytes,
    );
  }
}

class ServantChannelStats {
  const ServantChannelStats({this.followers = 0, this.listens = 0, this.teachings = 0, this.series = 0, this.podcasts = 0});
  final int followers;
  final int listens;
  final int teachings;
  final int series;
  final int podcasts;

  factory ServantChannelStats.fromJson(Object? v) => v is Map
      ? ServantChannelStats(
          followers: _int(v['followers']), listens: _int(v['listens']), teachings: _int(v['teachings']), series: _int(v['series']), podcasts: _int(v['podcasts']))
      : const ServantChannelStats();
}

/// État de ma chaîne : puis-je publier, limites, statistiques.
class ServantChannel {
  const ServantChannel({this.canPublish = false, this.reason, this.reasonMessage, this.limits = const ServantLimits(), this.stats = const ServantChannelStats()});
  final bool canPublish;

  /// `null` | `PENDING` | `REJECTED` | `SUSPENDED`.
  final String? reason;
  final String? reasonMessage;
  final ServantLimits limits;
  final ServantChannelStats stats;

  factory ServantChannel.fromJson(Map<String, dynamic> j) => ServantChannel(
        canPublish: j['canPublish'] == true,
        reason: _str(j['reason']),
        reasonMessage: _str(j['reasonMessage']),
        limits: ServantLimits.fromJson(j['limits']),
        stats: ServantChannelStats.fromJson(j['stats']),
      );
}

enum ServantMediaStatus {
  processing('PROCESSING'),
  ready('READY'),
  failed('FAILED');

  const ServantMediaStatus(this.api);
  final String api;
  static ServantMediaStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => processing);
}

/// Fichier envoyé (`POST /me/servant/media`, `GET /me/servant/media/:id`) ou média d'un enseignement.
class ServantMedia {
  const ServantMedia({required this.id, this.kind = ServantMediaKind.audio, this.status = ServantMediaStatus.processing, this.durationSec, this.sizeBytes, this.error, this.previewUrl});
  final String id;
  final ServantMediaKind kind;
  final ServantMediaStatus status;
  final int? durationSec;
  final int? sizeBytes;

  /// « Fichier illisible ou corrompu. » ou « Durée maximale dépassée ».
  final String? error;

  /// Lien signé (image).
  final String? previewUrl;

  bool get ready => status == ServantMediaStatus.ready;
  bool get failed => status == ServantMediaStatus.failed;

  factory ServantMedia.fromJson(Map<String, dynamic> j) => ServantMedia(
        id: (j['id'] ?? '') as String,
        kind: ServantMediaKind.parse(j['kind']),
        status: ServantMediaStatus.parse(j['status']),
        durationSec: (j['durationSec'] as num?)?.toInt(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt(),
        error: _str(j['error']),
        previewUrl: _str(j['previewUrl']),
      );
}

/// État d'un message dans « Mon espace » (champ `visibility` de l'API).
enum ServantVisibility {
  visible('VISIBLE'),
  processing('PROCESSING'),
  failed('FAILED'),
  draft('DRAFT'),
  archived('ARCHIVED'),
  hiddenByAdmin('HIDDEN_BY_ADMIN'),
  suspended('SUSPENDED');

  const ServantVisibility(this.api);
  final String api;
  static ServantVisibility parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => visible);
}

/// Série ou podcast d'un enseignement.
class ServantSeriesRef {
  const ServantSeriesRef({required this.id, required this.title, this.type = 'SERIES'});
  final String id;
  final String title;
  final String type;
  bool get isPodcast => type == 'PODCAST';

  static ServantSeriesRef? from(Object? v) => v is Map && v['id'] is String
      ? ServantSeriesRef(id: v['id'] as String, title: (v['title'] ?? '') as String, type: (v['type'] as String?) ?? 'SERIES')
      : null;
}

/// Un de mes messages (`/me/servant/teachings`).
class ServantTeaching {
  const ServantTeaching({
    required this.id,
    required this.title,
    this.description = '',
    this.language = 'fr',
    this.status = 'DRAFT',
    this.visibility = ServantVisibility.draft,
    this.publishedAt,
    this.createdAt,
    this.episodeNumber,
    this.commentsEnabled = true,
    this.hiddenByAdmin = false,
    this.adminHiddenReason,
    this.series,
    this.media,
    this.coverId,
    this.coverUrl,
    this.themes = const [],
    this.likes = 0,
    this.comments = 0,
    this.listens = 0,
  });
  final String id;
  final String title;
  final String description;
  final String language;

  /// `DRAFT` | `PUBLISHED` | `ARCHIVED`.
  final String status;
  final ServantVisibility visibility;
  final DateTime? publishedAt;
  final DateTime? createdAt;
  final int? episodeNumber;
  final bool commentsEnabled;
  final bool hiddenByAdmin;
  final String? adminHiddenReason;
  final ServantSeriesRef? series;
  final ServantMedia? media;
  final String? coverId;
  final String? coverUrl;
  final List<String> themes;
  final int likes;
  final int comments;
  final int listens;

  bool get isDraft => status == 'DRAFT';
  bool get isArchived => status == 'ARCHIVED';
  bool get isPublished => status == 'PUBLISHED';
  bool get isVideo => media?.kind == ServantMediaKind.video;

  /// Un brouillon peut être publié ; un archivé peut être republié.
  bool get canPublish => (isDraft || isArchived) && !hiddenByAdmin;

  /// Retirer de la publication : un message publié (même en traitement, sauf masqué).
  bool get canArchive => isPublished;

  /// Suppression : brouillons seulement.
  bool get canDelete => isDraft;

  factory ServantTeaching.fromJson(Map<String, dynamic> j) {
    final counts = j['counts'];
    final themes = j['themes'];
    return ServantTeaching(
      id: (j['id'] ?? '') as String,
      title: (j['title'] ?? '') as String,
      description: (j['description'] ?? '') as String,
      language: (j['language'] as String?) ?? 'fr',
      status: (j['status'] as String?) ?? 'DRAFT',
      visibility: ServantVisibility.parse(j['visibility']),
      publishedAt: _date(j['publishedAt']),
      createdAt: _date(j['createdAt']),
      episodeNumber: (j['episodeNumber'] as num?)?.toInt(),
      commentsEnabled: j['commentsEnabled'] != false,
      hiddenByAdmin: j['hiddenByAdmin'] == true,
      adminHiddenReason: _str(j['adminHiddenReason']),
      series: ServantSeriesRef.from(j['series']),
      media: j['media'] is Map ? ServantMedia.fromJson(Map<String, dynamic>.from(j['media'] as Map)) : null,
      coverId: _str(j['coverId']),
      coverUrl: _str(j['coverUrl']),
      themes: [
        if (themes is List)
          for (final t in themes)
            if (t is String) t else if (t is Map && t['name'] is String) t['name'] as String,
      ],
      likes: counts is Map ? _int(counts['likes']) : 0,
      comments: counts is Map ? _int(counts['comments']) : 0,
      listens: counts is Map ? _int(counts['listens']) : 0,
    );
  }
}

/// Une de mes séries ou un de mes podcasts.
class ServantSeries {
  const ServantSeries({required this.id, required this.title, this.description = '', this.type = 'SERIES', this.language, this.coverUrl, this.teachingCount = 0, this.publishedCount = 0});
  final String id;
  final String title;
  final String description;

  /// `SERIES` | `PODCAST`.
  final String type;
  final String? language;
  final String? coverUrl;

  /// Messages hors archivés ; une série ne se supprime que si elle est vide.
  final int teachingCount;
  final int publishedCount;

  bool get isPodcast => type == 'PODCAST';
  bool get isEmpty => teachingCount == 0;

  /// Épisodes en brouillon (ni en ligne ni archivés) : une série « en cours », à reprendre.
  int get draftCount => (teachingCount - publishedCount).clamp(0, teachingCount);

  factory ServantSeries.fromJson(Map<String, dynamic> j) => ServantSeries(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        type: (j['type'] as String?) ?? 'SERIES',
        language: _str(j['language']),
        coverUrl: _str(j['coverUrl']),
        teachingCount: _int(j['teachingCount']),
        publishedCount: _int(j['publishedCount']),
      );
}

/// Série ou podcast créé à la volée en publiant.
class NewServantSeries {
  const NewServantSeries({required this.type, required this.title, this.language});
  final String type;
  final String title;
  final String? language;

  Map<String, dynamic> toJson() => {'type': type, 'title': title.trim(), 'language': ?language};
}

/// Corps de `POST /me/servant/teachings`.
class ServantTeachingInput {
  const ServantTeachingInput({
    required this.title,
    required this.mediaId,
    required this.publish,
    this.description = '',
    this.language = 'fr',
    this.themeIds = const [],
    this.coverId,
    this.seriesId,
    this.newSeries,
    this.commentsEnabled = true,
  });
  final String title;
  final String mediaId;
  final bool publish;
  final String description;
  final String language;
  final List<String> themeIds;
  final String? coverId;
  final String? seriesId;
  final NewServantSeries? newSeries;
  final bool commentsEnabled;

  Map<String, dynamic> toJson() => {
        'title': title.trim(),
        'description': description.trim(),
        'language': language,
        'themeIds': themeIds,
        'mediaId': mediaId,
        'coverId': ?coverId,
        if (newSeries != null) 'newSeries': newSeries!.toJson() else 'seriesId': ?seriesId,
        'publish': publish,
        'commentsEnabled': commentsEnabled,
      };
}

/// Page publique d'un serviteur : une série ou un podcast.
class ServantShelf {
  const ServantShelf({required this.id, required this.title, this.type = 'SERIES', this.description = '', this.episodeCount = 0, this.coverUrl});
  final String id;
  final String title;
  final String type;
  final String description;
  final int episodeCount;
  final String? coverUrl;
  bool get isPodcast => type == 'PODCAST';

  factory ServantShelf.fromJson(Map<String, dynamic> j) => ServantShelf(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        type: (j['type'] as String?) ?? 'SERIES',
        description: (j['description'] ?? '') as String,
        episodeCount: _int(j['episodeCount']),
        coverUrl: _str(j['coverUrl'] ?? j['coverWideUrl']),
      );
}
