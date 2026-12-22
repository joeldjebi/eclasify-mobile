import 'package:eclesify/ui/code_fields.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue v(String text, [int? cursor]) =>
    TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor ?? text.length));

void main() {
  test('drapeau emoji depuis le code ISO2', () {
    expect(flagEmoji('CI'), '🇨🇮');
    expect(flagEmoji('sn'), '🇸🇳');
    expect(flagEmoji('C'), '');
    expect(flagEmoji('1A'), '');
  });

  test('groupes de deux ; trois puis deux pour une longueur impaire', () {
    expect(formatPhoneDigits('0712345678', 10), '07 12 34 56 78');
    expect(formatPhoneDigits('07123', 10), '07 12 3');
    expect(formatPhoneDigits('771234567', 9), '771 23 45 67');
    expect(formatPhoneDigits('07123456789999', 10), '07 12 34 56 78');
    expect(phonePlaceholder(10), '07 00 00 00 00');
    expect(phonePlaceholder(9), '700 00 00 00');
    expect(phonePlaceholder(9, country: 'FR'), '06 12 34 56 78');
    // France (9 chiffres utiles) : le « 0 » du préfixe national est accepté en plus
    expect(formatPhoneDigits('0612345678', 9), '06 12 34 56 78');
    expect(formatPhoneDigits('061234567899', 9), '06 12 34 56 78');
    expect(formatPhoneDigits('612345678', 9), '612 34 56 78');
    expect(phoneDigits('07 12-34 (56)78'), '0712345678');
  });

  group('PhoneNumberFormatter', () {
    const f = PhoneNumberFormatter(10);

    test('saisie chiffre par chiffre', () {
      var cur = v('');
      for (final ch in '0712345678'.split('')) {
        final next = v('${cur.text}$ch');
        cur = f.formatEditUpdate(cur, next);
      }
      expect(cur.text, '07 12 34 56 78');
      expect(cur.selection.baseOffset, cur.text.length);
    });

    test('lettres ignorées, excédent coupé, collage d’un numéro avec séparateurs', () {
      expect(f.formatEditUpdate(v(''), v('07a1')).text, '07 1');
      expect(f.formatEditUpdate(v(''), v('+07-12 34.56 78 99')).text, '07 12 34 56 78');
    });

    test('insertion au milieu : le curseur reste après le chiffre tapé', () {
      // « 07 12 34 56 78 », 9 tapé après « 07 1 » (curseur 4)
      final r = f.formatEditUpdate(v('07 12 34 56 78', 4), v('07 192 34 56 78', 5));
      expect(r.text, '07 19 23 45 67');
      expect(r.selection.baseOffset, 5);
    });

    test('effacer un chiffre garde le curseur au bon endroit', () {
      final r = f.formatEditUpdate(v('07 12 34 56 78', 6), v('07 1 34 56 78', 5));
      expect(r.text, '07 13 45 67 8');
      expect(r.selection.baseOffset, 4);
    });

    test('effacer une espace efface le chiffre qui la précède', () {
      final r = f.formatEditUpdate(v('07 12', 3), v('0712', 2));
      expect(r.text, '01 2');
      expect(r.selection.baseOffset, 1);
    });

    test('tout effacer', () {
      expect(f.formatEditUpdate(v('0'), v('')).text, '');
    });

    test('pays à longueur impaire', () {
      const odd = PhoneNumberFormatter(9);
      expect(odd.formatEditUpdate(v(''), v('771234567')).text, '771 23 45 67');
    });
  });
}
