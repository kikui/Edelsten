# Edelsten

Le « grimoire » des pierres précieuses (Flutter). Projet d'école de 2019-2020, remis à niveau fin 2026 (Flutter 3.50,
null safety). Le code vit sur `develop`. Dépôt public : aucun secret, aucune donnée personnelle, données d'exemple inventées.

## Lancer, tester

- `flutter pub get`, `flutter analyze` (zéro remarque), `flutter test` (quelques secondes).
- `flutter build web --no-web-resources-cdn` : environ 2 min, sortie dans `build/web`. L'option livre CanvasKit avec
  l'appli au lieu de le charger depuis un CDN. Ne pas lancer deux `flutter build` à la fois dans le même dossier.
- `dart format lib test` avant de commiter.
- Android et iOS : dossiers régénérés avec `flutter create` (Flutter 3.50), jamais compilés depuis (ni SDK Android ni
  Xcode sous la main). La version vérifiée est le web.

## Architecture (`lib/`)

- `main.dart` : démarre Firebase s'il est configuré, `setupLocator()` (get_it), puis l'appli. L'utilisateur connecté est
  fourni à tout l'arbre par un `StreamProvider<User?>`.
- `core/models/` : objets simples, sans import de Firebase. Les favoris sont des identifiants de pierres.
- `core/repositories/` : seul endroit qui parle à Firestore et Firebase Auth (avec `firebase_setup.dart`, et le code
  d'erreur lu par `login_model.dart`). La base est lue au premier usage, et peut être passée au constructeur.
- `core/services/authentication_service.dart` : l'utilisateur courant et son flux.
- `core/viewmodels/` : un `ChangeNotifier` par écran ; `StoneListModel` est commun à la liste et aux favoris (chargement,
  recherche, favoris).
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés.
- `routes/app_router.dart` : routes nommées ; `/stone` et `/comments` prennent une `Stone` en argument, et retombent sur
  la liste si la page est rechargée dans le navigateur.

## À savoir

- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
- Tests : `test/support/fake_data.dart` monte une base en mémoire (`fake_cloud_firestore`) et l'injecte par
  `setupLocator(...)` ; finir par `locator.reset()`. Cette fausse base ne sait pas mettre une référence de document dans
  `FieldValue.arrayUnion`.
- Firebase : aucune clé dans le code, valeurs par `--dart-define` (voir README). Sans elles, l'appli démarre et affiche
  « Catalogue indisponible ». Cap de la v1 : se passer de Firebase, avec un catalogue livré dans l'appli.
- `StoneImage` accepte une adresse web ou un chemin `assets/…`.
