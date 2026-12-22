import 'dart:io';

import 'package:eclesify/core/storage/captured_file.dart';
import 'package:eclesify/features/live/live_embed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('le lecteur des directs n’ouvre que des liens web', () {
    expect(isWebLink('https://www.youtube.com/watch?v=abc'), isTrue);
    expect(isWebLink('http://facebook.com/x'), isTrue);
    expect(isWebLink('intent://scan/#Intent;scheme=zxing;end'), isFalse);
    expect(isWebLink('tel:+2250100000000'), isFalse);
    expect(isWebLink('whatsapp://send?text=x'), isFalse);
    expect(isWebLink('javascript:alert(1)'), isFalse);
    expect(isWebLink('https:///sans-hote'), isFalse);
  });

  test('le selfie envoyé est effacé du téléphone', () async {
    final dir = await Directory.systemTemp.createTemp('selfie');
    final f = File('${dir.path}/selfie.jpg')..writeAsBytesSync([1, 2, 3]);
    await discardCapturedFile(f.path);
    expect(f.existsSync(), isFalse);
    await discardCapturedFile(f.path); // déjà effacé : sans erreur
    await dir.delete(recursive: true);
  });
}
