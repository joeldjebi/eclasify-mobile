# Audit design et fluidité — app mobile Eclesify

Date : 2026-12-16. Périmètre : toute l'app (`lib/`), clair et sombre, public cible : Android d'entrée de gamme, réseaux lents.

Captures : `/private/tmp/claude-501/s/529907140324/scratchpad/audit-design/`
- avant : `<écran>_clair.png`, `<écran>_sombre.png` ;
- après (étape 1) : `<écran>_clair_apres.png`, `<écran>_sombre_apres.png` ;
- après (étape 2) : `<écran>_clair_etape2.png`, `<écran>_sombre_etape2.png`.

Elles sont produites par `test/audit_shots_test.dart` (polices chargées, iPhone 393 × 852 pt, test sous Android donc **sans flou** après l'étape 1) :

```
AUDIT_SHOTS=<dossier> [AUDIT_SUFFIX=_apres] flutter test test/audit_shots_test.dart
```

Écrans : `accueil_haut`, `accueil_defile`, `explorer`, `theme`, `recherche`, `tendances`, `bibliotheque_{recent,favorites,downloads,subscriptions}`, `eglise`, `serie`, `lecteur_audio`, `lecteur_video`, `mini_lecteur`, `profil`, `langue`, `connexion`, `priere_{formulaire,mes_demandes,mur}`, `semences`, `etat_vide_accueil`, `etat_erreur_accueil`, `etat_erreur_theme`.

Limites des captures (artefacts du banc de test, pas de l'app) : le grand titre de `explorer` et de `profil` (barre Cupertino) s'affiche en bloc noir/blanc (police Ahem de test) ; les emojis sont des carrés (pas de police emoji) ; le bloc « Pour ce que vous vivez » de l'accueil reste en squelette (fournisseur non simulé) ; la capture `semences_*` « avant » n'existe pas (le premier essai n'avait pas de Scaffold, voir point 25).

Légende « Étape 1 » : **Corrigé** = fait dans l'étape 1 ; **Reporté** = proposé pour l'étape 2 (changement visible ou structurant, à valider) ; **Noté** = pas d'action nécessaire.

---

## Priorité 1 — Fluidité sur Android d'entrée de gamme

| # | Constat | Où | Étape 1 |
|---|---------|----|---------|
| 1 | **5 `BackdropFilter` (σ 24–28) toujours actifs** : barre compacte et puces fixées de l'accueil, barre d'onglets, mini-lecteurs, bannière du haut, barre des pages « chaîne ». Chacun force une copie du fond, un flou et une recomposition à chaque image de défilement (8 à 16 ms sur un GPU Mali/PowerVR modeste). La barre Cupertino (`CupertinoSliverNavigationBar`) en ajoute un 6e, σ 10, non visible dans le code. Captures : `accueil_defile_sombre.png`, `mini_lecteur_sombre.png`. | `home_screen.dart`, `page.dart`, `widgets.dart` (Glass), `banner.dart` | **Corrigé** : `AdaptiveBlur` (flou sur iOS, aplat à 98 % sur Android, jamais avec « Réduire les animations », réglage caché pour forcer). Barre Cupertino : fond opaque quand il n'y a pas de flou (`BackdropFilter` désactivé). Voir `accueil_defile_sombre_apres.png`. |
| 2 | **Images décodées à leur taille d'origine** : `CachedNetworkImage` sans `memCacheWidth`/`memCacheHeight` (pochettes 56 à 300 pt, avatars 28 à 72 pt). Une pochette de 1500 px décodée pour une vignette de 56 pt coûte ~9 Mo de RAM au lieu de ~150 Ko ; c'est la première cause de saccades et d'arrêts de l'app par Android sur 2 Go de RAM. | `widgets.dart` (Cover, WideCover, Avatar), `avatar.dart` | **Corrigé** : `NetImage` unique (taille d'affichage × densité, plafonnée à 1200 px) ; `Image.file` de l'avatar décodé avec `cacheWidth`. |
| 3 | **Cache mémoire des images par défaut** (1000 images, 100 Mo), trop grand pour un téléphone de 2 Go. | `main.dart` | **Corrigé** : 120 images / 48 Mo (`configureImageCache`). |
| 4 | **Fondu de sortie du placeholder à 1 s** : `fadeOutDuration` jamais réglé (défaut de la bibliothèque : 1000 ms), donc pochette générée et image se superposent une seconde (travail de composition inutile). | `widgets.dart`, `avatar.dart` | **Corrigé** : entrée et sortie à `AppMotion.fast`. |
| 5 | **Animations de chargement en boucle sans repos** : reflet du squelette (1,4 s), 20 roues `CupertinoActivityIndicator`, logo de rafraîchissement, pastille « direct ». Seul le squelette respectait « Réduire les animations ». | `skeleton.dart`, 20 fichiers, `live_widgets.dart` | **Corrigé** : `AppSpinner` (fixe si animations réduites) ; squelette, logo et pastille déjà conformes ; test dédié. |
| 6 | **Ombres lourdes** : pochette du lecteur (flou 36, décalage 14, noir 50 % en sombre : dalle sombre visible sous la pochette, `lecteur_audio_sombre.png`), bannière (flou 24), mini-lecteur (flou 22), page série (flou 12), reçu de semence (flou 30). Ombre à grand flou = `saveLayer` coûteux sur GPU modeste. | `player_screen.dart:99`, `banner.dart`, `shell.dart:219`, `series_screen.dart:112`, `seed_result_screen.dart:86` | **Corrigé (étape 2)** : jeton `AppShadow.soft` (flou 10, décalage 3, alpha 10 % ; **aucune en sombre**) pour les pochettes du lecteur et de la série ; `AppShadow.raised` (flou 16, décalage 5 ; alpha 40 % en sombre au lieu de 50 %) pour la bannière et le mini-lecteur ; lueur du reçu de semence flou 16, alpha 25 %. `AppPalette.shadow` : clair 14 % → 10 %, sombre 50 % → 40 %. Tests : `visuals_step2_test.dart`, `player_layout_test.dart`. |
| 7 | **`IntrinsicHeight` dans les étagères horizontales** (accueil : en vedette, témoignages, « Reprendre ») : double passe de mise en page par rangée. Étagères plafonnées à `kShelfMax` donc coût borné. | `home_screen.dart`, `history_widgets.dart` | **Reporté** : hauteur fixe par type de carte, ou `SliverList.builder` horizontal. |
| 8 | **Étagères et listes courtes non paresseuses** (`SingleChildScrollView` + `Row`/`Column`, `SliverList.list`) : acceptable car plafonnées (≤ 10 éléments) ; les vraies listes longues (prières, mur, commentaires, « Tout voir ») sont déjà `SliverList.builder`/`ListView.builder`. | divers | **Noté**. |
| 9 | **`Opacity` sur sous-arbres** : bannière du haut (animée, `Opacity` recalculé à chaque image), pochette vidéo 0,85, ligne de commentaire en attente, boutons inactifs. | `banner.dart`, `video_screen.dart:380`, `comments_sheet.dart:757` | **Corrigé** pour la bannière (`FadeTransition`). Les autres sont statiques (une seule composition) : **Noté**. |
| 10 | **`setState` larges** : 143 appels ; les plus larges (défilement de l'accueil) sont déjà bornés au franchissement de seuil (barre repliée, puces épinglées). `ref.watch` de 8 fournisseurs dans le `build` de l'accueil : tout l'écran se reconstruit si l'un change. | `home_screen.dart` | **Reporté** : découper l'accueil en sections qui lisent chacune leur fournisseur (`Consumer`/`select`). |
| 11 | **Animation continue hors écran** : aucune trouvée (les contrôleurs en boucle sont stoppés à la sortie de l'arbre ; le squelette est démonté quand le contenu arrive ; onglets de la coque en `indexedStack` conservent l'état mais pas de `Ticker` actif). | — | **Noté**. |
| 12 | **Saut brutal du squelette au contenu** : 9 écrans utilisaient `when` sans transition. | séries, église, pasteur, explorer, thème, classements, accueil (thème) | **Corrigé** : `whenFade` / `whenSlivers` / `whenSliver` (`async_fade.dart`, fondu `fast`, listes restant paresseuses). Reste sans fondu : écrans de prière, accueil (flux), bienvenue, semence, feuille « à suivre » (**Reporté**, mêmes helpers). |

## Priorité 2 — Cohérence des animations

| # | Constat | Étape 1 |
|---|---------|---------|
| 13 | 25 `Duration(milliseconds: …)` d'animation avec 10 valeurs différentes (90, 120, 150, 160, 180, 200, 220, 250, 260, 320, 420, 450) et 5 courbes (`easeOut`, `easeIn`, `easeOutCubic`, `easeOutBack`, défaut). | **Corrigé** : `lib/ui/motion.dart` (`AppMotion`) : `fast` 150, `normal` 250, `slow` 400 ; courbes `enter`, `exit`, `standard`, `spring`. Il ne reste dans `lib/` que des minuteurs de logique (anti-rebond de recherche 350 ms, délai du lecteur 700 ms et 900 ms, démo) et la valeur de défilement de débogage. Exceptions documentées dans `motion.dart` : retour en haut 450 ms, pression 90 ms, périodes de boucle. |
| 14 | Aucun égard pour « Réduire les animations » hors squelette/logo/pastille (barre repliée, ressort du mini-lecteur, bannière glissante, Pressable, cœur du lecteur). | **Corrigé** : `AppMotion.move/fade/curve/reduced` ; mouvements supprimés, fondus ≤ `fast`, ressort remplacé. Le test vérifie l'absence de `BackdropFilter` actif et de boucle. |
| 15 | Ressort `easeOutBack` utilisé à 4 endroits avec des durées différentes (260, 220, 320, 420). | **Corrigé** : `AppMotion.spring` + `normal`/`slow`. |
| 16 | `AnimatedContainer` de 200 ms sans propriété animée autour de la barre des pages « chaîne ». | **Corrigé** (supprimé). |

## Priorité 3 — Incohérences visuelles

| # | Constat | Étape 1 |
|---|---------|---------|
| 17 | **Rayons en dur** : 70 `BorderRadius.circular(n)` avec n ∈ {6, 8, 10, 12, 14, 16, 20, 99, 999} alors que `AppRadius` ne définit que 6/8/12/16/22. Le 14 (cartes de formulaire : suppression de compte, récupération, aide, semence) est entre `md` et `lg`. | **Corrigé** (valeurs inchangées) : `AppRadius.card` (14), `sheet` (20), `pill` (999) ajoutés ; tous les 6, 8, 12, 16, 14, 20, 99, 999 passent par les tokens. **Reporté** : unifier 14 → 12 ou 16 et 10 → 8 ou 12 (changement visible). |
| 18 | **Couleurs en dur** : aucune `Color(0x…)` hors `tokens.dart`, sauf `logo_refresh.dart` (noir/blanc du logo) et le dessin de la carte de partage. `Colors.transparent` (neutre). | **Noté**. |
| 19 | **Contraste en sombre** (calculé) : texte tertiaire sur fond 6,1:1, sur surface 5,3:1, sur élément posé 4,5:1 (limite) ; `accentText` sur surface 7,9:1 ; clair : tertiaire sur surface 4,5:1 (limite). Le rail du curseur (`track` #3A404B) et le filet `separator` (#2A2F38) sont à ~1,7:1 du fond : visibles mais discrets (`lecteur_audio_sombre.png`). | **Corrigé (étape 2)** : sombre `track` #3A404B → #6B7280 (1,7:1 → 3,4:1 sur le fond, 3,2:1 sur la surface) ; `opaqueSeparator` #3A404B → #5F6675 (3,3:1) ; `separator` #2A2F38 → #383E4A (1,7:1 → 1,9:1) ; reflet du squelette recalé pour rester inchangé. Texte tertiaire inchangé (≥ 4,5:1). Test de contraste (luminance relative). |
| 20 | **Badge de durée sur les petites pochettes** : le titre imprimé sur la pochette générée et le badge « 43:00 » se chevauchent dans les vignettes de 96 pt (`serie_clair.png`, `tendances_sombre.png`, `accueil_defile_sombre.png`). | **Corrigé (étape 2)** : sous 120 pt de large la pochette générée n'imprime plus le titre (`GeneratedCover.minTitleWidth`) ; au-dessus, le titre est relevé de `DurationBadge.reserve` (28 pt, 34 pt sur la grande carte « à la une ») pour passer au-dessus du badge. Test : rectangles badge/titre disjoints (100 pt et 140 pt, carré et 16:9, clair et sombre). |
| 21 | **Titres de page** : trois styles pour un titre de page (grand titre Cupertino 28 sur les onglets, `largeTitle` à la main sur Semences/Mur de prière/Bibliothèque, `title2` pour les feuilles et le formulaire de prière). Les chevrons « retour » sont dessinés à la main dans 4 écrans. | **Reporté**. |
| 22 | **Espacements** : marges horizontales de 16 partout, mais intervalles de section 18/22/24/28 et `SliverGap` ad hoc ; pas de token d'espacement. | **Reporté** : ajouter `AppSpace` (4, 8, 12, 16, 24). |
| 23 | **Icônes** : mélange `CupertinoIcons` (partout) et quelques `Icons` ; tailles 10, 13, 17, 19, 21, 22, 24, 26 sans échelle. | **Reporté**. |
| 24 | **États vides et erreurs** : `EmptyState` et `ErrorView` homogènes (icône + titre + message) ; mais le vide de l'accueil (`etat_vide_accueil_clair.png`) affiche un squelette permanent du bloc « Pour ce que vous vivez » (ici dû au banc de test) et la bibliothèque (`bibliotheque_downloads_sombre.png`) laisse 70 % de l'écran vide sans action (« Explorer »). | **Reporté** : action dans les états vides. |
| 25 | **`MySeedsScreen` sans `Scaffold`** : fond et style de texte dépendent du `Scaffold` du shell ; hors du shell (test, futur usage modal), fond transparent et texte souligné en jaune. | **Reporté** (correction triviale : `Scaffold` + `BackScaffold`). |
| 26 | **Textes tronqués** : « Jean-Baptiste K… », « il reste … » dans les lignes de séries à 1×, titres du mini-lecteur « … » ; voulu (une ligne), mais le nom du prédicateur est coupé alors que la place existe à droite (`serie_clair.png`). | **Reporté**. |
| 27 | **Éléments translucides sous le mini-lecteur** : avec le flou, le contenu dessous disparaît ; sans flou il fallait un fond quasi opaque pour ne pas voir le texte à travers. | **Corrigé** : 98 % d'opacité sans flou (mesuré : 250/255 sur blanc). |

## Priorité 4 — Améliorations proposées (non faites)

| # | Idée | Étape |
|---|------|-------|
| 28 | **Couleur dominante / blurhash** : l'API ne renvoie ni l'un ni l'autre (aucun champ dans `models.dart`). L'attente utilise donc le dégradé déterministe de la pochette générée (par identifiant). Si l'API ajoute `coverColor` ou `coverBlurhash`, brancher `CoverPlaceholder`. | Reporté (API) |
| 29 | **Images redimensionnées côté serveur** (`?w=`/miniatures) : le décodage à la bonne taille évite la RAM mais pas le téléchargement ; sur réseau lent, c'est le premier gain. | Reporté (API) |
| 30 | **Détection d'appareil** : si un jour un plugin léger est accepté (`device_info_plus`), lire `isLowRamDevice` et le nombre de cœurs pour affiner le mode automatique. | Reporté |

---

## Ce que fait l'étape 1 (fichiers clés)

- `lib/ui/motion.dart` : `AppMotion` (durées, courbes, réduction).
- `lib/ui/adaptive_blur.dart` : `AdaptiveBlur`, `BlurPolicy`, `BlurMode`.
- `lib/ui/net_image.dart` : `NetImage`, `CoverPlaceholder`, `configureImageCache`.
- `lib/ui/async_fade.dart` : `whenFade`, `whenSlivers`, `whenSliver`, `SliverFadeIn`.
- `lib/ui/spinner.dart` : `AppSpinner`.
- Tests : `test/motion_test.dart` (21 tests), `test/audit_shots_test.dart` (captures).

### Choix de la détection d'appareil modeste

Pas de dépendance ajoutée. La RAM et le GPU ne sont pas lisibles en Dart pur ; `device_info_plus` ajouterait un plugin natif pour une information (`isLowRamDevice`) qui ne couvre pas les GPU lents des téléphones à 3 ou 4 Go. Règle retenue :

1. « Réduire les animations » actif : jamais de flou ;
2. sinon, **iOS : flou ; Android : fond uni translucide à 98 %** (la quasi-totalité du public cible, et le flou est le premier coût de composition) ;
3. réglage caché « Mode léger » (Profil, appui long sur le logo en bas de page) : auto, léger (jamais de flou), complet (flou même sur Android) ; mémorisé (`blurMode`).

### Mesurer la fluidité sur un Android modeste

Pas de test automatique possible sans appareil (`traceAction` demande un téléphone ou un émulateur ; ajouter `integration_test` pour cela n'a pas été fait). À la main :

1. `flutter run --profile` sur le téléphone (jamais en debug) ;
2. DevTools → Performance, ou **Performance overlay** (`P` dans la console, ou `showPerformanceOverlay: true`) : deux courbes UI et Raster ; viser < 16 ms (< 8 ms à 120 Hz) ;
3. Faire défiler l'accueil du haut en bas, puis ouvrir et fermer le lecteur ; regarder les barres rouges. **Raster > UI** : flou, ombres, `saveLayer`. **UI > Raster** : reconstructions (voir point 10) ;
4. Comparer le Mode léger (auto sur Android) et « flou complet » (appui long sur le logo, deux fois) : l'écart de temps de raster est l'effet du flou ;
5. DevTools → Memory : après 2 minutes de défilement, la mémoire des images doit rester sous ~50 Mo (point 3) ; sans correction, elle montait à plusieurs centaines de Mo ;
6. Active « Highlight repaints » (DevTools) pour repérer les zones qui repeignent en continu ;
7. Avec le réglage Android « Supprimer les animations », vérifier : pas de reflet de squelette, pas de glissement du mini-lecteur ni de la bannière.

## Proposition pour l'étape 2

1. Ombres allégées (point 6) et suppression de l'ombre du lecteur en sombre.
2. Accueil découpé en sections qui lisent chacune leur fournisseur ; hauteur fixe des étagères (points 7, 10).
3. Badge de durée et titre des petites pochettes (point 20) ; nom du prédicateur moins tronqué (26).
4. Tokens d'espacement, de titres de page et d'icônes (21 à 23) ; rayons 14 → 12/16 et 10 → 8/12 (17).
5. États vides avec action ; fondu pour les écrans restants (24, 12).
6. Contraste du rail et des filets en sombre (19).
7. API : couleur dominante ou blurhash, miniatures redimensionnées (28, 29).
8. Test de performance d'intégration (`integration_test` + `traceAction` sur le défilement de l'accueil) dès qu'un appareil de référence est disponible.
