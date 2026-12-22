import 'package:eclesify/core/storage/playback_history.dart';
import 'package:eclesify/features/home/for_you.dart';
import 'package:flutter_test/flutter_test.dart';

HistoryEntry _entry(String id, {int position = 0, bool completed = false}) => HistoryEntry(
      id: id,
      title: id,
      orgId: 'o',
      orgName: 'Église',
      lastPlayedAt: DateTime(2026, 12, 22),
      positionSec: position,
      completed: completed,
    );

void main() {
  test('l’accueil ne réagit pas aux sauvegardes de position, seulement aux messages terminés', () {
    final before = [_entry('a', position: 10), _entry('b', completed: true)];
    // Écoute en cours : la position avance toutes les 5 s
    final playing = [_entry('a', position: 15), _entry('b', completed: true)];
    expect(completedSignature(playing), completedSignature(before));
    // Le message est terminé : l'accueil se met à jour (il passe après les autres)
    final finished = [_entry('a', position: 60, completed: true), _entry('b', completed: true)];
    expect(completedSignature(finished), isNot(completedSignature(before)));
    // L'ordre de l'historique ne compte pas
    expect(completedSignature(finished.reversed.toList()), completedSignature(finished));
  });
}
