# eclasify-mobile

App mobile des fidèles d'Eclesify (iOS et Android), en Flutter.

Style : fond sombre et grandes couvertures, accent or `#F2B544`, composants et icônes iOS (Cupertino), police système (SF Pro sur iPhone). Fidèle à la maquette « Eclesify — maquette de l'app mobile ».

## Démarrer

```bash
flutter pub get
flutter run                     # simulateur iOS ou émulateur Android
```

L'API (`eclasify-back`) doit tourner. Adresse par défaut : `http://localhost:3000/api/v1` (iOS) et `http://10.0.2.2:3000/api/v1` (émulateur Android). Autre adresse :

```bash
flutter run --dart-define=API_URL=https://api.exemple.com/api/v1
```

Connexion de test : n'importe quel numéro ivoirien à 10 chiffres et le code `2604` (code universel de l'API en développement).

## Écrans

| Onglet / parcours | Écrans |
|---|---|
| Accueil | Accueil (raccourcis, « De vos églises », ministères à découvrir) ; accueil d'un nouveau fidèle |
| Explorer | Ministères vérifiés, thèmes, recherche (Tous, Messages, Églises, Prédicateurs) |
| Pages | Ministère (suivre, église locale, derniers messages, séries) ; série / podcast |
| Lecteur | Plein écran : vitesse, ±15 s, minuteur de sommeil, téléchargement, versets, « semer » ; mini-lecteur au-dessus des onglets |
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
