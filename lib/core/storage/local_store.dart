import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

/// Préférences gardées sur le téléphone : églises suivies, église locale, réglages
/// (historique et positions d'écoute : playback_history.dart). Les églises suivies passeront côté serveur quand l'API le proposera.
final prefsProvider = Provider<SharedPreferences>((_) => throw UnimplementedError('initialisé dans main'));

class FollowsNotifier extends Notifier<List<OrgSummary>> {
  static const _key = 'eclesify.follows';

  @override
  List<OrgSummary> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((o) => OrgSummary.fromStored(o as Map<String, dynamic>)).toList();
  }

  bool isFollowing(String orgId) => state.any((o) => o.id == orgId);

  void toggle(OrgSummary org) {
    state = isFollowing(org.id) ? state.where((o) => o.id != org.id).toList() : [...state, org];
    _save();
  }

  /// Met à jour nom, sigle et logo des églises suivies à partir de données fraîches du catalogue
  /// (le lien du logo est temporaire : celui gardé sur le téléphone finit par expirer).
  void refreshFrom(Iterable<OrgSummary> fresh) {
    final byId = {for (final o in fresh) o.id: o};
    var changed = false;
    final next = <OrgSummary>[];
    for (final o in state) {
      final f = byId[o.id];
      if (f != null && (f.logoUrl != o.logoUrl || f.name != o.name || f.acronym != o.acronym || f.slug != o.slug)) {
        changed = true;
        next.add(OrgSummary(id: o.id, name: f.name, slug: f.slug, acronym: f.acronym, logoUrl: f.logoUrl));
      } else {
        next.add(o);
      }
    }
    if (!changed) return;
    state = next;
    _save();
  }

  /// Ajoute les églises suivies depuis un autre appareil (abonnements du compte).
  void addAll(Iterable<OrgSummary> orgs) {
    final known = state.map((o) => o.id).toSet();
    final added = orgs.where((o) => !known.contains(o.id)).toList();
    if (added.isEmpty) return;
    state = [...state, ...added];
    _save();
  }

  void setAll(List<OrgSummary> orgs) {
    state = orgs;
    _save();
  }

  void _save() => ref.read(prefsProvider).setString(_key, jsonEncode(state.map((o) => o.toJson()).toList()));
}

final followsProvider = NotifierProvider<FollowsNotifier, List<OrgSummary>>(FollowsNotifier.new);

/// Église locale choisie, par ministère (identifiant de branche).
class LocalChurchNotifier extends Notifier<Map<String, String>> {
  static const _key = 'eclesify.localChurch';

  @override
  Map<String, String> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  void set(String orgId, String branchId) {
    state = {...state, orgId: branchId};
    ref.read(prefsProvider).setString(_key, jsonEncode(state));
  }
}

final localChurchProvider = NotifierProvider<LocalChurchNotifier, Map<String, String>>(LocalChurchNotifier.new);

/// Réglages du profil (interrupteurs).
class SettingsNotifier extends Notifier<Map<String, bool>> {
  static const _key = 'eclesify.settings';
  static const defaults = {'wifiOnly': true, 'notifications': true, 'autoDownload': false, 'hapticsOff': false};

  @override
  Map<String, bool> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    return {...defaults, if (raw != null) ...Map<String, bool>.from(jsonDecode(raw) as Map)};
  }

  void toggle(String key) {
    state = {...state, key: !(state[key] ?? false)};
    ref.read(prefsProvider).setString(_key, jsonEncode(state));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Map<String, bool>>(SettingsNotifier.new);

/// Premier lancement déjà passé ?
final onboardedProvider = NotifierProvider<OnboardedNotifier, bool>(OnboardedNotifier.new);

class OnboardedNotifier extends Notifier<bool> {
  static const _key = 'eclesify.onboarded';
  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void done() {
    state = true;
    ref.read(prefsProvider).setBool(_key, true);
  }
}

/// Série suivie, gardée sur le téléphone (l'historique d'écoute est dans playback_history.dart).
class StoredItem {
  StoredItem({required this.id, required this.title, required this.subtitle, this.seed, this.durationSec});
  final String id;
  final String title;
  final String subtitle;
  final String? seed;
  final int? durationSec;

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'subtitle': subtitle, 'seed': seed, 'durationSec': durationSec};
  factory StoredItem.fromJson(Map<String, dynamic> j) => StoredItem(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: j['subtitle'] as String,
        seed: j['seed'] as String?,
        durationSec: j['durationSec'] as int?,
      );
}

/// Liste ordonnée (plus récent en premier) persistée sous une clé.
class StoredListNotifier extends Notifier<List<StoredItem>> {
  StoredListNotifier(this.key, {this.max = 50});
  final String key;
  final int max;

