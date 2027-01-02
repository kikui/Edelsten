# Compiler, publier, peser

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Compiler et publier

- `flutter build web --no-web-resources-cdn` : environ 2 min, sortie dans `build/web`. L'option livre CanvasKit avec
  l'appli au lieu de le charger depuis un CDN. Sans `--web-content-hash`, l'appli ne s'ouvre pas sans réseau. Ne pas lancer deux `flutter build` à la fois dans le même dossier.
- Publier la version web : `sh tool/publier.sh` (environ 5 min) teste l'appli et les règles, compile dans `firebase/public`,
  vérifie ce site sur l'émulateur, l'ouvre réseau coupé dans Chromium, publie les règles et les index, puis le site, et le revérifie en ligne. Toute erreur avant la
  publication l'arrête. `--essai` fait tout sauf publier, avec le projet inventé de `firebase/config.essai.json`. Demande Java,
  `firebase/config.json` et `npx firebase login --no-localhost`.
- `--wasm` : le code est publié deux fois, en WebAssembly (`main.dart.….wasm`, et le `.mjs` qui le lance, avec le moteur `skwasm`) et en
  JavaScript (`main.dart.….js`, avec CanvasKit). Flutter choisit à l'ouverture : WebAssembly dans Chromium (Chrome, Edge, Android), JavaScript dans Firefox
  et Safari (`defaultWasmSupport` dans son `flutter.js`, donc à revoir à une montée de version). Chaque personne n'en télécharge et n'en garde
  qu'un. `verifier-site.js` contrôle le type `application/wasm`, sans lequel l'appli ne s'ouvrirait pas.
