import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/home/needs_section.dart' show needTeachingsProvider;
import '../../router.dart';
import '../api/impact.dart' show needsProvider;
import '../api/api_client.dart';
import '../auth/auth_controller.dart';
import '../i18n/i18n.dart';
import '../lives/live_alerts.dart';
import '../storage/local_store.dart';
import '../storage/my_needs.dart';
import '../storage/playback_history.dart';
import '../push/push_service.dart';
import 'companion_rules.dart';

// Notifications d'accompagnement programmées par l'app (voir companion_rules.dart) :
//  • « Reprendre » : un message commencé il y a 1 à 7 jours et pas fini (jamais deux fois le même) ;
//  • « Pour ce que vous vivez » : un message du thème d'un besoin choisi, pris parmi ceux que
//    l'accueil a déjà chargés (aucune requête de plus : le serveur n'apprend rien des besoins) ; le
//    texte ne nomme jamais le besoin (écran verrouillé). Rien de chargé : texte général, page du thème.
// Elles marchent sans compte et sans réseau. Elles ne partent jamais app ouverte : la programmation
// est retirée quand l'app passe au premier plan et refaite quand elle le quitte (état d'écoute à
// jour). Rien n'est programmé si le téléphone refuse les notifications, ni dans les 24 h qui
// suivent une notification de publication (message publié, direct).
// Mesure : compteurs anonymes par jour et par type (envoyées, ouvertes) envoyés à l'API
// (POST /push/companion-stats), sans compte, sans contenu ni besoin.

/// Clés de stockage (téléphone).
abstract final class CompanionKeys {
  static const seed = 'eclesify.companion.seed';
  static const scheduled = 'eclesify.companion.scheduled';
  static const sent = 'eclesify.companion.sent';
  static const stats = 'eclesify.companion.stats';
  static const muted = 'eclesify.companion.muted';

  /// Compteurs pas encore envoyés à l'API : {« AAAA-MM-JJ|type » : {s, o}}.
  static const pending = 'eclesify.companion.pending';

  /// Dernière notification de publication reçue (millisecondes).
  static const lastPublication = 'eclesify.companion.lastPublicationAt';
}

/// Note une notification de publication (message, direct) reçue ou touchée : pas de suggestion de
/// l'app dans les 24 h qui suivent.
void notePublicationPush(SharedPreferences prefs, DateTime at) {
  final current = prefs.getInt(CompanionKeys.lastPublication) ?? 0;
  if (at.millisecondsSinceEpoch > current) prefs.setInt(CompanionKeys.lastPublication, at.millisecondsSinceEpoch);
}

/// Contenus déjà proposés gardés en mémoire (les plus anciens sont oubliés).
const companionSentCap = 100;

int companionNotificationId(String day) => notificationIdFor('companion:$day');

/// Types programmés par l'app coupés par le fidèle (Profil → Notifications → Suggestions).
class CompanionMutedNotifier extends Notifier<Set<CompanionLocalType>> {
  @override
  Set<CompanionLocalType> build() {
    final raw = ref.read(prefsProvider).getStringList(CompanionKeys.muted) ?? const <String>[];
    return {
      for (final t in CompanionLocalType.values)
        if (raw.contains(t.name)) t,
    };
  }

  void set(CompanionLocalType type, bool on) {
    state = on ? state.difference({type}) : {...state, type};
    ref.read(prefsProvider).setStringList(CompanionKeys.muted, [for (final t in state) t.name]..sort());
  }
}

final companionMutedProvider = NotifierProvider<CompanionMutedNotifier, Set<CompanionLocalType>>(CompanionMutedNotifier.new);

/// Autorisation des notifications par le téléphone (null : inconnue) ; remplacée dans les tests.
final companionPermissionProvider = Provider<Future<bool?> Function()>(
  (ref) =>
      () => ref.read(pushProvider).permissionGranted(),
);

/// Dernière notification de publication connue du serveur (GET /me/push → lastPublicationAt) ;
/// null sans compte ou hors connexion. Remplacée dans les tests.
final companionLastPublicationProvider = Provider<Future<DateTime?> Function()>(
  (ref) => () async {
    if (ref.read(meProvider) == null) return null;
    try {
      final res = await ref.read(apiProvider).get<Map<String, dynamic>>('/me/push').timeout(const Duration(seconds: 4));
      return DateTime.tryParse(res['lastPublicationAt'] as String? ?? '');
    } catch (_) {
      return null;
    }
  },
);

