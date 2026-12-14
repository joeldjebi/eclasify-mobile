import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/features/common/teaching_tiles.dart';
import 'package:eclesify/features/rankings/rankings_screen.dart';
import 'package:eclesify/core/api/engagement.dart' show RankingType;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

// Nombre d'écoutes de chaque enseignement (« 1,2 k écoutes · il y a 3 j », comme les vues YouTube) :
// lu dans `listenCount` (écoutes qualifiées depuis toujours), masqué tant qu'il vaut 0.

Map<String, dynamic> _json({int? listenCount, Map<String, dynamic>? metrics}) => {
      'id': 't-1',
      'title': 'La croix',
      'publishedAt': DateTime.now().subtract(const Duration(days: 3, hours: 1)).toIso8601String(),
      'preacher': {'id': 'p-1', 'firstName': 'Grâce', 'lastName': 'Bamba'},
      'branch': {
        'id': 'b-1',
        'name': 'Cocody',
        'organization': {'id': 'o-1', 'name': 'Assemblée Source de Vie', 'slug': 'source'},
      },
      'durationSec': 1500,
      'mediaKind': 'VIDEO',
      'listenCount': ?listenCount,
      'metrics': ?metrics,
    };

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('« 1,2 k écoutes · il y a 3 j »', () {
    final t = Teaching.fromJson(_json(listenCount: 1234));
    expect(t.listenCount, 1234);
    expect(teachingMeta(t), '1,2 k écoutes · il y a 3 j');
  });

  test('une écoute : singulier', () {
    expect(teachingMeta(Teaching.fromJson(_json(listenCount: 1))), '1 écoute · il y a 3 j');
  });

  test('aucune écoute : seulement la date (pas de « 0 écoute »)', () {
    final meta = teachingMeta(Teaching.fromJson(_json(listenCount: 0)));
    expect(meta, 'il y a 3 j');
    expect(meta, isNot(contains('écoute')));
  });

  test('classements : écoutes depuis toujours sur la carte, auditeurs de la période dans la mesure', () {
    final t = Teaching.fromJson(_json(listenCount: 5400, metrics: {'listeners': 42, 'likes': 3, 'score': 51}));
    expect(t.listenCount, 5400);
    expect(t.periodListeners, 42);
    expect(teachingMeta(t), startsWith('5,4 k écoutes'));
    expect(rankingMetric(RankingType.trending, t), startsWith('42 auditeurs qualifiés'));
  });
}
