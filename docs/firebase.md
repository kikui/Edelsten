# La communauté en ligne (Firestore)

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Dépôt des ressentis et connexion

- `core/repositories/firebase_feeling_repository.dart` : la version en ligne (Firestore, offre gratuite Spark : ni Cloud
  Functions, ni Storage). `firebase_setup.dart` la choisit si les valeurs `FIREBASE_…` sont données à la compilation
  (`firebase/config.example.json` ; `firebase/config.json` est ignoré par git) ; sans elles, la communauté d'exemple, et
  rien n'est contacté. À moitié données : l'appli refuse de démarrer.
  - `trends/all` : les tendances de toutes les pierres, 1 lecture, puis rien pendant une minute sauf si j'écris. Demandées deux fois en
    même temps (une page ouverte par son adresse et l'accueil dessous), elles ne se lisent qu'une fois (`_readingTrends`). Une fiche en
    coûte 32 au plus : les 20 ressentis les plus votés, les 10 derniers seulement s'il y en a 20 ou plus (sinon chacun
    serait compté deux fois), le mien, ma voix. Lecture toujours sur le serveur : hors ligne, le cache dirait « aucun ».
    Elles se lisent sans le SDK (`OnlineConnection.read`, `readDirectly` dans `firebase_setup.dart`) : une demande ordinaire, dès que
    l'appli démarre. Le SDK se charge derrière, pour la suite, et prend le relais si elle échoue. Un autre document que les règles laissent lire
    à tous peut passer par là ; une liste, ou ce qui demande un compte, non.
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

## Règles de sécurité

- `firebase/firestore.rules` : seules garantes des comptes, puisqu'il n'y a pas de serveur ; elles vérifient les trois
  documents ensemble (`getAfter`). Changer ce que le dépôt écrit = changer les règles et `firestore.test.js`. Ajouter une
  pierre, un mot ou un chakra = l'ajouter aussi dans les règles (`test/core/firebase_feelings_test.dart` échoue sinon) et les republier.
  Firestore refuse un envoi au-delà de 1 000 opérations dans les règles, et un appel de fonction par mot y mène vite : d'où
  `areAdded` et `areRemoved`, écrits en entier, et un décompte vérifié une seule fois, par la règle des tendances. Mesuré le
  30/12/2026 sur l'émulateur : de la place pour au moins 14 noms de plus que les 21 actuels, moins de 28. Le test « tous les
  mots, tous les chakras » est le pire cas : le garder à jour.

## Offre gratuite épuisée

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

## État du projet

- Aucun projet Firebase n'existe encore : la version livrée garde les ressentis écrits sur l'appareil. L'ancienne version
  Firebase (2019) est dans l'historique git (`bc5c1d5`).
