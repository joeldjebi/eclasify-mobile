import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/api/catalog.dart';
import 'core/api/engagement.dart';
import 'core/api/models.dart';
import 'core/auth/auth_controller.dart';
import 'core/player/player_controller.dart';
import 'core/player/video_controller.dart';
import 'core/storage/local_store.dart';
import 'features/auth/code_help_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/recover_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/explore/search_screen.dart';
import 'features/explore/theme_screen.dart';
import 'core/prayer/offering_models.dart';
import 'features/impact/all_testimonies_screen.dart';
import 'features/prayer/answered_testimonies_screen.dart';
import 'features/prayer/intercessor_screen.dart';
import 'features/prayer/offering_screens.dart';
import 'features/prayer/prayer_log_screen.dart';
import 'features/prayer/public_intercessor_screen.dart';
import 'features/prayer/my_prayers_screen.dart';
import 'features/prayer/prayer_form_screen.dart';
import 'features/prayer/prayer_wall_screen.dart';
import 'features/preacher/preacher_screen.dart';
import 'features/rankings/rankings_screen.dart';
import 'core/servants/servant_state.dart';
import 'features/servants/servant_apply_screen.dart';
import 'features/servants/servant_directory.dart';
import 'features/servants/servant_edit_screen.dart';
import 'features/servants/servant_identity_screen.dart';
import 'features/servants/servant_page_screen.dart';
import 'features/servants/servant_publish_screen.dart';
import 'features/servants/servant_series_screen.dart';
import 'features/servants/servant_shelf_screen.dart';
import 'features/servants/servant_space_screen.dart';
import 'features/servants/servant_status_screen.dart';
import 'features/home/home_screen.dart';
import 'features/live/live_screen.dart';
import 'features/library/library_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/org/org_screen.dart';
import 'features/player/open_teaching_screen.dart';
import 'features/player/player_screen.dart';
import 'features/player/video_screen.dart';
import 'features/profile/delete_account_screen.dart';
import 'features/profile/edit_profile_screen.dart';
import 'features/profile/my_seeds_screen.dart';
import 'features/profile/phone_change_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/suggestions_screen.dart';
import 'core/api/payments.dart';
import 'core/api/shop.dart' show ShopOrder;
import 'features/seed/seed_models.dart';
import 'features/seed/seed_pending_screen.dart';
import 'features/seed/seed_result_screen.dart';
import 'features/seed/seed_screen.dart';
import 'features/series/series_screen.dart';
import 'features/shop/my_orders_screen.dart';
import 'features/shop/shop_order_screen.dart';
import 'features/shop/shop_product_screen.dart';
import 'features/common/see_all.dart';
import 'ui/banner.dart';
import 'ui/shell.dart';

final _rootKey = rootNavigatorKey;

const _tabRoots = ['home', 'explore', 'trends', 'library', 'space'];

/// Navigation vers les pages partagées (ministère, série) en restant dans l'onglet courant.
extension AppNav on BuildContext {
  String get _tabRoot {
    final first = GoRouterState.of(this).uri.pathSegments.firstOrNull;
    return '/${_tabRoots.contains(first) ? first : 'explore'}';
  }

  void openOrg(String slug, {String? tab}) => push('$_tabRoot/org/$slug${tab == null ? '' : '?tab=$tab'}');

  /// Ouvre un enseignement : lecteur vidéo pour une vidéo, lecteur audio sinon.
  void openTeaching(WidgetRef ref, Teaching t) {
    if (t.isVideo) {
      ref.read(videoProvider.notifier).open(t);
      push('/video');
    } else {
      ref.read(videoProvider.notifier).close();
      ref.read(playerProvider.notifier).play(t);
      push('/player');
    }
  }
  void openSeries(String id) => push('$_tabRoot/series/$id');

  /// Page d'un serviteur de Dieu (jamais une page église).
  void openServant(String slugOrId) => push('/servants/${Uri.encodeComponent(slugOrId)}');

  /// Page « Voir tout » d'une section de l'accueil (pasteurs, nouveautés, séries, courts messages).
  void openSeeAll(SeeAllKind kind) => push('$_tabRoot/all/${kind.name}');

  /// Page « chaîne » d'un pasteur.
  void openPreacher(String id) => push('$_tabRoot/preacher/$id');

  /// Messages d'un thème de besoin.
  void openTheme(String slug) => push('$_tabRoot/theme/$slug');

  /// Classements (onglet Tendances), avec un classement présélectionné.
  void openRankings(WidgetRef ref, [RankingType type = RankingType.trending]) {
    ref.read(rankingTypeProvider.notifier).set(type);
    go('/trends');
  }

  /// Profil (depuis l'avatar de l'accueil).
  void openProfile() => go('/home/profile');
}

