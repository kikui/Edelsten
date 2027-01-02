# Le catalogue, ses sources et ses photos

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Ajouter ou corriger une pierre

- `assets/data/stones.json` : le catalogue livré (270 pierres), une liste d'objets aux champs de `Stone` (`id` en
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
- L'essai de bout en bout (`firebase/essai.parcours.js`) compte des pierres du vrai catalogue (les 4 de Thaïlande, « Voir 4 pierres ») :
  après un ajout, le passer (`npm run essai`).
- Sources : chaque fiche a ses `sources` (`title`, `url` de la version lue avec `oldid`, `fields` qu'elle affirme) ;
  chaque histoire pointe par `source` vers une de ces adresses. Les champs de `Stone.sourcedFields` doivent tous en
  avoir une. Ne rien écrire de mémoire : ajouter une pierre = lire ses pages, écrire ce qu'elles disent, les citer.
  Une donnée absente en français et en anglais (la dureté d'une roche) se trouve souvent dans une autre Wikipédia ; le titre
  de la source reste en lettres latines (« Shungite (Wikipédia en russe) »). Relire ensuite les fiches contre leurs pages.
  - `brain-atelier node node tool/relire.mjs --de 1 --a 270` (rangs du catalogue) : télécharge les pages citées en texte dans
    `build/relire/` (quelques minutes, Wikipédia refusant souvent : la relance reprend où elle s'est arrêtée) et liste les
    suites de 5 mots reprises des pages en français. Noms propres et expressions techniques restent. L'outil ne juge pas le
    fond : chaque affirmation se vérifie en lisant la page (les 150 premières fiches l’ont été le 31/12/2026, les 80 suivantes le 01/01/2027, puis encore le 02/01).
    L'outil ne voit que les pages en français : une phrase traduite mot à mot d'une page en anglais, allemand ou italien lui échappe, et c'était
    la faute la plus fréquente des 80 dernières. Comparer aussi chaque `fields` à la page : deux pages donnent souvent deux duretés.
    Fautes les plus fréquentes : phrase reprise à un ou deux mots près, « souvent », « depuis l'Antiquité » ou « chimiste »
    que la page de l'histoire ne dit pas. Tests : `firebase/relire.test.js` (`node --test relire.test.js`, sans émulateur).
- Autres noms (`otherNames`, facultatif, 183 noms pour 125 pierres au 02/01/2027) : ceux qu'on taperait pour la trouver, affichés dans le Résumé.
  - Chacun est écrit dans une page de la fiche, qui porte alors `otherNames` dans ses `fields`, et y nomme bien cette pierre : pas une variété,
    une roche voisine, ni un objet (« pierre à fusil » pour le silex). Jamais le titre d'une autre fiche (`catalog_test.dart`).
  - `brain-atelier node --rapide node tool/noms.mjs` vérifie que les pages les écrivent (quelques secondes : l'API rend 50 versions par demande, sans
    le 429 de `relire.mjs`). `--toutes` télécharge les pages de toutes les fiches dans `build/noms/`, pour y chercher d'autres noms. Il ne juge
    pas le sens : lire la phrase. Tests : `firebase/noms.test.js`.
  - Un nom introuvable dans Wikipédia : chercher dans Wikisource, espace « Page: » (`srnamespace=104`), les dictionnaires et revues d’avant 1930
    (Larousse, Buffon, Revue des Deux Mondes…). Citer la page numérisée (`Page:….djvu/N`), pas l’article : celui-ci n’a que des renvois, sans texte.
  - Un nom anglais sert s’il a les mots qu’on taperait : « Inca Rose » répond à « rose inca ».
  - `says()` passe aussi quand la page donne le nom à autre chose (« Saponite (pierre à savon) » sur la page Stéatite) : la source à citer est
    celle dont la phrase parle de la pierre.
  - Cherché sans page en français qui le dise : pierre de cannelle (hessonite ; seulement « cinnamon stone » en anglais).
- Wikipédia limite vite les lectures automatiques (erreur 429) : espacer les requêtes de quelques secondes.

## Photos

- Chercher une photo : la recherche de Wikimedia Commons répond souvent « too busy » ; patienter et réessayer, ou lister
  une catégorie (`generator=categorymembers&gcmtitle=Category:…` avec `prop=imageinfo`), ou prendre les images des articles de
  Wikipédia (`prop=images`). Une erreur `cirrussearch-too-busy-error` arrive avec un code 200 : zéro résultat n’est pas « rien ».
  Télécharger une taille que Commons propose déjà (960, 1280 px) : les originaux sont vite refusés. Un refus (429) dit combien attendre
  dans `retry-after` (600 s au plus vu) : insister avant ne sert à rien. La plupart des photos de Rob Lavinsky font moins de 960 px, donc des originaux : les prendre en dernier. La fiche s’ouvre sur la photo en
  plein écran : un petit objet sur un grand fond uni s’y voit mal, préférer une pierre qui remplit le cadre.
- Photos : `assets/images/stones/<id>.jpg` (960 px au plus), licence libre seulement (CC0, domaine public, CC BY,
  CC BY-SA), avec `author`, `license` et `url` dans `pictures`. Une licence nouvelle : son lien dans
  `lib/core/licenses.dart`. Ajouter ou changer une photo = relancer
  `sh tool/vignettes.sh` (ffmpeg), 2 min, qui refait `assets/images/thumbnails/<id>.webp` (640 px) et
  `assets/images/miniatures/<id>.webp` (carré de 192 px au centre de la photo, 4,6 ko : 64 points à 3 pixels par point ; qualité choisie photo par photo, voir plus bas). Une petite carte
  (`_StoneCard` : accueil, recherche par ressenti, pierres proches) prend `Stone.miniature` ; tout autre endroit en petit ou en liste, `Stone.thumbnail` ; seules la fiche et ses photos prennent la photo entière (`defaultPicture`).
  Une vignette pèse 80 ko au plus : une pierre très grenue (basalte) demande une photo moins large, 600 px. Une photo recadrée le dit dans `author`.
  L’atelier n’a pas ffmpeg : `tool/vignettes.sh` y échoue.
  Nuummite : pas encore de photo libre utilisable sur Commons au 01/01/2027 (150 px, ou une lame vue au microscope). Padparadscha : la seule photo assez grande est d’un rouge orangé trompeur.
  Jaspe dalmatien : des photos, mais les pages se contredisent (jaspe ou granite) et aucune ne donne sa dureté ; verre aventuriné : dureté sans source. À rechercher avant de les ajouter.
  Forstérite : les photos libres assez grandes montrent des péridots (doublon avec leur fiche) ; les cristaux de l’Eifel sont sous une licence absente de
  `licenses.dart`.
  Ammonite, porphyre, opalite : des photos, mais aucune page lue au 02/01/2027 ne donne leur dureté (ni les couleurs de l’ammonite).
  Une photo ne se télécharge que construite : garder les listes de pierres en `ListView.builder` ou `GridView.builder`.
- Crédits : `author` reprend le nom que la page demande quand elle en demande un (« Rob Lavinsky,
  iRocks.com »), sinon son auteur. Une page qui renvoie au bot d’import (« Original uploader ») donne le nom plus bas, dans sa source.
  Deux pierres ne montrent jamais la même photo (`catalog_test.dart`) : le nom du fichier sur Commons nomme parfois l’espèce voisine.
- Relire les crédits : `brain-atelier node node tool/credits.mjs` (auteur, licence, photo disparue ou contestée, et une petite
  copie de chaque image dans `build/credits/images/` à comparer avec la nôtre ; `--sans-images` en 15 s). Une ligne listée
  se juge en lisant la page : un nom écrit autrement n’est pas une faute (au
  01/01/2027, les 210 relues : neuf lignes de ce genre, dont le rubis et la howlite, nommés d’après le texte de leur page).
- Qualité des miniatures, réglée le 01/01/2027 (0,97 Mo pour 210 au lieu de 1,18, soit 18 % de moins ; la plus lourde passe de 12,6 à 10,2 ko) :
  `tool/vignettes.sh` essaie 50, 55, 60 puis 70 et garde la première fidèle au modèle sans perte (SSIM de la lumière, 0,94). 158 photos
  restent à 50 ; 29 demandent 70, comme avant. Les 32 les plus changées, comparées avant et après à leur taille et au double : pas de différence.
  - Écarté : une qualité plus basse pour les pierres grenues (30 : la mimétite et la tanzanite se ternissent, et le SSIM de la lumière ne
    le voit pas) ; 50 pour toutes (0,93 Mo, mais le rubis et la tourmaline melon d'eau perdent leur grain) ; 160 px (moins de 3 pixels par point).
- `StoneImage` accepte une adresse web ou un chemin `assets/…`.

## Communauté d'exemple et phrases du jour

- `assets/data/sample_feelings.json` : la communauté d'exemple, entièrement inventée (au moins un ressenti par pierre), un
  objet `id de pierre → liste de ressentis` (`author`, `words`, `text`, `date`, `votes`). Un pseudo n'écrit qu'une fois
  par pierre : `pierre/pseudo` sert d'identifiant aux votes, ne plus le changer.
- `assets/data/quotes.json` : les 41 phrases du jour, mot pour mot (orthographe d'origine comprise), avec `author`, `work`
  et `url` : la page de Wikisource lue, avec `oldid`. Domaine public seulement, traducteur compris (mort depuis plus de
  70 ans ; pas les traductions faites par des contributeurs de Wikisource). « / » sépare deux vers, « … » au bord ou « […] »
  marque une coupe, 200 caractères au plus, jamais deux fois de suite le même auteur (`test/core/quotes_test.dart`).
  Jamais de citation de mémoire : la retrouver dans la page, puis la copier.
- `core/repositories/quote_repository.dart` : la phrase du jour, la même pour tous : une par date, dans l'ordre du fichier.
  Ajouter une citation décale donc celle du jour. `now` se remplace dans les tests.
