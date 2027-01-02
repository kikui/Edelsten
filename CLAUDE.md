# Edelsten

> **Ce fichier fait environ 15 000 caractères au plus** (`wc -m CLAUDE.md`), car il est lu au début de chaque session. Il garde l'essentiel :
> lancer, tester, pièges, carte du code. Tout détail nouveau (mesure, essai écarté, fonctionnement d'un écran) s'écrit dans le fichier
> de `docs/` qui en parle, selon le sommaire. Ici, une ligne au plus, seulement si toute session doit la connaître.

Le « grimoire » des pierres précieuses (Flutter). Projet d'école de 2019-2020, remis à niveau fin 2026 (Flutter 3.50,
null safety). Le code vit sur `develop`. Dépôt public : aucun secret, aucune donnée personnelle, données d'exemple inventées.

## Quel fichier lire pour quel travail

Lire le fichier de sa ligne **avant** de changer le code : il dit ce qui casse, ce qui a été mesuré et ce qui a déjà été essayé pour rien.

| Travail | Fichier |
|---|---|
| Lancer la suite, écrire un test, tester les règles Firestore | [docs/tests.md](docs/tests.md) |
| Essayer dans Chromium, Firefox, WebKit, sur un téléphone imité | [docs/essais.md](docs/essais.md) |
| Compiler, publier, alléger l'appli, hébergement, icônes, planche des écrans | [docs/publier.md](docs/publier.md) |
| Ajouter ou corriger une pierre, une photo, une phrase du jour, la communauté d'exemple | [docs/catalogue.md](docs/catalogue.md) |
| Ressentis, chakras, votes, tendances, modération, corrections, photos proposées, demandes, « Mes ressentis » | [docs/communaute.md](docs/communaute.md) |
| Dépôts Firestore, règles, nombre de lectures, offre gratuite épuisée | [docs/firebase.md](docs/firebase.md) |
| Ouverture sans réseau, service worker, miniatures gardées d'avance | [docs/hors-ligne.md](docs/hors-ligne.md) |
| `web/index.html`, aperçu d'un lien, « Partager », installer sur l'écran d'accueil | [docs/partage.md](docs/partage.md) |
| Accueil, liste, filtres, tri, favoris, comparaison, adresses, notes, sauvegarde, « À propos » | [docs/ecrans.md](docs/ecrans.md) |
| Ordinateur, téléphone couché, formulaires, contraste, lecteur d'écran, clavier | [docs/mise-en-page.md](docs/mise-en-page.md) |

Un écran nouveau : `ecrans.md` et `mise-en-page.md`. Une donnée publiée de plus : `communaute.md` et `firebase.md`.
Ce que l'appli fait pour ses utilisateurs, et la mise en ligne pas à pas : `README.md`.

## Lancer, tester

Commandes de `firebase/` : `npm ci` d'abord.

| Commande | Durée | Quand |
|---|---|---|
| `flutter pub get`, `flutter analyze` | | zéro remarque |
| `dart format lib test` | | avant de commiter |
| `flutter test --timeout 30s test/core/search_test.dart` | | pendant le travail, le fichier touché |
| `sh tool/tester.sh` | 10 s à 11 min | les tests que les changements touchent, une fois le travail fini (`--tout` : toute la suite) |
| `flutter build web --no-web-resources-cdn` | 2 min | version web dans `build/web` |
| `cd firebase && npm test` | 1 min | règles Firestore (Java 25 ou plus : `sh installer-java.sh`, puis `PATH="$HOME/jre/bin:$PATH"` devant) |
| `sh tool/publier.sh --essai` | 5 min | tout sauf publier ; compile `firebase/public`, dont les essais suivants ont besoin |
| `npm run essai` | 4 à 6 min | un dépôt en ligne ou les règles changent |
| `npm run essai-telephone` | 4 à 6 min | un formulaire, `SlidingPanel`, `FormPage`, `SideBySide` ou l'onglet Ressentis change |
| `npm run essai-couche` | 1 min | `StonesSliver` ou `KeepPlace` change |
| `npm run essai-hors-ligne` | 30 s | `web/` change, ou Flutter ou Firebase monte de version |
| `npm run essai-navigateurs` | 25 min | mêmes cas : Firefox et WebKit (`essai-firefox`, `essai-webkit` : un seul) |
| `npm run essai-version` | 2 min | `service_worker.js` ou `index.html` change : passer d'une version publiée à la suivante (`essai-version-navigateurs` : Firefox et WebKit) |
| `npm run essai-installer` | 1 min | la proposition d'installer change |
| `npm run essai-poids` | 2 min | le catalogue ou les paquets grossissent |
| `npm run essai-poids-navigateurs` | 5 min | `service_worker.js` change : Firefox et WebKit téléchargent autrement |
| `npm run essai-ouverture` | 2 min | ce qui se passe avant l'accueil change (`main.dart`, `index.html`, lectures de l'accueil) |
| `node --test <fichier>.test.js` | | `navigateur`, `hors-ligne`, `relire`, `noms` : sans émulateur |
| `sh tool/publier.sh` | 5 min | publie pour de vrai (demande `firebase/config.json` et une connexion) |

