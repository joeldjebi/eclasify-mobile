import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/features/player/youtube_player.dart';
import 'package:flutter_test/flutter_test.dart';

/// Messages YouTube : lus avec le lecteur YouTube intégré, sans fichier Eclesify.
void main() {
  Map<String, dynamic> teachingJson({Object? youtube}) => {
        'id': 't-1',
        'title': 'La foi',
        'bibleReferences': <String>[],
        'preacher': {'id': 'p-1', 'firstName': 'Paul', 'lastName': 'K'},
        'branch': {
          'id': 'b-1',
          'name': 'Siège',
          'organization': {'id': 'o-1', 'name': 'Église Béthel', 'slug': 'bethel'},
        },
        'mediaKind': 'VIDEO',
        'youtube': youtube,
      };

  test('modèle : vidéo YouTube reconnue, jamais téléchargeable', () {
    final t = Teaching.fromJson(teachingJson(youtube: {'videoId': 'dQw4w9WgXcQ', 'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'}));
    expect(t.isYoutube, isTrue);
    expect(t.youtubeVideoId, 'dQw4w9WgXcQ');
    expect(t.isVideo, isTrue);
    expect(t.hasPlaybackLinks, isFalse);
    expect(t.ranked(1).youtubeVideoId, 'dQw4w9WgXcQ');
    // Ancienne API ou message avec fichier
    expect(Teaching.fromJson(teachingJson()).isYoutube, isFalse);
  });

  test('rapport du lecteur : position, durée, lecture, fin', () {
    final r = parseYoutubeReport('t:12.5:1834.2:1')!;
    expect(r.position, const Duration(milliseconds: 12500));
    expect(r.duration, const Duration(milliseconds: 1834200));
    expect(r.playing, isTrue);
    expect(r.ended, isFalse);
    expect(parseYoutubeReport('t:1834.2:1834.2:0')!.ended, isTrue);
    expect(parseYoutubeReport('t:3:0:-1'), isNull); // durée encore inconnue
    expect(parseYoutubeReport('ready'), isNull);
    expect(parseYoutubeReport('t:a:b:c'), isNull);
  });

  test('page du lecteur : vidéo, reprise et origine', () {
    final html = youtubePlayerHtml('dQw4w9WgXcQ', startSec: 95);
    expect(html, contains('videoId:"dQw4w9WgXcQ"'));
    expect(html, contains('start:95'));
    expect(html, contains('origin:"https://eclesify.app"'));
    expect(youtubeWatchUri('dQw4w9WgXcQ').toString(), 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  });
}
