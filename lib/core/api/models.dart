// Modèles des réponses de l'API Eclesify (catalogue public et compte).

import '../i18n/i18n.dart';

/// Clé de cache stable d'une image servie par lien signé : le lien sans ses paramètres
/// (signature, expiration), qui désigne toujours le même fichier.
String? imageCacheKey(String? url) {
  if (url == null) return null;
  final i = url.indexOf('?');
  return i < 0 ? url : url.substring(0, i);
}

/// Origine de la pochette choisie par l'API : image de l'enseignement, de sa série,
/// miniature extraite de la vidéo, logo du ministère ; null = couverture générée par l'app.
enum CoverSource {
  teaching,
  series,
  video,
  logo;

  static CoverSource? parse(Object? value) {
    for (final s in values) {
      if (s.name == value) return s;
    }
    return null;
  }
}

class PaymentMethodInfo {
  PaymentMethodInfo({required this.code, required this.name, required this.type});
  final String code;
  final String name;
  final String type; // MOBILE_MONEY | CARD
}

class Country {
  Country({
    required this.iso2,
    required this.name,
    required this.phoneCode,
    required this.phoneLength,
    required this.currencySymbol,
    required this.suggestedAmounts,
    required this.minAmount,
    required this.maxAmount,
    required this.paymentMethods,
  });
  final String iso2;
  final String name;
  final String phoneCode;
  final int phoneLength;
  final String currencySymbol;
  final List<int> suggestedAmounts;
  final int minAmount;
  final int maxAmount;
  final List<PaymentMethodInfo> paymentMethods;

  factory Country.fromJson(Map<String, dynamic> j) {
    int toInt(Object? v) => num.parse(v.toString()).round();
    return Country(
      iso2: j['iso2'] as String,
      name: j['name'] as String,
      phoneCode: j['phoneCode'] as String,
      phoneLength: j['phoneLength'] as int,
      currencySymbol: (j['currencySymbol'] as String?) ?? 'FCFA',
      suggestedAmounts: ((j['suggestedAmounts'] as List?) ?? const []).map(toInt).toList(),
      minAmount: toInt(j['minAmount'] ?? 100),
      maxAmount: toInt(j['maxAmount'] ?? 1000000),
      paymentMethods: ((j['paymentMethods'] as List?) ?? const [])
          .map((m) => PaymentMethodInfo(
                code: (m as Map<String, dynamic>)['code'] as String,
                name: m['name'] as String,
                type: m['type'] as String,
              ))
          .toList(),
    );
  }
}

class OrgSummary {
  OrgSummary({
    required this.id,
    required this.name,
    required this.slug,
    this.acronym,
    this.description,
    this.logoUrl,
    this.countryName,
    this.followerCount,
    this.followedByMe,
    this.verified = true,
    this.isLive = false,
  });
  final String id;
  final String name;
  final String slug;

  /// Sigle (ex : « MPV »), affiché quand le nom ne tient pas.
  final String? acronym;
  final String? description;

  /// Lien temporaire (signé) vers le logo : il expire, ne pas s'en servir comme identifiant.
  final String? logoUrl;
  final String? countryName;

  /// Nombre d'abonnés (null si l'API ne le fournit pas encore).
  final int? followerCount;

  /// Le fidèle connecté suit ce ministère (null sans connexion ou si l'API ne le dit pas).
  final bool? followedByMe;

  /// Seuls les ministères vérifiés apparaissent dans le catalogue public.
  final bool verified;

  /// L'église est en direct (catalogue, `isLive`) : affiché tant que le temps réel n'a pas répondu.
  final bool isLive;

