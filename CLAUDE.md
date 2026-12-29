# Edelsten

Le « grimoire » des pierres précieuses (Flutter). Projet d'école de 2019-2020, remis à niveau fin 2026 (Flutter 3.50,
null safety). Le code vit sur `develop`. Dépôt public : aucun secret, aucune donnée personnelle, données d'exemple inventées.

## Lancer, tester

- `flutter pub get`, `flutter analyze` (zéro remarque), `flutter test --timeout 30s` (moins d'une
  minute ; sans l'option, un test qui attend sans fin bloque 10 minutes).
- `flutter build web --no-web-resources-cdn` : environ 2 min, sortie dans `build/web`. L'option livre CanvasKit avec
  l'appli au lieu de le charger depuis un CDN. Ne pas lancer deux `flutter build` à la fois dans le même dossier.
- `dart format lib test` avant de commiter.
- Android et iOS : dossiers régénérés avec `flutter create` (Flutter 3.50), jamais compilés depuis (ni SDK Android ni
  Xcode sous la main). La version vérifiée est le web.

## Architecture (`lib/`)

- `assets/data/stones.json` : le catalogue livré (57 pierres), une liste d'objets aux champs de `Stone` (`id` en
  minuscules, sans accent, à ne plus changer : les favoris le gardent). L'ordre du fichier est l'ordre d'affichage :
  alphabétique, sans tenir compte des accents. `colors` : noms de l'enum `StoneColor` (un nom inconnu rend tout le
  catalogue illisible, le test le voit). `hardness` : « 7 » ou « 7,5 à 8 », relu en nombres pour le filtre. `group` : la
  famille (Silicates, Oxydes, Carbonates, Sulfures, Éléments natifs, Phosphates, Borates, Halogénures, Roches, Matières
  organiques) ; chaque valeur différente devient un choix du filtre.
  Formules en chiffres simples (`SiO2`) et aucun caractère hors latin : un indice ou du grec ferait télécharger une
  police à la version web.
