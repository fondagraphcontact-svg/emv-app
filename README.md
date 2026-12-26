# Electro Meca View

Application Flutter en français, utilisable hors ligne, pour comprendre et
suivre sa voiture ou sa moto : vues éclatées, codes défaut OBD, voyants, guides
de diagnostic, carnet d'entretien, dépenses, pré-contrôle technique et
assistant.

Contenus génériques rédigés par l'éditeur : l'application ne remplace pas un
professionnel.

## Développer

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Organisation

- `lib/` : code, un dossier par fonction ; thème dans `lib/theme.dart`
- `assets/data/`, `assets/views/`, `assets/lights/` : contenus
- `test/` : tests
- `codemagic.yaml` : construction et envoi vers l'App Store
- `web/privacy.html` : politique de confidentialité, à garder identique sur le
  fond à `privacyText` dans `lib/screens/profile.dart`

## Publication

- Fiche App Store : textes et captures dans `fiche-app-store/`, envoyés en brouillon par
  le workflow Codemagic « Fiche App Store (brouillon) ». Rien n'est soumis à Apple.
- Captures : `test/captures.dart`, lancé par le workflow GitHub « Captures ».
- `plateBackendUrl` vide : seule l'identification par VIN est proposée. Avant de
  renseigner cette adresse, mettre à jour les politiques de confidentialité.
