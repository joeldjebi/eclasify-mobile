# eclasify-mobile

App mobile des fidèles d'Eclesify (iOS et Android), en Flutter.

Style : fond sombre et grandes couvertures, accent or `#F2B544`, composants et icônes iOS (Cupertino). Fidèle à la maquette « Eclesify — maquette de l'app mobile ».

Typographie : police système uniquement (SF Pro sur iPhone, Roboto sur Android, aucune police embarquée). L'échelle `AppText` (`lib/ui/tokens.dart`) reprend les styles de texte iOS — Large Title, Title 1/2/3, Headline, Body, Callout, Subheadline, Footnote, Caption 1/2 — avec leurs interlignages et un léger resserrement des grandes tailles ; gras réservé au grand titre. Chiffres à chasse fixe (`.tabular`) pour les durées, compteurs et montants. La taille du texte choisie dans les réglages du téléphone est respectée, bornée entre 0,85× et 1,6× ; titres limités à deux lignes.

## Démarrer

```bash
flutter pub get
flutter run                     # simulateur iOS ou émulateur Android
```

Par défaut, l'app utilise l'API de production : `https://api.3virgules.online/api/v1`.

Pour travailler avec l'API lancée sur la machine (`npm run start:dev` dans `eclasify-back`) :

```bash
flutter run --dart-define=API_URL=local     # localhost (iOS) / 10.0.2.2 (Android)
flutter run --dart-define=API_URL=https://api.exemple.com/api/v1   # autre adresse
```

Connexion de test : n'importe quel numéro ivoirien à 10 chiffres et le code `2604` (code universel de l'API en développement).

## Écrans

| Onglet / parcours | Écrans |
|---|---|
| Accueil | Accueil (raccourcis, « De vos églises », ministères à découvrir) ; accueil d'un nouveau fidèle |
| Explorer | Ministères vérifiés, thèmes, recherche (Tous, Messages, Églises, Prédicateurs) |
| Pages | Ministère (suivre, église locale, derniers messages, séries) ; série / podcast |
| Lecteur | Plein écran : vitesse, sauts, minuteur de sommeil, file d'attente, répétition, partage, téléchargement, versets, « semer » ; mini-lecteur au-dessus des onglets |
| Semence | Montant, moyen de paiement, validation Mobile Money, reçu ; mes semences |
| Bibliothèque | Téléchargés, séries suivies, églises suivies, historique avec reprise |
| Compte | Connexion par code, code non reçu, récupération, profil, modifier le profil, changer de numéro, supprimer le compte |
| Premier lancement | Choisir ses églises |

## Ce qui fonctionne avec l'API, et ce qui attend

| Fonction | État |
|---|---|
| Catalogue (ministères, messages, séries, recherche), écoute en streaming | API |
| Lecture en arrière-plan, écran verrouillé, notification (just_audio_background) | Fait |
| Reprise de l'écoute, historique, statistiques d'écoute envoyées à l'API | Fait |
| Téléchargement et écoute hors ligne | Fait (sur le téléphone) |
| Connexion par code SMS, profil, changement de numéro | API |
| Églises et séries suivies | Sur le téléphone, en attendant les routes « suivre » de l'API |
| Semences | **Démonstration** (aucun paiement réel) jusqu'à l'intégration FineoPay |
| Récupération de compte, code par appel vocal ou e-mail, suppression du compte | Écrans prêts ; en attente de l'API |
| Vidéo : lecteur, bascule « Audio seul », mini-lecteur vidéo façon YouTube, plein écran | Fait |
| Options de lecture (audio et vidéo), mémorisées sur le téléphone : vitesse de 0,5× à 2× (− / + par 0,1, curseur, raccourcis) ; sauts de 10, 15 ou 30 s en arrière et en avant ; minuteur de sommeil (5 à 60 min ou fin de l'épisode, temps restant affiché) ; lecture automatique de l'épisode suivant d'une série et boutons précédent / suivant ; répéter l'épisode ; partager le lien `eclesify://app/t/<id>` (partage natif) ; feuille « Plus d'options » (vitesse, sauts, minuteur, répétition, file d'attente, télécharger / retirer du téléphone, partager, ministère, série, arrêter) | Fait |
| Vidéo : double-touche à gauche / à droite pour reculer / avancer, commandes en plein écran, verrouillage de l'orientation, qualité affichée (480p, seule qualité servie par l'API) | Fait |
| Écran verrouillé : sauts réglables (10 / 15 / 30 s) | Non : just_audio_background n'affiche que lecture / pause (et précédent / suivant pour une liste de lecture) ; les boutons de saut de l'écran verrouillé demanderaient un gestionnaire audio_service maison |
| Vidéo, téléphone verrouillé ou app quittée : passage automatique en audio seul, reprise de la vidéo au retour | Fait |
| Vidéo en incrustation au-dessus des autres apps (picture-in-picture) | À faire (module natif iOS / Android) |

## Liens profonds

`eclesify://app/<chemin>` ouvre l'app sur un écran, par exemple :

- `eclesify://app/t/<id>` : lance un enseignement (lien de partage) ;
- `eclesify://app/explore/org/<slug>` : page d'un ministère.

Sur le simulateur : `xcrun simctl openurl booted "eclesify://app/explore"`.

En développement uniquement, `eclesify://app/dev/demo` suit tous les ministères et passe le premier lancement.

## Organisation

```
lib/
  core/        API (client, modèles, catalogue), connexion, lecteur audio, téléchargements, stockage local
  ui/          Thème, couleurs, composants (couvertures, boutons, champs de code…), cadre à onglets
  features/    Écrans par parcours (home, explore, org, series, player, seed, library, auth, profile, onboarding)
  router.dart  Navigation (go_router)
```