- Sources : chaque fiche a ses `sources` (`title`, `url` de la version lue avec `oldid`, `fields` qu'elle affirme) ;
  chaque histoire pointe par `source` vers une de ces adresses. Les champs de `Stone.sourcedFields` doivent tous en
  avoir une. Ne rien écrire de mémoire : ajouter une pierre = lire ses pages, écrire ce qu'elles disent, les citer.
- Photos : `assets/images/stones/<id>.jpg` (960 px au plus), licence libre seulement (CC0, domaine public, CC BY,
  CC BY-SA), avec `author`, `license` et `url` dans `pictures`.
- `assets/data/sample_feelings.json` : la communauté d'exemple, entièrement inventée (au moins un ressenti par pierre), un
  objet `id de pierre → liste de ressentis` (`author`, `words`, `text`, `date`, `votes`). Un pseudo n'écrit qu'une fois
  par pierre : `pierre/pseudo` sert d'identifiant aux votes, ne plus le changer.
- `main.dart` : `setupLocator()` (get_it), puis l'appli.
- `core/models/` : objets simples (`Stone`, `History`, `Source`, `StonePicture`), couleurs (`StoneColor`), filtres et tranches de dureté (`StoneFilters`,
  `HardnessLevel`).
- `core/models/feeling.dart` et `feeling_word.dart` : un ressenti = un ou plusieurs mots de la liste commune
  `FeelingWord` (ne plus renommer un nom d'enum : les données le gardent), plus un texte libre facultatif. Un seul par
  personne et par pierre, pour que les tendances comptent des personnes. Il se supprime et se réécrit, sans « modifier ».
- `core/models/stone_trends.dart` : les tendances d'une pierre, en personnes par mot (« 12 personnes sur 20 : calme »).
  Écrire et voter « pareil pour moi » comptent pareil ; je compte une seule fois par pierre. Un mot choisi par une seule
  personne n'est pas une tendance (`shared`). Les écrans les demandent toujours à `FeelingRepository.getTrends()` (toutes
  les pierres d'un coup), jamais en les recomptant : une version en ligne doit y compter chaque personne une fois par
  pierre, ce que `StoneTrends.count` ne peut que supposer (il ne connaît que le nombre de votes).
- `core/stone_ranking.dart` : classe les pierres sur un mot (le plus de personnes, puis la plus grande part, puis le
  nom) ; l'accueil et la recherche par ressenti passent par là.
- `core/name_search.dart` : recherche par nom (sans accent, majuscule ni tiret) et ordre des suggestions.
- `core/repositories/` : seul endroit qui lit ou écrit des données. `StoneRepository` lit le catalogue (gardé en mémoire),
  `UserRepository` garde les favoris et le dernier pseudo sur l'appareil (`shared_preferences`, `localStorage` sur le web).
- `core/repositories/feeling_repository.dart` : le contrat des ressentis et des votes, seul connu des écrans.
  `SampleFeelingRepository` le remplit avec la communauté d'exemple, plus mes ressentis et mes votes gardés sur
  l'appareil. Une version en ligne se branche dans `setupLocator(feelingRepository: …)` ; `isSample` fait dire aux écrans
  que la communauté est inventée.
- `core/repositories/note_repository.dart` : mes notes (`Note` : texte, date, `stoneId` facultatif), sur l'appareil
  seulement, jamais publiées, même avec une version en ligne. Pas de copie en mémoire : chaque écriture relit d'abord ce
  qui est enregistré (un autre onglet a pu écrire) et passe après la précédente ; des notes illisibles ne sont jamais
  écrasées.
- `core/services/favorites_service.dart` : les favoris partagés par les écrans ; appeler `load()` avant de les lire.
- `core/services/link_opener.dart` : ouvre une source dans le navigateur (`url_launcher`), remplaçable dans les tests
  par `setupLocator(linkOpener: …)`.
- `core/viewmodels/` : un `ChangeNotifier` par écran ; `CommunityModel` (lecture des pierres et des tendances, panne,
  relecture) est commun à l'accueil et à la recherche par ressenti ; `StoneListModel` est commun à la liste et aux favoris (chargement,
  recherche, filtres, favoris). Les filtres proposés sont ceux qui existent parmi les pierres de l'écran.
- `views/widgets/stones/stone_search_bar.dart` (nom, suggestions) et `stone_filters_sheet.dart` (choix des filtres,
  rappel des filtres actifs) servent à la liste et aux favoris.
- `views/home/home_view.dart` : l'accueil, tourné vers la communauté : les 5 pierres au ressenti le plus partagé
  (`HomeModel`), relues au retour d'un autre écran ; « Ouvrir le grimoire » reste visible même si elles sont illisibles.
- `views/stone/feeling_search_view.dart` (route `/feelings`, depuis l'accueil) : chercher par effet ressenti. Un seul
  mot à la fois, les tendances ne comptant les personnes que mot par mot ; un mot choisi par une seule personne se
  trouve aussi, à la différence des tendances.
- `views/note/` : `NotesView` sert à l'onglet « Notes » du grimoire et à la route `/notes`, qui prend une `Stone` en
  argument pour ne montrer que les notes de cette pierre (ouverte par `StoneNotesButton`, sur la fiche). `NoteFormView`
  demande avant de perdre un texte non enregistré ; `StonePickerView` choisit la pierre à lier.
- `confirmLoss` (`views/widgets/common/confirm_dialog.dart`) : la question à poser avant toute perte de texte.
- Partout où la communauté dit ce qu'elle ressent : `CommunityNotice` (exemple inventé, pas des conseils de santé).
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés (`trend_bar.dart` : une tendance).
  La fiche a cinq onglets : Ressentis (le premier : le cœur de l'appli), Résumé (renvois « [1] » après chaque donnée),
  Histoires, Photos (crédit), Sources.
- `routes/app_router.dart` : routes nommées ; `/stone` prend une `Stone` en argument, et retombe sur la
  liste si la page est rechargée dans le navigateur.

## À savoir

- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
- Ni compte, ni serveur pour l'instant : les ressentis écrits restent sur l'appareil. L'ancienne version Firebase
  est dans l'historique git (`bc5c1d5`).
- `test/core/catalog_test.dart` contrôle le vrai catalogue (au moins 50 pierres, champs remplis, sources, photos libres
  et présentes) ; `test/views/catalog_views_test.dart` ouvre chaque fiche sur un petit écran.
- Tests : les écrans se testent sur `test/support/sample_catalog.dart` (5 fiches d'exemple), pas sur le vrai catalogue ;
  `test/support/fake_data.dart` donne un stockage en mémoire (`useMemoryStore()`, avant `setupLocator()`), un catalogue
  au choix (`FakeBundle`), un stockage en panne (`FlakyUsers`) et des ressentis ou des notes en panne (`FlakyFeelings`,
  `FlakyNotes`) ;
  finir par `locator.reset()`.
- Pas de `Future` créé d'avance dans un dépôt (`Future.value()` en champ) : attendu depuis `testWidgets`, il bloque.
- `StoneImage` accepte une adresse web ou un chemin `assets/…`.
- Wikipédia limite vite les lectures automatiques (erreur 429) : espacer les requêtes de quelques secondes.
