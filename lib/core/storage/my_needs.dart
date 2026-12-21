import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

/// Ce que vit le fidèle (« Deuil », « Anxiété »…), choisi au démarrage ou depuis l'accueil.
/// Information intime : gardée sur le téléphone seulement, jamais envoyée au serveur.
class MyNeeds {
  const MyNeeds({this.slugs = const [], this.chosenAt, this.askedAt});

  /// Besoins choisis, dans l'ordre du choix.
  final List<String> slugs;

  /// Dernier choix (ou dernière confirmation « Toujours ») : sert à reposer la question après 30 jours.
  final DateTime? chosenAt;

  /// Dernière fois que la question « Vivez-vous toujours ceci ? » a été posée (ou écartée).
  final DateTime? askedAt;

  bool get isEmpty => slugs.isEmpty;

  /// Délai après lequel l'accueil demande si le fidèle vit toujours ce qu'il a choisi.
  static const reviewAfter = Duration(days: 30);

  /// La question « Vivez-vous toujours ceci ? » est-elle à poser ?
  bool needsReview(DateTime now) {
    if (slugs.isEmpty || chosenAt == null) return false;
    final since = askedAt != null && askedAt!.isAfter(chosenAt!) ? askedAt! : chosenAt!;
    return now.difference(since) >= reviewAfter;
  }

  Map<String, dynamic> toJson() => {
        'slugs': slugs,
        if (chosenAt != null) 'chosenAt': chosenAt!.toIso8601String(),
        if (askedAt != null) 'askedAt': askedAt!.toIso8601String(),
      };

  static MyNeeds fromJson(Object? j) {
    if (j is! Map) return const MyNeeds();
    final slugs = [for (final s in (j['slugs'] as List? ?? const [])) if (s is String && s.isNotEmpty) s];
    return MyNeeds(
      slugs: slugs,
      chosenAt: DateTime.tryParse(j['chosenAt'] as String? ?? ''),
      askedAt: DateTime.tryParse(j['askedAt'] as String? ?? ''),
    );
  }
}

class MyNeedsNotifier extends Notifier<MyNeeds> {
  static const _key = 'eclesify.myNeeds';

  /// Horloge (remplacée dans les tests).
  static DateTime Function() now = DateTime.now;

  @override
  MyNeeds build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return const MyNeeds();
    try {
      return MyNeeds.fromJson(jsonDecode(raw));
    } catch (_) {
      return const MyNeeds();
    }
  }

  /// Remplace le choix (liste vide : le fidèle ne vit plus rien de particulier).
  void set(List<String> slugs) {
    final unique = <String>[];
    for (final s in slugs) {
      if (!unique.contains(s)) unique.add(s);
    }
    _save(MyNeeds(slugs: unique, chosenAt: unique.isEmpty ? null : now()));
  }

  /// Ajoute un besoin (carte de l'accueil : un toucher suffit).
  void add(String slug) => set([...state.slugs, slug]);

  /// « Toujours » : le choix reste, la question reviendra dans 30 jours.
  void confirm() => _save(MyNeeds(slugs: state.slugs, chosenAt: now()));

  /// Question écartée (croix) : elle reviendra dans 30 jours.
  void dismissReview() => _save(MyNeeds(slugs: state.slugs, chosenAt: state.chosenAt, askedAt: now()));

  void _save(MyNeeds next) {
    state = next;
    ref.read(prefsProvider).setString(_key, jsonEncode(next.toJson()));
  }
}

final myNeedsProvider = NotifierProvider<MyNeedsNotifier, MyNeeds>(MyNeedsNotifier.new);

/// Cartes de l'accueil fermées par le fidèle (« Suivez vos églises et serviteurs », « Que vivez-vous ? ») :
/// elles ne reviennent plus.
class DismissedHomeCardsNotifier extends Notifier<Set<String>> {
  static const _key = 'eclesify.dismissedHomeCards';
  static const follow = 'follow';
  static const needs = 'needs';

  @override
  Set<String> build() => (ref.read(prefsProvider).getStringList(_key) ?? const <String>[]).toSet();

  void dismiss(String card) {
    if (state.contains(card)) return;
    state = {...state, card};
    ref.read(prefsProvider).setStringList(_key, state.toList());
  }
}

final dismissedHomeCardsProvider = NotifierProvider<DismissedHomeCardsNotifier, Set<String>>(DismissedHomeCardsNotifier.new);
