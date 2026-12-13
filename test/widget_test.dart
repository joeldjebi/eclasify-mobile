import 'package:eclesify/features/seed/seed_models.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('initiales d’un ministère', () {
    expect(initialsOf('Ministère de la Grâce'), 'MG');
    expect(initialsOf('Église Parole de Vie'), 'ÉP');
    expect(initialsOf('Béthel'), 'B');
  });

  test('durées lisibles', () {
    expect(formatDuration(2580), '43 min');
    expect(formatDuration(4100), '1 h 08 min');
    expect(formatDuration(null), '');
    expect(formatClock(const Duration(minutes: 17, seconds: 12)), '17:12');
  });

  test('montants en FCFA', () {
    expect(formatAmount(2000), '2 000 FCFA');
    expect(formatAmount(1000000), '1 000 000 FCFA');
  });

  test('couleur de couverture stable', () {
    expect(AppColors.coverFor('abc'), AppColors.coverFor('abc'));
  });
}
