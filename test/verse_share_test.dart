import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:eclesify/core/config.dart';
import 'package:eclesify/features/home/verse_of_the_day.dart';
import 'package:eclesify/features/home/verse_share_card.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Image de partage du verset du jour (création aux couleurs d'Eclesify) : dimensions des deux
// formats, texte long sans débordement, texte partagé, repli texte, liens de l'app.

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

final _longest = verses.reduce((a, b) => a.text.length >= b.text.length ? a : b);
Verse _verse(String shortRef) => verses.firstWhere((v) => v.shortRef == shortRef);

Future<ui.Image> _decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

/// Le contenu de l'image reste dans le cadre, sans chevauchement, de haut en bas.
void _expectNoOverflow(VerseCardLayout l, String reason) {
  final frame = Offset.zero & l.format.size;
  for (final r in [...l.blocks, l.icon, l.tagline, l.line]) {
    expect(frame.contains(r.topLeft) && frame.contains(r.bottomRight - const Offset(0.01, 0.01)), isTrue,
        reason: '$reason : $r hors de l’image');
  }
  final b = l.blocks;
  for (var i = 1; i < b.length; i++) {
    expect(b[i].top, greaterThanOrEqualTo(b[i - 1].bottom), reason: '$reason : chevauchement (bloc $i)');
  }
  // Textes du bandeau dans le bandeau, à droite de l'icône
  for (final r in [l.icon, l.tagline, l.line]) {
    expect(l.band.contains(r.topLeft) && l.band.contains(r.bottomRight - const Offset(0.01, 0.01)), isTrue,
        reason: '$reason : $r hors du bandeau');
  }
  expect(l.tagline.left, greaterThan(l.icon.right));
  expect(l.line.top, greaterThanOrEqualTo(l.tagline.bottom));
}

