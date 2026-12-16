# Publication Android (Google Play)

## Une seule fois : clé d'envoi

Déjà fait le 16 décembre 2026. Ne pas refaire, sauf sur un nouveau Mac (copier alors le `.jks` sauvegardé).

1. Créer la clé (mot de passe demandé, à garder en lieu sûr avec une sauvegarde du fichier) :

```zsh
mkdir -p ~/.eclesify-keys && chmod 700 ~/.eclesify-keys
keytool -genkeypair -v -keystore ~/.eclesify-keys/eclesify-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias eclesify-upload
chmod 600 ~/.eclesify-keys/eclesify-upload.jks
```

2. Créer `android/key.properties` (exclu de git) :

```zsh
cd ~/Documents/BG/ECLESIFY/eclasify-mobile
read -s "KP?Mot de passe du keystore : "; echo
printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=eclesify-upload\nkeyPassword=%s\n' "$HOME/.eclesify-keys/eclesify-upload.jks" "$KP" "$KP" > android/key.properties
unset KP; chmod 600 android/key.properties
```

## À chaque publication

1. Dans `pubspec.yaml`, augmenter la version : `version: 1.0.0+1` → `1.0.1+2`
   (le nombre après `+` doit toujours être supérieur au précédent envoi).

2. Construire le bundle signé :

```zsh
cd ~/Documents/BG/ECLESIFY/eclasify-mobile
flutter clean && flutter pub get
flutter build appbundle --release
```

3. Vérifier la signature (empreinte SHA-256 attendue : `79:4D:F0:FB:B6:2D:51:B7:…`) :

```zsh
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep SHA256
```

4. Envoyer `build/app/outputs/bundle/release/app-release.aab` :
   Play Console → Tester et publier → Tests fermés → Créer une version → Importer le fichier → Enregistrer → Envoyer pour examen.
   Compte personnel : 12 testeurs pendant 14 jours avant l'accès à la production.

## Ne jamais

- Mettre `android/key.properties` ou le `.jks` dans git ou dans un message.
- Perdre le `.jks` ou son mot de passe (sauvegarde hors du Mac obligatoire).
