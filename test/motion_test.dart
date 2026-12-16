import 'package:eclesify/ui/adaptive_blur.dart';
import 'package:eclesify/ui/async_fade.dart';
import 'package:eclesify/ui/motion.dart';
import 'package:eclesify/ui/page.dart';
import 'package:eclesify/ui/net_image.dart';
import 'package:eclesify/ui/skeleton.dart';
import 'package:eclesify/ui/spinner.dart';
import 'package:eclesify/ui/theme.dart';
import 'package:eclesify/ui/tokens.dart';
import 'package:eclesify/ui/widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Étape 1 « fluidité et cohérence » : animations réduites, flou adaptatif, images à la bonne
// taille, couleur d'attente déterministe, fondu du chargement vers le contenu.

Widget _app(Widget child, {bool reduce = false, double dpr = 3, Brightness brightness = Brightness.light}) => MaterialApp(
      theme: buildTheme(brightness),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce, devicePixelRatio: dpr),
        child: c!,
      ),
      home: Scaffold(body: child),
    );

/// Flou réellement dessiné (la barre native de Cupertino garde un BackdropFilter désactivé quand son fond est opaque).
Finder get _blur => find.byWidgetPredicate((w) => w is BackdropFilter && w.enabled);

void main() {
  tearDown(() {
    BlurPolicy.mode.value = BlurMode.auto;
    debugDefaultTargetPlatformOverride = null;
  });

  group('AppMotion', () {
    test('trois durées et des courbes communes', () {
      expect(AppMotion.fast, const Duration(milliseconds: 150));
      expect(AppMotion.normal, const Duration(milliseconds: 250));
      expect(AppMotion.slow, const Duration(milliseconds: 400));
      // Valeur précise conservée : retour en haut d'une page
      expect(AppMotion.scrollToTop, const Duration(milliseconds: 450));
    });

    testWidgets('« Réduire les animations » : plus de mouvement, des fondus courts, pas de ressort', (tester) async {
      late BuildContext ctx;
      Future<void> pump(bool reduce) => tester.pumpWidget(_app(Builder(builder: (c) {
            ctx = c;
            return const SizedBox();
          }), reduce: reduce));
      await pump(false);
      expect(AppMotion.move(ctx, AppMotion.slow), AppMotion.slow);
      expect(AppMotion.fade(ctx, AppMotion.slow), AppMotion.slow);
      expect(AppMotion.curve(ctx, AppMotion.spring), AppMotion.spring);
      await pump(true);
      expect(AppMotion.move(ctx, AppMotion.slow), Duration.zero);
      expect(AppMotion.fade(ctx, AppMotion.slow), AppMotion.fast);
      expect(AppMotion.fade(ctx, AppMotion.fast), AppMotion.fast);
      expect(AppMotion.curve(ctx, AppMotion.spring), isNot(AppMotion.spring));
    });
  });

  group('AdaptiveBlur', () {
    Widget bar() => const AdaptiveBlur(child: SizedBox(height: 40, width: 200));

    Color fillOf(WidgetTester tester) {
      final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AdaptiveBlur), matching: find.byType(DecoratedBox)).first);
      return (box.decoration as BoxDecoration).color!;
    }

    testWidgets('mode complet : BackdropFilter et teinte translucide', (tester) async {
      BlurPolicy.mode.value = BlurMode.full;
      await tester.pumpWidget(_app(bar()));
      expect(_blur, findsOneWidget);
      expect(fillOf(tester).a, lessThan(AdaptiveBlur.solidAlpha));
    });

    testWidgets('mode léger : aucun BackdropFilter, fond plus opaque', (tester) async {
      BlurPolicy.mode.value = BlurMode.light;
      await tester.pumpWidget(_app(bar()));
      expect(_blur, findsNothing);
      expect(fillOf(tester).a, greaterThanOrEqualTo(AdaptiveBlur.solidAlpha));
    });

    testWidgets('automatique : flou sur iOS, fond uni sur Android', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await tester.pumpWidget(_app(bar()));
      expect(_blur, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpWidget(_app(bar()));
      expect(_blur, findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('« Réduire les animations » : jamais de flou, même forcé', (tester) async {
      BlurPolicy.mode.value = BlurMode.full;
      await tester.pumpWidget(_app(bar(), reduce: true));
      expect(_blur, findsNothing);
    });

    testWidgets('la barre d’onglets (Glass) suit la même règle', (tester) async {
      BlurPolicy.mode.value = BlurMode.full;
      await tester.pumpWidget(_app(const Glass(child: SizedBox(height: 40))));
      expect(_blur, findsOneWidget);
      BlurPolicy.mode.value = BlurMode.light;
      await tester.pumpWidget(_app(const Glass(shape: StadiumBorder(), child: SizedBox(height: 40))));
      await tester.pump();
      expect(_blur, findsNothing);
    });

    test('mode mémorisé : lecture tolérante', () {
      expect(BlurMode.parse('light'), BlurMode.light);
      expect(BlurMode.parse('full'), BlurMode.full);
      expect(BlurMode.parse('n’importe quoi'), BlurMode.auto);
      expect(BlurMode.parse(null), BlurMode.auto);
    });
  });

  group('barres de page', () {
    Widget page() => const LargeTitlePage(title: 'Titre', slivers: [SliverToBoxAdapter(child: SizedBox(height: 2000))]);
    Widget channel() => const ChannelPage(title: 'Titre', header: SizedBox(height: 100), slivers: [SliverToBoxAdapter(child: SizedBox(height: 2000))]);

    for (final (name, build) in [('LargeTitlePage', page), ('ChannelPage', channel)]) {
      testWidgets('$name : flou complet seulement si les animations ne sont pas réduites', (tester) async {
        BlurPolicy.mode.value = BlurMode.full;
        await tester.pumpWidget(_app(build()));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 400));
        expect(_blur, findsWidgets);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(build(), reduce: true));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 400));
        expect(_blur, findsNothing, reason: '« Réduire les animations » : aucun BackdropFilter');
        await tester.pumpWidget(const SizedBox());
        BlurPolicy.mode.value = BlurMode.light;
        await tester.pumpWidget(_app(build()));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 400));
        expect(_blur, findsNothing, reason: 'mode léger : aucun BackdropFilter');
      });
    }
  });

  group('animations de chargement', () {
    testWidgets('squelette : reflet en boucle, sauf « Réduire les animations »', (tester) async {
      await tester.pumpWidget(_app(const Skeleton(child: SkeletonBox(width: 100, height: 20))));
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue, reason: 'le reflet tourne');
      expect(find.byType(ShaderMask), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await tester.pumpWidget(_app(const Skeleton(child: SkeletonBox(width: 100, height: 20)), reduce: true));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse, reason: 'aucune boucle');
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byType(SkeletonBox), findsOneWidget, reason: 'les boîtes restent affichées, immobiles');
    });

    testWidgets('roue de chargement : fixe si les animations sont réduites', (tester) async {
      await tester.pumpWidget(_app(const AppSpinner()));
      expect(tester.widget<CupertinoActivityIndicator>(find.byType(CupertinoActivityIndicator)).animating, isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(const AppSpinner(), reduce: true));
      expect(tester.widget<CupertinoActivityIndicator>(find.byType(CupertinoActivityIndicator)).animating, isFalse);
    });
  });

  group('images', () {
    test('taille de décodage = taille d’affichage × densité, plafonnée', () {
      expect(NetImage.decodeSize(100, 3), 300);
      expect(NetImage.decodeSize(56, 2.625), 147);
      expect(NetImage.decodeSize(2000, 3), NetImage.maxDecodePx);
      expect(NetImage.decodeSize(null, 3), isNull);
      expect(NetImage.decodeSize(double.infinity, 3), isNull);
    });

    testWidgets('pochette et avatar : décodés à leur taille d’affichage (cacheWidth)', (tester) async {
      await tester.pumpWidget(_app(
        Column(children: const [
          Cover(seed: 'a', imageUrl: 'https://exemple.test/c.jpg', size: 100),
          Avatar(seed: 'b', name: 'Awa Koné', imageUrl: 'https://exemple.test/a.jpg', size: 40),
        ]),
        dpr: 3,
      ));
      final images = tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).toList();
      expect(images.map((i) => i.memCacheWidth), [300, 120]);
      expect(images.every((i) => i.memCacheHeight == null), isTrue, reason: 'une seule dimension : le rapport est gardé');
      expect(images.every((i) => i.fadeInDuration == AppMotion.fast), isTrue);
      // Les images ne sont pas réellement chargées dans ce test : on démonte avant la fin.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('image sans taille fixe : la taille vient de la mise en page', (tester) async {
      await tester.pumpWidget(_app(const SizedBox(width: 200, child: WideCover(seed: 'x', imageUrl: 'https://exemple.test/w.jpg')), dpr: 2));
      expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).memCacheWidth, 400);
      await tester.pumpWidget(const SizedBox());
    });

    test('cache mémoire borné', () {
      final cache = ImageCache();
      configureImageCache(cache);
      expect(cache.maximumSize, 120);
      expect(cache.maximumSizeBytes, 48 << 20);
    });
  });

  group('couleur d’attente des pochettes', () {
    test('déterministe : même identifiant, même couleur', () {
      for (final id in ['org-1', 't-42', 'série', '']) {
        expect(CoverPlaceholder.colorFor(id), CoverPlaceholder.colorFor(id));
        expect(AppColors.covers, contains(CoverPlaceholder.colorFor(id)));
      }
      // Les identifiants se répartissent sur la palette (pas une couleur unique)
      final used = {for (var i = 0; i < 40; i++) CoverPlaceholder.colorFor('id-$i')};
      expect(used.length, greaterThan(3));
    });

    testWidgets('le placeholder reprend le dégradé de la pochette générée de la même graine', (tester) async {
      await tester.pumpWidget(_app(const SizedBox(width: 50, height: 50, child: CoverPlaceholder(seed: 'org-1'))));
      final deco = tester.widget<DecoratedBox>(find.descendant(of: find.byType(CoverPlaceholder), matching: find.byType(DecoratedBox))).decoration as BoxDecoration;
      expect(deco.gradient, AppColors.coverGradientFor('org-1'));
    });

    testWidgets('Cover : couleur d’attente pendant le chargement de l’image', (tester) async {
      await tester.pumpWidget(_app(const Cover(seed: 'org-1', imageUrl: 'https://exemple.test/c.jpg', size: 80)));
      expect(find.byType(CoverPlaceholder), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('du chargement au contenu en fondu', () {
    testWidgets('whenFade : fondu enchaîné fast, puis le seul contenu', (tester) async {
      final p = FutureProvider.autoDispose<String>((ref) => Future.delayed(const Duration(milliseconds: 100), () => 'contenu'));
      await tester.pumpWidget(ProviderScope(
        child: _app(Consumer(builder: (context, ref, _) => ref.watch(p).whenFade(
              loading: () => const Text('squelette'),
              error: (e, _) => const Text('erreur'),
              data: (v) => Text(v),
            ))),
      ));
      expect(find.text('squelette'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 50));
      // En cours de fondu : les deux sont montés, le contenu est à moitié visible
      expect(find.text('squelette'), findsOneWidget);
      expect(find.text('contenu'), findsOneWidget);
      final fade = tester.widget<FadeTransition>(find.ancestor(of: find.text('contenu'), matching: find.byType(FadeTransition)).first);
      expect(fade.opacity.value, inInclusiveRange(0.05, 0.95));
      await tester.pump(AppMotion.fast + const Duration(milliseconds: 20));
      expect(find.text('squelette'), findsNothing);
      expect(find.text('contenu'), findsOneWidget);
    });

    testWidgets('whenSlivers : les données arrivent par un fondu', (tester) async {
      final p = FutureProvider.autoDispose<String>((ref) async => Future.delayed(const Duration(milliseconds: 100), () => 'liste'));
      await tester.pumpWidget(ProviderScope(
        child: _app(Consumer(builder: (context, ref, _) => CustomScrollView(slivers: [
              ...ref.watch(p).whenSlivers(
                    loading: () => [const SliverToBoxAdapter(child: Text('squelette'))],
                    error: (e, _) => [const SliverToBoxAdapter(child: Text('erreur'))],
                    data: (v) => [SliverList.list(children: [Text(v)])],
                  ),
            ]))),
      ));
      expect(find.text('squelette'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('squelette'), findsNothing);
      final fade = tester.widget<SliverFadeTransition>(find.byType(SliverFadeTransition));
      expect(fade.opacity.value, inInclusiveRange(0.05, 0.95), reason: 'fondu en cours');
      await tester.pump(AppMotion.fast);
      expect(tester.widget<SliverFadeTransition>(find.byType(SliverFadeTransition)).opacity.value, 1);
    });
  });
}