  factory OrgSummary.fromJson(Map<String, dynamic> j) => OrgSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        slug: (j['slug'] as String?) ?? '',
        acronym: j['acronym'] as String?,
        description: j['description'] as String?,
        logoUrl: j['logoUrl'] as String?,
        countryName: (j['country'] as Map<String, dynamic>?)?['name'] as String?,
        followerCount: (j['followerCount'] as num?)?.toInt(),
        followedByMe: j['followedByMe'] as bool?,
        verified: (j['verified'] as bool?) ?? true,
        isLive: (j['isLive'] as bool?) ?? false,
      );

  /// Sigle s'il existe, sinon le nom.
  String get shortName => (acronym != null && acronym!.isNotEmpty) ? acronym! : name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'slug': slug, 'acronym': acronym, 'logoUrl': logoUrl};
  factory OrgSummary.fromStored(Map<String, dynamic> j) => OrgSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        slug: j['slug'] as String,
        acronym: j['acronym'] as String?,
        logoUrl: j['logoUrl'] as String?,
      );
}

class BranchSummary {
  BranchSummary({required this.id, required this.name, this.city, this.parentId});
  final String id;
  final String name;
  final String? city;
  final String? parentId;

  factory BranchSummary.fromJson(Map<String, dynamic> j) => BranchSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        city: j['city'] as String?,
        parentId: j['parentId'] as String?,
      );
}

class SeriesSummary {
  SeriesSummary(
      {required this.id,
      required this.title,
      required this.type,
      this.coverUrl,
      this.coverWideUrl,
      this.coverSource,
      this.language,
      this.posterUrl,
      this.ageRating,
      this.episodeCount,
      this.orgName});
  final String id;
  final String title;
  final String type; // SERIES | PODCAST | DRAMA

  /// Drama : affiche verticale (2:3, lien signé ; null : pochette recadrée) et âge conseillé
  /// (ALL, AGE_12, AGE_16).
  final String? posterUrl;
  final String? ageRating;

  /// Épisodes visibles et ministère (liste des dramas : `GET /catalog/series`).
  final int? episodeCount;
  final String? orgName;

  /// Langue de la série (« fr », « en ») ; null si l'API ne la donne pas.
  final String? language;

  /// Pochette carrée et 16:9 (liens signés temporaires) ; fournie dans la fiche d'un ministère.
  final String? coverUrl;
  final String? coverWideUrl;
  final CoverSource? coverSource;

  bool get isPodcast => type == 'PODCAST';
  bool get isDrama => type == 'DRAMA';

  factory SeriesSummary.fromJson(Map<String, dynamic> j) {
    final org = (j['branch'] as Map?)?['organization'] as Map?;
    return SeriesSummary(
      id: j['id'] as String,
      title: j['title'] as String,
      type: (j['type'] as String?) ?? 'SERIES',
      coverUrl: j['coverUrl'] as String?,
      coverWideUrl: j['coverWideUrl'] as String?,
      coverSource: CoverSource.parse(j['coverSource']),
      language: j['language'] as String?,
      posterUrl: j['posterUrl'] as String?,
      ageRating: j['ageRating'] as String?,
      episodeCount: (j['episodeCount'] as num?)?.toInt(),
      orgName: org == null ? null : (org['acronym'] as String?) ?? org['name'] as String?,
    );
  }
}

class OrgDetail {
  OrgDetail({required this.org, required this.branches, required this.series, this.preachers = const [], this.currencyCode});
  final OrgSummary org;
  final List<BranchSummary> branches;
  final List<SeriesSummary> series;

  /// « Nos pasteurs » : prédicateurs ayant publié dans ce ministère (vide si l'API ne le fournit pas).
  final List<Person> preachers;
  final String? currencyCode;

  factory OrgDetail.fromJson(Map<String, dynamic> j) => OrgDetail(
        org: OrgSummary.fromJson(j),
        currencyCode: (j['country'] as Map<String, dynamic>?)?['currencyCode'] as String?,
        branches: (j['branches'] as List).map((b) => BranchSummary.fromJson(b as Map<String, dynamic>)).toList(),
        series: (j['series'] as List).map((s) => SeriesSummary.fromJson(s as Map<String, dynamic>)).toList(),
        preachers: ((j['preachers'] as List?) ?? const []).map((p) => Person.fromJson(p as Map<String, dynamic>)).toList(),
      );
}

