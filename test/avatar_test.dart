import 'dart:async';
import 'dart:io';

import 'package:eclesify/core/i18n/i18n.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:eclesify/core/api/models.dart';
import 'package:eclesify/core/auth/auth_controller.dart';
import 'package:eclesify/core/storage/local_store.dart';
import 'package:eclesify/features/profile/avatar.dart';
import 'package:eclesify/features/profile/edit_profile_screen.dart';
import 'package:eclesify/features/profile/profile_screen.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eclesify/core/servants/servant_repository.dart';

import 'fake_servants.dart';

/// Session simulée : pas d'appel réseau, les envois de photo sont enregistrés.
class FakeAuth extends AuthController {
  FakeAuth(this.initial);
  final Me? initial;
  final uploads = <(String, String)>[];
  int removals = 0;

  /// Retient l'envoi tant qu'il n'est pas complété (pour observer l'état intermédiaire).
  Completer<void>? gate;

  @override
  Future<Me?> build() async => initial;

  @override
  Future<void> setAvatar(String filePath, {required String contentType, void Function(double)? onProgress}) async {
    uploads.add((filePath, contentType));
    onProgress?.call(0.5);
    await gate?.future;
    state = AsyncData(_with(avatarUrl: 'https://cdn.test/users/u-1/avatar/nouvelle.jpg?signature=abc'));
  }

  @override
  Future<void> removeAvatar() async {
    removals++;
    state = AsyncData(_with(avatarUrl: null));
  }

  Me _with({String? avatarUrl}) => Me(
        id: initial!.id,
        phone: initial!.phone,
        firstName: initial!.firstName,
        lastName: initial!.lastName,
        avatarUrl: avatarUrl,
      );
}

