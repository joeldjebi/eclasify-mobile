// Modèles des réponses de l'API Eclesify (catalogue public et compte).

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
  OrgSummary({required this.id, required this.name, required this.slug, this.acronym, this.description, this.logoUrl, this.countryName});
  final String id;
  final String name;
  final String slug;

  /// Sigle (ex : « MPV »), affiché quand le nom ne tient pas.
  final String? acronym;
  final String? description;

  /// Lien temporaire (signé) vers le logo : il expire, ne pas s'en servir comme identifiant.
  final String? logoUrl;
  final String? countryName;

  factory OrgSummary.fromJson(Map<String, dynamic> j) => OrgSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        slug: j['slug'] as String,
        acronym: j['acronym'] as String?,
        description: j['description'] as String?,
        logoUrl: j['logoUrl'] as String?,
        countryName: (j['country'] as Map<String, dynamic>?)?['name'] as String?,
      );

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
  SeriesSummary({required this.id, required this.title, required this.type, this.coverUrl, this.coverWideUrl, this.coverSource});
  final String id;
  final String title;
  final String type; // SERIES | PODCAST

  /// Pochette carrée et 16:9 (liens signés temporaires) ; fournie dans la fiche d'un ministère.
  final String? coverUrl;
  final String? coverWideUrl;
  final CoverSource? coverSource;

  bool get isPodcast => type == 'PODCAST';

  factory SeriesSummary.fromJson(Map<String, dynamic> j) => SeriesSummary(
        id: j['id'] as String,
        title: j['title'] as String,
        type: (j['type'] as String?) ?? 'SERIES',
        coverUrl: j['coverUrl'] as String?,
        coverWideUrl: j['coverWideUrl'] as String?,
        coverSource: CoverSource.parse(j['coverSource']),
      );
}

class OrgDetail {
  OrgDetail({required this.org, required this.branches, required this.series, this.currencyCode});
  final OrgSummary org;
  final List<BranchSummary> branches;
  final List<SeriesSummary> series;
  final String? currencyCode;

  factory OrgDetail.fromJson(Map<String, dynamic> j) => OrgDetail(
        org: OrgSummary.fromJson(j),
        currencyCode: (j['country'] as Map<String, dynamic>?)?['currencyCode'] as String?,
        branches: (j['branches'] as List).map((b) => BranchSummary.fromJson(b as Map<String, dynamic>)).toList(),
        series: (j['series'] as List).map((s) => SeriesSummary.fromJson(s as Map<String, dynamic>)).toList(),
      );
}

class Person {
  Person({required this.id, this.firstName, this.lastName});
  final String id;
  final String? firstName;
  final String? lastName;

  String get fullName {
    final n = [firstName, lastName].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    return n.isEmpty ? 'Prédicateur' : n;
  }

  factory Person.fromJson(Map<String, dynamic> j) =>
      Person(id: j['id'] as String, firstName: j['firstName'] as String?, lastName: j['lastName'] as String?);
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
  });

  final String id;
  final String title;
  final String? description;
  final List<String> bibleReferences;
  final int? episodeNumber;
  final DateTime? publishedAt;
  final Person preacher;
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

  bool get isVideo => mediaKind == 'VIDEO';

  factory Teaching.fromJson(Map<String, dynamic> j) {
    final branch = j['branch'] as Map<String, dynamic>;
    return Teaching(
      id: j['id'] as String,
      title: j['title'] as String,
      description: j['description'] as String?,
      bibleReferences: ((j['bibleReferences'] as List?) ?? const []).cast<String>(),
      episodeNumber: j['episodeNumber'] as int?,
      publishedAt: j['publishedAt'] == null ? null : DateTime.parse(j['publishedAt'] as String),
      preacher: Person.fromJson(j['preacher'] as Map<String, dynamic>),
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
    );
  }
}

class SeriesDetail {
  SeriesDetail(
      {required this.series, this.description, required this.org, this.coverUrl, this.coverWideUrl, this.coverSource, required this.teachings});
  final SeriesSummary series;
  final String? description;
  final OrgSummary org;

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
  Me({required this.id, this.phone, this.email, this.firstName, this.lastName, this.countryIso2, this.avatarUrl});
  final String id;
  final String? phone;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? countryIso2;

  /// Photo de profil : lien signé temporaire (ne pas le stocker), null = initiales.
  final String? avatarUrl;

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
    return n.isEmpty ? 'Mon compte' : n;
  }

  factory Me.fromJson(Map<String, dynamic> j) => Me(
        id: j['id'] as String,
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        firstName: j['firstName'] as String?,
        lastName: j['lastName'] as String?,
        countryIso2: (j['country'] as Map<String, dynamic>?)?['iso2'] as String?,
        avatarUrl: j['avatarUrl'] as String?,
      );
}