/// Serviteur de Dieu présenté sur un message, une série ou un partage (champ `servant` de l'API) :
/// nom, photo, type. Une chaîne de serviteur n'est PAS une église : on ouvre sa page serviteur.
class ServantRef {
  const ServantRef({required this.id, required this.slug, required this.displayName, this.photoUrl, this.typeName, this.verified = true});
  final String id;
  final String slug;
  final String displayName;

  /// Photo du compte (lien signé temporaire) ; null = initiales.
  final String? photoUrl;

  /// « Prophète », « Pasteur »…
  final String? typeName;
  final bool verified;

  /// Adresse de la page publique (repli : identifiant).
  String get pageKey => slug.isEmpty ? id : slug;

  static ServantRef? from(Object? v) {
    if (v is! Map) return null;
    final id = v['id'];
    if (id is! String || id.isEmpty) return null;
    final type = v['type'];
    return ServantRef(
      id: id,
      slug: (v['slug'] as String?) ?? '',
      displayName: (v['displayName'] as String?) ?? '',
      photoUrl: v['photoUrl'] as String?,
      typeName: type is Map ? type['name'] as String? : null,
      verified: v['verified'] != false,
    );
  }
}

/// Prédicateur tel qu'il apparaît sur une carte d'enseignement : nom, titre, photo.
class Person {
  Person({required this.id, this.firstName, this.lastName, this.name, this.title, this.avatarUrl});
  final String id;
  final String? firstName;
  final String? lastName;

  /// Nom affiché fourni par l'API (sinon prénom + nom).
  final String? name;

  /// Titre public, ex : « Pasteur principal ».
  final String? title;

  /// Photo (lien signé temporaire), null = initiales.
  final String? avatarUrl;

  String get fullName {
    if (name != null && name!.trim().isNotEmpty) return name!.trim();
    final n = [firstName, lastName].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    return n.isEmpty ? AppLanguage.l10n.modelPreacherFallback : n;
  }

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'] as String,
        firstName: j['firstName'] as String?,
        lastName: j['lastName'] as String?,
        name: j['name'] as String?,
        title: j['title'] as String?,
        avatarUrl: j['avatarUrl'] as String?,
      );
}

/// Thème de besoin (Foi, Prière, Famille…) : nom, clé d'icône, nombre de messages.
class ThemeInfo {
  ThemeInfo({this.id, required this.slug, required this.name, this.iconKey, this.count});

  /// Identifiant (attendu par l'API pour ranger un message dans un thème) ; null pour les thèmes par défaut.
  final String? id;
  final String slug;
  final String name;

  /// Nom d'icône interprété par l'app (ex : « flame », « hands », « family »).
  final String? iconKey;

  /// Nombre d'enseignements publiés (null si inconnu).
  final int? count;

  factory ThemeInfo.fromJson(Map<String, dynamic> j) => ThemeInfo(
        id: j['id'] as String?,
        slug: j['slug'] as String,
        name: j['name'] as String,
        iconKey: (j['iconKey'] ?? j['icon']) as String?,
        count: ((j['count'] ?? j['teachingCount']) as num?)?.toInt(),
      );
}

/// Piste de sous-titres d'un message (VTT servi par l'API).
class SubtitleTrack {
  const SubtitleTrack({required this.language, this.label = '', this.auto = true, this.translated = false, required this.url});
  final String language;
  final String label;

  /// Générés automatiquement (transcription).
  final bool auto;

  /// Traduction automatique d'une autre langue.
  final bool translated;

  /// Adresse relative à l'hôte de l'API (« /api/v1/teachings/:id/subtitles/fr.vtt »).
  final String url;

  factory SubtitleTrack.fromJson(Map<String, dynamic> j) => SubtitleTrack(
        language: ((j['language'] as String?) ?? '').toLowerCase(),
        label: (j['label'] as String?) ?? '',
        auto: j['auto'] != false,
        translated: j['translated'] == true,
        url: (j['url'] as String?) ?? '',
      );
}

