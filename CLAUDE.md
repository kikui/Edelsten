# Edelsten

Le « grimoire » des pierres précieuses (Flutter). Projet d'école de 2019-2020, remis à niveau fin 2026 (Flutter 3.50,
null safety). Le code vit sur `develop`. Dépôt public : aucun secret, aucune donnée personnelle, données d'exemple inventées.

## Lancer, tester

- `flutter pub get`, `flutter analyze` (zéro remarque).
- Toute la suite : `sh tool/tester.sh` (environ 8 min pour 972 tests). Il compile tous les fichiers en une fois, chacun gardant sa propre
  mémoire (`--experimental-faster-testing`), et lance deux moitiés à la fois. Mesuré le 30/12/2026 sur 499 tests : 400 s de processeur au lieu
  de 560 à 650, 221 s d'attente au lieu de 240 à 280. À la fin, deux lignes « All tests passed! », une par moitié.
  - Pas un fichier qui importe les autres : ils partageraient `locator` et le stockage en mémoire.
  - Jamais deux `--experimental-faster-testing` à la fois dans le même dossier : ils s'écrasent (code 245). Le script en copie un.
  - Une moitié arrêtée par manque de mémoire (« The Dart compiler exited unexpectedly », ou code 137 ou 247) sans test en échec
    est relancée une fois, seule, quand l'autre a fini : rien à faire à la main, le script le dit et c'est son code de fin
    qui compte. « La suite n'est pas complète » : arrêtée aussi seule (2,8 Go au plus), libérer de la mémoire.
  - Flutter laisse ses compilateurs ouverts pendant tous les tests (1,5 Go par moitié) : le script leur écrit « quit » dès que les tests
    d'une moitié partent (Linux seulement). Mesuré le 31/12/2026 dans 4 Go : 460 à 480 s sans arrêt (3,2 à 3,5 Go au plus, pendant la
    compilation, puis 2,4) au lieu de 774 s avec un compilateur tué et une relance. Essayé et écarté, plus lent : compiler une moitié après l'autre
    (526 s, 2,4 Go au plus : à reprendre si la mémoire manque de nouveau), donner à chaque moitié ses propres fichiers (532 s, mal équilibré).
  - Si Flutter retire l'option ou qu'un doute survient : `flutter test --timeout 30s`, la commande stable, que `tool/publier.sh` garde.
- Un seul fichier : `flutter test --timeout 30s test/core/search_test.dart`. L'option arrête un `test` qui attend sans fin, pas un
  `testWidgets`, qui bloque alors jusqu'à 10 minutes, dans les deux modes.
- `flutter build web --no-web-resources-cdn` : environ 2 min, sortie dans `build/web`. L'option livre CanvasKit avec
  l'appli au lieu de le charger depuis un CDN. Sans `--web-content-hash`, l'appli ne s'ouvre pas sans réseau. Ne pas lancer deux `flutter build` à la fois dans le même dossier.
- Publier la version web : `sh tool/publier.sh` (environ 5 min) teste l'appli et les règles, compile dans `firebase/public`,
  vérifie ce site sur l'émulateur, l'ouvre réseau coupé dans Chromium, publie les règles et les index, puis le site, et le revérifie en ligne. Toute erreur avant la
  publication l'arrête. `--essai` fait tout sauf publier, avec le projet inventé de `firebase/config.essai.json`. Demande Java,
  `firebase/config.json` et `npx firebase login --no-localhost`.
- Poids en ligne : compilé sans l'option. Le moteur de dessin (CanvasKit) et la police viennent alors de Google,
  hors du quota de l'hébergeur. Mesuré par `npm run essai-poids` dans `firebase/` (1 min 30, Chromium, site compilé comme pour l'essai de bout en
  bout, compressé en brotli) le 01/01/2027, 190 pierres : 1,06 Mo chez l'hébergeur à la première ouverture (0,9 de code, 0,02 de photos,
  0,14 de textes ; 1,21 Mo avant les miniatures, 3,3 avant les vignettes et avec l'option), puis 0,18 Mo pour ouvrir la liste sur un téléphone, 0,46 sur un ordinateur, et
  environ 30 ko par pierre défilée, une seule fois. À partir de la deuxième visite, 60 miniatures jamais vues par jour de visite
  (0,30 à 0,35 Mo), rien de plus le même jour, et plus rien une fois toutes gardées (4 jours de retour sur un téléphone, 3 sur un ordinateur, 0,99 Mo en tout ; jusqu'au 01/01/2027
  c'étaient les vignettes, 15 par jour : une dizaine de jours et 5,3 Mo). L'offre gratuite de
  Firebase, 10 Go par mois, fait donc environ 9 000 premières visites par mois, 5 500 personnes qui ouvrent la liste et reviennent un autre jour
  (1 700 quand toutes les vignettes partaient d'un coup), ou 4 500 qui reviennent dix jours sans défiler plus loin (1 700 avec les vignettes) ; au-delà, Firebase coupe le site jusqu'au mois suivant. `--wasm`, essayé : 10 % de moins seulement, pas retenu.
  - L'essai échoue au-delà de 1,25 Mo, au-delà de 0,45 Mo pour un jour de retour, au-delà de 4 jours de retour ou de 1,2 Mo pour que chaque pierre ait une image sans réseau, si un même contenu part deux fois (sous deux adresses comprises), si un fichier que la version en ligne ne lit pas est envoyé, si l'accueil prend plus grand qu'une miniature, si une vignette ou une photo part d'avance, ou si une miniature part alors que sa vignette est gardée. À relancer quand le catalogue ou les paquets grossissent.
    À 190 pierres, un téléphone est au plafond de 4 jours et à 0,99 Mo sur 1,2 : si une extension le dépasse, augmenter
    `MINIATURES_A_DAY` ou relever le plafond en connaissance de cause.
  - Le code (3,5 Mo, 0,89 compressé) : 8 % sont à nous, le reste est surtout Flutter, son moteur et Material. Essayé et écarté le 31/12/2026, ne pas
    recommencer sans du neuf : charger à l'ouverture (`deferred`) « À propos », sauvegarde, demandes, « Mes ressentis », comparaison et formulaires de
    correction et de photo, 28 ko de moins en tout, alors que Flutter refuse `deferred` avec `--web-content-hash`, dont dépend l'ouverture sans
    réseau ; tous les écrans sauf l'accueil, 140 ko, mais le service worker doit les garder dès la première visite ; re-minifier (terser,
    esbuild), 2 % ; écrire les couleurs au lieu de `ColorScheme.fromSeed`, rien (`ThemeData` garde le calcul) ; se passer de `showLicensePage`,
    12 ko au plus. `flutter build web --dump-info` dit ce que pèse chaque bibliothèque.
  - `core/online_build.dart` : `isOnlineBuild`, connu à la compilation, retire de la version en ligne les dépôts d'exemple (4 ko).
- `dart format lib test` avant de commiter.
- Règles Firestore, sur l'émulateur : `cd firebase && npm ci && npm test` (environ 1 min, Java 25 ou plus). Sans Java :
  `sh installer-java.sh`, puis `PATH="$HOME/jre/bin:$PATH" npm test` (dans l'atelier, `$HOME` est gardé d'une fois à l'autre).
- Essayer la version en ligne sans projet Firebase : `sh tool/publier.sh --essai`, puis `npm run site` dans `firebase/`
  (http://127.0.0.1:5005, plus les ports 8085 et 9099). Ou `npm run emulators`, et compiler avec
  `--dart-define-from-file=firebase/config.essai.json`. L'appli charge le SDK Firebase depuis `www.gstatic.com`.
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
  - Tous passés le 30/12/2026 (Firefox 162, WebKit 27.2), avec `essai.demandes.js`, `essai.ressentis.js` et `essai.chakras.js`. Pas vus : un vrai iPhone (son clavier, son menu de
    partage) et Firefox avec une carte graphique (ici, il dessine sans).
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
- Proposer l'installation : `npm run essai-installer` dans `firebase/` (1 min, Chromium, même site compilé, n'importe quelle
  configuration). Il prête à la page l'événement du navigateur, que Playwright, en navigation privée, ne reçoit pas.
- Android et iOS : dossiers régénérés avec `flutter create` (Flutter 3.50), jamais compilés depuis (ni SDK Android ni
  Xcode sous la main). La version vérifiée est le web.

## Architecture (`lib/`)

- `assets/data/stones.json` : le catalogue livré (190 pierres), une liste d'objets aux champs de `Stone` (`id` en
  minuscules, sans accent, à ne plus changer : les favoris le gardent). L'ordre du fichier est l'ordre d'affichage :
  alphabétique, sans tenir compte des accents. `colors` : noms de l'enum `StoneColor` (un nom inconnu rend tout le
  catalogue illisible, le test le voit). `hardness` : « 7 » ou « 7,5 à 8 », relu en nombres pour le filtre. `group` : la
  famille (Silicates, Oxydes, Carbonates, Sulfates, Sulfures, Éléments natifs, Phosphates, Borates, Halogénures, Roches, Matières
  organiques) ; chaque valeur différente devient un choix du filtre. `countries` : la provenance telle que la source la dit, pays ou région
  (« Sardaigne »). Le filtre range les régions sous leur pays (`core/countries.dart`) : une région nouvelle s'y ajoute. Un pays
  s'écrit comme dans `test/support/country_names.dart` (norme ISO 3166-1), sinon `catalog_test.dart` échoue. Un territoire qui a son
  code dans cette norme (Groenland, Nouvelle-Calédonie…) reste un choix à lui.
  Formules en chiffres simples (`SiO2`) et aucun caractère hors latin : un indice ou du grec ferait télécharger une
  police à la version web.
  `added` : le jour d'entrée au catalogue (« 2026-12-30 »), à mettre sur toute pierre ajoutée, sans jamais changer celui des autres.