/// Envoi des compteurs anonymes (POST /push/companion-stats) ; true si accepté. Remplacé dans les tests.
final companionStatsUploadProvider = Provider<Future<bool> Function(Map<String, dynamic> body)>(
  (ref) => (body) async {
    try {
      await ref.read(apiProvider).post<dynamic>('/push/companion-stats', body).timeout(const Duration(seconds: 6));
      return true;
    } catch (_) {
      return false;
    }
  },
);

class CompanionScheduler {
  CompanionScheduler(this.ref, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final Ref ref;
  final DateTime Function() _now;

  LiveNotificationsBackend get _backend => ref.read(liveNotificationsBackendProvider);

  String get _seed {
    final prefs = ref.read(prefsProvider);
    var s = prefs.getString(CompanionKeys.seed);
    if (s == null || s.isEmpty) {
      final r = Random.secure();
      s = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      prefs.setString(CompanionKeys.seed, s);
    }
    return s;
  }

  Map<String, Map<String, dynamic>> _readScheduled() {
    final raw = ref.read(prefsProvider).getString(CompanionKeys.scheduled);
    if (raw == null) return {};
    try {
      return {for (final e in (jsonDecode(raw) as Map).entries) e.key as String: Map<String, dynamic>.from(e.value as Map)};
    } catch (_) {
      return {};
    }
  }

  Map<CompanionLocalType, TypeStats> readStats() {
    final raw = ref.read(prefsProvider).getString(CompanionKeys.stats);
    if (raw == null) return {};
    try {
      final m = jsonDecode(raw) as Map;
      return {
        for (final t in CompanionLocalType.values)
          if (m.containsKey(t.name)) t: TypeStats.fromJson(m[t.name]),
      };
    } catch (_) {
      return {};
    }
  }

  Map<String, Map<String, int>> readPending() {
    final raw = ref.read(prefsProvider).getString(CompanionKeys.pending);
    if (raw == null) return {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map).entries)
          e.key as String: {'s': ((e.value as Map)['s'] as num?)?.toInt() ?? 0, 'o': ((e.value as Map)['o'] as num?)?.toInt() ?? 0},
      };
    } catch (_) {
      return {};
    }
  }

  void _count(String day, CompanionLocalType type, {int sent = 0, int opened = 0}) {
    final pending = readPending();
    final row = pending['$day|${type.name}'] ?? {'s': 0, 'o': 0};
    pending['$day|${type.name}'] = {'s': row['s']! + sent, 'o': row['o']! + opened};
    ref.read(prefsProvider).setString(CompanionKeys.pending, jsonEncode(pending));
  }

  /// Envoie les compteurs en attente (30 derniers jours) ; effacés une fois acceptés.
  Future<void> _upload(DateTime now) async {
    final pending = readPending();
    if (pending.isEmpty) return;
    final oldest = dayKey(DateTime(now.year, now.month, now.day - 30));
    final items = <Map<String, dynamic>>[];
    for (final MapEntry(key: k, value: v) in pending.entries) {
      final [day, type] = k.split('|');
      if (day.compareTo(oldest) < 0) continue;
      items.add({'date': day, 'type': type, 'sent': v['s']!.clamp(0, 5), 'opened': v['o']!.clamp(0, 5)});
      if (items.length == 62) break;
    }
    final ok =
        items.isEmpty ||
        await ref.read(companionStatsUploadProvider)({
          'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
          'items': items,
        });
    if (!ok) return;
    // Relu (un compteur a pu bouger pendant l'envoi) : on retire ce qui a été accepté
    final after = readPending()..removeWhere((k, _) => k.split('|').first.compareTo(oldest) < 0);
    for (final i in items) {
      final k = '${i['date']}|${i['type']}';
      final row = after[k];
      if (row == null) continue;
      final s = row['s']! - (i['sent'] as int), o = row['o']! - (i['opened'] as int);
      if (s <= 0 && o <= 0) {
        after.remove(k);
      } else {
        after[k] = {'s': s < 0 ? 0 : s, 'o': o < 0 ? 0 : o};
      }
    }
    await ref.read(prefsProvider).setString(CompanionKeys.pending, jsonEncode(after));
  }

  void _writeStats(Map<CompanionLocalType, TypeStats> stats) =>
      ref.read(prefsProvider).setString(CompanionKeys.stats, jsonEncode({for (final e in stats.entries) e.key.name: e.value.toJson()}));

  Future<void> _queue = Future.value();

  /// Refait la programmation (appels mis en file : jamais deux programmations en même temps).
  Future<void> sync() => _queue = _queue.then((_) => _sync()).catchError((Object _) {});

  /// App au premier plan : les suggestions à venir sont retirées (rien ne s'affiche pendant qu'on
  /// utilise l'app) ; celles déjà parties restent notées pour être comptées.
  Future<void> suspend() => _queue = _queue.then((_) => _suspend()).catchError((Object _) {});

  /// Selon l'état de l'app : retire (premier plan) ou programme (arrière-plan).
  Future<void> refresh() => ref.read(appInForegroundProvider)() ? suspend() : sync();

  Future<void> _suspend() async {
    final now = _now();
    final kept = <String, Map<String, dynamic>>{};
    for (final MapEntry(key: day, value: e) in _readScheduled().entries) {
      final at = DateTime.tryParse(e['at'] as String? ?? '');
      if (at != null && !at.isAfter(now)) {
        kept[day] = e;
      } else {
        await _backend.cancel(companionNotificationId(day));
      }
    }
    await ref.read(prefsProvider).setString(CompanionKeys.scheduled, jsonEncode(kept));
  }

  Future<void> _sync() async {
    final prefs = ref.read(prefsProvider);
    final now = _now();
    final stats = readStats();
    final sent = [...prefs.getStringList(CompanionKeys.sent) ?? const <String>[]];

    // 1. Celles qui sont parties sont comptées ; les autres sont annulées pour être refaites
    for (final MapEntry(key: day, value: e) in _readScheduled().entries) {
      final at = DateTime.tryParse(e['at'] as String? ?? '');
      final type = CompanionLocalType.values.where((t) => t.name == e['type']).firstOrNull;
      if (at != null && !at.isAfter(now)) {
        if (type != null) {
          stats[type] = TypeStats(sent: (stats[type]?.sent ?? 0) + 1, opened: stats[type]?.opened ?? 0);
          _count(day, type, sent: 1);
        }
        final content = e['content'];
        if (content is String && !sent.contains(content)) sent.add(content);
      } else {
        await _backend.cancel(companionNotificationId(day));
      }
    }
    if (sent.length > companionSentCap) sent.removeRange(0, sent.length - companionSentCap);
    await prefs.setStringList(CompanionKeys.sent, sent);
    _writeStats(stats);

    // 2. Nouvelle programmation (réglage « Notifications » coupé ou refus du téléphone : rien)
    final next = <String, Map<String, dynamic>>{};
    final enabled = ref.read(settingsProvider)['notifications'] ?? true;
    final muted = ref.read(companionMutedProvider);
    final granted = enabled ? await ref.read(companionPermissionProvider)() : null;
    if (enabled && granted != false && muted.length < CompanionLocalType.values.length) {
      // Dernière notification de publication : notée sur le téléphone, et selon le serveur
      final remote = await ref.read(companionLastPublicationProvider)();
      if (remote != null) notePublicationPush(prefs, remote);
      final lastMs = prefs.getInt(CompanionKeys.lastPublication);
      final lastPublication = lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs);
      final seed = _seed;
      final history = [
        for (final h in ref.read(playbackHistoryProvider))
          if (h.inProgress) h,
      ]..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
      final byId = {for (final h in history) h.id: h};
      final finished = {
        for (final h in ref.read(playbackHistoryProvider))
          if (h.completed) h.id,
      };
      final needSlugs = ref.read(myNeedsProvider).slugs;
      final needs = {for (final n in ref.read(needsProvider).value ?? const []) n.slug: n};
      final taken = {...sent};
      final l10n = AppLanguage.l10n;

      final today = DateTime(now.year, now.month, now.day);
      for (var d = 0; d < companionHorizonDays; d++) {
        final date = DateTime(today.year, today.month, today.day + d);
        if (!isAppDay(date)) continue;
        final day = dayKey(date);
        final fireAt = date.add(Duration(minutes: plannedMinute(seed, day)));
        if (!fireAt.isAfter(now) || afterPublication(fireAt, lastPublication)) continue;

        final resumeId = muted.contains(CompanionLocalType.resume)
            ? null
            : resumeCandidate([for (final h in history) (h.id, h.lastPlayedAt)], fireAt, taken);
        final needSlug = muted.contains(CompanionLocalType.needs) ? null : needCandidate(needSlugs, date);
        final type = pickType(
          [if (resumeId != null) CompanionLocalType.resume, if (needSlug != null) CompanionLocalType.needs],
          stats,
          dailyRandom(seed, day),
        );
        if (type == null) continue;

        final String title, body, location, content;
        if (type == CompanionLocalType.resume) {
          final h = byId[resumeId]!;
          final left = h.remainingSec;
          title = l10n.companionResumeTitle;
          body = left != null && left >= 60
              ? l10n.companionResumeBody(formatRemaining(left), h.title)
              : l10n.companionResumeBodyShort(h.title);
          location = '/t/${Uri.encodeComponent(h.id)}';
          content = h.id;
          taken.add(h.id);
        } else {
          final theme = needs[needSlug]?.themeSlug ?? '';
          // Messages déjà chargés par l'accueil seulement (ref.exists : aucune requête lancée ici)
          final loaded = theme.isNotEmpty && ref.exists(needTeachingsProvider(theme))
              ? ref.read(needTeachingsProvider(theme)).value?.items ?? const []
              : const [];
          final t = pickNeedTeaching(
            [
              for (final t in loaded)
                if (!finished.contains(t.id)) t.id,
            ],
            taken,
            '$seed:$day',
          );
          title = l10n.companionNeedsTitle;
          if (t != null) {
            final teaching = loaded.firstWhere((x) => x.id == t);
            body = l10n.companionNeedsTeachingBody(teaching.title, teaching.servant?.displayName ?? teaching.org.name);
            location = '/t/${Uri.encodeComponent(t)}';
            content = t;
            taken.add(t);
          } else {
            body = l10n.companionNeedsBody;
            location = theme.isEmpty ? '/home' : '/home/theme/${Uri.encodeComponent(theme)}';
            content = 'need:$needSlug';
          }
        }
        await _backend.schedule(
          id: companionNotificationId(day),
          title: title,
          body: body,
          at: fireAt,
          payload: companionPayload(type, location),
          companion: true,
        );
        next[day] = {'at': fireAt.toUtc().toIso8601String(), 'type': type.name, 'content': content};
      }
    }
    await prefs.setString(CompanionKeys.scheduled, jsonEncode(next));
    await _upload(now);
  }

  /// Notification touchée : ouverture comptée (le type devient plus fréquent), puis navigation.
  void open(String payload) {
    final p = parseCompanionPayload(payload);
    final type = p.type;
    if (type != null) {
      final stats = readStats();
      stats[type] = TypeStats(sent: stats[type]?.sent ?? 0, opened: (stats[type]?.opened ?? 0) + 1);
      _writeStats(stats);
      _count(dayKey(_now()), type, opened: 1);
    }
    final location = p.location;
    if (location == null) return;
    final router = ref.read(routerProvider);
    location == '/home' ? router.go(location) : router.push(location);
  }
}