/// Version audio d'un message : l'original, ou une piste doublée par l'église (autre langue).
/// Chaque piste a son propre master HLS (le lecteur ne sait pas choisir une piste audio : on change de source).
class AudioTrack {
  const AudioTrack({required this.language, this.original = true, this.dubbed = false, this.automatic = false, this.hlsUrl, this.audioHlsUrl});
  final String language;
  final bool original;
  final bool dubbed;

  /// Doublage automatique : voix de synthèse lisant la traduction (mention « Doublage automatique »).
  final bool automatic;

  /// Master HLS (vidéo + son de cette langue pour une vidéo ; audio pour un enseignement audio).
  final String? hlsUrl;

  /// Master audio seul de cette langue.
  final String? audioHlsUrl;

  bool get hasSource => hlsUrl != null || audioHlsUrl != null;

  factory AudioTrack.fromJson(Map<String, dynamic> j) {
    final dubbed = j['dubbed'] == true;
    return AudioTrack(
      language: ((j['language'] as String?) ?? '').toLowerCase(),
      original: j['original'] != null ? j['original'] == true : !dubbed,
      dubbed: dubbed,
      automatic: dubbed && j['automatic'] == true,
      hlsUrl: j['hlsUrl'] as String?,
      audioHlsUrl: j['audioHlsUrl'] as String?,
    );
  }

  /// Sans les liens (mémorisé avec un téléchargement pour proposer le menu hors ligne).
  Map<String, dynamic> toJson() => {'language': language, 'original': original, 'dubbed': dubbed, 'automatic': automatic};
}

class Teaching {
  Teaching({
    required this.id,
    required this.title,
    this.description,
    required this.bibleReferences,
    this.episodeNumber,
    this.publishedAt,
    required this.preacher,
    this.servant,
    this.series,
    required this.branchId,
    required this.branchName,
    required this.org,
    this.durationSec,
    this.coverUrl,
    this.coverWideUrl,
    this.coverSource,
    this.streamUrl,
    this.mediaKind = 'AUDIO',
    this.videoUrl,
    this.hlsUrl,
    this.audioHlsUrl,
    this.downloadUrl,
    this.downloadSize,
    this.hlsQualities,
    this.youtubeVideoId,
    this.genre = 'MESSAGE',
    this.ageRating,
    this.posterUrl,
    this.themes = const [],
    this.likeCount,
    this.likedByMe = false,
    this.listenCount,
    this.periodListeners,
    this.shareCount,
    this.periodOpenedShares,
    this.downloadCount,
    this.commentCount,
    this.helpedCount,
    this.rank,
    this.language,
    this.subtitles = const [],
    List<AudioTrack>? audioTracks,
  }) : _audioTracks = audioTracks;

  final List<AudioTrack>? _audioTracks;

  /// Versions audio du message, l'original en premier. Absent du JSON (API plus ancienne) : seulement
  /// l'original, construit à partir des liens existants ; vide si le message n'a pas de média lisible.
  List<AudioTrack> get audioTracks =>
      _audioTracks ??
      (hlsUrl == null && audioHlsUrl == null
          ? const []
          : [AudioTrack(language: language ?? '', hlsUrl: hlsUrl, audioHlsUrl: audioHlsUrl)]);

  /// Au moins une version doublée (badge « Doublé EN »).
  List<AudioTrack> get dubbedTracks => audioTracks.where((a) => a.dubbed).toList();

  /// Pistes de sous-titres disponibles (vide si aucune ou API plus ancienne).
  final List<SubtitleTrack> subtitles;

  /// Piste dans la langue [code], si elle existe.
  SubtitleTrack? subtitleIn(String code) => subtitles.where((s) => s.language == code && s.url.isNotEmpty).firstOrNull;

  /// Langue du message (« fr », « en ») ; null si l'API ne la donne pas.
  final String? language;

  final String id;
  final String title;
  final String? description;
  final List<String> bibleReferences;
  final int? episodeNumber;
  final DateTime? publishedAt;
  final Person preacher;

  /// Serviteur de Dieu qui a publié ce message (chaîne sans église) ; null pour une église.
  final ServantRef? servant;
  final SeriesSummary? series;
  final String branchId;
  final String branchName;
  final OrgSummary org;
  final int? durationSec;