- Sources : chaque fiche a ses `sources` (`title`, `url` de la version lue avec `oldid`, `fields` qu'elle affirme) ;
  chaque histoire pointe par `source` vers une de ces adresses. Les champs de `Stone.sourcedFields` doivent tous en
  avoir une. Ne rien écrire de mémoire : ajouter une pierre = lire ses pages, écrire ce qu'elles disent, les citer.
  Une donnée absente en français et en anglais (la dureté d'une roche) se trouve souvent dans une autre Wikipédia ; le titre
  de la source reste en lettres latines (« Shungite (Wikipédia en russe) »). Relire ensuite les fiches contre leurs pages.
  - `brain-atelier node node tool/relire.mjs --de 1 --a 190` (rangs du catalogue) : télécharge les pages citées en texte dans
    `build/relire/` (quelques minutes, Wikipédia refusant souvent : la relance reprend où elle s'est arrêtée) et liste les
    suites de 5 mots reprises des pages en français. Noms propres et expressions techniques restent. L'outil ne juge pas le
    fond : chaque affirmation se vérifie en lisant la page (les 150 premières fiches l’ont été le 31/12/2026, les 40 suivantes le 01/01/2027).
    Fautes les plus fréquentes : phrase reprise à un ou deux mots près, « souvent », « depuis l'Antiquité » ou « chimiste »
    que la page de l'histoire ne dit pas. Tests : `firebase/relire.test.js` (`node --test relire.test.js`, sans émulateur).
- Chercher une photo : la recherche de Wikimedia Commons répond souvent « too busy » ; patienter et réessayer, ou lister
  une catégorie (`generator=categorymembers&gcmtitle=Category:…` avec `prop=imageinfo`). La fiche s’ouvre sur la photo en
  plein écran : un petit objet sur un grand fond uni s’y voit mal, préférer une pierre qui remplit le cadre.
- Photos : `assets/images/stones/<id>.jpg` (960 px au plus), licence libre seulement (CC0, domaine public, CC BY,
  CC BY-SA), avec `author`, `license` et `url` dans `pictures`. Une licence nouvelle : son lien dans
  `lib/core/licenses.dart`. Ajouter ou changer une photo = relancer
  `sh tool/vignettes.sh` (ffmpeg), 25 s, qui refait `assets/images/thumbnails/<id>.webp` (640 px) et
  `assets/images/miniatures/<id>.webp` (carré de 192 px au centre de la photo, 5 ko : 64 points à 3 pixels par point). Une petite carte
  (`_StoneCard` : accueil, recherche par ressenti, pierres proches) prend `Stone.miniature` ; tout autre endroit en petit ou en liste, `Stone.thumbnail` ; seules la fiche et ses photos prennent la photo entière (`defaultPicture`).
  Une vignette pèse 80 ko au plus : une pierre très grenue (basalte) demande une photo moins large, 600 px. Une photo recadrée le dit dans `author`.
  Nuummite : pas encore de photo libre utilisable sur Commons au 01/01/2027 (150 px, ou une lame vue au microscope).
  Une photo ne se télécharge que construite : garder les listes de pierres en `ListView.builder` ou `GridView.builder`.
- `assets/data/sample_feelings.json` : la communauté d'exemple, entièrement inventée (au moins un ressenti par pierre), un
  objet `id de pierre → liste de ressentis` (`author`, `words`, `text`, `date`, `votes`). Un pseudo n'écrit qu'une fois
  par pierre : `pierre/pseudo` sert d'identifiant aux votes, ne plus le changer.
- `assets/data/quotes.json` : les 41 phrases du jour, mot pour mot (orthographe d'origine comprise), avec `author`, `work`
  et `url` : la page de Wikisource lue, avec `oldid`. Domaine public seulement, traducteur compris (mort depuis plus de
  70 ans ; pas les traductions faites par des contributeurs de Wikisource). « / » sépare deux vers, « … » au bord ou « […] »
  marque une coupe, 200 caractères au plus, jamais deux fois de suite le même auteur (`test/core/quotes_test.dart`).
  Jamais de citation de mémoire : la retrouver dans la page, puis la copier.
- Sans réseau (web) : `web/service_worker.js`, écrit à la main, garde l'appli sur l'appareil. `web/index.html` l'enregistre 2 s
  après la première image et lui dit ce que la page a chargé.
  - Il lit `precache_manifest.json`, que Flutter n'écrit qu'avec `--web-content-hash` (mis par `tool/publier.sh`) : les noms
    des fichiers changent avec leur contenu, donc un fichier gardé est toujours bon et deux versions ne se mêlent pas.
  - La page, `flutter_bootstrap.js` et `logo.png` gardent leur nom : pris au réseau d'abord, la copie gardée servant s'il
    manque, tarde (4 s) ou si l'hébergeur a coupé le site. Un fichier de plus sans nom changeant : dans `FIXED`.
  - Première visite : l'appli, ses textes, les photos vues, mais pas ce que la version en ligne ne lit jamais (`onDemand` : communauté
    d'exemple, `AssetManifest.….bin`, logo de l'appli). Compilée sans Firebase, une donnée d'exemple n'est donc gardée qu'une fois lue. Ensuite : `MINIATURES_A_DAY` miniatures jamais vues par jour de
    visite, sauf en économie de données ; le dernier jour servi est noté dans
    le cache des pages. Vignettes et photos : jamais gardées d'avance, seulement vues. Une grande photo jamais vue : la fiche montre la vignette.
  - Vignette de la même photo déjà gardée : le service worker la donne à la place de la miniature, rien ne part, et la part du jour
    saute cette pierre. Vignette impossible à joindre, ou qui tarde plus de 4 s : il donne la miniature gardée (`otherSize`, dans la même
    version du site seulement), et garde la vignette si elle finit par arriver. Sans réseau, une pierre jamais vue se montre donc par sa
    miniature, dans la liste comme sur sa fiche : floue sur un téléphone (192 px étirés sur toute la largeur, et seul le centre de la
    photo), presque nette dans les colonnes d'un ordinateur, la pierre se reconnaît. Pas encore de miniature (premiers jours) : pas d'image.
  - Essayé le 01/01/2027 et gardé : les miniatures d'avance à la place des vignettes (15 par jour, 5,3 Mo en dix jours de retour) ; un
    retour coûte 0,35 Mo au lieu de 0,56 et chaque pierre a son image sans réseau au bout de 3 jours de retour au lieu de 11.
    Ne pas garder de nouveau les vignettes d'avance sans du neuf : c'est ce que coûtait le plus une personne fidèle.
  - Moteur de dessin, police et SDK Firebase viennent de Google : gardés aussi, reconnus par leur adresse (`versioned`). Si
    Flutter ou Firebase en change, l'appli ne s'ouvre plus sans réseau : seul l'essai ci-dessous le voit.
  - `firebase/essai.hors-ligne.js` (`npm run essai-hors-ligne`, 30 s, sur `firebase/public` compilé avec n'importe quelle
    configuration) : deux visites dans Chromium, le réseau coupé, puis accueil, liste, fiche et notes, et les vignettes jamais vues que remplace leur miniature (`miniaturesADay`, à changer avec `MINIATURES_A_DAY`). `tool/publier.sh` le lance
    et ne publie rien s'il échoue. À lancer aussi après une montée de version de Flutter ou de Firebase, ou un changement de
    `web/`. Tout passe par un relais qui n'autorise que le site et Google : charger quelque chose d'un autre site pour
    ouvrir l'appli = l'ajouter à `outside`, et au service worker.
  - `web/flutter_bootstrap.js` : le nôtre, pour que celui de Flutter n'enregistre pas son service worker à la place.
  - Rien de la communauté en ligne n'est gardé : elle passerait pour à jour. Tests : `firebase/hors-ligne.test.js`
    (`node --test hors-ligne.test.js`, sans émulateur).
- `core/services/network_status.dart` : vrai si le navigateur se dit hors connexion (jamais hors du web). `OnlineConnection`
  échoue alors tout de suite, sans attendre Firebase. Un écran qui lit la communauté : `RetryMessage(online: !isSample)`, qui
  parle du réseau et se relit seul à son retour ; une action ratée : `failureText`. Avec la communauté d'exemple, tout est sur
  l'appareil : ne pas y accuser le réseau.
- Offre gratuite épuisée (50 000 lectures ou 20 000 écritures par jour) : `core/services/daily_quota.dart` retient quand elle revient,
  à minuit heure du Pacifique, calculé sans base de fuseaux. `RetryMessage` et `failureText` le disent au lieu d'accuser le réseau.
  - Toute demande d'un dépôt en ligne passe par `OnlineConnection.ask`, qui reconnaît ce refus. Le SDK le dit mal : une lecture
    refusée ressort « unavailable », comme sans réseau, et dans une transaction, sur le web, sans code. Dans le doute,
    `readsExhausted` (`firebase_setup.dart`) lit donc les tendances sans le SDK : 429 = épuisée. Une lecture, seulement après un échec.
  - Déjà épuisée, `ask` revérifie d'abord ainsi : réponse immédiate, sans les essais du SDK. L'échec d'une écriture, lui, prend
    quelques secondes, le SDK réessayant.
  - `DraftKeeper` (`views/widgets/common/draft_keeper.dart`), sur les trois formulaires à publier et la demande d'une pierre : ce refus-là, et lui seul, garde ce
    qui est rempli en brouillon sur l'appareil (`DraftRepository`, un par formulaire et par pierre), l'attente durant des heures.
    Un champ de plus dans un formulaire = l'ajouter à `draft` et à `fill`.
  - Jamais vu en vrai : l'émulateur n'a pas de limite, les tests et l'essai imitent le refus.
- `web/index.html` : l'écran d'ouverture (logo, nom, barre), en HTML et CSS dans la page pour s'afficher avant le code de
  l'appli ; `web/logo.png` est une copie de celui de l'appli, dont le nom en ligne change, et `LogoWidget` montre cette copie dans un navigateur pour ne pas télécharger les deux. Il part à l'événement `flutter-first-frame`. Une panne avant (script, moteur de dessin) y montre un message et
  « Réessayer ». Couleurs recopiées de `GradientBackground` et `LogoWidget`, contrôlées par `test/web_splash_test.dart`.
  Script et style sont dans la page : un en-tête `Content-Security-Policy` chez l'hébergeur devrait les autoriser.
  L'essayer : servir `build/web` et ralentir le réseau (outils du navigateur).
- Aperçu d'un lien partagé (messageries, réseaux sociaux) : les balises `og:` de `web/index.html`, lues sans lancer l'appli. L'image,
  `web/partage.jpg`, est la photo de `tool/apercu.html` prise par `sh tool/apercu.sh` : changer la page, le logo ou une de ses photos
  = la refaire. Photos CC0 ou du domaine public seulement. Son adresse doit être complète : `--web-define=SITE_ADDRESS=https://…/`, mis
  par `tool/publier.sh` (un autre domaine que `…web.app` : le changer là et dans `verifier-site.js`) ; sans lui, Flutter avertit et
  l'aperçu n'a pas d'image. L'adresse d'une fiche (`…/#/stones/ruby`) a ce même aperçu : ce qui suit `#` n'est jamais envoyé au site.
- Planche des principaux écrans, `docs/apercu.jpg` (en tête du README) : `sh tool/ecrans.sh` compile sans Firebase, donc avec la
  communauté d'exemple, puis `firebase/ecrans.js` photographie huit écrans de 390 × 844 dans Chromium et les réunit. Sans émulateur ;
  même port que lui (5005). `--sans-compiler` garde `build/web` ; `CAPTURES=dossier` garde chaque écran. Favoris, notes et date y sont
  fixés. À refaire quand l'allure d'un de ces écrans change.
- Aperçu du lien d'une pierre : `…/pierre/ruby.html`, son nom, sa photo, l'auteur et la licence dans la description, puis la fiche
  s'ouvre (`location.replace`). `tool/pages.mjs` fait ces pages sur le site compilé, lancé par `tool/publier.sh`.
  - Des liens partagés y mènent : ne plus renommer le dossier `pierre/`, écrit aussi dans `stone_sharing.dart` et `service_worker.js`.
  - Pas de balise « refresh » : des messageries la suivent et montreraient l'accueil. `og:image` prend la photo publiée, au nom changeant.
  - « Partager » ne donne cette adresse qu'avec `--dart-define=STONE_PAGES=true` (mis par `tool/publier.sh`) ; sinon `…/#/stones/ruby`,
    qui marche toujours. À mettre aussi pour une version native, avec `WEB_ADDRESS`, une fois le site en ligne.
  - Appli déjà gardée sur l'appareil : le service worker ouvre la fiche sans lire la page, donc sans réseau aussi.
  - Tests : `firebase/pages.test.js` (sans émulateur), `verifier-site.js`, `essai.parcours.js`, `essai.hors-ligne.js`.
  Tests : `test/web_sharing_test.dart`, et `verifier-site.js` sur le site compilé.
- `main.dart` : `setupLocator()` (get_it), puis l'appli.
- `core/models/` : objets simples (`Stone`, `History`, `Source`, `StonePicture`), couleurs (`StoneColor`), filtres et tranches de dureté (`StoneFilters`,
  `HardnessLevel`).
- `core/models/feeling.dart` et `feeling_word.dart` : un ressenti = un ou plusieurs mots de la liste commune
  `FeelingWord` (ne plus renommer un nom d'enum : les données le gardent), plus un texte libre facultatif. Un seul par
  personne et par pierre, pour que les tendances comptent des personnes. Il se supprime et se réécrit, sans « modifier ».
- `core/models/chakra.dart` : les sept chakras, facultatifs dans un ressenti (`Feeling.chakras`). Une croyance : ils se montrent
  avec les ressentis, jamais parmi les faits ni dans `stones.json`. Un vote compte aussi pour eux. En tendances
  (`StoneTrends.sharedChakras`), sans « sur 20 personnes » : ceux qui n'en citent pas n'ont pas dit non. En ligne, ils sont
  comptés avec les mots (`trends/all`, `choices`) : aucun nom ne doit être à la fois un mot et un chakra.
- Modération, sans personne pour relire :
  - `core/text_filter.dart` (`TextProblem.of`) : ce qui empêche de publier (insultes, mails et « @ », liens, téléphones). Le
    formulaire l'affiche sous le champ ; les règles Firestore refusent les mêmes motifs, recopiés tels quels
    (`test/core/text_filter_test.dart` échoue sinon, et le dit). Les insultes maquillées (« c0nnard », « p.u.t.e ») ne sont vues
    que par l'appli. Ajouter un mot : dans le motif, dans les règles et dans `firebase/moderation.examples.json`, lu par les
    deux suites de tests ; ce fichier garde aussi des phrases ordinaires qui doivent passer. Dans le doute, laisser passer.
  - « Signaler » (`FeelingRepository.report`) : une fois par personne, sans retour. Je ne vois plus ce que j'ai signalé ; à
    `Feeling.maxReports` (3) personnes, plus personne ne le voit, sauf son auteur, à qui la fiche le dit. Ses mots
    comptent encore dans les tendances : ils viennent de la liste commune.
- `core/models/stone_trends.dart` : les tendances d'une pierre, en personnes par mot (« 12 personnes sur 20 : calme »).
  Écrire et voter « pareil pour moi » comptent pareil ; je compte une seule fois par pierre. Un mot choisi par une seule
  personne n'est pas une tendance (`shared`). Les écrans les demandent toujours à `FeelingRepository.getTrends()` (toutes
  les pierres d'un coup), jamais en les recomptant : une version en ligne doit y compter chaque personne une fois par
  pierre, ce que `StoneTrends.count` ne peut que supposer (il ne connaît que le nombre de votes).
- Toucher une tendance sur la fiche (mot ou chakra, un seul à la fois) ne laisse que les ressentis qui en parlent : `FeelingsModel.shown`,
  pris dans `feelings`, déjà lus. Rien n'est relu, `essai.chakras.js` le vérifie. La fiche ne lit d'abord que 30 ressentis : une tendance
  peut n'en avoir aucun à montrer, et l'écran renvoie à « En voir d'autres ». Écrire son ressenti enlève le choix, sinon il pourrait ne pas se voir.
- « En voir d'autres », en bas des ressentis d'une fiche (`FeelingsModel.readMore`, `FeelingRepository.getMore`) : 10 de plus par appui, à la
  suite, sans rien déplacer. Si une tendance est choisie, seulement ceux qui en parlent : un appui suffit donc à en trouver.
  - Aucun ressenti montré ne parle de la tendance touchée : le bouton est dans la réponse (`_answer`), et vient à l'écran avec elle,
    même sur un téléphone couché. Sinon, en bas de la liste.
  - Par votes, à la suite des 20 plus votés. Le dépôt retient où il en est par pierre ouverte (`_Reading`) ; rouvrir la fiche repart du début.
  - En ligne, 10 lectures, ou une page de plus quand la première n'a que du déjà lu (les 10 derniers écrits surtout). Pas de bouton
    sous 20 ressentis ; de 20 à 30, il peut ne rien trouver de plus, et l'écran dit alors « Il n'y en a pas d'autres ».
  - La communauté d'exemple suit la même règle, mais aucune de ses pierres n'a assez de ressentis pour montrer le bouton : `sampleMany`
    dans les tests.
  - `essai.ressentis.js` compte les lectures de chaque appui.
- `core/stone_ranking.dart` : classe les pierres sur un mot (le plus de personnes, puis la plus grande part, puis le
  nom) ; l'accueil et la recherche par ressenti passent par là.
- `core/close_stones.dart` : les pierres au ressenti proche, en bas de l'onglet Ressentis (3 au plus). Part du ressenti en
  commun : pour chaque mot partagé, la plus petite des deux parts de personnes, rapportée à la plus grande ; sous un tiers
  (`minCloseness`), pas proches. Calculé par `FeelingsModel` sur les tendances qu'il vient de lire, sans autre lecture.
- Comparer deux pierres (`views/stone/compare_view.dart`, bouton dans l'en-tête de la fiche) : rien n'y est lu. Les données
  viennent du catalogue en mémoire, les ressentis des tendances de toutes les pierres que la fiche a déjà lues
  (`FeelingsModel.allTrends`), d'où une page empilée sur la fiche, sans adresse à elle. `core/stone_comparison.dart` :
  « En commun » et « La plus dure ». L'une sous l'autre seulement quand le texte ne tient plus en deux colonnes.
- `core/name_search.dart` : recherche par nom (sans accent, majuscule ni tiret) et ordre des suggestions.
- Trier la liste et les favoris (`core/stone_order.dart`, choix dans la feuille des filtres, `StoneListModel.sortBy`) : par nom, les plus
  dures (milieu de l'intervalle, inconnue en dernier), les plus ressenties (`StoneTrends.people`). La carte montre alors ce qui la classe
  (`rankLabel`). Comme les filtres, l'ordre s'oublie avec l'écran, et n'est pas dans l'adresse.
  - Seuls ce tri et le résumé des favoris lisent en ligne : `getTrends()` (`StoneListModel.readTrends`), au plus une fois par
    écran pour les deux, et seulement s'ils en ont besoin. Au retour d'une fiche, `FeelingRepository.knownTrends` rend les
    dernières déjà lues, mon ressenti compris. `essai.chakras.js` compte cette lecture.
  - Ressentis illisibles : l'ordre d'avant reste, et la feuille le dit.
- Ce qui revient dans mes favoris (`core/recurring_trends.dart`, `favorites_summary.dart`, au-dessus des pierres) : les mots et
  les chakras qui font partie des tendances de deux favoris au moins, 3 de chaque au plus, comptés en pierres et non en
  personnes. D'une pierre ne comptent que les `StoneTrends.shown` tendances que sa fiche montre. Avec moins de deux favoris,
  rien n'est lu ni montré ; caché pendant une recherche ou un filtre, et compté sur tous les favoris.
- `core/repositories/` : seul endroit qui lit ou écrit des données. `StoneRepository` lit le catalogue (gardé en mémoire),
  `UserRepository` garde les favoris et le dernier pseudo sur l'appareil (`shared_preferences`, `localStorage` sur le web).
- `core/repositories/quote_repository.dart` : la phrase du jour, la même pour tous : une par date, dans l'ordre du fichier.
  Ajouter une citation décale donc celle du jour. `now` se remplace dans les tests.
- `core/repositories/feeling_repository.dart` : le contrat des ressentis et des votes, seul connu des écrans.
  `SampleFeelingRepository` le remplit avec la communauté d'exemple, plus mes ressentis et mes votes gardés sur
  l'appareil. `isSample` fait dire aux écrans que la communauté est inventée.
- `core/repositories/firebase_feeling_repository.dart` : la version en ligne (Firestore, offre gratuite Spark : ni Cloud
  Functions, ni Storage). `firebase_setup.dart` la choisit si les valeurs `FIREBASE_…` sont données à la compilation
  (`firebase/config.example.json` ; `firebase/config.json` est ignoré par git) ; sans elles, la communauté d'exemple, et
  rien n'est contacté. À moitié données : l'appli refuse de démarrer.
  - `trends/all` : les tendances de toutes les pierres, 1 lecture, puis rien pendant une minute sauf si j'écris. Demandées deux fois en
    même temps (une page ouverte par son adresse et l'accueil dessous), elles ne se lisent qu'une fois (`_readingTrends`). Une fiche en
    coûte 32 au plus : les 20 ressentis les plus votés, les 10 derniers seulement s'il y en a 20 ou plus (sinon chacun
    serait compté deux fois), le mien, ma voix. Lecture toujours sur le serveur : hors ligne, le cache dirait « aucun ».
  - `stones/{pierre}/voices/{uid}` : ma voix, privée : le ressenti que j'ai écrit et ceux que j'ai votés, avec leurs mots.
    C'est elle qui fait compter une personne une seule fois par pierre et par mot. L'identifiant de l'auteur n'est jamais
    dans le ressenti public.
  - Ma voix répète mon identifiant (`uid`) : `getMine` retrouve ainsi mes voix sur toutes les pierres d'une seule requête
    (groupe de collections), que les règles n'acceptent qu'avec ce filtre. Coût : une lecture par pierre où j'ai une voix,
    même vide, plus une par ressenti écrit ou voté. `CorrectionRepository.getMine` fait de même avec mes avis (`reviews`).
  - Ma voix garde aussi mes signalements (`reported`) : la réécrire sans eux est refusé. Le ressenti porte leur nombre
    (`reports`) et `hidden`, sur lequel toute liste doit filtrer, sinon les règles la refusent.
  - Les derniers ressentis, sur l'accueil (`getLatest`, `LatestFeelingsModel`) : les 6 plus récents de toutes les pierres, le mien
    compris, une requête sur le groupe de collections `feelings`. 12 lectures au plus (6, plus ma voix sur chaque pierre), gardées
    10 minutes ; ce que j'écris, vote, supprime ou signale entre-temps s'y reporte sans relire (`_updateLatest`) : toute nouvelle
    écriture sur un ressenti doit y passer. En lire plus = changer `maxLatest` et la limite dans les règles.
  - `firebase/firestore.indexes.json` : les index de ces listes, à publier avec les règles. L'émulateur ne les réclame pas :
    une requête nouvelle qui marche en test peut échouer en ligne.
  - Écrire, voter, signaler, supprimer = une transaction (ressenti, voix, tendances) ; les tendances bougent par `increment`, sans
    être lues.
  - Lever ses propres exceptions après la transaction, jamais dedans : sur le web, elles ressortent sous un autre type.
  - Les règles jugent l'état du moment, une transaction part de ce qu'elle a lu : signaler à plusieurs en même temps, ou retirer
    son vote pendant que l'auteur supprime, finit en refus, que Firestore ne réessaie pas. Toute écriture qui touche au texte
    d'un autre passe donc par `retryRefused`, qui relit et recommence.
  - Un texte disparu depuis que je l'ai lu (`GoneException`) quitte l'écran, qui le dit, au lieu de proposer de réessayer.
  - Compte anonyme créé au premier vote ou ressenti, pas avant. Données du navigateur effacées = compte perdu.
  - Un ressenti supprimé : ceux qui avaient voté « pareil pour moi » comptent encore.
- `core/services/online_connection.dart` : la connexion à Firebase et le compte anonyme, une seule pour tous les dépôts en
  ligne (sinon deux comptes). `main.dart` la donne aux dépôts Firebase ; absente, tout reste en communauté d'exemple.
- Corrections des fiches (`Correction`, `CorrectionRepository`, versions `Sample…` et `Firebase…`) : une donnée
  (`StoneField`, mêmes noms que `Stone.sourcedFields`, à ne plus renommer), ce qu'il faudrait lire, une source, un pseudo.
  - Une par personne et par donnée, jamais modifiée : on la supprime et on recommence, sans garder ses approbations.
  - À `Correction.minApprovals` (3) approbations, sans compter l'auteur, elle se montre sous la donnée livrée, qui reste
    toujours affichée : trois comptes anonymes ne doivent pas pouvoir remplacer un fait relu. Reprise dans `stones.json`
    avec le même texte, elle ne s'y répète pas.
  - `core/source_url.dart` : sites acceptés comme source, seul endroit où un lien se publie. Ajouter un site = l'ajouter
    aussi dans les règles (`isSource`) ; exemples lus par les deux suites : `firebase/sources.examples.json`.
  - Même filtre de texte et mêmes 3 signalements que les ressentis.
  - En ligne : `stones/{pierre}/corrections/{id}`, et mon avis privé `stones/{pierre}/reviews/{uid}`, dont `last` dit aux
    règles quelle correction vérifier. Une requête (30 au plus, photos comprises) plus mon avis, seulement à l'ouverture de
    l'onglet Résumé ou Photos.
  - À approuver, sur l'accueil (`getPending`, `PendingModel`) : les 10 plus récentes de toutes les pierres, une requête sur le
    groupe de collections `corrections`, moins les miennes et celles que j'ai déjà approuvées ou signalées. 20 lectures au
    plus (10, plus mon avis sur chaque pierre), gardées 10 minutes ; mes avis donnés entre-temps s'en retirent sans relire.
    Par date et non par approbations : une proposition que personne ne veut resterait sinon toujours en tête.
    - Les plus anciennes, à la demande (`getPending(older: true)`, « Voir les plus anciennes ») : les 10 suivantes à chaque appui, 20 lectures
      au plus, souvent moins, mon avis sur une pierre déjà rencontrée n'étant pas relu (`_treated` retient ce que j'ai fait depuis).
      Tout ce qui est lu reste au retour sur l'accueil, 10 minutes de plus à chaque appui. Même index et même règle que la première page.
    - Une page peut ne contenir que des propositions déjà traitées : l'écran le dit et garde le bouton, sans lire la suite de lui-même.
    - Le curseur est le document, pas sa date (deux peuvent avoir la même). La base en mémoire des tests applique la requête dans l'ordre
      où on l'écrit : `limit` après `startAfterDocument`.
  - `assets/data/sample_corrections.json` : pseudos et approbations inventés, mais contenu vrai, lu dans la page citée
    (`oldid`) : ne pas y inventer de fait. Ses photos existent sur Commons, avec leur vrai auteur et leur vraie licence.
- Pierres demandées (`StoneRequest`, `RequestRepository`, versions `Sample…` et `Firebase…` ; écran `stone_requests_view.dart`, route
  `/requests`, depuis l'accueil et une recherche sans résultat) : une pierre absente du catalogue, les plus soutenues en tête.
  - Une seule demande par nom, sans auteur : `StoneRequest.idOf` (ni accent, ni majuscule, ni tiret) en est l'identifiant, et les
    règles refont le même calcul (`requestId`). Demander un nom qui existe, c'est le soutenir. Le dernier soutien retiré l'efface.
  - 10 soutiens au plus par personne (`maxSupported`) : sinon tout serait en tête, et mes demandes coûteraient plus à relire.
  - Un nom : lettres latines, chiffres, espaces, tirets, apostrophe droite (le lecteur des règles Firestore ne sait pas lire une
    courbe), plus le filtre de texte. Exemples lus par les deux suites : `firebase/requests.examples.json`.
  - 3 signalements la masquent, sauf pour ceux qui la soutiennent ; masquée, elle n'est jamais effacée, sinon on la republierait. On ne
    signale pas ce qu'on soutient, ni l'inverse.
  - En ligne : `requests/{nom}` et, privé, `supporters/{uid}`. L'écran : 31 lectures au plus ; « Mes ressentis », 11 de plus au plus.
  - Une pierre qui entre au catalogue : la retirer de `assets/data/sample_requests.json` (`test/core/requests_test.dart` échoue
    sinon), et effacer sa demande en ligne (`npx firebase firestore:delete requests/<nom>`) : l'appli la cache, mais elle prendrait
    une des 20 places lues. Ceux qui la demandaient voient alors « Elle est entrée dans le grimoire »,
    et l'accueil la leur montre en tête des nouvelles.
- Photos proposées : une `Correction` de plus, sur `StoneField.picture` (donc même avis, mêmes règles, mêmes requêtes, « Mes
  ressentis » compris), où `value` est l'auteur de la photo, `source` sa page sur Commons, et `license` en plus. Une par
  personne et par pierre. `StoneField.facts` : les données seules, sans la photo.
  - `core/commons_file.dart` : une photo est connue par son nom ; sa page et son image (960 px au plus) s'en déduisent. Rien d'autre
    n'est gardé : personne ne peut citer une page et montrer une autre image. Motifs du lien et des licences recopiés dans
    les règles (`isPicture`) ; exemples lus par les deux suites : `firebase/commons.examples.json`.
  - `core/services/commons_lookup.dart` : demande à Commons, au moment de proposer seulement, l'auteur et la licence, jamais
    tapés à la main. Remplaçable dans les tests par `setupLocator(commonsLookup: …)`. Les règles ne peuvent pas vérifier
    qu'ils sont vrais : restent les approbations et les signalements.
  - Non approuvée, la photo d'un autre ne se charge que si on appuie sur « Voir la photo » : Commons a aussi des images
    choquantes. La mienne se montre d'emblée, sauf approuvée : la fiche l'a déjà juste au-dessus. Proposée deux fois au même
    moment, une photo approuvée ne se montre qu'une fois (`adoptedPictures`).
  - Un en-tête `Content-Security-Policy` chez l'hébergeur doit autoriser `https://commons.wikimedia.org` (`connect-src`) et
    `https://thumb.wikimedia.org` (`connect-src` et `img-src`).
- `firebase/firebase.json`, partie `hosting` : `assets/`, dont les noms changent avec le contenu, gardé un an par le navigateur
  sans être redemandé ; tout le reste redemandé à chaque visite (`no-cache` : une réponse vide si rien n'a changé). Le site doit être sous `firebase/` :
  l'outil refuse un dossier voisin. L'émulateur ne compresse rien et ignore `ignore`. Contrôlé par `verifier-site.js` sur le
  site compilé ; `publier.test.js` (dans `npm test`) contrôle l'ordre des étapes de `tool/publier.sh`, et `tester.test.js` les deux moitiés
  de `tool/tester.sh`, leur relance et la fermeture des compilateurs.
- `firebase/firestore.rules` : seules garantes des comptes, puisqu'il n'y a pas de serveur ; elles vérifient les trois
  documents ensemble (`getAfter`). Changer ce que le dépôt écrit = changer les règles et `firestore.test.js`. Ajouter une
  pierre, un mot ou un chakra = l'ajouter aussi dans les règles (`test/core/firebase_feelings_test.dart` échoue sinon) et les republier.
  Firestore refuse un envoi au-delà de 1 000 opérations dans les règles, et un appel de fonction par mot y mène vite : d'où
  `areAdded` et `areRemoved`, écrits en entier, et un décompte vérifié une seule fois, par la règle des tendances. Mesuré le
  30/12/2026 sur l'émulateur : de la place pour au moins 14 noms de plus que les 21 actuels, moins de 28. Le test « tous les
  mots, tous les chakras » est le pire cas : le garder à jour.
- `core/repositories/note_repository.dart` : mes notes (`Note` : texte, date, `stoneId` facultatif), sur l'appareil
  seulement, jamais publiées, même avec une version en ligne. Pas de copie en mémoire : chaque écriture relit d'abord ce
  qui est enregistré (un autre onglet a pu écrire) et passe après la précédente ; des notes illisibles ne sont jamais
  écrasées.
- Partager une note (`ShareNoteButton`, sur chaque carte) : seulement à l'appui, son texte entier même si la carte n'en montre qu'un
  extrait, puis « Pierre : Rubis » (`Note.sharedText`). Catalogue illisible : le texte seul. Le formulaire n'a pas ce bouton : on ne
  saurait pas s'il envoie le texte enregistré ou celui qu'on tape.
- Chercher dans ses notes (`core/note_search.dart`, champ de `NotesView` dès deux notes) : tous les mots, dans le texte ou le nom de la
  pierre, avec le `searchKey` des noms de pierres. Parmi les notes déjà lues, rien n'est relu ni retenu (`NotesModel.visibleNotes`).
  - Sur les notes d'une seule pierre, son nom ne compte pas : il les trouverait toutes.
  - Un mot trop loin pour se voir sur la carte : elle montre l'extrait qui commence près de lui (`noteExcerpt`).
  - La croix efface sans rendre le champ : dans un navigateur, le reprendre dans le même appui échoue (vu dans Chromium, pas dans les
    tests Flutter). La loupe, champ vide, y mène.
  - Enregistrer une note que la recherche ne trouve pas efface la recherche, sinon on la croirait perdue.
- Sauver et reprendre (`views/backup/`, route `/backup`, depuis « Notes » et « À propos ») : mes notes et mes favoris dans un
  fichier JSON (`core/models/backup.dart`), que l'appli n'envoie nulle part.
  - Des fichiers existent chez les gens : ne plus renommer un champ. Changer leur sens = nouvelle `Backup.version`, et savoir
    encore lire les anciennes. Un fichier douteux est refusé en entier.
  - Reprendre ajoute, sans jamais remplacer ni supprimer. Une note se reconnaît à son texte et à sa pierre, pas à son `id` :
    changée d'un côté, elle est gardée en deux versions, et reprendre deux fois le même fichier n'ajoute rien.
  - `core/services/backup_files.dart` : téléchargement sur le web, menu de partage sur téléphone (jamais essayé sur un vrai).
    Remplaçable par `setupLocator(backupFiles: …)` (`FakeBackupFiles`). Rien d'attendu entre l'appui et `pick` : le navigateur
    refuserait. Un vieux navigateur ne dit pas qu'on a renoncé : ne pas bloquer l'écran pendant le choix. Un en-tête
    `Content-Security-Policy` devrait autoriser `blob:` (`connect-src`).
- `core/services/favorites_service.dart` : les favoris partagés par les écrans ; appeler `load()` avant de les lire.
- `core/services/link_opener.dart` : ouvre une source dans le navigateur (`url_launcher`), remplaçable dans les tests
  par `setupLocator(linkOpener: …)`.
- `shareOrCopy` (`views/widgets/common/share_or_copy.dart`) : partager une adresse ou un texte, commun aux fiches et aux notes. Android et
  iOS, navigateur compris : le menu de partage (`core/services/share_sheet.dart`, `share_plus`) ; ailleurs, ou s'il échoue : copié, et
  l'appli le dit. Tests : `test/views/share_test.dart`, et `essai.parcours.js`, où un faux téléphone reçoit ce que la page donne au menu.
- `core/services/stone_sharing.dart` : l'adresse complète d'une fiche, pour le
  bouton « Partager » (`views/widgets/stones/share_button.dart`). Sur le web, elle part de la page ouverte ; une version native a besoin de
  `--dart-define=WEB_ADDRESS=https://…`, sinon pas de bouton (donc pas dans les tests, sauf
  `setupLocator(stoneSharing: StoneSharing(site: …))`). Rien d'attendu entre l'appui et `openShareSheet` : le navigateur refuserait.
- Installer la version web sur l'écran d'accueil : `core/services/app_install.dart` (`AppInstall`, `InstallWay`), proposé sur
  l'accueil (`InstallOffer`, une ligne qu'on masque pour de bon) et dans « À propos ».
  - Chrome et ses cousins : `web/index.html` garde l'événement `beforeinstallprompt`, qui peut venir avant l'appli, pour notre
    bouton. Il ne sert qu'une fois, dans l'appui même (rien d'attendu avant `ask`). Déjà installée : le navigateur ne l'envoie pas.
  - iPhone et iPad : la marche à suivre, par le menu de partage (`addsFromShareMenu`, d'après le nom du navigateur). Safari ne dit
    pas à la page si l'appli est déjà installée : d'où « Ne plus proposer ». L'appli installée y a son propre stockage, vide au
    départ (notes, favoris, compte anonyme) : la marche à suivre le dit, et mène à la sauvegarde.
  - Ouverte depuis l'écran d'accueil, ou dans un navigateur sans l'un ni l'autre (Firefox) : rien.
  - Dans les tests : `setupLocator(appInstall: AppInstall(InstallWay.shareMenu))`. Pas essayé : un vrai téléphone.
- `core/viewmodels/` : un `ChangeNotifier` par écran ; `CommunityModel` (lecture des pierres et des tendances, panne,
  relecture) est commun à l'accueil et à la recherche par ressenti ; `StoneListModel` est commun à la liste et aux favoris (chargement,
  recherche, filtres, tri, favoris). Les filtres proposés sont ceux qui existent parmi les pierres de l'écran.
- `views/widgets/stones/stone_search_bar.dart` (nom, suggestions) et `stone_filters_sheet.dart` (choix du tri et des filtres,
  rappel de ceux qui sont actifs) servent à la liste et aux favoris. Provenance : les 12 pays les plus fréquents de l'écran, plus ceux
  déjà choisis ; les autres (plus de 80 en tout) à la demande.
- `views/home/home_view.dart` : l'accueil, tourné vers la communauté : les 5 pierres au ressenti le plus partagé
  (`HomeModel`), relues au retour d'un autre écran ; « Ouvrir le grimoire » reste visible même si elles sont illisibles.
  La phrase du jour (`QuoteOfDay`) vient avant elles, courte pour les laisser visibles sans défiler, et se relit quand l'appli revient au premier plan ; illisible, elle
  ne s'affiche pas.
- « Nouvelles dans le grimoire » (`new_stones_section.dart`, sous les tendances) : les pierres entrées depuis moins de 60 jours
  (`core/new_stones.dart`), 6 au plus, celles que j'avais demandées en tête et toutes montrées. Jamais celles de la première
  date, le catalogue de départ. Entrées le même jour, elles se montrent à tour de rôle, un jour après l'autre.
  - Aucune lecture en ligne : `RequestRepository.getAsked` rend mes demandes retenues sur l'appareil, recopiées par la version Firebase
    chaque fois qu'elle les lit ou les change. Demandées depuis un autre appareil, elles n'y sont pas (autre compte anonyme de toute façon).
  - Dépliée, elle le reste par sa `PageStorageKey`, pas par `AutomaticKeepAliveClientMixin` : une section gardée construite hors de
    l'écran, au milieu de la liste, fait tourner Tab en rond (« Ouvrir le grimoire » n'était plus atteint).
- `views/widgets/stones/latest_feelings.dart`, « Les derniers ressentis », plus bas, puis `pending_corrections.dart`,
  « À approuver » : trois cartes puis les autres à la demande (`FirstItems`), à voter, approuver ou signaler sur place.
  - `FirstItems.end` : ce qui suit une liste, une fois dépliée (« Voir les plus anciennes ») : jamais deux boutons l'un sous l'autre.
  - La liste de l'accueil ne les construit, donc ne lit, qu'à leur approche : ne pas la passer en `Column`. Pour la même
    raison, ils attendent les tendances, et les derniers ressentis gardent la hauteur d'un écran tant qu'ils ne sont pas lus.
  - Tendances illisibles : pas de derniers ressentis, le même message s'afficherait deux fois.
  - Un vote donné là ne change les tendances du dessus qu'au retour d'un autre écran : elles se déplaceraient sous le doigt.
- `views/stone/feeling_search_view.dart` (route `/feelings`, depuis l'accueil) : chercher par effet ressenti ou par
  chakra. Un seul choix à la fois, mot ou chakra, les tendances ne comptant les personnes que nom par nom ; ce qu'une seule
  personne a choisi se trouve aussi, à la différence des tendances. Un chakra dit « Cité par 8 personnes », jamais « sur 20 »,
  et ne se classe donc pas à la part (`rankStonesByChakra`).
- `views/stone/my_feelings_view.dart` (route `/my-feelings`, depuis l'accueil) : « Mes ressentis », ce que j'ai écrit et
  voté, mes corrections et mes approbations, pierre par pierre, puis mes demandes de pierres (`MyFeelingsModel`). Un vote ou une approbation dont le
  texte a été supprimé, masqué ou signalé par moi y reste à retirer, sans ce texte (`Feeling.gone`, `Correction.gone`). «
  Tout effacer » avance un par un, les règles n'acceptant qu'un changement à la fois, et continue si on quitte l'écran ;
  un échec garde ce qui reste.
- `core/viewmodels/feeling_list_model.dart` : voter, signaler, supprimer un ressenti, commun à la fiche et à l'accueil
  (`FeelingCard` marche avec les deux).
- `core/viewmodels/correction_list_model.dart` : approuver, signaler, supprimer, commun à la fiche et à l'accueil
  (`CorrectionCard` marche avec les deux).
- `views/about/about_view.dart` (route `/about`, depuis l'accueil) : « À propos ». Un texte fixe, qui ne lit rien, en deux
  versions : communauté d'exemple ou en ligne (`isSample`). Ce sont des promesses : changer ce qui est publié, gardé sur
  l'appareil, effacé ou modéré, ou charger quelque chose d'un nouveau site = relire cette page. `core/licenses.dart` : le lien de
  chaque licence des photos du catalogue (une licence nouvelle sans lien fait échouer `test/views/about_test.dart`).
- `views/widgets/stones/stone_corrections.dart` : la correction approuvée sous une donnée, et la liste en bas du Résumé ;
  `views/stone/correction_form_view.dart` et `picture_form_view.dart` : les formulaires. `correction_panel.dart` : une correction
  ou une photo proposée, commune à la fiche et à « Mes ressentis ». `CorrectionsSection(pictures: true)` : la même liste, pour
  les photos, dans l'onglet Photos.
- `views/widgets/stones/feeling_panel.dart` : un ressenti à lire, commun à la fiche et à « Mes ressentis ».
- `views/note/` : `NotesView` sert à l'onglet « Notes » du grimoire et à la route `/notes`, qui prend une `Stone` en
  argument pour ne montrer que les notes de cette pierre (ouverte par `StoneNotesButton`, sur la fiche). `NoteFormView`
  demande avant de perdre un texte non enregistré ; `StonePickerView` choisit la pierre à lier.
- `confirmLoss` (`views/widgets/common/confirm_dialog.dart`) : la question à poser avant toute perte de texte ; `UnsavedGuard`
  la pose quand on quitte un formulaire.
- Partout où la communauté dit ce qu'elle ressent : `CommunityNotice` (exemple inventé, pas des conseils de santé).
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés (`trend_bar.dart` : une tendance).
  La fiche a cinq onglets : Ressentis (le premier : le cœur de l'appli), Résumé (renvois « [1] » après chaque donnée),
  Histoires, Photos (crédit), Sources.
- `routes/app_router.dart` : routes nommées. Une fiche a son adresse, `/stones/<id>` (`RoutesNames.stone(id)`, sans argument) :
  elle se recharge et se partage. Sur le web, elle vient après `#` (`…/#/stones/ruby`) : n'importe quel hébergement de
  fichiers suffit, sans règle de réécriture. Changer l'`id` d'une pierre casse les liens déjà partagés.
- Du Résumé d'une fiche aux pierres du même pays, de la même couleur ou famille (`views/widgets/stones/similar_links.dart`) : la liste
  du grimoire déjà filtrée, sur une page à elle avec sa flèche de retour (`StonesListView(filters: …)`).
  - Son adresse porte les filtres : `/stones?pays=Inde`, `couleur=rouge`, `famille=Silicates` (`RoutesNames.stonesWith` et
    `filtersOf`). Elle se recharge et se partage : ne plus renommer ces mots, ni un nom de `StoneColor`. La dureté n'y est pas.
  - Une région ouvre son pays. Ce que la pierre est seule à avoir (un pays sur trois) reste un texte : la liste n'aurait qu'elle.
- D'une fiche à une autre (pierre proche, liste ci-dessus) : `routes/open_stone.dart`, à appeler dès qu'une fiche est dessous. La fiche s'empile, et reçoit en argument les pierres déjà ouvertes dessous
  (`StoneView.previous`). Rouvrir l'une d'elles revient à sa fiche : deux fiches de la même pierre ne se diraient pas leurs votes.
- Ouverte par son adresse, une fiche a sous elle l'accueil et la liste, déjà construits. Un écran se relit donc au retour par
  `BaseView(onReturn: …)` (`routeObserver`), jamais en attendant `Navigator.pushNamed`, qui ne voit que ses propres boutons.

## Sur un écran d'ordinateur, ou un téléphone couché

- `isWideScreen` (`views/widgets/common/wide_screen.dart`) : au moins 900 de large et 500 de haut, donc jamais un téléphone,
  même couché. Seule question à poser pour ranger un écran autrement ; sous ces tailles, rien ne change.
- `isLowScreen` (même fichier) : un téléphone couché, au moins 560 de large et moins de 500 de haut. Une fenêtre d'ordinateur aussi basse
  l'est aussi. La fiche, la liste et les favoris s'y rangent autrement. Fiche : `SideBySide`, sans marges, la photo et ses boutons à gauche (276 au moins, plus
  l'encoche), le texte à droite sur toute la hauteur. Un bouton de plus dans l'en-tête de la fiche = élargir ce minimum.
- Tourner le téléphone, ou changer la fenêtre de taille, garde l'onglet et l'endroit lu, et ne relit rien : les onglets de la fiche
  ont une `GlobalKey` et passent d'une présentation à l'autre sans être refaits.
- Liste : une grille (`StonesListViewWidget`), des cartes de 400 de large au plus. Fiche : `SideBySide` à la place de
  `SlidingPanel`, photo entière à gauche avec son nom dessous, onglets à droite. Les deux partagent les mêmes onglets et le
  même en-tête (`stone_view.dart`).
- Liste et favoris partagent leurs cartes (`StonesSliver`) : sur un téléphone couché, deux ou trois par ligne, 150 px de haut marge
  comprise, hors de l'encoche ; ailleurs, chacun donne les siennes (200 px dans la liste, carrées dans les favoris).
- Tourner le téléphone garde en haut la première pierre visible, pas le même nombre de pixels (`KeepPlace`, autour de la grille, la
  dernière de sa page), et y revient d'un tour à l'autre tant qu'on ne défile pas.
- Favoris couchés : le résumé (`FavoritesSummary`) passe sous les pierres, il prendrait tout l'écran.
- Écrire un ressenti, une note, une correction ou une photo : `FormPage` (`views/widgets/common/form_page.dart`). Couché, le clavier ne laisse qu'une centaine de pixels :
  la croix passe à gauche, le bouton et ce qu'il attend à droite, toujours visibles, et les champs ont toute la hauteur. Tourner le téléphone garde le
  texte et le clavier : les champs doivent rester à la même place dans l'arbre. Un champ n'y défile pas lui-même (`maxLines: null`),
  sinon le doigt n'en sortirait plus. Tests : `lying_forms_test.dart`.
  - `FormColumns` (même fichier) : ces trois colonnes seules, pour un écran qui n'est pas qu'un formulaire. « Pierres demandées » : la flèche,
    le champ et les demandes, le bouton. `StonePickerView` : la croix, le champ, les pierres trouvées à côté au lieu d'être dessous.
    Mes notes (`NotesView`), même sans clavier : la flèche, le champ et « Nouvelle note » (pas de bouton flottant, il cacherait les notes), les notes à côté.
    Dans les trois, le champ garde sa place dans l'arbre, debout comme couché : une `GlobalKey` garde son texte dans Flutter et dans Chromium, mais dans WebKit en
    iPhone, tourner le téléphone le vide (le navigateur reçoit un autre champ). Les tests comparent le nœud lu par un lecteur d'écran, et
    `essai.telephone.js` (`turnTyping`) relit le texte dans WebKit.
    Une liste de résultats a la recherche pour clé : elle reprend du début à chaque lettre, et le moteur web de Flutter 3.50, qui garde le décalage
    d'une liste défilée puis trop courte pour défiler, ne donne plus aux lecteurs d'écran une place fausse.
    Tourner ramène aussi le curseur à l'écran : Flutter ne le fait que si le clavier grandit, et couché il est plus bas.
  - Chercher dans la liste des pierres, couché : la barre se resserre et les propositions se rangent côte à côte (`_SuggestionsRow`), le
    clavier n'en laissant voir qu'une l'une sous l'autre.
  - Ouvrir un écran à champ depuis un champ : fermer d'abord le clavier (`NoteFormView._pickStone`). Sinon, au retour, le premier champ le reprend
    pendant que l'autre le rend ; dans un navigateur, Flutter calcule alors un clavier de hauteur négative et la page reste vide, sans
    aucune erreur. Aucun test Flutter ne le voit, seul `essai.telephone.js`.
- Une page à lire ou à remplir : une colonne au milieu, 640 au plus marges comprises (480 pour l'accueil, la recherche par
  ressenti et la sauvegarde). Toute liste qui défile prend `readablePadding(context, …)` comme marges, qui les rend telles quelles
  sur un téléphone. Des marges, pas une liste étroite : la molette doit défiler même à côté du texte. `NarrowPage` : en plus,
  étroite aussi sur une tablette debout. Les favoris gardent leur grille sur toute la largeur.
- `test/views/wide_screen_test.dart` contrôle les deux présentations, la frontière entre elles, la largeur des pages et la
  molette ; un écran nouveau s'ajoute aussi à `_wideScreens` de `readability_test.dart`.

## Lisible par tous

- `test/views/readability_test.dart` ouvre chaque écran (`_screens` : y ajouter tout écran nouveau) sur un téléphone, sur un petit
  avec le texte doublé, et couché (la fiche, la liste, les favoris, les notes, les formulaires et le choix d'une pierre, aussi en texte doublé et au clavier). Il contrôle le contraste (WCAG AA : 4,5 pour 1, 3 pour un grand texte ou une icône),
  les textes coupés, la taille (44 px) et le nom des boutons, et au moins un titre par écran. Il mesure le contraste sur
  l'écran dessiné, avec des photos toutes blanches (`test/support/readability.dart`). Pas contrôlés : ce qui est
  désactivé, le texte tapé dans un champ, les bordures.
- Couleurs : `views/widgets/common/palette.dart`. Le rose est clair, donc avec un texte `Palette.night` dessus
  (`colorScheme.onSecondary`), jamais blanc. Texte secondaire : `Palette.soft`, pas `Colors.white70` (trop pâle sur un
  panneau). Sur une photo : `PhotoCaption` pour un texte, `PageHeader.button` pour un bouton.
- Titres : `Heading`, pas un `Text` en gras : un lecteur d'écran saute de l'un à l'autre. Attente : `Loading`. Étiquette d'un
  champ : `label: FittingLabel(…)`, pas `labelText`, que Flutter coupe en grand texte ; donner aussi `helperMaxLines`, `errorMaxLines`.
- `StoneImage` se tait pour un lecteur d'écran, sauf avec `label`. Un bouton répété dans une liste dit aussi sa pierre
  (`FavoryButton.stoneTitle`).
- `SlidingPanel` : faire défiler son contenu au doigt l'agrandit, tirer encore une fois en haut le réduit ; ni la molette ni `ensureVisible`.
- `SteadySliver` (`views/widgets/common/steady_sliver.dart`) : un bloc qui change de hauteur sans déplacer ce qui le suit. Les tendances
  d'une fiche y sont : elles arrivent parfois 4 s après un vote, et poussaient la carte votée hors de l'écran.
- Envoyer un formulaire : `FocusManager.instance.primaryFocus?.unfocus()` d'abord, sinon le clavier du téléphone revient sur la réponse ; et
  le bouton dit « Publication… » ou « Envoi… ».
- `SlidingPanel.caption` : ce qui se pose sur la photo, dans la place que le panneau laisse ; elle suit son ouverture.
- `main.dart` : sur le web, le lecteur d'écran est servi d'office (sinon il faut trouver un bouton caché, en anglais), et
  les mots de Flutter lui-même sont en français (`french_localizations.dart` : une seule langue, pour le poids).

## Au clavier

- `KeyboardSupport` (`views/widgets/common/keyboard_support.dart`), posé une fois autour de l'appli par `main.dart` : rien à
  prévoir écran par écran. Il entoure ce qui est choisi (`FocusRing`, dès une touche de déplacement, jusqu'au premier appui),
  ferme un formulaire plein écran avec Échap (toute route `fullscreenDialog`), et fait défiler la page avec les flèches,
  Page, Début et Fin. Échap ne quitte pas une page ordinaire.
- `readability_test.dart` fait aussi le tour de chaque écran avec Tab (`test/support/keyboard.dart`) : tout ce qui se choisit
  est entouré, pas recouvert, et rien n'est sauté. Un élément qu'une liste a jeté puis reconstruit est reconnu à son nom et à sa place. `keyboard_test.dart` : ordre, Échap, recherche, défilement.
- Une liste se parcourt en entier avant ce qui l'entoure (`KeyboardScrollBehavior`). Dans le grimoire, les onglets du bas
  viennent d'abord, sinon il faudrait passer 300 boutons pour en changer.
- Formulaire à remplir : `UnsavedGuard` autour, et une croix qui appelle `Navigator.maybePop` (pas `pop`, qui ne demande rien).
- Dans un navigateur, ce qui s'ouvre par-dessus la page (infobulle, propositions) change l'ordre de ce que reçoit un lecteur
  d'écran ; Flutter déplace alors la page elle-même, et le champ choisi ne l'est plus : la suite de ce qu'on tape se perd. Vu avec
  l'infobulle du bouton de recherche, que taper ferme donc (`StoneSearchBar`). Aucun test Flutter ne le voit, seul un navigateur.
- Dans un navigateur, Flutter a d'autres raccourcis qu'en test (`_defaultWebShortcuts`) : essayer là aussi. Chromium
  (Playwright) lit l'élément choisi dans `document.activeElement`, grâce aux noms donnés au lecteur d'écran.

## À savoir

- Icônes (web, Android dont l'adaptative, iOS) : toutes faites par `node tool/icones.mjs` d'après `assets/images/logo.png`,
  sur fond blanc (le bleu marine du logo disparaîtrait sur celui de l'appli). Ne pas les retoucher à la main :
  changer le script ou le logo, le relancer, puis `test/icons_test.dart` (tailles, transparence, zones sûres).
- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
- Aucun projet Firebase n'existe encore : la version livrée garde les ressentis écrits sur l'appareil. L'ancienne version
  Firebase (2019) est dans l'historique git (`bc5c1d5`).
- Limite connue : trois comptes anonymes d'une même personne suffisent à masquer un ressenti, ou à approuver une correction. En cas d'abus, le projet prévoit
  d'exiger une connexion Google pour écrire.
- Tests du dépôt en ligne : `MemoryFirestore` (`test/support/fake_firestore.dart`), pas `FakeFirebaseFirestore`, dont les
  transactions ignorent `merge`. Cette base ne connaît pas les règles. Elle garde aussi les tris d'une requête à l'autre
  sur un même objet collection : en demander un neuf par requête.
- `test/core/catalog_test.dart` contrôle le vrai catalogue (au moins 190 pierres, champs remplis, sources, photos libres
  et présentes) ; `test/views/catalog_views_test.dart` ouvre chaque fiche sur un petit écran.
- Tests : les écrans se testent sur `test/support/sample_catalog.dart` (5 fiches d'exemple), pas sur le vrai catalogue ;
  `test/support/fake_data.dart` donne un stockage en mémoire (`useMemoryStore()`, avant `setupLocator()`), un catalogue
  au choix (`FakeBundle`), un stockage en panne (`FlakyUsers`) et des ressentis ou des notes en panne (`FlakyFeelings`,
  `FlakyNotes`) ;
  finir par `locator.reset()`. De même `FlakyCorrections`, `FlakyRequests`, `sample_corrections.dart` et `sample_requests.dart`.
- Pas de `Future` créé d'avance dans un dépôt (`Future.value()` en champ) : attendu depuis `testWidgets`, il bloque.
- `StoneImage` accepte une adresse web ou un chemin `assets/…`.
- Wikipédia limite vite les lectures automatiques (erreur 429) : espacer les requêtes de quelques secondes.
