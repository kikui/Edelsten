# Mise en page, lecture par tous, clavier

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Sur un écran d'ordinateur, ou un téléphone couché

- `isWideScreen` (`views/widgets/common/wide_screen.dart`) : au moins 900 de large et 500 de haut, donc jamais un téléphone,
  même couché. Seule question à poser pour ranger un écran autrement ; sous ces tailles, rien ne change.
- `isLowScreen` (même fichier) : un téléphone couché, au moins 560 de large et moins de 500 de haut. Une fenêtre d'ordinateur aussi basse
  l'est aussi. La fiche, la liste et les favoris s'y rangent autrement. Fiche : `SideBySide`, sans marges, la photo et ses boutons à gauche (276 au moins, plus
  l'encoche), le texte à droite sur toute la hauteur. Un bouton de plus dans l'en-tête de la fiche = élargir ce minimum.
- Tourner le téléphone, ou changer la fenêtre de taille, garde l'onglet et l'endroit lu, et ne relit rien : les onglets de la fiche
  ont une `GlobalKey` et passent d'une présentation à l'autre sans être refaits.
  - Même pendant qu'un onglet glisse (0,3 s) : Flutter vise une place en pixels et la garde si la largeur change, donc « Histoires » finissait
    sur « Photos ». Les onglets changent alors de parent (`KeyedSubtree`, dont la clé est la largeur), ce qui les remet sur l'onglet choisi.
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
  - Redresser un Android clavier ouvert : Flutter 3.50 ne reconnaît un tour qu'à la hauteur visible, plus petite ou plus grande que la largeur. Un clavier
    qui laisse moins de hauteur que de largeur (360 sur 360 dans l'essai) lui cachait le tour : la page gardait la largeur du téléphone couché, « Enregistrer »
    hors de l'écran, jusqu'à la fermeture du clavier. Un script de `web/index.html` lui donne d'abord la hauteur entière, puis celle que laisse le
    clavier ; iPhone non concerné. Tests : `firebase/rotation.test.js`, et la largeur dans `essai.telephone.js` (`inside`, `place`). À revoir si Flutter
    le corrige (`_isRotation`, dans `window.dart` de son moteur web).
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
  molette ; un écran nouveau s'ajoute aussi à `_wideScreens` de `readability_screens.dart`.

## Lisible par tous

- `test/support/readability_screens.dart` ouvre chaque écran (`_screens` : y ajouter tout écran nouveau, que `_partOf` range dans une
  partie de l'appli ; un fichier `test/views/readability_…_test.dart` par partie) sur un téléphone, sur un petit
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
- `readability_screens.dart` fait aussi le tour de chaque écran avec Tab (`test/support/keyboard.dart`) : tout ce qui se choisit
  est entouré, pas recouvert, et rien n'est sauté. Un élément qu'une liste a jeté puis reconstruit est reconnu à son nom et à sa place. `keyboard_test.dart` : ordre, Échap, recherche, défilement.
- Une liste se parcourt en entier avant ce qui l'entoure (`KeyboardScrollBehavior`). Dans le grimoire, les onglets du bas
  viennent d'abord, sinon il faudrait passer 300 boutons pour en changer.
- Formulaire à remplir : `UnsavedGuard` autour, et une croix qui appelle `Navigator.maybePop` (pas `pop`, qui ne demande rien).
- Dans un navigateur, ce qui s'ouvre par-dessus la page (infobulle, propositions) change l'ordre de ce que reçoit un lecteur
  d'écran ; Flutter déplace alors la page elle-même, et le champ choisi ne l'est plus : la suite de ce qu'on tape se perd. Vu avec
  l'infobulle du bouton de recherche, que taper ferme donc (`StoneSearchBar`). Aucun test Flutter ne le voit, seul un navigateur.
- Dans un navigateur, Flutter a d'autres raccourcis qu'en test (`_defaultWebShortcuts`) : essayer là aussi. Chromium
  (Playwright) lit l'élément choisi dans `document.activeElement`, grâce aux noms donnés au lecteur d'écran.

## Widgets Material

- Widgets Material : `package:material_ui/material_ui.dart`, pas `package:flutter/material.dart` (déprécié dans le SDK).