- `tool/tester.sh` saute les fichiers de test qui ont déjà réussi avec exactement le code et les données dont ils se servent : « rien à relancer »
  est une réussite. C'est son code de fin qui compte ; une moitié arrêtée par manque de mémoire est relancée seule. Toujours lancer aussi
  `flutter analyze`, qui voit le code qui ne compile plus. Un doute : `--tout`, ou `flutter test --timeout 30s`, la commande stable.
- Jamais deux `flutter build`, ni deux `--experimental-faster-testing`, à la fois dans le même dossier.
- Un `testWidgets` qui attend sans fin bloque jusqu'à 10 minutes, malgré `--timeout`.
- `npx playwright install --only-shell chromium` avant le premier essai ; Firefox et WebKit : `sh installer-navigateurs.sh`. `NAVIGATEUR=firefox` ou
  `webkit` devant un essai change de navigateur, `CAPTURES=/tmp/captures` garde des images.
- Sans `--web-content-hash` (mis par `tool/publier.sh`), l'appli ne s'ouvre pas sans réseau.
- Android et iOS n'ont jamais été compilés depuis la remise à niveau : la version vérifiée est le web.

## Carte du code

`lib/` :

- `main.dart` : `setupLocator()` (get_it, `locator.dart`), puis l'appli. `firebase_setup.dart` choisit la communauté en ligne si les valeurs
  `FIREBASE_…` sont données à la compilation (`--dart-define-from-file=firebase/config.json`, jamais dans git), sinon la communauté d'exemple.
- `core/models/` : objets simples (`Stone`, `Feeling`, `FeelingWord`, `Chakra`, `StoneTrends`, `Correction`, `StoneRequest`, `Note`, `Backup`, `StoneFilters`).
- `core/repositories/` : seul endroit qui lit ou écrit des données. Un contrat (`FeelingRepository`, `CorrectionRepository`,
  `RequestRepository`), une version `Sample…` et une version `Firebase…`. Sur l'appareil seulement : `NoteRepository`, `UserRepository`
  (favoris, pseudo), `DraftRepository`. Livrés avec l'appli : `StoneRepository`, `QuoteRepository`.
- `core/services/` : connexion à Firebase (`online_connection`), réseau, offre épuisée (`daily_quota`), favoris, liens, partage, fichiers de sauvegarde,
  installation, Commons. Remplaçables dans les tests par `setupLocator(linkOpener: …)`, `backupFiles:`, `commonsLookup:`, `appInstall:`, `stoneSharing:`.
- `core/*.dart` : calculs sans écran (recherche, tri, classement, pierres proches, comparaison, nouvelles pierres, filtre de texte,
  sites et licences acceptés).
- `core/viewmodels/` : un `ChangeNotifier` par écran ; communs : `CommunityModel`, `StoneListModel`, `FeelingListModel`, `CorrectionListModel`.
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés (`common/`, `stones/`, `notes/`).
- `routes/app_router.dart` : routes nommées ; une fiche est à `/stones/<id>`, après `#` sur le web.

Autour :

- `assets/data/` : `stones.json` (le catalogue, 250 pierres), `quotes.json`, `sample_*.json` (communauté inventée). `assets/images/` : `stones/`
  (960 px), `thumbnails/` (640 px) et `miniatures/` (192 px), les deux dernières faites par `sh tool/vignettes.sh`.
- `firebase/` : `firestore.rules`, index, hébergement (`firebase.json`), tests des règles (`*.test.js`), essais en navigateur (`essai.*.js`),
  exemples lus par les deux suites (`*.examples.json`). `navigateur.js` : les personnes, et le relais qui compte les lectures.
