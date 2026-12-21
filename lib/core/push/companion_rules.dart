import 'dart:convert';

// Règles des notifications d'accompagnement programmées par l'app (sans réseau, testées à part).
//
// Deux moteurs se partagent les jours (comptés depuis le 1er janvier 1970, date locale) :
//  • le serveur envoie les jours IMPAIRS (« Populaire chez vous », « Témoignage ») :
//    eclasify-back/src/push/push-companion.rules.ts ;
//  • l'app programme les siennes un jour PAIR sur deux (numéro du jour multiple de 4) :
//    « Reprendre » et « Pour ce que vous vivez ».
// Un fidèle reçoit donc au plus une notification d'accompagnement par jour, environ 2 par semaine
// de chaque côté, sans que l'app et le serveur aient à se parler.

/// Types programmés par l'app.
enum CompanionLocalType { resume, needs }

/// Types envoyés par le serveur (réglés par PUT /me/push { companion: {...} }).
const companionServerTypes = ['popular', 'testimony'];

/// Plages d'envoi (minutes depuis minuit, heure locale) : matin, midi, fin d'après-midi.
const companionSlots = <(int, int)>[(7 * 60, 9 * 60), (12 * 60, 14 * 60), (18 * 60, 20 * 60)];

/// Jours examinés à chaque programmation (relancée à chaque ouverture et mise en arrière-plan).
const companionHorizonDays = 8;

/// « Reprendre » : message écouté il y a 1 à 7 jours, pas fini.
const resumeMinAge = Duration(days: 1);
const resumeMaxAge = Duration(days: 7);

/// Numéro du jour (jours depuis le 1er janvier 1970) d'une date locale.
int dayNumber(DateTime local) => DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/ 86400000;

/// Jour de l'app : un jour pair sur deux (les jours impairs sont ceux du serveur).
bool isAppDay(DateTime local) => dayNumber(local) % 4 == 0;

/// Clé AAAA-MM-JJ d'une date locale.
String dayKey(DateTime local) =>
    '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';

/// Empreinte FNV-1a 32 bits (même calcul que le serveur).
int fnv32(String s) {
  var h = 0x811c9dc5;
  for (final c in utf8.encode(s)) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Minute d'envoi d'un jour : plage et minute tirées au hasard, mais toujours les mêmes pour ce
/// téléphone et ce jour (la programmation est refaite souvent sans que l'heure bouge).
int plannedMinute(String seed, String day) {
  final h = fnv32('$seed:$day');
  final (start, end) = companionSlots[h % companionSlots.length];
  return start + (h ~/ companionSlots.length) % (end - start);
}

/// Nombre pseudo-aléatoire stable entre 0 et 1 pour ce téléphone et ce jour.
double dailyRandom(String seed, String day) => fnv32('pick:$seed:$day') / 0x100000000;

/// Envois et ouvertures passés d'un type, sur ce téléphone.
class TypeStats {
  const TypeStats({this.sent = 0, this.opened = 0});
  final int sent;
  final int opened;

  Map<String, int> toJson() => {'s': sent, 'o': opened};
  static TypeStats fromJson(Object? j) =>
      j is Map ? TypeStats(sent: (j['s'] as num?)?.toInt() ?? 0, opened: (j['o'] as num?)?.toInt() ?? 0) : const TypeStats();
}

/// Poids d'un type : taux d'ouverture lissé (1 ouverture sur 2 envois au départ). Un type jamais
/// ouvert devient rare sans disparaître (même formule que le serveur).
double typeWeight(TypeStats? s) => ((s?.opened ?? 0) + 1) / ((s?.sent ?? 0) + 2);

/// Tirage pondéré parmi [types] ; [rand] entre 0 et 1 (exclu).
CompanionLocalType? pickType(List<CompanionLocalType> types, Map<CompanionLocalType, TypeStats> stats, double rand) {
  if (types.isEmpty) return null;
  final weights = [for (final t in types) typeWeight(stats[t])];
  var x = rand * weights.fold<double>(0, (a, b) => a + b);
  for (var i = 0; i < types.length; i++) {
    x -= weights[i];
    if (x < 0) return types[i];
  }
  return types.last;
}

/// Message à reprendre ce jour-là : écouté entre 1 et 7 jours avant, pas fini, jamais proposé.
/// [entries] : (id, dernière écoute), du plus récent au plus ancien.
String? resumeCandidate(List<(String, DateTime)> entries, DateTime fireAt, Set<String> alreadySent) {
  for (final (id, at) in entries) {
    final age = fireAt.difference(at);
    if (age >= resumeMinAge && age <= resumeMaxAge && !alreadySent.contains(id)) return id;
  }
  return null;
}

/// Besoin à rappeler ce jour-là : à tour de rôle parmi ceux choisis.
String? needCandidate(List<String> needs, DateTime day) => needs.isEmpty ? null : needs[(dayNumber(day) ~/ 4) % needs.length];

/// Message à proposer pour un besoin : tiré parmi [ids] (pas finis), jamais déjà proposé ; stable
/// pour un même téléphone et un même jour ([key]).
String? pickNeedTeaching(List<String> ids, Set<String> alreadySent, String key) {
  final fresh = [
    for (final id in ids)
      if (!alreadySent.contains(id)) id,
  ];
  return fresh.isEmpty ? null : fresh[fnv32('need:$key') % fresh.length];
}

/// Pas de suggestion dans les 24 h qui suivent une notification de publication (message, direct).
const publicationQuiet = Duration(hours: 24);

bool afterPublication(DateTime fireAt, DateTime? lastPublication) =>
    lastPublication != null && !fireAt.isBefore(lastPublication) && fireAt.difference(lastPublication) < publicationQuiet;

/// Contenu d'une notification touchée : type et lien de l'app à ouvrir.
const companionPayloadPrefix = 'companion:';

String companionPayload(CompanionLocalType type, String location) =>
    '$companionPayloadPrefix${jsonEncode({'t': type.name, 'r': location})}';

bool isCompanionPayload(String payload) => payload.startsWith(companionPayloadPrefix);

({CompanionLocalType? type, String? location}) parseCompanionPayload(String payload) {
  try {
    final m = jsonDecode(payload.substring(companionPayloadPrefix.length)) as Map;
    final loc = m['r'];
    return (
      type: CompanionLocalType.values.where((t) => t.name == m['t']).firstOrNull,
      // Seulement un chemin interne de l'app
      location: loc is String && loc.startsWith('/') && !loc.startsWith('//') ? loc : null,
    );
  } catch (_) {
    return (type: null, location: null);
  }
}
