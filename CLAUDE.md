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

- `assets/data/stones.json` : le catalogue livré, une liste d'objets aux champs de `Stone` (`id` en minuscules, sans
  accent, à ne plus changer : les favoris le gardent). L'ordre du fichier est l'ordre d'affichage : alphabétique.
  `colors` : noms de l'enum `StoneColor` (un nom inconnu rend tout le catalogue illisible, le test le voit).
  `hardness` : « 7 » ou « 7,5 à 8 », relu en nombres pour le filtre. `group` : la famille ; reprendre une valeur déjà
  utilisée quand elle convient, chaque valeur différente devient un choix du filtre.
  Formules en chiffres simples (`SiO2`) : un indice ou du grec ferait télécharger une police à la version web.
- `main.dart` : `setupLocator()` (get_it), puis l'appli.
- `core/models/` : objets simples (`Stone`, `History`), couleurs (`StoneColor`), filtres et tranches de dureté (`StoneFilters`,
  `HardnessLevel`).
- `core/name_search.dart` : recherche par nom (sans accent, majuscule ni tiret) et ordre des suggestions.
- `core/repositories/` : seul endroit qui lit ou écrit des données. `StoneRepository` lit le catalogue (gardé en mémoire),
  `UserRepository` garde les favoris sur l'appareil (`shared_preferences`, `localStorage` sur le web).
- `core/services/favorites_service.dart` : les favoris partagés par les écrans ; appeler `load()` avant de les lire.
- `core/viewmodels/` : un `ChangeNotifier` par écran ; `StoneListModel` est commun à la liste et aux favoris (chargement,
  recherche, filtres, favoris). Les filtres proposés sont ceux qui existent parmi les pierres de l'écran.
- `views/widgets/stones/stone_search_bar.dart` (nom, suggestions) et `stone_filters_sheet.dart` (choix des filtres,
  rappel des filtres actifs) servent à la liste et aux favoris.
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés.
- `routes/app_router.dart` : routes nommées ; `/stone` prend une `Stone` en argument, et retombe sur la
  liste si la page est rechargée dans le navigateur.

## À savoir

- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
- Ni compte, ni commentaires, ni serveur : hors de la v1. L'ancienne version Firebase est dans l'historique git
  (`bc5c1d5`).
- `test/core/catalog_test.dart` contrôle le vrai catalogue (champs remplis, identifiants uniques, images présentes).
- Tests : `test/support/fake_data.dart` donne un stockage en mémoire (`useMemoryStore()`, avant `setupLocator()`), un
  catalogue inventé (`FakeBundle`) et un stockage en panne (`FlakyUsers`) ; finir par `locator.reset()`.
- L'écran « Notes » (`InComingView`) est encore vide.
- `StoneImage` accepte une adresse web ou un chemin `assets/…`.
