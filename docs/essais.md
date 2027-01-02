# Les essais dans un vrai navigateur

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## La version en ligne, sans projet Firebase

- Essayer la version en ligne sans projet Firebase : `sh tool/publier.sh --essai`, puis `npm run site` dans `firebase/`
  (http://127.0.0.1:5005, plus les ports 8085 et 9099). Ou `npm run emulators`, et compiler avec
  `--dart-define-from-file=firebase/config.essai.json`. L'appli charge le SDK Firebase depuis `www.gstatic.com`.

## De bout en bout, à plusieurs

- Essai de bout en bout, à quatre personnes dans Chromium : `npm run essai` dans `firebase/` (4 à 6 min), sur le site compilé dans
  `firebase/public` avec `config.essai.json` (`npx playwright install --only-shell chromium` la première fois). `essai.ressentis.js` et
  `essai.corrections.js` : écrire, voter, signaler, corriger, effacer, souvent en même temps, et le plafond de lectures de
  chaque écran ; `essai.demandes.js`, les pierres demandées ; `essai.chakras.js` ; `essai.parcours.js`, une visite complète, seul ; `essai.photos.js`, avec le vrai Wikimedia Commons, donc du réseau, et des photos qui
  doivent y rester (il échoue si l'une est renommée ou supprimée) ; `essai.quota.js`, l'offre gratuite épuisée, que le relais simule
  (`exhaust`), aussi seul par `npm run essai-quota` (1 min 30) ; un seul : `npx firebase emulators:exec` comme dans
  `package.json`, avec son nom ; `navigateur.js` : les personnes, et le relais qui compte les lectures. À relancer dès qu'un dépôt en ligne ou les
  règles changent : la base en mémoire des tests n'a ni règles, ni vraies transactions. Le compte ne voit pas les lectures
  que font les règles elles-mêmes, que Firebase facture aussi.
  - Le relais compte les messages de Firestore par numéro : un flux de réponses qui tarde de 0,2 s (machine chargée), le SDK
    l'abandonne et le rouvre, et les mêmes messages reviennent, que Firebase ne facture pas. Comptés deux fois jusqu'au
    01/01/2027 (« 2 lectures au lieu d'une »). Tests du compte : `firebase/navigateur.test.js` (`node --test navigateur.test.js`, sans émulateur).

## Firefox et WebKit (Safari)

- Firefox et WebKit, le moteur de Safari : `npm run essai-navigateurs` dans `firebase/` (environ 25 min, même site compilé que
  l'essai de bout en bout ; `essai-firefox` et `essai-webkit` : l'un ou l'autre, à lancer ensemble dans deux conteneurs pour attendre moins) : `essai.parcours.js` (de l'accueil à une note enregistrée, sauvegarde comprise, puis les derniers
  ressentis, une pierre demandée, deux pierres comparées, une tendance touchée, les pierres du même pays, le tri, les nouvelles pierres et « Tout effacer »),
  `essai.chakras.js`, `essai.telephone.js`, `essai.couche.js`, puis `essai.hors-ligne.js`, dans l'un puis l'autre. Les installer : `npx playwright install --with-deps firefox webkit`, ou sans
  droits d'administrateur, comme dans l'atelier, `sh installer-navigateurs.sh` (2 min, gardés dans `$HOME`). `tool/publier.sh` ne le lance pas :
  à faire après une montée de version de Flutter ou de Firebase, ou un changement de `web/`.
  - N'importe quel autre essai : `NAVIGATEUR=firefox` ou `webkit` devant. `CAPTURES=/tmp/captures` : les images du parcours, hors du dépôt.
  - Quelques étapes seulement : `--test-name-pattern` ; de « descendre jusqu'aux derniers ressentis » à la fin, elles se passent des premières.
  - Le texte d'un champ (`inputValue`) : Flutter ne le donne à la page que si le champ est choisi, et un instant après : `holds`. `scrollTo` défile à la molette.
  - Un écran tactile, ou une personne de plus : `visit(…, { hasTouch: true })`, puis `tap`. Une puce (tri, filtre, chakra) : `choice`.
  - Les nouvelles pierres : l'essai se date du lendemain de la dernière entrée au catalogue, sinon il échouerait 60 jours après.
  - Un champ qui se choisit tout seul : `focused` avant de taper, WebKit étant un peu en retard. `type` pour les autres.
  - `typeSurely` relit ce qu'il a tapé et recommence : une fois sur une centaine de saisies, WebKit, machine chargée, a perdu des lettres (« b » pour « bob »). Jamais
    reproduit, ni à vitesse humaine ; il écrit « ⚠ lettres perdues » dans la sortie de l'essai : si cela revient, chercher dans l'appli.
  - Rejoués le 01/01/2027 avec 190 pierres, les miniatures gardées d'avance et la vignette nette au retour du réseau : tous passés (mêmes versions).
    Firefox a mis 25 min à lui seul, sur une machine occupée, et un conteneur de l'atelier est arrêté à 30 : lancer `essai-firefox` et `essai-webkit` à part.
  - Rejoués le 02/01/2027 avec 250 pierres. Firefox s'est figé une fois plus de 20 s sur une case à cocher (« Racine »), machine très chargée, sans erreur dans
    la page ; pas revu en rejouant. Si cela revient, chercher dans l'appli.
  - « Téléphone couché, proposer une correction » : le champ « Source » n'a pas pris l'appui une fois sur trois dans Chromium, le 02/01/2027. Le geste seul, répété
    14 fois, réseau lent compris, n'a jamais raté. Cause inconnue.
  - Regarder aussi les images (`CAPTURES`) : un écran trop large y sautait aux yeux alors que tous les essais passaient.
  - Un conteneur limité à 1,75 Go ne suffit ni à l'essai réseau coupé dans Firefox, ni aux quatre personnes de `essai.chakras.js` dans WebKit : le navigateur
    est tué (« Target crashed », « browser has been closed »), sans que l'appli y soit pour rien. `essai.couche.js` y tient, dans les trois.
  - Ce que coûte chaque visite y est différent de Chromium : `npm run essai-poids-navigateurs` (voir `publier.md`).
  - Tous passés le 30/12/2026 (Firefox 162, WebKit 27.2), avec `essai.demandes.js`, `essai.ressentis.js` et `essai.chakras.js`. Pas vus : un vrai iPhone (son clavier, son menu de
    partage) et Firefox avec une carte graphique (ici, il dessine sans).

## Petit téléphone, téléphone couché

- Un petit téléphone, au doigt, clavier ouvert, debout et couché, sur un réseau lent : `npm run essai-telephone` dans `firebase/` (4 à 6 min, 10 dans Firefox ; Chromium, même site
  compilé que l'essai de bout en bout). `NAVIGATEUR=webkit` devant : un iPhone ; `firefox` : un Android ; les deux sans le réseau lent. `CAPTURES=dossier` : des images, le clavier en
  rouge. À relancer après un changement d'un formulaire, de `SlidingPanel`, de `FormPage`, de `SideBySide` ou de l'onglet Ressentis.
  - Aucun navigateur d'ici n'a de clavier à l'écran : l'essai réduit `visualViewport.height`, la seule chose que Flutter regarde.
  - `touch` appuie là où l'élément se voit et refuse ce que le clavier cache ; le `tap` de Playwright, lui, ferait défiler sans le dire.
  - Taper seulement une fois le clavier ouvert (`ready`) : dans WebKit en iPhone, les lettres des tout premiers instants se perdent.
  - Un iPhone imité doit aussi changer `navigator.platform` : sans cela, Flutter se croit sur un ordinateur (« Partager » copie).
- La liste et les favoris sur un téléphone couché, puis redressé : `npm run essai-couche` dans `firebase/` (1 min, même site compilé que
  l'essai de bout en bout), `NAVIGATEUR=firefox` ou `webkit` devant. Cartes entières, même pierre en haut. `CAPTURES=dossier` : des images.
  À relancer après un changement de `StonesSliver` ou de `KeepPlace`.

## Temps d'ouverture

- Une première visite sur un téléphone modeste, processeur ralenti 4 fois et 4G lente : `npm run essai-ouverture` dans `firebase/` (2 min,
  Chromium, même site compilé que l'essai de bout en bout, servi compressé par `hebergeur.js`, commun avec l'essai du poids). Échoue si le temps
  du milieu dépasse de beaucoup celui mesuré (`most`). Résultats et pistes : `publier.md`.
  - `DETAIL=1` : chaque fichier, quand il est demandé et reçu. `PASSAGES=5` : plus de visites. `DOSSIER=../build/avant` : une autre version
    compilée, à comparer. `PROFIL=../build/a.cpuprofile` : où part le calcul, sur une version compilée avec `--profile`.
  - Machine occupée : les temps montent et se dispersent (25 s au lieu de 21 vu une fois). Comparer deux versions l'une juste après l'autre.
  - Le service worker y est bloqué : ce qu'il demande échappe au réseau lent de Chromium.
  - Pas de carte graphique ici : Flutter dessine par le processeur, ce qu'un vrai téléphone ne fait pas. Après l'accueil, compter moins.

## D'une version publiée à la suivante

- `npm run essai-version` dans `firebase/` (2 min, Chromium, même site compilé que l'essai de bout en bout, sans émulateur) et
  `essai-version-navigateurs` (5 min ; Firefox et WebKit). À relancer quand `service_worker.js` ou `index.html` change. Ce qu'il vérifie : `hors-ligne.md`.
  - La version suivante est inventée par `nouvelle-version.js` à partir du site compilé : code, catalogue, licences, images de 12 pierres et
    moteur de dessin changés, et les noms qui vont avec. `AVANT=dossier` : une vraie version d'avant, que `public/` remplace.
    Compilée avant le commit 54b2172, sa page demande son code par `flutter_bootstrap.js` : quand le réseau tarde, c'est la nouvelle qui s'ouvre, et l'étape échoue à tort.
  - Dans Chromium, le code suivi est celui en WebAssembly, ailleurs celui en JavaScript (`codeOf`).
  - L'hébergeur de l'essai (`hebergeur.js`) publie comme Firebase : les fichiers de la version d'avant répondent aussitôt 404. Il peut publier au milieu
    d'une ouverture, ou faire attendre une réponse. Le relais de `reseau.js` coupe tout, service worker compris.
  - L'essai n'a pas de communauté (aucun émulateur) : l'accueil dit les tendances indisponibles, c'est normal.
  - Mesuré le 01/01/2027, dans les trois navigateurs : passer à la version suivante coûte 1,0 Mo à l'hébergeur, dont 0,89 de code, plus la
    part de miniatures du jour. Presque autant qu'une première visite : chaque publication se paie une fois par personne qui revient.

## Installation

- Proposer l'installation : `npm run essai-installer` dans `firebase/` (1 min, Chromium, même site compilé, n'importe quelle
  configuration). Il prête à la page l'événement du navigateur, que Playwright, en navigation privée, ne reçoit pas.
