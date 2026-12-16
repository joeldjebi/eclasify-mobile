# Notifications push (Firebase Cloud Messaging)

Projet Firebase : `eclesify-30049`. Identifiants : iOS `com.eclesify.ios`, Android `com.eclesify.eclesify`.
Les deux fichiers sont en place. S'ils manquent, l'app compile et fonctionne normalement : le push est simplement désactivé. iOS 15 minimum (exigé par firebase_core).

## Fichiers à ajouter (non versionnés par défaut)

| Plateforme | Fichier | Emplacement |
|---|---|---|
| Android | `google-services.json` | `android/app/google-services.json` |
| iOS | `GoogleService-Info.plist` | `ios/Runner/GoogleService-Info.plist` (à ajouter aussi à la cible Runner dans Xcode : glisser le fichier, cocher « Copy items if needed » et la cible Runner) |

Téléchargement : console Firebase → Paramètres du projet → Vos applications.
Le plugin Gradle `google-services` n'est appliqué que si `google-services.json` existe.

## iOS : clé APNs

1. Apple Developer → Certificates, Identifiers & Profiles → Keys → créer une clé « Apple Push Notifications service (APNs) », télécharger le `.p8` (une seule fois), noter Key ID et Team ID.
2. Firebase → Paramètres du projet → Cloud Messaging → Configuration de l'app Apple → « Clé d'authentification APNs » : déposer le `.p8` avec Key ID et Team ID.
3. L'identifiant iOS `com.eclesify.ios` doit avoir la capacité Push Notifications (le fichier `ios/Runner/Runner.entitlements` déclare `aps-environment` ; Xcode le passe en `production` à l'archivage) et Background Modes → Remote notifications est déjà dans `Info.plist`.
4. Les notifications ne fonctionnent pas sur le simulateur : tester sur un iPhone réel.

## Fonctionnement dans l'app

- Autorisation : jamais au premier lancement. Écran d'explication Eclesify après une connexion ou après avoir suivi une église (une seule fois, un refus est respecté), puis demande du téléphone (Android 13+ : `POST_NOTIFICATIONS`). Le réglage Profil → Notifications active/désactive.
- Jeton : `POST /api/v1/me/devices { token, platform, locale, appVersion }` à la connexion, à chaque lancement, au renouvellement du jeton et au changement de langue ; `DELETE /api/v1/me/devices/:token` à la déconnexion ou réglage coupé.
- Message : `notification {title, body, image?}` + `data {type, route, campaignId?}`.
  - Premier plan : notification locale (canal Android « Annonces », `com.eclesify.announcements`, distinct du canal des directs).
  - Arrière-plan / app fermée : navigation via `getInitialMessage` / `onMessageOpenedApp`.
  - Ouverture : `POST /api/v1/push/opened { campaignId }` (erreurs ignorées).
- `route` (chemin interne ou `eclesify://…`) → écran : `/teachings/<id>` → enseignement, `/series/<id>` → série, `/organizations/<id>` → ministère, `/lives/<id>` → direct, `/prayer` → mur de prière, `/prayers/<id>` → demande de prière. Route inconnue : l'app s'ouvre simplement. Voir `pushLocation` dans `lib/core/push/push_service.dart`.

## Tester

1. Lancer l'app sur un appareil réel, se connecter, accepter les notifications.
2. Récupérer le jeton enregistré (table des appareils de l'API) ou le journal de l'app.
3. Console Firebase → Messaging → Nouvelle campagne → « Envoyer un message test » avec ce jeton. Ajouter en « Données personnalisées » : `route` = `/lives/<id>`, `campaignId` = `test1`.
4. Vérifier : app ouverte (notification locale), en arrière-plan et fermée (tap → bon écran).

## Préférence

Le réglage Profil → Notifications est envoyé au compte (`PUT /api/v1/me/push { enabled }`) et repris à la connexion (`GET /api/v1/me/push`). Contrat complet : `eclasify-back/docs/push-notifications.md`.
