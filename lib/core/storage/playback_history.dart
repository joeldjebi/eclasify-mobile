import 'dart:convert';
import 'dart:math' show max;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import 'account_scope.dart';
import 'local_store.dart';
import '../i18n/i18n.dart';

// ── Règles de reprise ──

/// Part de la durée à partir de laquelle un enseignement est considéré comme écouté en entier.
const finishedRatio = 0.95;

/// Secondes restantes en dessous desquelles un enseignement est considéré comme écouté en entier.
const finishedTailSec = 5;

/// Nombre maximal d'enseignements gardés dans l'historique.
const historyCap = 200;

/// Écoute terminée ? 95 % de la durée atteints, ou moins de 5 s restantes. Sans durée : non.
bool isFinished(int positionSec, int? durationSec) {
  if (durationSec == null || durationSec <= 0) return false;
  return positionSec >= durationSec * finishedRatio || durationSec - positionSec < finishedTailSec;
}

/// Position où reprendre un enseignement : zéro s'il n'a jamais été écouté, s'il est terminé
/// ou presque (règle des 95 % / 5 s), sinon la dernière position mémorisée.
Duration resumePosition(HistoryEntry? entry, {int? durationSec}) {
  if (entry == null || entry.completed) return Duration.zero;
  final duration = (durationSec ?? 0) > 0 ? durationSec : entry.durationSec;
  if (entry.positionSec < finishedTailSec || isFinished(entry.positionSec, duration)) return Duration.zero;
  return Duration(seconds: entry.positionSec);
}