  /// Pochette carrée (1000×1000) : tuiles audio, mini-lecteur, écran verrouillé.
  /// Choisie par l'API (enseignement → série → vidéo → logo) ; null = couverture générée.
  final String? coverUrl;

  /// Pochette 16:9 (1280×720) : vignettes et affiche des vidéos ; null quand seule
  /// une image carrée existe (logo), posée alors sur un fond coloré.
  final String? coverWideUrl;
  final CoverSource? coverSource;
  final String? streamUrl;

  /// AUDIO ou VIDEO
  final String mediaKind;

  /// Lien de la vidéo (détail d'une prédication vidéo)
  final String? videoUrl;

  /// Master playlist HLS adaptatif (audio pour un audio, image + son pour une vidéo) ; null s'il n'est pas prêt.
  final String? hlsUrl;

  /// Vidéo seulement : master playlist HLS de l'audio seul.
  final String? audioHlsUrl;

  /// Fichier léger pour le hors-ligne (m4a audio léger, ou MP4 360p pour une vidéo) et son poids exact en octets.
  final String? downloadUrl;
  final int? downloadSize;

  /// Variantes HLS disponibles, avec leur poids (null : HLS pas prêt ou API plus ancienne).
  final List<HlsQuality>? hlsQualities;

  /// Vidéo YouTube (null sinon) : lue avec le lecteur YouTube intégré. Pas de lien de lecture
  /// Eclesify, de hors ligne, de doublage ni de sous-titres pour ce message.
  final String? youtubeVideoId;

  bool get isYoutube => youtubeVideoId != null;

  /// MESSAGE, FILM, DOCUMENTARY ou DRAMA (épisode d'un drama) ; MESSAGE si l'API ne le donne pas.
  final String genre;

  /// Âge conseillé d'un film, d'un documentaire ou d'un drama : ALL, AGE_12, AGE_16 (null sinon).
  final String? ageRating;

  /// Affiche verticale (2:3) d'un film ; null : la pochette, recadrée.
  final String? posterUrl;

  /// Film, documentaire ou épisode de drama (vidéos des ministères).
  bool get isFilm => genre != 'MESSAGE';

  /// Le détail (liens de lecture) est chargé : l'API le donne, la liste jamais.
  bool get hasPlaybackLinks => streamUrl != null || videoUrl != null || hlsUrl != null;

  /// Une piste audio seule existe (la vidéo peut passer en « audio seul »).
  bool get hasAudioTrack => streamUrl != null || audioHlsUrl != null;

  /// Thèmes (0 à 3).
  final List<ThemeInfo> themes;

  /// Nombre de « J'aime » (null si l'API ne le fournit pas encore).
  final int? likeCount;
  final bool likedByMe;

  /// Nombre d'écoutes affiché sur les cartes (« 1,2 k écoutes ») : écoutes qualifiées depuis
  /// toujours (≥ 25 % ou 10 min, une par auditeur et par jour, hors équipe de l'église).
  /// Ancienne API sans ce champ : auditeurs du classement, sinon null.
  final int? listenCount;

  /// Classements : auditeurs qualifiés uniques sur la période du classement (7 ou 30 jours).
  final int? periodListeners;

  /// Partages affichés sous le lecteur : liens de partage créés depuis toujours, hors équipe
  /// de l'église (ancienne API : partages ouverts du classement).
  final int? shareCount;

  /// Classement « Plus partagés » : partages OUVERTS par quelqu'un d'autre sur la période.
  final int? periodOpenedShares;

  /// Personnes ayant téléchargé le message hors ligne (une fois chacune), hors équipe de l'église.
  final int? downloadCount;

  /// Nombre de commentaires visibles (null si l'API ne le fournit pas encore).
  final int? commentCount;

  /// Personnes que ce message a aidées (« Ce message m'a aidé ») ; null : API plus ancienne.
  final int? helpedCount;

  /// Rang dans un classement (1, 2, 3…).
  final int? rank;

  bool get isVideo => mediaKind == 'VIDEO';