/// Fait avancer à la fois le vrai temps (fichiers, encodage) et le temps simulé des tests.
Future<void> _settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 150 && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('liens de l’app (constante unique)', () {
    test('app pas encore publiée : un message à la place du lien de téléchargement', () {
      expect(storeLinks.available, isFalse);
      expect(storeLinks.appStoreUrl, isNull);
      expect(storeLinks.playStoreUrl, isNull);
      expect(storeLinks.webUrl, 'https://front.3virgules.online');
      expect(StoreLinks.tagline, 'Écoutez les prédications de vos églises sur Eclesify');
      expect(storeLinks.imageLine, 'Bientôt sur l’App Store et Google Play · En attendant : front.3virgules.online');
      expect(storeLinks.imageUrl, 'front.3virgules.online');
      expect(storeLinks.shareLine,
          'Écoutez les prédications de vos églises sur Eclesify — bientôt sur l’App Store et Google Play. '
          'En attendant : https://front.3virgules.online');
    });

    test('app publiée : « Téléchargez l’app » et les liens des stores', () {
      const single = StoreLinks(available: true, downloadUrl: 'https://eclesify.app/telecharger', webUrl: 'https://eclesify.app');
      expect(single.imageLine, 'Téléchargez l’app : eclesify.app/telecharger');
      expect(single.shareLine,
          'Écoutez les prédications de vos églises sur Eclesify — téléchargez l’app : https://eclesify.app/telecharger');
      const stores = StoreLinks(
          available: true,
          appStoreUrl: 'https://apps.apple.com/app/id1',
          playStoreUrl: 'https://play.google.com/store/apps/details?id=x',
          webUrl: 'https://eclesify.app');
      expect(stores.imageLine, 'Téléchargez l’app : eclesify.app');
      expect(stores.shareLine, contains('App Store : https://apps.apple.com/app/id1'));
      expect(stores.shareLine, contains('Google Play : https://play.google.com/store/apps/details?id=x'));
      expect(stores.shareLine, isNot(contains('Bientôt')));
      expect(verseShareText(_verse('Ph 4.13'), links: stores), isNot(contains('bientôt')));
    });
  });

  test('texte partagé exact : « verset » — Référence (LSG), puis l’appel à l’action', () {
    expect(verseShareText(_verse('Lm 3.22-23')),
        '«\u00A0Les bontés de l’Éternel ne sont pas épuisées, Ses compassions ne sont pas à leur terme ; '
        'Elles se renouvellent chaque matin. Oh ! que ta fidélité est grande !\u00A0» — Lamentations 3.22-23 (LSG)\n'
        'Écoutez les prédications de vos églises sur Eclesify — bientôt sur l’App Store et Google Play. '
        'En attendant : https://front.3virgules.online');
  });

  group('image du verset', () {
    for (final format in VerseCardFormat.values) {
      test('PNG aux dimensions exactes : ${format.label} (${format.width}×${format.height})', () async {
        final png = await renderVerseCardPng(_verse('Lm 3.22-23'), format);
        expect(png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], reason: 'signature PNG');
        final image = await _decode(png);
        expect(image.width, format.width);
        expect(image.height, format.height);
        // Fond blanc opaque (« Blanc épuré »), quel que soit le mode du téléphone
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        for (final offset in [0, (format.width - 1) * 4, pixels.lengthInBytes - 4]) {
          final rgba = pixels.getUint32(offset);
          expect([rgba >> 24, (rgba >> 16) & 0xFF, (rgba >> 8) & 0xFF], everyElement(greaterThanOrEqualTo(0xEE)),
              reason: 'fond clair (coin $offset)');
          expect(rgba & 0xFF, 0xFF, reason: 'opaque');
        }
        // Bandeau d'appel à l'action en bleu d'action
        final layout = layoutVerseCard(_verse('Lm 3.22-23'), format);
        final probe = Offset(layout.band.right - 12, layout.band.center.dy);
        layout.dispose();
        final band = pixels.getUint32((probe.dy.round() * format.width + probe.dx.round()) * 4);
        expect(band & 0xFF, 0xFF);
        expect((band >> 8) & 0xFF, greaterThan(0xC0), reason: 'bleu dominant');
        expect(band >> 24, lessThan(0x40), reason: 'rouge faible');
        image.dispose();
      });
    }

    test('chaque verset de la liste tient en entier, en grand, dans les deux formats', () {
      expect(VerseCardFormat.chat.size, const Size(1080, 1080));
      expect(VerseCardFormat.status.size, const Size(1080, 1920));
      for (final format in VerseCardFormat.values) {
        double? shortSize, longSize;
        for (final v in verses) {
          final l = layoutVerseCard(v, format);
          expect(l.fits, isTrue, reason: '${v.reference} (${format.label})');
          expect(l.verseFontSize, greaterThanOrEqualTo(26), reason: 'lisible : ${v.reference} (${format.label})');
          _expectNoOverflow(l, '${v.reference} (${format.label})');
          if (v == _verse('Ph 4.13')) shortSize = l.verseFontSize;
          if (v == _longest) longSize = l.verseFontSize;
          l.dispose();
        }
        // Taille adaptée à la longueur : un verset court s'affiche plus grand
        expect(shortSize, greaterThan(longSize!), reason: format.label);
      }
    });

    test('texte très long : la taille se réduit, rien ne déborde', () {
      final huge = Verse('Test', 'Test 1.1-9', List.filled(4, _longest.text).join(' '));
      for (final format in VerseCardFormat.values) {
        final l = layoutVerseCard(huge, format);
        final normal = layoutVerseCard(_longest, format);
        expect(l.fits, isTrue, reason: format.label);
        expect(l.verseFontSize, lessThan(normal.verseFontSize));
        _expectNoOverflow(l, 'texte très long (${format.label})');
        l.dispose();
        normal.dispose();
      }
    });

    test('nom du fichier partagé', () {
      expect(verseCardFileName(_verse('Lm 3.22-23'), VerseCardFormat.chat), 'eclesify-verset-lm-3-22-23-discussion.png');
      expect(verseCardFileName(_verse('Hé 11.1'), VerseCardFormat.status), 'eclesify-verset-he-11-1-statut.png');
    });
  });

  group('feuille : aperçu et partage de l’image', () {
    late List<Map<Object?, Object?>> shared;
    late Directory temp;
    String? copied;

    setUp(() {
      shared = [];
      copied = null;
      temp = Directory.systemTemp.createTempSync('verse_share_test');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_shareChannel, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return 'dev.fluttercommunity.plus/share/success';
      });
      messenger.setMockMethodCallHandler(_pathChannel, (call) async => temp.path);
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
    });

    tearDown(() {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_shareChannel, null);
      messenger.setMockMethodCallHandler(_pathChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      temp.deleteSync(recursive: true);
    });

    Future<void> pumpSheet(WidgetTester tester, Verse verse, VerseCardRenderer renderer,
        {Size size = const Size(390, 844)}) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: buildTheme(Brightness.light),
        home: VerseSheet(verse: verse, renderer: renderer),
      ));
      await tester.pump();
    }

    testWidgets('Partager : image PNG du format choisi + texte, ancrée sur le bouton (iPad)', (tester) async {
      final verse = _verse('Lm 3.22-23');
      final png = (await tester.runAsync(() => renderVerseCardPng(verse, VerseCardFormat.chat)))!;
      final calls = <VerseCardFormat>[];
      // Tablette (iPad) : la fenêtre de partage doit s'ancrer sur le bouton
      await pumpSheet(tester, verse, (v, f) async {
        calls.add(f);
        return png;
      }, size: const Size(820, 1180));

      // Aperçu du format « Discussion » (carré)
      expect(find.text('Discussion'), findsOneWidget);
      expect(find.text('Statut WhatsApp'), findsOneWidget);
      final preview = tester.getSize(find.byKey(const ValueKey('verse-preview')));
      expect(preview.width, closeTo(preview.height, 0.5));
      expect(calls, [VerseCardFormat.chat]);

      // « Statut WhatsApp » : aperçu 9:16
      await tester.tap(find.text('Statut WhatsApp'));
      await tester.pumpAndSettle();
      final story = tester.getSize(find.byKey(const ValueKey('verse-preview')));
      expect(story.width / story.height, closeTo(9 / 16, 0.01));
      expect(calls, [VerseCardFormat.chat, VerseCardFormat.status]);

      await tester.ensureVisible(find.byKey(const ValueKey('verse-share')));
      final button = tester.getRect(find.byKey(const ValueKey('verse-share')));
      await tester.tap(find.byKey(const ValueKey('verse-share')));
      await _settle(tester, () => shared.isNotEmpty);

      expect(shared, hasLength(1));
      final args = shared.single;
      expect(args['text'], verseShareText(verse));
      expect(args['mimeTypes'], ['image/png']);
      final paths = (args['paths']! as List).cast<String>();
      expect(paths, hasLength(1));
      expect(paths.single, endsWith('eclesify-verset-lm-3-22-23-statut.png'));
      expect(File(paths.single).readAsBytesSync(), png);
      expect(Rect.fromLTWH(args['originX']! as double, args['originY']! as double, args['originWidth']! as double,
          args['originHeight']! as double), button);
      expect(calls, hasLength(2), reason: 'image composée une seule fois par format');

      // Copier : texte seul
      await tester.tap(find.byKey(const ValueKey('verse-copy')));
      await tester.pump();
      expect(copied, verseShareText(verse));
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('échec de l’image : message bienveillant et partage du texte seul', (tester) async {
      final verse = _verse('Ph 4.13');
      await pumpSheet(tester, verse, (v, f) => Future.error(StateError('rendu impossible')));
      await tester.pump();
      expect(find.text('Aperçu indisponible.\nLe verset sera partagé en texte.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('verse-share')));
      await _settle(tester, () => shared.isNotEmpty);
      expect(shared, hasLength(1));
      expect(shared.single['text'], verseShareText(verse));
      expect(shared.single['paths'], isNull, reason: 'texte seul');
      expect(shared.single['originWidth'], greaterThan(0));
      await tester.pump();
      expect(find.text('L’image n’a pas pu être préparée : le verset est partagé en texte.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('indicateur pendant la génération', (tester) async {
      final pending = Completer<Uint8List>();
      await pumpSheet(tester, _verse('Ph 4.13'), (v, f) => pending.future);
      expect(find.descendant(of: find.byKey(const ValueKey('verse-preview')), matching: find.byType(CupertinoActivityIndicator)),
          findsOneWidget);
      // Partager pendant la génération : le bouton passe en chargement
      await tester.tap(find.byKey(const ValueKey('verse-share')));
      await tester.pump();
      expect(find.descendant(of: find.byKey(const ValueKey('verse-share')), matching: find.byType(CupertinoActivityIndicator)),
          findsOneWidget);
      pending.completeError(StateError('annulé'));
      await _settle(tester, () => shared.isNotEmpty);
      expect(shared, hasLength(1));
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