void main() {
  final withoutPhoto = Me(id: 'u-1', phone: '+2250700000000', firstName: 'Awa', lastName: 'Koné');
  final withPhoto = Me(
    id: 'u-1',
    phone: '+2250700000000',
    firstName: 'Awa',
    lastName: 'Koné',
    avatarUrl: 'https://cdn.test/users/u-1/avatar/a.jpg?signature=x',
  );

  group('modèle', () {
    test('lit avatarUrl et calcule les initiales', () {
      final me = Me.fromJson({'id': 'u-1', 'firstName': 'élodie', 'lastName': 'Yao', 'avatarUrl': 'https://x/y.jpg'});
      expect(me.avatarUrl, 'https://x/y.jpg');
      expect(me.initials, 'ÉY');
      expect(Me.fromJson({'id': 'u-2'}).initials, 'E');
      expect(Me.fromJson({'id': 'u-2'}).avatarUrl, isNull);
    });

    test('type MIME d’après l’extension', () {
      expect(avatarContentType('/tmp/a.JPG'), 'image/jpeg');
      expect(avatarContentType('/tmp/a.jpeg'), 'image/jpeg');
      expect(avatarContentType('/tmp/a.png'), 'image/png');
      expect(avatarContentType('/tmp/a.webp'), 'image/webp');
      expect(avatarContentType('/tmp/a.heic'), isNull);
    });
  });

  Future<(ProviderContainer, FakeAuth)> pump(
    WidgetTester tester,
    Widget home, {
    required Me? me,
    PickImage? pick,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final auth = FakeAuth(me);
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      authProvider.overrideWith(() => auth),
      servantRepositoryProvider.overrideWithValue(FakeServantRepository()),
      if (pick != null) pickImageProvider.overrideWithValue(pick),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(locale: const Locale('fr'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, 
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ));
    await tester.pump();
    return (container, auth);
  }

  testWidgets('sans photo : initiales ; avec photo : image réseau', (tester) async {
    await pump(tester, Scaffold(body: Row(children: [UserAvatar(me: withoutPhoto, size: 48), UserAvatar(me: null)])), me: null);
    expect(find.text('AK'), findsOneWidget);
    expect(find.text('E'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);

    await pump(tester, Scaffold(body: UserAvatar(me: withPhoto, size: 48)), me: null);
    final image = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    // Clé de cache stable malgré la signature du lien
    expect(image.cacheKey, 'https://cdn.test/users/u-1/avatar/a.jpg');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('feuille d’actions : « Supprimer la photo » seulement s’il y en a une', (tester) async {
    await pump(tester, const Scaffold(body: Center(child: MyAvatar(size: 96, editable: true))), me: withoutPhoto);
    await tester.tap(find.byType(MyAvatar));
    await tester.pumpAndSettle();
    expect(find.text('Prendre un selfie'), findsOneWidget);
    expect(find.textContaining('profils d’intercesseur et de serviteur'), findsOneWidget);
    expect(find.text('Choisir dans la galerie'), findsNothing, reason: 'selfie uniquement, pas de galerie');
    expect(find.text('Prendre une photo'), findsNothing);
    expect(find.text('Supprimer la photo'), findsNothing);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    await pump(tester, const Scaffold(body: Center(child: MyAvatar(size: 96, editable: true))), me: withPhoto);
    await tester.tap(find.byType(MyAvatar));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer la photo'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('prendre un selfie : aperçu et progression, puis photo envoyée', (tester) async {
    final dir = Directory.systemTemp.createTempSync('avatar-test-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/photo.jpg')..writeAsBytesSync([0xff, 0xd8, 0xff, 0xe0]);
    ImageSource? asked;

    final (container, auth) = await pump(
      tester,
      const Scaffold(body: Center(child: MyAvatar(size: 96, editable: true))),
      me: withoutPhoto,
      pick: (source) async {
        asked = source;
        return file.path;
      },
    );
    auth.gate = Completer<void>();
    await tester.tap(find.byType(MyAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prendre un selfie'));
    // La taille du fichier est lue sur le disque : vraies entrées-sorties
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(asked, ImageSource.camera);
    expect(container.read(avatarUploadProvider)?.localPath, file.path);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Pas de seconde feuille d'actions pendant un envoi
    await tester.tap(find.byType(MyAvatar));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CupertinoActionSheet), findsNothing);

    auth.gate!.complete();
    await tester.pumpAndSettle();
    expect(auth.uploads, [(file.path, 'image/jpeg')]);
    expect(container.read(meProvider)?.avatarUrl, contains('nouvelle.jpg'));
    expect(container.read(avatarUploadProvider), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Photo de profil mise à jour.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('bloc selfie des formulaires : « Prendre » sans photo, « Changer » avec, ouvre la feuille caméra', (tester) async {
    await pump(tester, const Scaffold(body: SelfieField()), me: withoutPhoto);
    expect(find.text('Prendre mon selfie'), findsOneWidget);
    expect(find.text('Changer mon selfie'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('selfie-button')));
    await tester.pumpAndSettle();
    expect(find.text('Prendre un selfie'), findsOneWidget);
    expect(find.text('Choisir dans la galerie'), findsNothing);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());

    await pump(tester, const Scaffold(body: SelfieField()), me: withPhoto);
    expect(find.text('Changer mon selfie'), findsOneWidget);
    expect(find.text('Prendre mon selfie'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('supprimer la photo revient aux initiales', (tester) async {
    final (container, auth) = await pump(
      tester,
      const Scaffold(body: Center(child: MyAvatar(size: 96, editable: true))),
      me: withPhoto,
    );
    await tester.tap(find.byType(MyAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer la photo'));
    await tester.pumpAndSettle();
    expect(auth.removals, 1);
    expect(container.read(meProvider)?.avatarUrl, isNull);
    expect(find.text('AK'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('profil et modification du profil : pas de débordement à ${AppTextScale.max}', (tester) async {
    final longName = Me(
      id: 'u-1',
      phone: '+2250700000000',
      firstName: 'Marie-Christine Adjoua',
      lastName: 'Kouassi-N’Guessan',
      avatarUrl: 'https://cdn.test/users/u-1/avatar/a.jpg?signature=x',
    );
    await pump(tester, const Scaffold(body: ProfileScreen()), me: longName, textScale: AppTextScale.max);
    expect(tester.takeException(), isNull);
    await pump(tester, const EditProfileScreen(), me: longName, textScale: AppTextScale.max);
    expect(tester.takeException(), isNull);
    expect(find.text('Modifier la photo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