  /// Même enseignement avec un rang et des mesures de classement.
  Teaching ranked(int rank, {int? listens, int? likes, int? shares}) => Teaching(
        id: id,
        title: title,
        description: description,
        bibleReferences: bibleReferences,
        episodeNumber: episodeNumber,
        publishedAt: publishedAt,
        preacher: preacher,
        servant: servant,
        series: series,
        branchId: branchId,
        branchName: branchName,
        org: org,
        durationSec: durationSec,
        coverUrl: coverUrl,
        coverWideUrl: coverWideUrl,
        coverSource: coverSource,
        streamUrl: streamUrl,
        mediaKind: mediaKind,
        videoUrl: videoUrl,
        hlsUrl: hlsUrl,
        audioHlsUrl: audioHlsUrl,
        downloadUrl: downloadUrl,
        downloadSize: downloadSize,
        hlsQualities: hlsQualities,
        youtubeVideoId: youtubeVideoId,
        genre: genre,
        ageRating: ageRating,
        posterUrl: posterUrl,
        themes: themes,
        likeCount: likes ?? likeCount,
        likedByMe: likedByMe,
        listenCount: listenCount,
        periodListeners: listens ?? periodListeners,
        shareCount: shareCount,
        periodOpenedShares: shares ?? periodOpenedShares,
        language: language,
        subtitles: subtitles,
        audioTracks: _audioTracks,
        downloadCount: downloadCount,
        commentCount: commentCount,
        helpedCount: helpedCount,
        rank: rank,
      );

  factory Teaching.fromJson(Map<String, dynamic> j) {
    final branch = j['branch'] as Map<String, dynamic>;
    final metrics = j['metrics'] as Map<String, dynamic>?;
    int? count(Object? v) => (v as num?)?.toInt();
    return Teaching(
      id: j['id'] as String,
      title: j['title'] as String,
      description: j['description'] as String?,
      bibleReferences: ((j['bibleReferences'] as List?) ?? const []).cast<String>(),
      episodeNumber: j['episodeNumber'] as int?,
      publishedAt: j['publishedAt'] == null ? null : DateTime.parse(j['publishedAt'] as String),
      preacher: Person.fromJson(j['preacher'] as Map<String, dynamic>),
      servant: ServantRef.from(j['servant']),
      series: j['series'] == null ? null : SeriesSummary.fromJson(j['series'] as Map<String, dynamic>),
      branchId: branch['id'] as String,
      branchName: branch['name'] as String,
      org: OrgSummary.fromJson(branch['organization'] as Map<String, dynamic>),
      durationSec: j['durationSec'] as int?,
      coverUrl: j['coverUrl'] as String?,
      coverWideUrl: j['coverWideUrl'] as String?,
      coverSource: CoverSource.parse(j['coverSource']),
      streamUrl: j['streamUrl'] as String?,
      mediaKind: (j['mediaKind'] as String?) ?? 'AUDIO',
      videoUrl: j['videoUrl'] as String?,
      hlsUrl: j['hlsUrl'] as String?,
      audioHlsUrl: j['audioHlsUrl'] as String?,
      downloadUrl: j['downloadUrl'] as String?,
      downloadSize: count(j['downloadSize']),
      hlsQualities: j['hlsQualities'] is List
          ? [for (final q in j['hlsQualities'] as List) HlsQuality.fromJson(q as Map<String, dynamic>)]
          : null,
      youtubeVideoId: j['youtube'] is Map ? (j['youtube'] as Map)['videoId'] as String? : null,
      genre: (j['genre'] as String?) ?? 'MESSAGE',
      ageRating: j['ageRating'] as String?,
      posterUrl: j['posterUrl'] as String?,
      themes: ((j['themes'] as List?) ?? const []).map((t) => ThemeInfo.fromJson(t as Map<String, dynamic>)).toList(),
      likeCount: count(j['likeCount'] ?? metrics?['likes']),
      likedByMe: (j['likedByMe'] as bool?) ?? false,
      listenCount: count(j['listenCount'] ?? metrics?['listeners'] ?? metrics?['listens']),
      periodListeners: count(metrics?['listeners']),
      shareCount: count(j['shareCount'] ?? metrics?['openedShares'] ?? metrics?['shares']),
      periodOpenedShares: count(metrics?['openedShares'] ?? metrics?['shares']),
      downloadCount: count(j['downloadCount']),
      commentCount: count(j['commentCount'] ?? metrics?['comments']),
      helpedCount: count(j['helpedCount'] ?? metrics?['helped']),
      rank: count(j['rank']),
      language: j['language'] as String?,
      subtitles: [
        for (final s in (j['subtitles'] as List?) ?? const [])
          if (s is Map && (s['url'] as String?)?.isNotEmpty == true) SubtitleTrack.fromJson(Map<String, dynamic>.from(s)),
      ],
      audioTracks: j['audioTracks'] is List
          ? [
              for (final a in j['audioTracks'] as List)
                if (a is Map) AudioTrack.fromJson(Map<String, dynamic>.from(a)),
            ]
          : null,
    );
  }
}

