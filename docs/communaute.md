# Ressentis, tendances, corrections, demandes

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Ressentis et chakras

- `core/models/feeling.dart` et `feeling_word.dart` : un ressenti = un ou plusieurs mots de la liste commune
  `FeelingWord` (ne plus renommer un nom d'enum : les données le gardent), plus un texte libre facultatif. Un seul par
  personne et par pierre, pour que les tendances comptent des personnes. Il se supprime et se réécrit, sans « modifier ».
- `core/models/chakra.dart` : les sept chakras, facultatifs dans un ressenti (`Feeling.chakras`). Une croyance : ils se montrent
  avec les ressentis, jamais parmi les faits ni dans `stones.json`. Un vote compte aussi pour eux. En tendances
  (`StoneTrends.sharedChakras`), sans « sur 20 personnes » : ceux qui n'en citent pas n'ont pas dit non. En ligne, ils sont
  comptés avec les mots (`trends/all`, `choices`) : aucun nom ne doit être à la fois un mot et un chakra.
- `core/repositories/feeling_repository.dart` : le contrat des ressentis et des votes, seul connu des écrans.
  `SampleFeelingRepository` le remplit avec la communauté d'exemple, plus mes ressentis et mes votes gardés sur
  l'appareil. `isSample` fait dire aux écrans que la communauté est inventée.
- Partout où la communauté dit ce qu'elle ressent : `CommunityNotice` (exemple inventé, pas des conseils de santé).
- `core/viewmodels/feeling_list_model.dart` : voter, signaler, supprimer un ressenti, commun à la fiche et à l'accueil
  (`FeelingCard` marche avec les deux).
- `views/widgets/stones/feeling_panel.dart` : un ressenti à lire, commun à la fiche et à « Mes ressentis ».

## Modération

- Modération, sans personne pour relire :
  - `core/text_filter.dart` (`TextProblem.of`) : ce qui empêche de publier (insultes, mails et « @ », liens, téléphones). Le
    formulaire l'affiche sous le champ ; les règles Firestore refusent les mêmes motifs, recopiés tels quels
    (`test/core/text_filter_test.dart` échoue sinon, et le dit). Les insultes maquillées (« c0nnard », « p.u.t.e ») ne sont vues
    que par l'appli. Ajouter un mot : dans le motif, dans les règles et dans `firebase/moderation.examples.json`, lu par les
    deux suites de tests ; ce fichier garde aussi des phrases ordinaires qui doivent passer. Dans le doute, laisser passer.
  - « Signaler » (`FeelingRepository.report`) : une fois par personne, sans retour. Je ne vois plus ce que j'ai signalé ; à
    `Feeling.maxReports` (3) personnes, plus personne ne le voit, sauf son auteur, à qui la fiche le dit. Ses mots
    comptent encore dans les tendances : ils viennent de la liste commune.
- Limite connue : trois comptes anonymes d'une même personne suffisent à masquer un ressenti, ou à approuver une correction. En cas d'abus, le projet prévoit
  d'exiger une connexion Google pour écrire.

## Tendances et recherche par ressenti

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
- `views/stone/feeling_search_view.dart` (route `/feelings`, depuis l'accueil) : chercher par effet ressenti ou par
  chakra. Un seul choix à la fois, mot ou chakra, les tendances ne comptant les personnes que nom par nom ; ce qu'une seule
  personne a choisi se trouve aussi, à la différence des tendances. Un chakra dit « Cité par 8 personnes », jamais « sur 20 »,
  et ne se classe donc pas à la part (`rankStonesByChakra`).

## Corrections et photos proposées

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
- `core/viewmodels/correction_list_model.dart` : approuver, signaler, supprimer, commun à la fiche et à l'accueil
  (`CorrectionCard` marche avec les deux).
- `views/widgets/stones/stone_corrections.dart` : la correction approuvée sous une donnée, et la liste en bas du Résumé ;
  `views/stone/correction_form_view.dart` et `picture_form_view.dart` : les formulaires. `correction_panel.dart` : une correction
  ou une photo proposée, commune à la fiche et à « Mes ressentis ». `CorrectionsSection(pictures: true)` : la même liste, pour
  les photos, dans l'onglet Photos.
- Autres noms proposés : une `Correction` sur `StoneField.otherNames` (mêmes avis, règles, « À approuver » et « Mes ressentis »), `value`
  étant le nom, de 2 à 40 caractères, mêmes lettres qu'une demande de pierre (`StoneRequest.clean` change l'apostrophe courbe en droite).
  Un par personne et par pierre. Il s'ajoute : tous les approuvés se montrent sous « Autres noms », jamais parmi les noms sourcés.
  - Le formulaire refuse un nom que la pierre porte déjà, qui est celui d'une autre pierre du catalogue, ou déjà proposé
    (`CorrectionsModel.nameProblem`). Les règles ne connaissent pas le catalogue : `core/community_names.dart` (`usableNames`) écarte à la
    lecture les noms pris.
  - La liste et les favoris les lisent à l'ouverture du champ, les notes à la première lettre, jamais avant
    (`NamedStones`, `CorrectionRepository.getAdoptedNames`). Le choix d'une pierre (comparer, lier une note) seulement quand aucun nom du
    catalogue ne contient ce qui est tapé : comparer ne doit rien lire (`essai.parcours.js`). Une fois lus, ils sont dans `Stone.communityNames`, et la recherche compare
    `Stone.searchNames`. Illisibles, elle s'en passe sans le dire.
  - En ligne : une requête sur le groupe de collections `corrections` (`field`, `hidden`, `approvals`, son index), 100 au plus, une lecture
    par nom approuvé (une s'il n'y en a aucun), puis rien pendant une heure, sauf si j'approuve, signale ou supprime un nom. La règle du
    groupe n'accorde plus de 10 documents qu'à cette liste-là.
  - Un nom signalé une fois me disparaît de la fiche, mais la recherche peut encore s'en servir après avoir rechargé l'appli : relire mes
    avis coûterait une lecture par pierre. Trois signalements le retirent à tous.
  - Les pierres demandées (`StoneRequest.idsFor`) ne tiennent pas compte de ces noms.

## Pierres demandées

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

## « Mes ressentis »

- `views/stone/my_feelings_view.dart` (route `/my-feelings`, depuis l'accueil) : « Mes ressentis », ce que j'ai écrit et
  voté, mes corrections et mes approbations, pierre par pierre, puis mes demandes de pierres (`MyFeelingsModel`). Un vote ou une approbation dont le
  texte a été supprimé, masqué ou signalé par moi y reste à retirer, sans ce texte (`Feeling.gone`, `Correction.gone`). «
  Tout effacer » avance un par un, les règles n'acceptant qu'un changement à la fois, et continue si on quitte l'écran ;
  un échec garde ce qui reste.