/// Pages ministère et série, disponibles dans chaque onglet (la barre d'onglets reste visible).
List<RouteBase> _sharedRoutes() => [
      GoRoute(path: 'org/:slug', builder: (_, s) => OrgScreen(slug: s.pathParameters['slug']!, initialTab: s.uri.queryParameters['tab'])),
      GoRoute(path: 'series/:id', builder: (_, s) => SeriesScreen(id: s.pathParameters['id']!)),
      GoRoute(path: 'preacher/:id', builder: (_, s) => PreacherScreen(id: s.pathParameters['id']!)),
      GoRoute(path: 'theme/:slug', builder: (_, s) => ThemeScreen(slug: s.pathParameters['slug']!)),
      GoRoute(
        path: 'all/:kind',
        builder: (_, s) => SeeAllScreen(kind: SeeAllKind.parse(s.pathParameters['kind']!) ?? SeeAllKind.series),
      ),
    ];

/// Écran plein, glissé depuis le bas (lecteur, semence…).
Page<void> _sheetPage(GoRouterState state, Widget child) => CupertinoPage(
      key: state.pageKey,
      fullscreenDialog: true,
      child: child,
    );

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/home',
    redirect: (context, state) {
      final onboarded = ref.read(onboardedProvider);
      if (!onboarded && state.uri.path == '/home') return '/welcome';
      // Anciennes adresses du profil (onglet supprimé : il s'ouvre depuis l'accueil)
      if (state.uri.path == '/profile') return '/home/profile';
      if (state.uri.path == '/profile/seeds') return '/home/profile/seeds';
      // « Mon espace » : seulement avec un profil de serviteur validé ou suspendu
      if (state.uri.path == '/space') {
        final status = servantStatusOf(ref.read(servantProfileProvider));
        if (status != null && !status.hasSpace) return '/home';
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/home',
                // Développement : « /home?scroll=900 » ouvre l'accueil défilé (captures sur simulateur)
                builder: (_, s) => HomeScreen(debugScroll: kDebugMode ? double.tryParse(s.uri.queryParameters['scroll'] ?? '') : null),
                routes: [
              // Profil : ouvert depuis l'avatar de l'accueil
              GoRoute(path: 'profile', builder: (_, _) => const ProfileScreen(), routes: [
                GoRoute(path: 'seeds', builder: (_, _) => const MySeedsScreen()),
                GoRoute(path: 'suggestions', builder: (_, _) => const SuggestionsScreen()),
                GoRoute(path: 'orders', builder: (_, _) => const MyOrdersScreen()),
              ]),
              ..._sharedRoutes(),
            ]),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/explore', builder: (_, _) => const ExploreScreen(), routes: [
              GoRoute(path: 'search', builder: (_, _) => const SearchScreen()),
              GoRoute(path: 'format/:kind', builder: (_, s) => FormatScreen(format: CatalogFormat.parse(s.pathParameters['kind']!))),
              ..._sharedRoutes(),
            ]),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/trends', builder: (_, _) => const RankingsScreen(), routes: _sharedRoutes()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/library', builder: (_, _) => const LibraryScreen(), routes: _sharedRoutes()),
          ]),
          // 5ᵉ onglet « Mon espace » (serviteur de Dieu) : la barre ne le montre que pour un profil validé ou suspendu
          StatefulShellBranch(routes: [
            GoRoute(path: '/space', builder: (_, _) => const ServantSpaceScreen()),
          ]),
        ],
      ),
      // Développement uniquement : suit les ministères et passe le premier lancement (tests sur simulateur)
      // Développement : ouvre un enseignement puis sa feuille de commentaires (captures sur simulateur)
      if (kDebugMode)
        GoRoute(
          path: '/dev/comments/:id',
          parentNavigatorKey: _rootKey,
          builder: (_, s) => OpenTeachingScreen(id: s.pathParameters['id']!, openComments: true),
        ),
      if (kDebugMode)
        GoRoute(
          path: '/dev/demo',
          redirect: (_, _) async {
            final orgs = await ref.read(catalogProvider).organizations();
            ref.read(followsProvider.notifier).setAll(orgs.items);
            ref.read(onboardedProvider.notifier).done();
            return '/home';
          },
        ),
      // Lien de partage ouvert dans l'app : l'ouverture est comptée, puis le message s'ouvre
      GoRoute(
        path: '/s/:code',
        redirect: (_, s) async {
          try {
            final route = await ref.read(engagementProvider).resolveShareRoute(s.pathParameters['code']!, deviceId: ref.read(deviceIdProvider));
            if (route != null) return route;
          } catch (_) {}
          return '/home';
        },
      ),
      // Direct d'une église (aussi ouvert par une notification : eclesify://app/live/<id>)
      GoRoute(
        path: '/live/:id',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => _sheetPage(s, LiveScreen(id: s.pathParameters['id']!)),
      ),
      // Lien profond d'une série ou d'un podcast (eclesify://app/series/ID) : ouvre la série
      GoRoute(path: '/series/:id', redirect: (_, s) => '/home/series/${s.pathParameters['id']}'),
      GoRoute(path: '/t/:id', parentNavigatorKey: _rootKey, builder: (_, s) => OpenTeachingScreen(id: s.pathParameters['id']!)),
      GoRoute(
        path: '/video',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => _sheetPage(s, const VideoScreen()),
      ),
      GoRoute(
        path: '/player',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => _sheetPage(s, const PlayerScreen()),
      ),
      GoRoute(
        path: '/seed/:teachingId',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => _sheetPage(
            s, SeedScreen(teachingId: s.pathParameters['teachingId']!, target: s.extra is Teaching ? s.extra as Teaching : null)),
      ),
      GoRoute(
        path: '/seed-pending',
        parentNavigatorKey: _rootKey,
        // Ouvert seulement depuis l'app (données jointes) : un lien sans données mène à l'accueil
        redirect: (_, s) => s.extra is SeedPendingArgs ? null : '/home',
        builder: (_, s) {
          final a = s.extra as SeedPendingArgs;
          return SeedPendingScreen(seedId: a.seed.id, seed: a.seed);
        },
      ),
      // Retour de la page de paiement FineoPay (lien profond eclesify://app/seed-return/<id>) : vérifie le statut
      GoRoute(
        path: '/seed-return/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => SeedPendingScreen(seedId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/seed-result',
        parentNavigatorKey: _rootKey,
        redirect: (_, s) => s.extra is SeedInfo ? null : '/home',
        builder: (_, s) => SeedResultScreen(seed: s.extra as SeedInfo),
      ),
      // Boutique : fiche produit (aussi pour le partage) et commande (attente du paiement, puis résultat avec
      // le code de retrait). Lien profond d'une commande : eclesify://app/shop/orders/<id> (notification,
      // retour du paiement) ; l'identifiant peut être celui du paiement.
      GoRoute(
        path: '/shop/products/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ShopProductScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/shop/orders/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!, order: s.extra is ShopOrder ? s.extra as ShopOrder : null),
      ),
      // Retour de la page de paiement boutique (eclesify://app/shop-return/<id du paiement>) : attente puis résultat
      GoRoute(
        path: '/shop-return/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ShopOrderScreen(orderId: s.pathParameters['id']!),
      ),
      // Demandes de prière : formulaire (feuille plein écran), mes demandes, détail, mur de prière
      GoRoute(
        path: '/prayer/new',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => _sheetPage(s, PrayerFormScreen(initialOrgId: s.uri.queryParameters['org'])),
      ),
      GoRoute(
        path: '/prayers',
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const MyPrayersScreen(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootKey,
            builder: (_, s) => PrayerDetailScreen(id: s.pathParameters['id']!),
            routes: [
              GoRoute(path: 'log', parentNavigatorKey: _rootKey, builder: (_, s) => PrayerLogScreen(id: s.pathParameters['id']!)),
              GoRoute(
                path: 'offer/:iid',
                parentNavigatorKey: _rootKey,
                builder: (_, s) => OfferingScreen(requestId: s.pathParameters['id']!, intercessorId: s.pathParameters['iid']!),
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: '/prayer-wall', parentNavigatorKey: _rootKey, builder: (_, _) => const PrayerWallScreen()),
      // « Voir tout » des prières exaucées de l'accueil
      GoRoute(path: '/prayer-testimonies', parentNavigatorKey: _rootKey, builder: (_, _) => const AnsweredTestimoniesScreen()),
      GoRoute(path: '/testimonies', parentNavigatorKey: _rootKey, builder: (_, _) => const AllTestimoniesScreen()),
      // Offrandes : attente / résultat (retour de la page de paiement : eclesify://app/offering-return/<id>) et « Mes offrandes »
      GoRoute(
        path: '/offering-pending/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => OfferingPendingScreen(id: s.pathParameters['id']!, offering: s.extra is IntercessorOffering ? s.extra as IntercessorOffering : null),
      ),
      GoRoute(path: '/offering-return/:id', parentNavigatorKey: _rootKey, builder: (_, s) => OfferingPendingScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/offerings', parentNavigatorKey: _rootKey, builder: (_, _) => const MyOfferingsScreen()),
      // Annuaire et pages publiques des intercesseurs
      GoRoute(
        path: '/intercessors',
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const IntercessorDirectoryScreen(),
        routes: [GoRoute(path: ':id', parentNavigatorKey: _rootKey, builder: (_, s) => PublicIntercessorScreen(id: s.pathParameters['id']!))],
      ),
      // Espace intercesseur (profil, sujets à porter, engagements)
      GoRoute(
        path: '/intercession',
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const IntercessorScreen(),
        routes: [
          GoRoute(path: 'wallet', parentNavigatorKey: _rootKey, builder: (_, _) => const IntercessorWalletScreen()),
          GoRoute(path: 'kyc', parentNavigatorKey: _rootKey, builder: (_, _) => const KycScreen()),
          GoRoute(path: 'commitments', parentNavigatorKey: _rootKey, builder: (_, _) => const IntercessorScreen(initialTab: IntercessorTab.commitments)),
        ],
      ),
      // Serviteurs de Dieu : annuaire et pages publiques (eclesify://app/servants/<adresse>)
      GoRoute(
        path: '/servants',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ServantDirectoryScreen(initialType: s.uri.queryParameters['type']),
        routes: [GoRoute(path: ':slug', parentNavigatorKey: _rootKey, builder: (_, s) => ServantPageScreen(slug: s.pathParameters['slug']!))],
      ),
      // Notification « serviteur » (eclesify://app/servant) : mon espace s'il est ouvert, sinon le suivi de la demande
      GoRoute(
        path: '/servant',
        redirect: (_, _) async {
          if (ref.read(meProvider) == null) return '/servant-apply';
          try {
            final p = await ref.read(servantProfileProvider.future);
            if (p == null) return '/servant-apply';
            return p.status.hasSpace ? '/space' : '/servant-status';
          } catch (_) {
            return '/servant-apply';
          }
        },
      ),
      GoRoute(path: '/servant-apply', parentNavigatorKey: _rootKey, builder: (_, _) => const ServantApplyScreen()),
      GoRoute(path: '/servant-status', parentNavigatorKey: _rootKey, builder: (_, _) => const ServantStatusScreen()),
      GoRoute(path: '/servant-edit', parentNavigatorKey: _rootKey, builder: (_, _) => const ServantEditScreen()),
      // Publier un message (ou modifier un message : ?edit=<id>) depuis « Mon espace »
      GoRoute(path: '/servant-publish', parentNavigatorKey: _rootKey, builder: (_, s) => ServantPublishScreen(editId: s.uri.queryParameters['edit'])),
      // Page d'une de mes séries (épisodes, actions) et modification de la série
      GoRoute(
        path: '/servant-shelf/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ServantShelfScreen(seriesId: s.pathParameters['id']!),
        routes: [GoRoute(path: 'edit', parentNavigatorKey: _rootKey, builder: (_, s) => ServantSeriesEditScreen(seriesId: s.pathParameters['id']!))],
      ),
      // Série ou podcast en plusieurs épisodes ; ?series=<id> pour compléter une série existante
      GoRoute(
          path: '/servant-series',
          parentNavigatorKey: _rootKey,
          builder: (_, s) => ServantSeriesScreen(seriesId: s.uri.queryParameters['series'], type: s.uri.queryParameters['type'] ?? 'SERIES')),
      GoRoute(path: '/servant-kyc', parentNavigatorKey: _rootKey, builder: (_, s) => ServantKycScreen(fromApply: s.uri.queryParameters['apply'] == '1')),
      GoRoute(path: '/login', parentNavigatorKey: _rootKey, pageBuilder: (_, s) => _sheetPage(s, const LoginScreen())),
      GoRoute(
        path: '/login-help',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => switch (s.extra) {
          final CodeHelpArgs a => CodeHelpScreen(phone: a.phone, resendAt: a.resendAt),
          final String phone => CodeHelpScreen(phone: phone),
          _ => const CodeHelpScreen(),
        },
      ),
      GoRoute(path: '/recover', parentNavigatorKey: _rootKey, builder: (_, _) => const RecoverScreen()),
      GoRoute(
        path: '/welcome',
        parentNavigatorKey: _rootKey,
        // ?step=needs : seulement « Que vivez-vous ? » (Modifier, carte de l'accueil)
        builder: (_, s) => WelcomeScreen(startAtNeeds: s.uri.queryParameters['step'] == 'needs'),
      ),
      GoRoute(path: '/profile-edit', parentNavigatorKey: _rootKey, builder: (_, _) => const EditProfileScreen()),
      GoRoute(path: '/phone-change', parentNavigatorKey: _rootKey, builder: (_, _) => const PhoneChangeScreen()),
      GoRoute(path: '/delete-account', parentNavigatorKey: _rootKey, builder: (_, _) => const DeleteAccountScreen()),
    ],
  );
});
