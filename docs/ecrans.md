# Écrans, adresses et données de l'appareil

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Socle

- `main.dart` : `setupLocator()` (get_it), puis l'appli.
- `core/models/` : objets simples (`Stone`, `History`, `Source`, `StonePicture`), couleurs (`StoneColor`), filtres et tranches de dureté (`StoneFilters`,
  `HardnessLevel`).
- `core/repositories/` : seul endroit qui lit ou écrit des données. `StoneRepository` lit le catalogue (gardé en mémoire),
  `UserRepository` garde les favoris et le dernier pseudo sur l'appareil (`shared_preferences`, `localStorage` sur le web).
- `core/viewmodels/` : un `ChangeNotifier` par écran ; `CommunityModel` (lecture des pierres et des tendances, panne,
  relecture) est commun à l'accueil et à la recherche par ressenti ; `StoneListModel` est commun à la liste et aux favoris (chargement,
  recherche, filtres, tri, favoris). Les filtres proposés sont ceux qui existent parmi les pierres de l'écran.
- `views/` : écrans, dans `BaseView<Modèle>` ; `views/widgets/` : morceaux réutilisés (`trend_bar.dart` : une tendance).
  La fiche a cinq onglets : Ressentis (le premier : le cœur de l'appli), Résumé (renvois « [1] » après chaque donnée),
  Histoires, Photos (crédit), Sources.
- `core/services/favorites_service.dart` : les favoris partagés par les écrans ; appeler `load()` avant de les lire.
- `core/services/link_opener.dart` : ouvre une source dans le navigateur (`url_launcher`), remplaçable dans les tests
  par `setupLocator(linkOpener: …)`.

## Accueil et « À propos »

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
- `views/about/about_view.dart` (route `/about`, depuis l'accueil) : « À propos ». Un texte fixe, qui ne lit rien, en deux
  versions : communauté d'exemple ou en ligne (`isSample`). Ce sont des promesses : changer ce qui est publié, gardé sur
  l'appareil, effacé ou modéré, ou charger quelque chose d'un nouveau site = relire cette page. `core/licenses.dart` : le lien de
  chaque licence des photos du catalogue (une licence nouvelle sans lien fait échouer `test/views/about_test.dart`).

## Liste, favoris et comparaison

- `views/widgets/stones/stone_search_bar.dart` (nom, suggestions) et `stone_filters_sheet.dart` (choix du tri et des filtres,
  rappel de ceux qui sont actifs) servent à la liste et aux favoris. Provenance : les 12 pays les plus fréquents de l'écran, plus ceux
  déjà choisis ; les autres (plus de 80 en tout) à la demande.
- `core/name_search.dart` : recherche par nom (sans accent, majuscule ni tiret) et ordre des suggestions, dans le titre et les autres noms
  (`Stone.searchNames` : ceux du catalogue, puis ceux que la communauté a approuvés, voir `communaute.md`). Chaque nom se cherche à part :
  un mot du titre et un mot d'un autre nom ne font pas un nom.
  - Les pierres que leur titre trouve passent devant, même dans la liste : en tapant « rub » sur un téléphone couché, Anyolite (« Ruby zoisite ») et
    Cuprite (« Rubérite ») cachaient le rubis (`essai.telephone.js`).
  - Trouvée par un autre nom, la pierre le montre (proposition, carte, choix d'une pierre) : sinon « schorl » → « Tourmaline noire » surprendrait.
  - Aucun nom ne contient ce qui est tapé : les plus proches, et eux seuls, sous « Noms proches », avec « Demander cette pierre » (elle peut
    manquer pour de vrai). Les mots se comparent par le son (`_sounds` : ph = f, y = i, ch = k…), puis à 1 faute près dès 5 lettres, 2 dès 9. En
    dessous de 5, aucune : « vert » donnait « Verre libyque ».
  - La recherche porte sur toutes les pierres, les filtres viennent après : une pierre qu'ils cachent ne doit pas être remplacée par une voisine.
  - Une demande à un autre nom du catalogue mène à sa fiche (`StoneRequest.idsFor`) ; un titre l'emporte sur l'autre nom d'une autre pierre.
  - Les propositions sont dessinées ici (`_Suggestions`), debout comme couché : celles de Flutter ne montrent que le texte mis dans le champ.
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
- Comparer deux pierres (`views/stone/compare_view.dart`, bouton dans l'en-tête de la fiche) : rien n'y est lu. Les données
  viennent du catalogue en mémoire, les ressentis des tendances de toutes les pierres que la fiche a déjà lues
  (`FeelingsModel.allTrends`), d'où une page empilée sur la fiche, sans adresse à elle. `core/stone_comparison.dart` :
  « En commun » et « La plus dure ». L'une sous l'autre seulement quand le texte ne tient plus en deux colonnes.

## Adresses et passage d'un écran à l'autre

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

## Notes et sauvegarde

- `core/repositories/note_repository.dart` : mes notes (`Note` : texte, date, `stoneId` facultatif), sur l'appareil
  seulement, jamais publiées, même avec une version en ligne. Pas de copie en mémoire : chaque écriture relit d'abord ce
  qui est enregistré (un autre onglet a pu écrire) et passe après la précédente ; des notes illisibles ne sont jamais
  écrasées.
- `views/note/` : `NotesView` sert à l'onglet « Notes » du grimoire et à la route `/notes`, qui prend une `Stone` en
  argument pour ne montrer que les notes de cette pierre (ouverte par `StoneNotesButton`, sur la fiche). `NoteFormView`
  demande avant de perdre un texte non enregistré ; `StonePickerView` choisit la pierre à lier.
- Partager une note (`ShareNoteButton`, sur chaque carte) : seulement à l'appui, son texte entier même si la carte n'en montre qu'un
  extrait, puis « Pierre : Rubis » (`Note.sharedText`). Catalogue illisible : le texte seul. Le formulaire n'a pas ce bouton : on ne
  saurait pas s'il envoie le texte enregistré ou celui qu'on tape.
- Chercher dans ses notes (`core/note_search.dart`, champ de `NotesView` dès deux notes) : tous les mots, dans le texte ou dans un même
  nom de la pierre (titre ou `otherNames`), avec le `searchKey` des noms de pierres. Parmi les notes déjà lues, rien n'est relu ni retenu
  (`NotesModel.found`).
  - Trouvée par un autre nom, la carte le montre : « Tourmaline noire · Schorl ».
  - Aucune note ne contient ce qui est tapé : celles dont la pierre a un nom proche, sous « Nom proche ». Une faute ne se pardonne que dans
    le nom de la pierre, pas dans le texte. Le nom proche se cherche dans tout le catalogue, pas parmi les seules pierres des notes :
    « grenat », bien écrit, ne doit pas mener à la note sur une pierre qui lui ressemble.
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
- `confirmLoss` (`views/widgets/common/confirm_dialog.dart`) : la question à poser avant toute perte de texte ; `UnsavedGuard`
  la pose quand on quitte un formulaire.
