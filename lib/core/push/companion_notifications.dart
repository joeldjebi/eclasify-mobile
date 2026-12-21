import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../router.dart';
import '../api/impact.dart' show needsProvider;
import '../i18n/i18n.dart';
import '../lives/live_alerts.dart';
import '../storage/local_store.dart';
import '../storage/my_needs.dart';
import '../storage/playback_history.dart';
import 'companion_rules.dart';

// Notifications d'accompagnement programmées par l'app (voir companion_rules.dart) :
//  • « Reprendre » : un message commencé il y a 1 à 7 jours et pas fini (jamais deux fois le même) ;
//  • « Pour ce que vous vivez » : les besoins choisis restent sur le téléphone ; le texte de la
//    notification ne les nomme pas (écran verrouillé), elle ouvre la page du thème.
// Elles marchent sans compte et sans réseau. La programmation est refaite au lancement, à chaque
// passage en arrière-plan (état d'écoute à jour) et quand un réglage change.

/// Clés de stockage (téléphone).
abstract final class CompanionKeys {
  static const seed = 'eclesify.companion.seed';
  static const scheduled = 'eclesify.companion.scheduled';
  static const sent = 'eclesify.companion.sent';
  static const stats = 'eclesify.companion.stats';
  static const muted = 'eclesify.companion.muted';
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

  void _writeStats(Map<CompanionLocalType, TypeStats> stats) =>
      ref.read(prefsProvider).setString(CompanionKeys.stats, jsonEncode({for (final e in stats.entries) e.key.name: e.value.toJson()}));

  Future<void> _queue = Future.value();

  /// Refait la programmation (appels mis en file : jamais deux programmations en même temps).
  Future<void> sync() => _queue = _queue.then((_) => _sync()).catchError((Object _) {});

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
        if (type != null) stats[type] = TypeStats(sent: (stats[type]?.sent ?? 0) + 1, opened: stats[type]?.opened ?? 0);
        final content = e['content'];
        if (content is String && !sent.contains(content)) sent.add(content);
      } else {
        await _backend.cancel(companionNotificationId(day));
      }
    }
    if (sent.length > companionSentCap) sent.removeRange(0, sent.length - companionSentCap);
    await prefs.setStringList(CompanionKeys.sent, sent);
    _writeStats(stats);

    // 2. Nouvelle programmation (réglage « Notifications » coupé : rien)
    final next = <String, Map<String, dynamic>>{};
    final enabled = ref.read(settingsProvider)['notifications'] ?? true;
    final muted = ref.read(companionMutedProvider);
    if (enabled && muted.length < CompanionLocalType.values.length) {
      final seed = _seed;
      final history = [
        for (final h in ref.read(playbackHistoryProvider))
          if (h.inProgress) h,
      ]..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
      final byId = {for (final h in history) h.id: h};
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
        if (!fireAt.isAfter(now)) continue;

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
          title = l10n.companionNeedsTitle;
          body = l10n.companionNeedsBody;
          location = theme.isEmpty ? '/home' : '/home/theme/${Uri.encodeComponent(theme)}';
          content = 'need:$needSlug';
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
  }

  /// Notification touchée : ouverture comptée (le type devient plus fréquent), puis navigation.
  void open(String payload) {
    final p = parseCompanionPayload(payload);
    final type = p.type;
    if (type != null) {
      final stats = readStats();
      stats[type] = TypeStats(sent: stats[type]?.sent ?? 0, opened: (stats[type]?.opened ?? 0) + 1);
      _writeStats(stats);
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
  ref.listen(settingsProvider.select((v) => v['notifications']), (_, _) => s.sync());
  ref.listen(companionMutedProvider, (_, _) => s.sync());
  ref.listen(myNeedsProvider, (_, _) => s.sync());
  ref.listen(appLanguageProvider, (_, _) => s.sync());
  ref.listen(needsProvider, (_, next) {
    if (next.hasValue) s.sync();
  });
  final observer = _LifecycleObserver(s.sync);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
  s.sync();
});

class _LifecycleObserver with WidgetsBindingObserver {
  _LifecycleObserver(this.onChange);
  final void Function() onChange;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.resumed) onChange();
  }
}
