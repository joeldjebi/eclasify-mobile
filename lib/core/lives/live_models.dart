// Directs (lives) des églises diffusés sur YouTube, Facebook ou TikTok.
//
// Contrat de l'API (eclasify-back, module lives) :
//   GET /lives (?status=LIVE|SCHEDULED)    → { items: [LivePublic] }
//   GET /lives/:id                          → LivePublic
//   GET /organizations/:id/lives            → { items: [LivePublic] }
//   Catalogue : les organisations portent `isLive: boolean`.
//   Temps réel (Socket.IO, espace « /realtime ») : 'live.scheduled', 'live.started',
//   'live.updated' (LivePublic), 'live.ended' ({ id, organizationId }).

import '../api/models.dart';

/// Plateforme de diffusion d'un direct.
enum LivePlatform {
  youtube('YOUTUBE', 'YouTube'),
  facebook('FACEBOOK', 'Facebook'),
  tiktok('TIKTOK', 'TikTok');

  const LivePlatform(this.api, this.label);
  final String api;

  /// Nom affiché (« Regarder sur YouTube »).
  final String label;

  static LivePlatform? parse(Object? value) {
    for (final p in values) {
      if (p.api == value) return p;
    }
    return null;
  }
}

/// État d'un direct.
enum LiveStatus {
  scheduled('SCHEDULED'),
  live('LIVE'),
  ended('ENDED');

  const LiveStatus(this.api);
  final String api;

  static LiveStatus? parse(Object? value) {
    for (final s in values) {
      if (s.api == value) return s;
    }
    return null;
  }
}

/// Église qui diffuse le direct.
class LiveOrg {
  const LiveOrg({required this.id, required this.name, this.acronym, this.logoUrl, this.slug});
  final String id;
  final String name;

  /// Sigle (`sigle` dans l'API).
  final String? acronym;

  /// Lien temporaire (signé) vers le logo.
  final String? logoUrl;

  /// Adresse de la page de l'église, si l'API la fournit (sinon : église suivie ou catalogue).
  final String? slug;

  String get shortName => (acronym != null && acronym!.isNotEmpty) ? acronym! : name;

  factory LiveOrg.fromJson(Map<String, dynamic> j) => LiveOrg(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    acronym: (j['sigle'] ?? j['acronym']) as String?,
    logoUrl: j['logoUrl'] as String?,
    slug: j['slug'] as String?,
  );

  /// Résumé utilisable par le bouton « Suivre » et la liste des églises suivies.
  OrgSummary toSummary({String? slug}) => OrgSummary(id: id, name: name, slug: slug ?? this.slug ?? '', acronym: acronym, logoUrl: logoUrl);
}

/// Branche (église locale) d'où vient le direct.
class LiveBranch {
  const LiveBranch({required this.id, required this.name});
  final String id;
  final String name;

  factory LiveBranch.fromJson(Map<String, dynamic> j) => LiveBranch(id: j['id'] as String, name: (j['name'] as String?) ?? '');
}

/// Direct public (`LivePublic` de l'API).
class LivePublic {
  const LivePublic({
    required this.id,
    required this.platform,
    required this.url,
    this.embedUrl,
    required this.title,
    this.description,
    required this.status,
    this.scheduledAt,
    this.startedAt,
    this.endedAt,
    required this.org,
    this.branch,
  });

  final String id;
  final LivePlatform platform;

  /// Lien public du direct sur la plateforme (ouvert hors de l'app en secours).
  final String url;

  /// Lien du lecteur intégrable (YouTube, Facebook) ; null pour TikTok.
  final String? embedUrl;
  final String title;
  final String? description;
  final LiveStatus status;
  final DateTime? scheduledAt;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final LiveOrg org;
  final LiveBranch? branch;

  bool get isLive => status == LiveStatus.live;
  bool get isScheduled => status == LiveStatus.scheduled;
  bool get isEnded => status == LiveStatus.ended;

  /// Le direct peut être lu dans l'app (lecteur YouTube ou Facebook intégré).
  bool get embeddable => platform != LivePlatform.tiktok && (embedUrl?.isNotEmpty ?? false);

  /// Lecture inconnue de l'API : le direct est ignoré (plutôt que de faire échouer toute la liste).
  static LivePublic? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    try {
      return LivePublic.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  factory LivePublic.fromJson(Map<String, dynamic> j) {
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final platform = LivePlatform.parse(j['platform']);
    final status = LiveStatus.parse(j['status']);
    if (platform == null || status == null) throw FormatException('Direct inconnu : ${j['platform']} / ${j['status']}');
    final branch = j['branch'];
    final embed = j['embedUrl'] as String?;
    return LivePublic(
      id: j['id'] as String,
      platform: platform,
      url: (j['url'] as String?) ?? '',
      embedUrl: (embed == null || embed.isEmpty) ? null : embed,
      title: (j['title'] as String?) ?? '',
      description: j['description'] as String?,
      status: status,
      scheduledAt: date(j['scheduledAt']),
      startedAt: date(j['startedAt']),
      endedAt: date(j['endedAt']),
      org: LiveOrg.fromJson(j['org'] as Map<String, dynamic>),
      branch: branch is Map<String, dynamic> ? LiveBranch.fromJson(branch) : null,
    );
  }

  /// Liste `{ items: [...] }` (ou tableau nu) renvoyée par l'API.
  static List<LivePublic> listFrom(Object? data) {
    final raw = data is Map ? data['items'] : data;
    if (raw is! List) return const [];
    return raw.map(tryParse).whereType<LivePublic>().toList();
  }
}

/// Fin d'un direct (`live.ended`).
class LiveEnded {
  const LiveEnded({required this.id, this.organizationId});
  final String id;
  final String? organizationId;

  static LiveEnded? tryParse(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    return LiveEnded(id: json['id'] as String, organizationId: json['organizationId'] as String?);
  }
}