/// Une variante HLS annoncée par l'API (`hlsQualities`) : `light`, `standard`, `240p`… `720p`.
class HlsQuality {
  const HlsQuality({required this.id, required this.type, this.height, this.bitrate, this.peakBitrate, this.sizeBytes, this.codec});
  final String id;

  /// `audio` ou `video`.
  final String type;
  final int? height;
  final int? bitrate;
  final int? peakBitrate;
  final int? sizeBytes;
  final String? codec;

  bool get isAudio => type == 'audio';

  factory HlsQuality.fromJson(Map<String, dynamic> j) => HlsQuality(
        id: j['id'] as String,
        type: (j['type'] as String?) ?? 'video',
        height: (j['height'] as num?)?.toInt(),
        bitrate: (j['bitrate'] as num?)?.toInt(),
        peakBitrate: (j['peakBitrate'] as num?)?.toInt(),
        sizeBytes: (j['sizeBytes'] as num?)?.toInt(),
        codec: j['codec'] as String?,
      );
}

class SeriesDetail {
  SeriesDetail(
      {required this.series, this.description, required this.org, this.servant, this.coverUrl, this.coverWideUrl, this.coverSource, required this.teachings});
  final SeriesSummary series;
  final String? description;
  final OrgSummary org;

  /// Serviteur de Dieu propriétaire de la série (null pour une église).
  final ServantRef? servant;

  /// Pochette de la série : la sienne, sinon l'image du premier épisode vidéo, sinon le logo.
  final String? coverUrl;
  final String? coverWideUrl;
  final CoverSource? coverSource;
  final List<Teaching> teachings;

  factory SeriesDetail.fromJson(Map<String, dynamic> j) {
    final branch = j['branch'] as Map<String, dynamic>;
    return SeriesDetail(
      series: SeriesSummary.fromJson(j),
      description: j['description'] as String?,
      org: OrgSummary.fromJson(branch['organization'] as Map<String, dynamic>),
      servant: ServantRef.from(j['servant']),
      coverUrl: j['coverUrl'] as String?,
      coverWideUrl: j['coverWideUrl'] as String?,
      coverSource: CoverSource.parse(j['coverSource']),
      teachings: (j['teachings'] as List).map((t) => Teaching.fromJson(t as Map<String, dynamic>)).toList(),
    );
  }
}

class Paginated<T> {
  Paginated({required this.items, required this.total});
  final List<T> items;
  final int total;
}

class Me {
  Me({required this.id, this.phone, this.email, this.firstName, this.lastName, this.countryIso2, this.avatarUrl, this.deletionScheduledAt, this.locale});
  final String id;
  final String? phone;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? countryIso2;

  /// Photo de profil : lien signé temporaire (ne pas le stocker), null = initiales.
  final String? avatarUrl;

  /// Suppression du compte programmée à cette date (null sinon) ; se reconnecter l'annule.
  final DateTime? deletionScheduledAt;

  /// Langue choisie sur le compte (« fr », « en ») ; null = automatique (langue du téléphone).
  final String? locale;

