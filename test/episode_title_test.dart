import 'package:eclesify/core/servants/episode_title.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('titre et numéro tirés du nom de fichier (même règle que le back-office)', () {
    expect(titleFromFileName('01-la-foi-qui-agit.mp3'), (title: 'La foi qui agit', number: 1));
    expect(titleFromFileName('Episode_3 - Le pardon.m4a'), (title: 'Le pardon', number: 3));
    expect(titleFromFileName('culte du 12 mai.mp3'), (title: 'Culte du 12 mai', number: null));
    expect(titleFromFileName('La foi (partie 2).mp3'), (title: 'La foi', number: 2));
    expect(titleFromFileName('E05 Grâce.mp4'), (title: 'Grâce', number: 5));
    expect(titleFromFileName('03.mp3'), (title: '', number: 3));
  });

  test('tri naturel : 2 avant 10', () {
    final names = ['ep10.mp3', 'ep2.mp3', 'Ep1.mp3'];
    names.sort(naturalCompare);
    expect(names, ['Ep1.mp3', 'ep2.mp3', 'ep10.mp3']);
  });
}
