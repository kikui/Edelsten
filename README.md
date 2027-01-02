# Edelsten

![Les principaux écrans d'Edelsten sur un téléphone](docs/apercu.jpg)

La communauté montrée est un exemple inventé. Les photos des pierres viennent de Wikimedia Commons : auteur et licence de chacune dans
`assets/data/stones.json`. Planche refaite par `sh tool/ecrans.sh`.

## Edelsten : pierre précieuse en Norvégien

### Descriptif projet

Cette application a pour but de référencer un catalogue de pierres précieuses et semi-précieuses.
Comme pour wikipédia, la communauté améliore son contenue et sa fiabilité.
Edelsten sera composée de deux sections :

- une liste de pierres,
- une partie "personnelle" où l'utilisateur pourra éditer ses articles sur le thème des pierres, et ses ressentis.

Il y aura une barre de recherche pour trouver une pierre selon plusieurs paramètres : le nom, la couleur, l’aspect, l’effet, la typologie moléculaire, la propriété recherchée.

L’application prendra la forme d’un grimoire. Pour chaque pierre il y aura un premier aperçu sur le grimoire, avec une image de la pierre à l’état brut, son nom en gros et une rapide description.

Ensuite, pour compléter le grimoire, une section sera dédier à l'utilisateur où il en aura la pleine propriété, où il pourra écrire ses notes, ses propres pages du grimoire, un coin où il peut écrire ses pensées, ses constatations, ses formules, ses expériences. L'utilisateur aura la possibilité de connecter l'application à son compte google drive, pour sauvegarder ses pages du grimoire sur le cloud.

### Descriptif technique

#### système d'authentification

- firebase
- des rôles (administrateur / utilisateur)

#### système de recherche de pierres

- autocomplétion
- filtrage par caractéristique

#### affichage des pierres

- L’apparence brut,
- Les apparences dérivés (polie, collier, bague),
- Les propriétés de la pierre,
- Les chakras sur lesquels la pierre agit (chakras du cœur, de la gorge, etc…),
- L’expérience ressentie avec chaque pierre,
- L’étymologie du nom,
- La provenance de la pierre, les mines, où en trouver en nature
- L’histoire de la pierre (Son utilisation dans certaine tribu/civilisation),
- Sa dureté
- Etc...

#### système de gestion de la communauté

- gestion des commentaires sur une pierre
  - commentaire débattre / partager
  - commentaire constructif pour l'article
- système de votes
- remonter les informations aux administrateurs pour modification de l'article
- un administrateur peut créer un article non existant pour le publier

#### espace personnel

- ajouter la pierre dans ses favoris
- espace d'édition personnel (prise de note libre)
  - possibilité de lier à un tag d'un article (possibilité de le rendre public => ajout aux commentaires)
  - organisation libre de son espace personnel sous forme de dossier / fichier
  
### Fonctionnalités futures

L'application proposera des anecdotes, des petites comptines, des histoires qui font réfléchir/méditer, ou encore des références à des films ou des livres en fonction des recherches effectuées. Une phrase du jour, composée de bonnes paroles,de citations ou encore d'expressions de films, auteurs et acteurs apparaîtra sur la page d'accueil.

Enfin, on pourra accéder à un dictionnaire de langage dans le but de comprendre la définition de certains mots "techniques" comme chakras, multi-dimensions, auras, univers, etc.

# Lancer l'application

Il faut le [Flutter stable actuel](https://docs.flutter.dev/get-started/install) (3.50 ou plus).

```sh
flutter pub get
flutter run -d chrome                         # ou un téléphone branché
sh tool/tester.sh                             # tests touchés par les changements (--tout : tous)
flutter analyze                               # doit rester sans remarque
flutter build web --no-web-resources-cdn      # version web dans build/web
```

Pour mettre en ligne ailleurs que chez Firebase, compiler plutôt avec `flutter build web --wasm --web-content-hash` : le moteur de Flutter et la
police viennent alors des serveurs de Google, et une première ouverture ne prend qu’environ 1,3 Mo à l'hébergeur au lieu de 3.
Ajouter `--web-define=SITE_ADDRESS=https://…/` (l'adresse du site, `/` final compris) pour que l'aperçu d'un lien partagé ait son image.
Chez Firebase, une commande fait tout : voir « Mettre en ligne chez Firebase ».

La liste se cherche par nom, avec des suggestions pendant la frappe, malgré une faute (« amethiste ») ou par un autre nom courant
(« schorl » pour la tourmaline noire), et se filtre par couleur, dureté et famille.

Le catalogue compte 250 pierres. Sur chaque fiche, chaque donnée renvoie à la page d'où elle vient (onglet « Sources »).
Les textes sont rédigés d'après Wikipédia et le Wiktionnaire et se partagent sous licence
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/deed.fr). Les photos viennent de Wikimedia Commons, chacune
sous sa licence libre, avec son auteur dans la fiche et dans `assets/data/stones.json`. Les listes en montrent une version
réduite, sous la même licence, faite par `sh tool/vignettes.sh` : à relancer quand une photo change.

Chaque pierre a son adresse web (`…/#/stones/ruby` pour le rubis) : on peut recharger sa fiche ou en envoyer le lien.
« Partager », sur la fiche, ouvre le partage du téléphone ; sur un ordinateur, il copie l'adresse. Une version pour Android ou
iOS ne connaît pas l'adresse web de l'appli : la donner à la compilation (`--dart-define=WEB_ADDRESS=https://…`), sinon le
bouton n'y est pas.

Dans une messagerie ou un réseau social, l'adresse de l'appli montre son nom, une phrase et une image (`web/partage.jpg`, refaite
par `sh tool/apercu.sh`). Sur le site publié, « Partager » donne une adresse propre à la pierre (`…/pierre/ruby.html`) : l'aperçu
montre son nom et sa photo, avec l'auteur et la licence, et le lien ouvre sa fiche. Ces pages sont faites à la publication, par
`node tool/pages.mjs`. Une version pour Android ou iOS les utilise avec `--dart-define=STONE_PAGES=true`.

Sur chaque fiche, l'onglet « Ressentis » montre ce que d'autres ressentent avec la pierre : on dit le sien (des mots d'une
liste commune, plus un texte libre) et on vote « pareil pour moi ». On peut aussi y citer les chakras sur lesquels la pierre
agit pour soi : les plus cités se montrent là, jamais parmi les faits de la fiche. La communauté livrée est un exemple inventé
(`assets/data/sample_feelings.json`) ; ce qu'on écrit reste sur l'appareil. Ce sont des impressions personnelles, pas des
conseils de santé.

Personne ne relit : une insulte, une adresse mail, un lien ou un numéro de téléphone empêche de publier. « Signaler » fait
disparaître un ressenti pour soi, et pour tout le monde après 3 signalements de personnes différentes.

En bas de l'onglet « Résumé », on propose une correction : la donnée, ce qu'il faudrait lire, et la page qui le dit, sur un
site de référence (Wikipédia, Mindat…). On approuve celles des autres ; à 3 approbations, une correction se montre sur la
fiche, sous la donnée livrée. De la même façon, on propose un autre nom pour une pierre : approuvé, il se montre sur sa fiche,
et la recherche la trouve par lui. Le même filtre et les mêmes signalements s'appliquent. Les corrections livrées
(`assets/data/sample_corrections.json`) ont des pseudos et des approbations inventés.

En bas de l'onglet « Photos », on propose de même une photo de Wikimedia Commons en collant son lien ; l'appli y lit l'auteur
et la licence, et n'accepte que les licences libres qui ne demandent qu'un crédit. À 3 approbations, la photo rejoint celles
de la fiche. L'image reste chez Commons, d'où chaque appareil la charge.

Les ressentis les plus partagés ressortent en tendances (« Calme, 12 personnes sur 20 ») : les trois premiers sur chaque
fiche, et les cinq pierres qui rassemblent le plus de monde dès l'accueil. Écrire un ressenti et voter comptent pareil,
une fois par personne.

Une fiche montre d'abord trente ressentis au plus : les vingt plus votés et les dix derniers. « En voir d'autres », en bas
de la liste, en ajoute dix, ou ceux qui parlent de la tendance qu'on a touchée.

Sous les ressentis d'une pierre, jusqu'à trois pierres au ressenti proche, avec les mots en commun, mènent d'une fiche à
l'autre.

« Les derniers ressentis », sur l'accueil, montre les plus récents, toutes pierres confondues : on y vote « pareil pour moi »
ou on les signale sans ouvrir chaque fiche.

« Comparer », en haut d'une fiche, met deux pierres côte à côte : ressentis et chakras les plus partagés, couleurs,
dureté, famille et provenance, avec ce qu'elles ont en commun.

« À approuver », en bas de l'accueil, réunit les corrections et les photos les plus récentes qui attendent encore des
approbations, toutes pierres confondues : on les approuve ou les signale sans ouvrir chaque fiche.

« Chercher par ressenti », sur l'accueil, fait le chemin inverse : on choisit un effet (calme, courage, sommeil…) et les
pierres où le plus de personnes l'ont ressenti viennent d'abord. On peut aussi y choisir un chakra, d'après ceux que la
communauté cite.

« Mes ressentis », sur l'accueil, réunit pierre par pierre ce qu'on a écrit et les « pareil pour moi » qu'on a donnés,
ainsi que les corrections et les photos proposées, et les approbations, à effacer un par un ou tous d'un coup.

Sur l'accueil, une phrase du jour sur les pierres ou la nature, tirée de 41 citations du domaine public livrées avec
l'appli (`assets/data/quotes.json`). L'auteur et l'œuvre ouvrent la page de Wikisource où elle a été lue.

« À propos », sur l'accueil, dit ce qui est publié et ce qui reste sur l'appareil, comment tout effacer, comment marche la
modération, d'où viennent les textes et les photos, et sous quelles licences. Ce qu'elle dit de la publication change selon
que la communauté est l'exemple livré ou en ligne.

Dès deux pierres en favori, l'onglet « Favoris » dit les ressentis et les chakras qui reviennent de l'une à l'autre, d'après
les tendances de la communauté.

L'onglet « Notes » du grimoire garde des notes libres, liées à une pierre si on veut ; celles d'une pierre s'ouvrent aussi
depuis sa fiche. Elles restent sur l'appareil et ne sont jamais publiées ; « Partager la note »
en envoie une seule, avec le nom de sa pierre, par le menu du téléphone, ou la copie sur un ordinateur. Dès deux notes, on y cherche
par un mot du texte ou par un nom de la pierre (« schorl » pour la tourmaline noire), malgré une faute dans ce nom et sans tenir compte des accents.

« Les sauver ou les reprendre », sous les notes, met les notes et les favoris dans un fichier, à ouvrir sur un autre
appareil : ce qui y manque s'ajoute, rien n'est remplacé, et une note changée des deux côtés est gardée en deux versions.
L'appli n'envoie ce fichier nulle part. Il n'est pas chiffré.

Après une première visite, la version web s'ouvre sans réseau (en `https`, compilée avec `--web-content-hash`) : catalogue,
fiches, favoris et notes, avec les photos déjà vues. Une petite image des autres pierres se garde peu à peu, 60 par jour de visite : sans réseau, elles se montrent un peu floues. La communauté en
ligne, elle, a besoin du réseau : les écrans le disent, et se relisent seuls quand il revient.

Rien à configurer : le catalogue est livré avec l'application (`assets/data/stones.json`) et les favoris et les notes
restent sur l'appareil. Ni compte, ni serveur.

## Partager les ressentis en ligne (facultatif)

Avec un projet Firebase (l'offre gratuite Spark suffit), les ressentis, les votes et les corrections sont partagés entre tous :

1. dans la console Firebase, créer une base Firestore et activer la connexion anonyme ;
2. publier les règles de sécurité et les index, sans lesquels les fiches restent illisibles : depuis `firebase/`,
   `npx firebase deploy --only firestore --project <identifiant>` ;
3. copier `firebase/config.example.json` en `firebase/config.json` et y mettre les valeurs du projet (ce fichier ne va
   jamais dans git) ;
4. ajouter `--dart-define-from-file=firebase/config.json` à `flutter run` ou `flutter build`.

On publie avec un simple pseudo, sans mot de passe : un compte anonyme est créé au premier ressenti ou au premier vote. Une
personne ne compte qu'une fois par pierre, et peut supprimer ses textes depuis le même appareil. Les règles se testent sur
l'émulateur Firestore (Java 25 ou plus) :

```sh
cd firebase
npm ci
npm test
```

## Mettre en ligne chez Firebase

Une fois le projet créé et `firebase/config.json` rempli (ci-dessus, étapes 1 et 3), se connecter une première fois :

```sh
cd firebase
npm ci
npx firebase login --no-localhost
```

Puis, à chaque version :

```sh
sh tool/publier.sh
```

La commande teste l'appli et les règles, compile, vérifie le site sur l'émulateur, publie les règles, les index et le site
(`https://<identifiant>.web.app`), puis le vérifie en ligne. Si une étape échoue avant la publication, rien n'est publié.
`sh tool/publier.sh --essai` fait tout sauf publier, sans projet ni compte. Il faut Java 25 ou plus
(`sh firebase/installer-java.sh`).

L'offre gratuite donne 10 Go de téléchargements par mois, soit environ 8 000 premières visites. Au-delà, Firebase coupe le site
jusqu'au mois suivant. Dans la console, limiter le nombre de versions gardées évite de remplir les 10 Go de stockage.