/// Enseignement écouté : de quoi l'afficher sans réseau (titre, ministère, pochette…),
/// la dernière position et la date de la dernière écoute.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.title,
    required this.orgId,
    required this.orgName,
    this.orgSlug = '',
    this.orgAcronym,
    this.coverUrl,
    this.coverWideUrl,
    this.coverSource,
    this.mediaKind = 'AUDIO',
    this.durationSec,
    this.preacher,
    this.branchName = '',
    this.seriesId,
    this.seriesTitle,
    required this.lastPlayedAt,
    this.positionSec = 0,
    this.completed = false,
    this.listenedSec = 0,
  });

  final String id;
  final String title;
  final String orgId;
  final String orgName;
  final String orgSlug;
  final String? orgAcronym;

  /// Liens temporaires (signés) : ils expirent ; ils sont rafraîchis dès que l'enseignement
  /// repasse par le catalogue ou l'historique du serveur. En attendant, l'image reste lisible
  /// depuis le cache (clé sans signature) ou retombe sur la couverture générée.
  final String? coverUrl;
  final String? coverWideUrl;
  final CoverSource? coverSource;
  final String mediaKind;
  final int? durationSec;
  final String? preacher;
  final String branchName;
  final String? seriesId;
  final String? seriesTitle;
  final DateTime lastPlayedAt;
  final int positionSec;
  final bool completed;

  /// Temps réellement écouté, cumulé, en secondes de média (droit de témoigner : 80 %).
  final int listenedSec;

  bool get isVideo => mediaKind == 'VIDEO';

  /// Avancement de 0 à 1 (1 si terminé).
  double get progress {
    if (completed) return 1;
    final d = durationSec ?? 0;
    return d <= 0 ? 0 : (positionSec / d).clamp(0.0, 1.0);
  }

  /// Secondes restantes (null si la durée est inconnue).
  int? get remainingSec {
    final d = durationSec ?? 0;
    if (d <= 0) return null;
    return completed ? 0 : (d - positionSec).clamp(0, d);
  }

  /// Commencé mais pas fini : affiché dans « Reprendre la lecture ».
  bool get inProgress => !completed && positionSec >= finishedTailSec && !isFinished(positionSec, durationSec);

  /// « Terminé », « Il reste 8 min », « Reprendre à 12:34 »…
  String get statusLabel {
    final l10n = AppLanguage.l10n;
    if (completed) return l10n.historyCompleted;
    final r = remainingSec;
    if (r != null && positionSec > 0) {
      if (r < 60) return l10n.historyLessThanMinuteLeft;
      return l10n.historyTimeLeft(formatRemaining(r));
    }
    return positionSec > 0 ? l10n.historyResumeAt(_clock(positionSec)) : '';
  }

  factory HistoryEntry.fromTeaching(Teaching t,
          {required DateTime at, int positionSec = 0, bool completed = false, int? durationSec, int listenedSec = 0}) =>
      HistoryEntry(
        id: t.id,
        title: t.title,
        orgId: t.org.id,
        orgName: t.org.name,
        orgSlug: t.org.slug,
        orgAcronym: t.org.acronym,
        coverUrl: t.coverUrl,
        coverWideUrl: t.coverWideUrl,
        coverSource: t.coverSource,
        mediaKind: t.mediaKind,
        durationSec: (durationSec ?? 0) > 0 ? durationSec : t.durationSec,
        preacher: t.preacher.fullName,
        branchName: t.branchName,
        seriesId: t.series?.id,
        seriesTitle: t.series?.title,
        lastPlayedAt: at,
        positionSec: positionSec,
        completed: completed,
        listenedSec: listenedSec,
      );

  /// Enseignement minimal pour relancer la lecture (le lecteur récupère le lien d'écoute).
  Teaching toTeaching() => Teaching(
        id: id,
        title: title,
        bibleReferences: const [],
        preacher: Person(id: '', firstName: preacher),
        series: seriesId == null ? null : SeriesSummary(id: seriesId!, title: seriesTitle ?? '', type: 'SERIES'),
        branchId: '',
        branchName: branchName,
        org: OrgSummary(id: orgId, name: orgName, slug: orgSlug, acronym: orgAcronym),
        durationSec: durationSec,
        coverUrl: coverUrl,
        coverWideUrl: coverWideUrl,
        coverSource: coverSource,
        mediaKind: mediaKind,
      );

  HistoryEntry copyWith({
    DateTime? lastPlayedAt,
    int? positionSec,
    bool? completed,
    int? durationSec,
    int? listenedSec,
    String? title,
    String? coverUrl,
    String? coverWideUrl,
    CoverSource? coverSource,
  }) =>
      HistoryEntry(
        id: id,
        title: title ?? this.title,
        orgId: orgId,
        orgName: orgName,
        orgSlug: orgSlug,
        orgAcronym: orgAcronym,
        coverUrl: coverUrl ?? this.coverUrl,
        coverWideUrl: coverWideUrl ?? this.coverWideUrl,
        coverSource: coverSource ?? this.coverSource,
        mediaKind: mediaKind,
        durationSec: durationSec ?? this.durationSec,
        preacher: preacher,
        branchName: branchName,
        seriesId: seriesId,
        seriesTitle: seriesTitle,
        lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
        positionSec: positionSec ?? this.positionSec,
        completed: completed ?? this.completed,
        listenedSec: listenedSec ?? this.listenedSec,
      );

  /// Même entrée avec les liens de pochette frais du serveur (la position ne change pas).
  HistoryEntry withFreshCover(String? coverUrl, String? coverWideUrl, CoverSource? coverSource) => HistoryEntry(
        id: id,
        title: title,
        orgId: orgId,
        orgName: orgName,
        orgSlug: orgSlug,
        orgAcronym: orgAcronym,
        coverUrl: coverUrl,
        coverWideUrl: coverWideUrl,
        coverSource: coverSource,
        mediaKind: mediaKind,
        durationSec: durationSec,
        preacher: preacher,
        branchName: branchName,
        seriesId: seriesId,
        seriesTitle: seriesTitle,
        lastPlayedAt: lastPlayedAt,
        positionSec: positionSec,
        completed: completed,
        listenedSec: listenedSec,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'orgId': orgId,
        'orgName': orgName,
        'orgSlug': orgSlug,
        'orgAcronym': orgAcronym,
        'coverUrl': coverUrl,
        'coverWideUrl': coverWideUrl,
        'coverSource': coverSource?.name,
        'mediaKind': mediaKind,
        'durationSec': durationSec,
        'preacher': preacher,
        'branchName': branchName,
        'seriesId': seriesId,
        'seriesTitle': seriesTitle,
        'lastPlayedAt': lastPlayedAt.toUtc().toIso8601String(),
        'positionSec': positionSec,
        'completed': completed,
        'listenedSec': listenedSec,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        title: j['title'] as String,
        orgId: (j['orgId'] as String?) ?? '',
        orgName: (j['orgName'] as String?) ?? '',
        orgSlug: (j['orgSlug'] as String?) ?? '',
        orgAcronym: j['orgAcronym'] as String?,
        coverUrl: j['coverUrl'] as String?,
        coverWideUrl: j['coverWideUrl'] as String?,
        coverSource: CoverSource.parse(j['coverSource']),
        mediaKind: (j['mediaKind'] as String?) ?? 'AUDIO',
        durationSec: j['durationSec'] as int?,
        preacher: j['preacher'] as String?,
        branchName: (j['branchName'] as String?) ?? '',
        seriesId: j['seriesId'] as String?,
        seriesTitle: j['seriesTitle'] as String?,
        lastPlayedAt: DateTime.tryParse((j['lastPlayedAt'] as String?) ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        positionSec: (j['positionSec'] as int?) ?? 0,
        completed: (j['completed'] as bool?) ?? false,
        listenedSec: (j['listenedSec'] as num?)?.toInt() ?? 0,
      );

  /// Élément de GET /me/history : enseignement du catalogue + `progress`.
  factory HistoryEntry.fromServer(Map<String, dynamic> j) {
    final t = Teaching.fromJson(j);
    final p = (j['progress'] as Map?)?.cast<String, dynamic>() ?? const {};
    return HistoryEntry.fromTeaching(
      t,
      at: DateTime.tryParse((p['updatedAt'] as String?) ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      positionSec: (p['positionSec'] as int?) ?? 0,
      completed: (p['completed'] as bool?) ?? false,
      durationSec: p['durationSec'] as int?,
      listenedSec: (p['listenedSec'] as num?)?.toInt() ?? 0,
    );
  }
}

/// « 8 min », « 1 h 05 min » (temps restant).
String formatRemaining(int seconds) {
  final h = seconds ~/ 3600;
  final m = ((seconds % 3600) / 60).ceil();
  if (h > 0) return AppLanguage.l10n.historyHoursMinutes(h, m.toString().padLeft(2, '0'));
  return AppLanguage.l10n.historyMinutes(m);
}

String _clock(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

// ── Opérations sur la liste (pures, testées) ──

/// Trie du plus récent au plus ancien et garde au plus [cap] éléments.
List<HistoryEntry> sortAndCap(Iterable<HistoryEntry> entries, {int cap = historyCap}) {
  final list = entries.toList()..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
  return list.length > cap ? list.sublist(0, cap) : list;
}

/// Remplace (ou ajoute) l'entrée de même identifiant.
List<HistoryEntry> upsertEntry(List<HistoryEntry> list, HistoryEntry entry, {int cap = historyCap}) =>
    sortAndCap([entry, ...list.where((e) => e.id != entry.id)], cap: cap);

/// Fusion téléphone ↔ serveur : pour chaque enseignement, la dernière écoute l'emporte.
/// Les informations d'affichage fraîches du serveur (pochette signée) sont gardées.
List<HistoryEntry> mergeHistories(List<HistoryEntry> local, List<HistoryEntry> remote, {int cap = historyCap}) {
  final byId = {for (final e in local) e.id: e};
  for (final r in remote) {
    final l = byId[r.id];
    // Le temps écouté ne diminue jamais : le plus grand cumul est gardé (autre appareil, visite précédente)
    final listened = l == null ? r.listenedSec : (r.listenedSec > l.listenedSec ? r.listenedSec : l.listenedSec);
    if (l == null || r.lastPlayedAt.isAfter(l.lastPlayedAt)) {
      byId[r.id] = r.copyWith(listenedSec: listened);
    } else {
      byId[r.id] = l.withFreshCover(r.coverUrl, r.coverWideUrl, r.coverSource).copyWith(listenedSec: listened);
    }
  }
  return sortAndCap(byId.values, cap: cap);
}

// ── Historique gardé sur le téléphone ──

/// Historique d'écoute (« Récents ») et positions de reprise, **par compte** : chaque compte
/// connecté a le sien, l'écoute sans compte aussi (voir account_scope.dart). Il se reconstruit
/// quand le compte change. Les anciennes clés `eclesify.history` et `eclesify.positions`
/// (attribuées au premier compte connecté) sont reprises à la première lecture.
class PlaybackHistoryNotifier extends Notifier<List<HistoryEntry>> {
  /// Préfixe de la clé ; la clé réelle est [keyFor].
  static const key = AccountData.playbackHistory;

  /// Clé de l'historique du compte [userId] (null : écoute sans compte).
  static String keyFor(String? userId) => AccountData.key(key, userId);

  late String _key;

  @override
  List<HistoryEntry> build() {
    final userId = ref.watch(accountScopeProvider);
    _key = keyFor(userId);
    final prefs = ref.read(prefsProvider);
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return sortAndCap((jsonDecode(raw) as List).map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)));
      } catch (_) {
        return [];
      }
    }
    return userId == null ? [] : _migrateOld(userId);
  }

  /// Reprend l'ancien historique (30 éléments) et les anciennes positions du compte.
  List<HistoryEntry> _migrateOld(String userId) {
    final prefs = ref.read(prefsProvider);
    final oldHistoryKey = AccountData.key(AccountData.oldHistory, userId);
    final oldPositionsKey = AccountData.key(AccountData.oldPositions, userId);
    try {
      final positions = prefs.getString(oldPositionsKey) == null
          ? <String, int>{}
          : Map<String, int>.from(jsonDecode(prefs.getString(oldPositionsKey)!) as Map);
      final old = prefs.getString(oldHistoryKey);
      if (old == null) return [];
      final now = DateTime.now();
      final items = (jsonDecode(old) as List).cast<Map<String, dynamic>>();
      final migrated = <HistoryEntry>[
        for (var i = 0; i < items.length; i++)
          HistoryEntry(
            id: items[i]['id'] as String,
            title: items[i]['title'] as String,
            orgId: (items[i]['seed'] as String?) ?? '',
            orgName: (items[i]['subtitle'] as String?) ?? '',
            durationSec: items[i]['durationSec'] as int?,
            // L'ordre d'origine est gardé : une minute d'écart entre deux éléments
            lastPlayedAt: now.subtract(Duration(minutes: i)),
            positionSec: positions[items[i]['id']] ?? 0,
          ),
      ];
      final list = sortAndCap(migrated);
      _persist(list);
      prefs.remove(oldHistoryKey);
      prefs.remove(oldPositionsKey);
      return list;
    } catch (_) {
      return [];
    }
  }

  HistoryEntry? entry(String id) {
    for (final e in state) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Écoute d'un enseignement : met à jour sa position et le remonte en tête.
  /// [completed] absent : déduit de la position (95 % / 5 s).
  HistoryEntry record(Teaching t, {required Duration position, Duration? duration, bool? completed, DateTime? at, int? listenedSec}) {
    final durationSec = (duration?.inSeconds ?? 0) > 0 ? duration!.inSeconds : (t.durationSec ?? entry(t.id)?.durationSec);
    final pos = position.inSeconds;
    final done = completed ?? isFinished(pos, durationSec);
    final previous = entry(t.id);
    final next = HistoryEntry.fromTeaching(
      t,
      at: at ?? DateTime.now(),
      positionSec: done && durationSec != null ? durationSec : pos,
      completed: done,
      durationSec: durationSec,
      // Le cumul ne diminue jamais ; sans nouvelle mesure, l'ancien est gardé
      listenedSec: max(listenedSec ?? 0, previous?.listenedSec ?? 0),
    );
    // Snapshot minimal (lecture hors ligne d'un téléchargement) : on garde la pochette connue
    final merged = next.coverUrl == null && next.coverWideUrl == null && previous != null
        ? next.withFreshCover(previous.coverUrl, previous.coverWideUrl, previous.coverSource)
        : next;
    _set(upsertEntry(state, merged));
    return merged;
  }

  /// Le serveur connaît un cumul plus grand que celui envoyé (autre appareil, visite précédente) :
  /// l'écart s'ajoute à la base locale, sans perdre le temps écouté depuis l'envoi. La position et
  /// la date d'écoute ne changent pas (rien à renvoyer).
  void addListened(String id, int gapSec) {
    final e = entry(id);
    if (e == null || gapSec <= 0) return;
    _set([for (final x in state) x.id == id ? x.copyWith(listenedSec: x.listenedSec + gapSec) : x]);
  }

  /// Rafraîchit titre et pochettes (liens signés) des enseignements de l'historique à partir
  /// de données fraîches du catalogue, sans toucher à l'ordre ni aux positions.
  void refreshFrom(Iterable<Teaching> fresh) {
    if (state.isEmpty) return;
    final byId = {for (final t in fresh) t.id: t};
    var changed = false;
    final next = <HistoryEntry>[];
    for (final e in state) {
      final t = byId[e.id];
      if (t != null && (t.coverUrl != e.coverUrl || t.coverWideUrl != e.coverWideUrl || t.title != e.title)) {
        changed = true;
        next.add(e.withFreshCover(t.coverUrl, t.coverWideUrl, t.coverSource).copyWith(title: t.title));
      } else {
        next.add(e);
      }
    }
    if (changed) _set(next);
  }

  void remove(String id) => _set(state.where((e) => e.id != id).toList());

  void clear() => _set(const []);

  /// Fusion avec l'historique du serveur (la dernière écoute l'emporte).
  void merge(List<HistoryEntry> remote) => _set(mergeHistories(state, remote));

  void _set(List<HistoryEntry> list) {
    state = list;
    _persist(list);
  }

  void _persist(List<HistoryEntry> list) =>
      ref.read(prefsProvider).setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
}

final playbackHistoryProvider =
    NotifierProvider<PlaybackHistoryNotifier, List<HistoryEntry>>(PlaybackHistoryNotifier.new);

/// Entrée d'historique d'un enseignement (null s'il n'a jamais été écouté).
final historyEntryProvider = Provider.family<HistoryEntry?, String>((ref, id) {
  final list = ref.watch(playbackHistoryProvider);
  for (final e in list) {
    if (e.id == id) return e;
  }
  return null;
});

/// « Reprendre la lecture » : commencés mais pas finis, du plus récent au plus ancien.
final continueListeningProvider = Provider<List<HistoryEntry>>(
  (ref) => ref.watch(playbackHistoryProvider).where((e) => e.inProgress).toList(),
);