- `firebase/firebase.json`, partie `hosting` : `assets/`, dont les noms changent avec le contenu, gardé un an par le navigateur
  sans être redemandé ; tout le reste redemandé à chaque visite (`no-cache` : une réponse vide si rien n'a changé). Le site doit être sous `firebase/` :
  l'outil refuse un dossier voisin. L'émulateur ne compresse rien et ignore `ignore`. Contrôlé par `verifier-site.js` sur le
  site compilé ; `publier.test.js` (dans `npm test`) contrôle l'ordre des étapes de `tool/publier.sh`, `tester.test.js` les deux moitiés
  de `tool/tester.sh`, leur relance et la fermeture des compilateurs, et `tests-touches.test.js` le choix des tests à lancer.

## Poids en ligne et offre gratuite

- Poids en ligne : compilé sans l'option. Le moteur de dessin (CanvasKit) et la police viennent alors de Google,
  hors du quota de l'hébergeur. Mesuré par `npm run essai-poids` dans `firebase/` (1 min 30, Chromium, site compilé comme pour l'essai de bout en
  bout, compressé en brotli) le 02/01/2027, 250 pierres : 1,20 Mo (1,21 sur un ordinateur) chez l'hébergeur à la première ouverture dans Chromium, en WebAssembly (1,07 dans Firefox et
  WebKit, en JavaScript, mesurés à 210 pierres) : 1,01 de code (0,9 en JavaScript), 0,02 de photos,
  0,17 de textes (1,21 Mo avant les miniatures, 3,3 avant les vignettes et avec l'option), puis 0,18 Mo pour ouvrir la liste sur un téléphone, 0,53 sur un ordinateur, et
  environ 30 ko par pierre défilée, une seule fois. À partir de la deuxième visite, 75 miniatures jamais vues par jour de visite
  (0,34 à 0,36 Mo), rien de plus le même jour, et plus rien une fois toutes gardées (4 jours de retour, 1,11 Mo en tout sur un téléphone, 1,05 sur un ordinateur ; jusqu'au 01/01/2027
  c'étaient les vignettes, 15 par jour : une dizaine de jours et 5,3 Mo). L'offre gratuite de
  Firebase, 10 Go par mois, fait donc environ 8 400 premières visites par mois, 5 200 personnes qui ouvrent la liste et reviennent un autre jour
  (1 700 quand toutes les vignettes partaient d'un coup), ou 4 300 qui reviennent dix jours sans défiler plus loin (1 700 avec les vignettes) ; au-delà, Firebase coupe le site jusqu'au mois suivant.
  - L'essai échoue au-delà de 1,25 Mo, au-delà de 0,45 Mo pour un jour de retour, au-delà de 4 jours de retour ou de 1,2 Mo pour que chaque pierre ait une image sans réseau, si un même contenu part deux fois (sous deux adresses comprises), si un fichier que la version en ligne ne lit pas est envoyé, si l'accueil prend plus grand qu'une miniature, si une vignette ou une photo part d'avance, ou si une miniature part alors que sa vignette est gardée. À relancer quand le catalogue ou les paquets grossissent.
    À 250 pierres, un téléphone en est à 4 jours sur 4 (le dernier presque vide : 16 miniatures sur 75) et à 1,11 Mo sur 1,2 : à 4,6 ko la miniature, il
    reste la place d'environ 18 pierres. La première ouverture, à 1,21 Mo sur 1,25, grossit d'environ 0,5 ko par pierre (`stones.json`) : elle laisse plus de marge. Au-delà, c'est le poids total qui bloque, pas `MINIATURES_A_DAY`. Les alléger
    encore se verrait (`catalogue.md`) : en garder moins d'avance, ou relever le plafond en connaissance de cause.
  - Firefox et WebKit (`npm run essai-poids-navigateurs`) : mêmes plafonds depuis le 01/01/2027. Avant, leur première visite coûtait 2,1 Mo : le
    service worker redemandait les fichiers avec `credentials: 'omit'`, et ces deux moteurs ne reprennent alors pas dans leur cache ce que la page
    vient de charger. Chromium, si, donc l'essai ne voyait rien. Ne pas remettre cette option (`hors-ligne.test.js` le refuse).
    L'essai ouvre une fenêtre ordinaire (`launch(…, profile)`) : en navigation privée, WebKit n'a pas de cache sur le disque et télécharge tout
    deux fois à la première visite, puis 83 ko à chaque retour, sans que l'appli y puisse grand-chose.
  - Le code (3,5 Mo, 0,89 compressé) : 8 % sont à nous, le reste est surtout Flutter, son moteur et Material. Essayé et écarté le 31/12/2026, ne pas
    recommencer sans du neuf : charger à l'ouverture (`deferred`) « À propos », sauvegarde, demandes, « Mes ressentis », comparaison et formulaires de
    correction et de photo, 28 ko de moins en tout, alors que Flutter refuse `deferred` avec `--web-content-hash`, dont dépend l'ouverture sans
    réseau ; tous les écrans sauf l'accueil, 140 ko, mais le service worker doit les garder dès la première visite ; re-minifier (terser,
    esbuild), 2 % ; écrire les couleurs au lieu de `ColorScheme.fromSeed`, rien (`ThemeData` garde le calcul) ; se passer de `showLicensePage`,
    12 ko au plus. `flutter build web --dump-info` dit ce que pèse chaque bibliothèque.
  - `core/online_build.dart` : `isOnlineBuild`, connu à la compilation, retire de la version en ligne les dépôts d'exemple (4 ko).

## Temps d'ouverture

- `npm run essai-ouverture` (détail dans `essais.md`), première visite, processeur ralenti 4 fois et 4G lente, 190 pierres, le 01/01/2027 :

  | Depuis l'adresse ouverte | Avant | Maintenant |
  |---|---|---|
  | logo | 0,7 s | 0,8 s |
  | accueil lisible | 20,6 s | 20,1 s |
  | tendances à l'écran | 30,5 s | 22,7 s |
  | liste, ouverte aussitôt les tendances là | 33,0 s | 25,8 s |

  De l'accueil à la liste seule : 3,1 s au lieu de 2,5, le SDK se chargeant pendant ce temps au lieu d'avant.

- Où part le temps, en gros : 14 s à télécharger 2,5 Mo (1,57 de moteur de dessin chez Google, 0,89 de code), 1,5 s à lancer le moteur, 3 s pour
  calculer et dessiner la première image, sans rien de l'appli qui domine.
- Gardé :
  - les tendances lues sans le SDK Firebase (`firebase.md`), environ 8 s : il pèse 0,27 Mo, ne partait qu'après l'accueil, puis faisait trois demandes de suite ;
  - ce qui lance Flutter écrit dans `index.html`, 0,5 à 1 s selon les mesures : un aller-retour de moins avant de demander le moteur et le code.
  - `--wasm`, depuis le 01/01/2027, dans Chromium seulement : moteur de 1,23 Mo au lieu de 1,57, code de 1,0 Mo au lieu de 0,89, calcul plus rapide.
    Mesuré l'un après l'autre, deux séries de trois visites, 210 pierres :

    | Depuis l'adresse ouverte | JavaScript | WebAssembly |
    |---|---|---|
    | accueil lisible | 19,9 et 19,7 s | 18,2 et 18,0 s |
    | tendances à l'écran | 22,1 et 22,4 s | 20,0 et 19,9 s |
    | de l'accueil à la liste | 2,5 et 2,5 s | 1,6 et 1,6 s |

- Pas essayé : le WebAssembly dans Firefox et Safari (`wasmAllowList`), que Flutter y laisse éteint ; leur moteur, `skwasm_heavy`, pèse plus lourd
  (5,2 Mo non compressé). Le dessin dans un fil à part demande d'isoler la page (en-têtes COOP et COEP), ce qui peut bloquer les photos de Commons.
- Sans effet à attendre : demander plus tôt la police, les icônes ou `stones.json` ; ils arrivent avant que le moteur soit prêt, et prendraient
  sa place sur le réseau.

## Planche des écrans et icônes

- Planche des principaux écrans, `docs/apercu.jpg` (en tête du README) : `sh tool/ecrans.sh` compile sans Firebase, donc avec la
  communauté d'exemple, puis `firebase/ecrans.js` photographie huit écrans de 390 × 844 dans Chromium et les réunit. Sans émulateur ;
  même port que lui (5005). `--sans-compiler` garde `build/web` ; `CAPTURES=dossier` garde chaque écran. Favoris, notes et date y sont
  fixés. À refaire quand l'allure d'un de ces écrans change.
- Icônes (web, Android dont l'adaptative, iOS) : toutes faites par `node tool/icones.mjs` d'après `assets/images/logo.png`,
  sur fond blanc (le bleu marine du logo disparaîtrait sur celui de l'appli). Ne pas les retoucher à la main :
  changer le script ou le logo, le relancer, puis `test/icons_test.dart` (tailles, transparence, zones sûres).

## Android et iOS

- Android et iOS : dossiers régénérés avec `flutter create` (Flutter 3.50), jamais compilés depuis (ni SDK Android ni
  Xcode sous la main). La version vérifiée est le web.
