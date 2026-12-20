/// Titre lisible et numéro d'ordre à partir d'un nom de fichier (même règle que le back-office) :
/// « 01-la-foi-qui-agit.mp3 » → (1, « La foi qui agit ») ; « Episode_3 - Le pardon.m4a » → (3, « Le pardon ») ;
/// « culte du 12 mai.mp3 » → (null, « Culte du 12 mai »).
({String title, int? number}) titleFromFileName(String name) {
  var base = name.replaceFirst(RegExp(r'\.[a-z0-9]{2,5}$', caseSensitive: false), '');
  base = base.replaceAll(RegExp(r'[_\-.]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  int? number;
  final lead = RegExp(r'^(?:(?:ep(?:isode)?|épisode|partie|part|e|#|n°|no)\s*)?(\d{1,3})(?:\s+|$)', caseSensitive: false).firstMatch(base);
  if (lead != null) {
    number = int.parse(lead.group(1)!);
    base = base.substring(lead.end).trim();
  } else {
    final tail = RegExp(r'(?:\(|\s)(?:(?:ep(?:isode)?|épisode|partie|part)\s*)(\d{1,3})\)?$', caseSensitive: false).firstMatch(base);
    if (tail != null) {
      number = int.parse(tail.group(1)!);
      base = base.substring(0, tail.start).trim();
    }
  }
  base = base.replaceFirst(RegExp(r'^[\s:–—]+'), '');
  final title = base.isEmpty ? '' : base[0].toUpperCase() + base.substring(1);
  return (title: title, number: number);
}

/// Tri naturel des noms (« 2 » avant « 10 »), insensible à la casse.
int naturalCompare(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final pa = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
  final pb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final na = int.tryParse(pa[i]);
    final nb = int.tryParse(pb[i]);
    final c = na != null && nb != null ? na.compareTo(nb) : pa[i].compareTo(pb[i]);
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}