- `web/` : `index.html` (écran d'ouverture, aperçu d'un lien), `service_worker.js` et `flutter_bootstrap.js`, écrits à la main.
- `tool/` : suite de tests, publication, vignettes, pages des pierres, icônes, planches d'images, relecture des sources et des crédits.
- `test/` : `core/`, `views/`, `support/` (catalogue d'exemple, faux dépôts, faux Firestore, contrôles de lisibilité et de clavier).

## Pièges

### À ne jamais changer, des données ou des liens en dépendent

- L'`id` d'une pierre, le dossier `pierre/`, les mots des filtres dans l'adresse (`pays`, `couleur`, `famille`).
- Un nom d'enum de `FeelingWord`, `Chakra`, `StoneField` ou `StoneColor` ; un champ de la sauvegarde (sinon, nouvelle `Backup.version`) ;
  un pseudo de la communauté d'exemple ; la date `added` d'une pierre.

### Catalogue

- Ne rien écrire de mémoire : lire la page, écrire ce qu'elle dit avec ses propres mots, la citer (`oldid`), puis relire la fiche contre elle.
- Photos et citations sous licence libre ou du domaine public seulement. Chakras et effets : avec les ressentis, jamais parmi les faits.
- Un autre nom (`otherNames`) : écrit dans une page de la fiche, ce que `tool/noms.mjs` vérifie.
- Aucun caractère hors latin dans les textes (`SiO2`, pas d'indice ni de grec) : une police de plus serait téléchargée.
- Une pierre ajoutée demande aussi : sa date `added`, une photo et `sh tool/vignettes.sh`, un ressenti d'exemple, son `id` dans
  `firestore.rules`, et de la retirer de `sample_requests.json` si elle y est.
- Wikipédia et Commons refusent vite les lectures automatiques (429) : espacer de quelques secondes.

### Communauté et Firestore

- Offre gratuite Spark : ni Cloud Functions, ni Storage. Chaque lecture compte ; les plafonds par écran sont dans `firebase.md` et
  `communaute.md`, et `npm run essai` les contrôle.
- Les règles sont seules garantes : changer ce qu'un dépôt écrit = changer `firestore.rules` et `firestore.test.js`. Un mot, un chakra,
  une pierre, un site de source, une licence ou un motif du filtre s'y recopie aussi (un test échoue sinon) ; les republier ensuite.
- Une requête nouvelle : son index dans `firestore.indexes.json`, que l'émulateur ne réclame pas ; toute liste filtre sur `hidden`.
- Toute demande en ligne passe par `OnlineConnection.ask`. Lever ses propres exceptions après une transaction, jamais dedans. Écrire sur le texte
  d'un autre : par `retryRefused`. Toute écriture sur un ressenti passe par `_updateLatest`.
- Les tendances viennent de `FeelingRepository.getTrends()`, jamais recomptées : une personne compte une fois par pierre et par mot.
- Chercher par nom : `Stone.searchNames` (avec les noms approuvés par la communauté, lus à la première recherche), jamais `otherNames` seul.
- Un dépôt en ligne se teste avec `MemoryFirestore`, qui ne connaît pas les règles.
- Un changement de ce qui est publié, gardé, effacé ou modéré, ou un nouveau site contacté : relire « À propos » (`about_view.dart`).

### Écrans

- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
- Listes de pierres en `ListView.builder` ou `GridView.builder`, jamais en `Column` : une photo, et la lecture en ligne de
  certaines sections de l'accueil, ne partent que construites. En petit : `Stone.miniature` ou `Stone.thumbnail`, pas la photo entière.
- Un écran nouveau s'ajoute à `_screens` et `_wideScreens` de `test/support/readability_screens.dart` (contraste, 44 px, texte doublé, Tab).
- Ranger selon la taille : `isWideScreen` et `isLowScreen` seulement. Marges d'une page : `readablePadding`. Formulaire : `FormPage`.
- Texte `Palette.night` sur le rose, `Palette.soft` pour le secondaire ; `Heading` pour un titre, `Loading` pour une attente,
  `label: FittingLabel(…)` pour un champ.
- Un formulaire : `UnsavedGuard` autour, croix qui appelle `Navigator.maybePop`, `unfocus()` avant d'envoyer, et un champ nouveau dans
  `draft` et `fill` s'il y a un `DraftKeeper`.
- Ouvrir un écran à champ depuis un champ : fermer d'abord le clavier, sinon la page reste vide dans un navigateur, sans erreur.
- Se relire au retour d'un écran : `BaseView(onReturn: …)`, pas l'attente de `pushNamed`. D'une fiche à une autre : `routes/open_stone.dart`.
- Partager, choisir un fichier, installer : rien d'attendu (`await`) entre l'appui et l'appel, le navigateur refuserait.
- Flutter se comporte autrement dans un navigateur (raccourcis, champ choisi, clavier) et ses tests ne le voient pas : essayer là aussi.

### Version web

- Charger quelque chose d'un nouveau site : l'ajouter au service worker et à `outside` (`essai.hors-ligne.js`).
- Publier retire aussitôt les fichiers de la version d'avant : ce qu'une page ouverte demande encore peut répondre 404 (`hors-ligne.md`).
- Un fichier de `web/` dont le nom ne change pas avec son contenu : dans `FIXED` (`service_worker.js`).
- Un en-tête `Content-Security-Policy` chez l'hébergeur casserait l'écran d'ouverture, les photos proposées et la sauvegarde sans les
  autorisations notées dans `partage.md`, `communaute.md` et `ecrans.md`.
- `--wasm` publie le code deux fois : WebAssembly dans Chromium, JavaScript dans Firefox et Safari. Un changement de code se voit donc dans deux
  compilations : essayer dans Chromium et dans un autre navigateur (`publier.md`).
- Déjà essayé pour alléger, sans gain suffisant : `deferred`, re-minifier (détail dans `publier.md`).

### Tests

- Écrans sur `test/support/sample_catalog.dart`, pas sur le vrai catalogue ; `useMemoryStore()` avant `setupLocator()` ; finir par `locator.reset()`.
- Pas de `Future` créé d'avance dans un champ d'un dépôt : attendu depuis `testWidgets`, il bloque.

## État

- Aucun projet Firebase branché : la version livrée garde les ressentis sur l'appareil, avec une communauté d'exemple inventée.
- Limite connue : trois comptes anonymes d'une même personne suffisent à masquer un ressenti ou à approuver une correction. En cas d'abus, exiger une connexion Google.