  /// Initiales du fidèle (« Awa Koné » → « AK »), « E » sans nom.
  String get initials {
    final letters = [firstName, lastName]
        .map((s) => s?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .map((s) => String.fromCharCode(s.runes.first).toUpperCase())
        .join();
    return letters.isEmpty ? 'E' : letters;
  }

  String get displayName {
    final n = [firstName, lastName].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    return n.isEmpty ? AppLanguage.l10n.modelMyAccount : n;
  }

  factory Me.fromJson(Map<String, dynamic> j) => Me(
        id: j['id'] as String,
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        firstName: j['firstName'] as String?,
        lastName: j['lastName'] as String?,
        countryIso2: (j['country'] as Map<String, dynamic>?)?['iso2'] as String?,
        avatarUrl: j['avatarUrl'] as String?,
        deletionScheduledAt: DateTime.tryParse(j['deletionScheduledAt'] as String? ?? '')?.toLocal(),
        locale: j['locale'] as String?,
      );
}

/// Pasteur (page « chaîne ») : photo, nom, titre, églises, abonnés.
class Preacher {
  Preacher({
    required this.id,
    required this.name,
    this.title,
    this.avatarUrl,
    this.bio,
    this.churches = const [],
    this.followerCount,
    this.teachingCount,
    this.followedByMe,
  });
  final String id;
  final String name;
  final String? title;
  final String? avatarUrl;
  final String? bio;

  /// Églises où il prêche (logo, sigle, badge vérifié).
  final List<OrgSummary> churches;
  final int? followerCount;
  final int? teachingCount;
  final bool? followedByMe;

  /// Église principale (la première).
  OrgSummary? get church => churches.firstOrNull;

  Person get asPerson => Person(id: id, name: name, title: title, avatarUrl: avatarUrl);

  factory Preacher.fromJson(Map<String, dynamic> j) {
    final person = Person.fromJson(j);
    final churches = (j['churches'] ?? j['organizations']) as List?;
    return Preacher(
      id: person.id,
      name: person.fullName,
      title: person.title,
      avatarUrl: person.avatarUrl,
      bio: j['bio'] as String?,
      churches: (churches ?? const []).map((o) => OrgSummary.fromJson(o as Map<String, dynamic>)).toList(),
      followerCount: (j['followerCount'] as num?)?.toInt(),
      teachingCount: (j['teachingCount'] as num?)?.toInt(),
      followedByMe: j['followedByMe'] as bool?,
    );
  }

  /// Pasteur déduit d'enseignements (quand l'API des pasteurs n'est pas encore disponible).
  factory Preacher.fromTeachings(List<Teaching> list) {
    final p = list.first.preacher;
    final churches = <String, OrgSummary>{for (final t in list) t.org.id: t.org};
    return Preacher(
      id: p.id,
      name: p.fullName,
      title: p.title,
      avatarUrl: p.avatarUrl,
      churches: churches.values.toList(),
      teachingCount: list.length,
    );
  }
}

/// Page d'un pasteur : profil, messages et séries.
class PreacherDetail {
  PreacherDetail({required this.preacher, required this.teachings, required this.series});
  final Preacher preacher;
  final List<Teaching> teachings;
  final List<SeriesSummary> series;

  factory PreacherDetail.fromJson(Map<String, dynamic> j) {
    final profile = (j['preacher'] as Map<String, dynamic>?) ?? j;
    final teachings = (j['teachings'] is Map ? (j['teachings'] as Map)['items'] : j['teachings']) as List?;
    return PreacherDetail(
      preacher: Preacher.fromJson(profile),
      teachings: (teachings ?? const []).map((t) => Teaching.fromJson(t as Map<String, dynamic>)).toList(),
      series: ((j['series'] as List?) ?? const []).map((s) => SeriesSummary.fromJson(s as Map<String, dynamic>)).toList(),
    );
  }
}

/// Lien de partage suivi (code court) renvoyé par l'API.
class ShareLink {
  ShareLink({required this.url, this.code});
  final String url;
  final String? code;
}