final companionSchedulerProvider = Provider<CompanionScheduler>(CompanionScheduler.new);

/// Garde la programmation à jour : réglages, besoins, langue, passage en arrière-plan.
/// À observer depuis l'app (après l'initialisation des notifications).
final companionSyncProvider = Provider<void>((ref) {
  final s = ref.read(companionSchedulerProvider);
  ref.listen(settingsProvider.select((v) => v['notifications']), (_, _) => s.refresh());
  ref.listen(companionMutedProvider, (_, _) => s.refresh());
  ref.listen(myNeedsProvider, (_, _) => s.refresh());
  ref.listen(appLanguageProvider, (_, _) => s.refresh());
  ref.listen(pushPermissionProvider, (_, _) => s.refresh());
  final observer = _LifecycleObserver(s);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
  s.refresh();
});

/// Premier plan : suggestions retirées ; l'app quitte le premier plan (y compris le sélecteur
/// d'apps, d'où l'on ferme souvent l'app) : suggestions programmées.
class _LifecycleObserver with WidgetsBindingObserver {
  _LifecycleObserver(this.scheduler);
  final CompanionScheduler scheduler;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        scheduler.suspend();
      case AppLifecycleState.inactive || AppLifecycleState.paused || AppLifecycleState.hidden:
        scheduler.sync();
      case AppLifecycleState.detached:
        break;
    }
  }
}