  @override
  List<StoredItem> build() {
    final raw = ref.read(prefsProvider).getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => StoredItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  bool contains(String id) => state.any((e) => e.id == id);

  /// Ajoute en tête (ou remonte un élément existant).
  void push(StoredItem item) {
    state = [item, ...state.where((e) => e.id != item.id)].take(max).toList();
    _save();
  }

  void toggle(StoredItem item) {
    state = contains(item.id) ? state.where((e) => e.id != item.id).toList() : [item, ...state];
    _save();
  }

  void _save() => ref.read(prefsProvider).setString(key, jsonEncode(state.map((e) => e.toJson()).toList()));
}

final followedSeriesProvider = NotifierProvider<StoredListNotifier, List<StoredItem>>(
  () => StoredListNotifier('eclesify.followedSeries', max: 100),
);

/// Identifiant anonyme et aléatoire de l'installation (écoutes qualifiées sans compte) :
/// le serveur n'en garde qu'une empreinte.
final deviceIdProvider = Provider<String>((ref) {
  const key = 'eclesify.deviceId';
  final prefs = ref.read(prefsProvider);
  final existing = prefs.getString(key);
  if (existing != null) return existing;
  final random = Random.secure();
  final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  prefs.setString(key, id);
  return id;
});

/// Pasteurs suivis, gardés sur le téléphone (fusionnés avec le compte à la connexion).
class FollowedPreachersNotifier extends Notifier<List<Person>> {
  static const _key = 'eclesify.followedPreachers';

  @override
  List<Person> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((p) => Person.fromJson(p as Map<String, dynamic>)).toList();
  }

  bool isFollowing(String id) => state.any((p) => p.id == id);

  void toggle(Person p) {
    state = isFollowing(p.id) ? state.where((x) => x.id != p.id).toList() : [...state, p];
    _save();
  }

  /// Ajoute les pasteurs suivis depuis un autre appareil (abonnements du compte).
  void addAll(Iterable<Person> list) {
    final known = state.map((p) => p.id).toSet();
    final added = list.where((p) => !known.contains(p.id)).toList();
    if (added.isEmpty) return;
    state = [...state, ...added];
    _save();
  }

  void _save() => ref.read(prefsProvider).setString(
      _key,
      jsonEncode(state
          .map((p) => {'id': p.id, 'name': p.fullName, 'title': p.title, 'avatarUrl': p.avatarUrl})
          .toList()));
}

final followedPreachersProvider =
    NotifierProvider<FollowedPreachersNotifier, List<Person>>(FollowedPreachersNotifier.new);

/// Serviteurs de Dieu suivis (alimentent « Abonnements » et le fil de l'accueil). Copie locale
/// pour l'affichage immédiat ; remplacée par la liste du compte (GET /me/servants/following) à la
/// connexion et quand on actualise la bibliothèque.
class FollowedServantsNotifier extends Notifier<List<ServantRef>> {
  static const _key = 'eclesify.followedServants';

  @override
  List<ServantRef> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return [];
    try {
      return [for (final e in jsonDecode(raw) as List) ?ServantRef.from(e)];
    } catch (_) {
      return [];
    }
  }

  bool isFollowing(String id) => state.any((s) => s.id == id);

  /// Serviteurs suivis sans compte (écran de démarrage) : l'abonnement sera enregistré par l'API à
  /// la connexion (voir [pending], [clearPending]).
  static const _pendingKey = 'eclesify.pendingServantFollows';

  /// Identifiants des serviteurs suivis sur le téléphone mais pas encore sur le compte.
  List<String> get pending => ref.read(prefsProvider).getStringList(_pendingKey) ?? const [];

  void clearPending() => ref.read(prefsProvider).remove(_pendingKey);

  /// Remplace la liste par celle du compte (le serveur fait foi) ; les serviteurs encore en attente
  /// d'envoi restent.
  void replaceAll(List<ServantRef> list) {
    final ids = {for (final s in list) s.id};
    final waiting = pending.toSet();
    state = [...list, ...state.where((s) => waiting.contains(s.id) && !ids.contains(s.id))];
    _save();
  }

  /// Retient (ou oublie) un serviteur ; remplace l'entrée existante pour garder nom et photo à jour.
  /// [local] : sans compte, l'abonnement est gardé sur le téléphone et envoyé à la connexion.
  void set(ServantRef s, bool follow, {bool local = false}) {
    final others = state.where((x) => x.id != s.id).toList();
    state = follow ? [...others, s] : others;
    _save();
    final waiting = pending.where((id) => id != s.id).toList();
    if (follow && local) waiting.add(s.id);
    ref.read(prefsProvider).setStringList(_pendingKey, waiting);
  }

  void _save() {
    ref.read(prefsProvider).setString(
        _key,
        jsonEncode([
          for (final x in state) {'id': x.id, 'slug': x.slug, 'displayName': x.displayName, 'photoUrl': x.photoUrl, 'type': {'name': x.typeName}, 'verified': x.verified},
        ]));
  }
}

final followedServantsProvider = NotifierProvider<FollowedServantsNotifier, List<ServantRef>>(FollowedServantsNotifier.new);
