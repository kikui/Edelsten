# Les tests de l'appli et des règles

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Suite Flutter

- `sh tool/tester.sh` ne lance que les fichiers de test touchés par les changements ; « rien à relancer » est une réussite. `--tout` lance
  toute la suite. Avec une option de `flutter test` (`--name`…), toute la suite aussi, sans tri ni mémoire.
  - Le tri (`tool/tests_touches.dart`) ne compare pas deux commits. Il saute un fichier de test qui a **déjà réussi avec exactement les
    mêmes fichiers**, dans ce dossier ou un autre, sur n'importe quelle branche. Après un rebase, seul ce que les commits des autres touchent repart.
  - De quoi un test dépend : la suite tourne sur des copies jetables où chaque fonction de `lib/` porte une marque (`marques.vu(12)`), et
    où les lectures de fichiers sont notées. Un test réussi laisse la liste : ses fichiers et leurs aides de `test/support/`, les fichiers de `lib/` exécutés
    (par lui, pas seulement importés : `main.dart` et `locator.dart` mènent à tout), les données et pages lues, les images présentes s'il en montre.
  - Ce qui agit sans s'exécuter compte à part : constantes, enums, constructeurs `const`, ce qu'une classe donne à celles qui en héritent. Elles comptent pour
    tout test dont le code les nomme. Changer `Palette` relance donc presque tout, ajouter un fichier que personne n'appelle encore, rien.
  - Repart en entier si changent : `pubspec.yaml`, `pubspec.lock`, la version de Flutter, `dart_test.yaml`, `tests_touches.dart`, ou au premier
    lancement sur une machine. Si le tri échoue, toute la suite part, sans marques.
  - Ne relance rien : un commentaire, la mise en forme, `docs/`, un fichier de `firebase/` qu'aucun test ne lit, une image de plus (le test qui lit le catalogue, lui, repart).
  - Ce qu'il ne voit pas : du code qui ne compile plus dans un écran qu'aucun test choisi n'importe. `flutter analyze` le dit : toujours le lancer aussi.
    Un test qui dépend de la date ou du hasard n'est pas relancé pour autant ; `tool/publier.sh` lance toujours tout.
  - Mémoire : `~/.cache/edelsten-tests` (ou `EDELSTEN_TESTS`), 12 réussites par fichier de test. La supprimer relance tout, sans autre effet.
  - Un fichier de test qui passe par tous les écrans repart à chaque changement : le couper par partie de l'appli, comme `readability_…_test.dart`.
  - Mesuré les 1er et 2 janvier 2027, serveur partagé et chargé : toute la suite 9 à 11 min (535 et 645 s, jusqu'à 17 min à 20 de charge) ; rien
    à relancer 8 s ; le dépôt Firestore des ressentis 95 s (7 fichiers sur 63) ; l'écran des notes 196 s (8) ; une donnée du catalogue 172 s (14). Sur les 150
    derniers commits, estimation d'après ces traces : la moitié relancent moins de 8 % de la durée des tests, un quart plus de 77 % (accueil, fiche, code commun).
    Contre-épreuve : quatre erreurs mises exprès, toute la suite lancée ; les 12 fichiers de test en échec étaient tous parmi les 46 choisis.
  - Compiler l'outil prend 20 s, à cause de l'analyseur : il est gardé compilé dans la mémoire. Moins de 120 s de tests prévus : une seule moitié.
  - Écarté : trier d'après les imports (presque tous les écrans mènent à tous) ; la couverture de Flutter (en mode rapide, tous les fichiers de test
    partagent le même code compilé, elle ne dit pas lequel a exécuté quoi).
- Toute la suite : `sh tool/tester.sh --tout` (environ 8 min pour 990 tests). Il compile tous les fichiers en une fois, chacun gardant sa propre
  mémoire (`--experimental-faster-testing`), et lance deux moitiés à la fois. Mesuré le 30/12/2026 sur 499 tests : 400 s de processeur au lieu
  de 560 à 650, 221 s d'attente au lieu de 240 à 280. À la fin, deux lignes « All tests passed! », une par moitié.
  - Les fichiers de test d'une moitié se partagent aussi un seul fil : un test long qui ne rend jamais la main bloque les autres au-delà de leur délai
    (le tour des 210 fiches arrêtait ainsi `icons_test.dart`). Dans une longue boucle : `await tester.runAsync(() => Future<void>.delayed(Duration.zero))`.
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

## Écrire un test

- Tests : les écrans se testent sur `test/support/sample_catalog.dart` (5 fiches d'exemple), pas sur le vrai catalogue ;
  `test/support/fake_data.dart` donne un stockage en mémoire (`useMemoryStore()`, avant `setupLocator()`), un catalogue
  au choix (`FakeBundle`), un stockage en panne (`FlakyUsers`) et des ressentis ou des notes en panne (`FlakyFeelings`,
  `FlakyNotes`) ;
  finir par `locator.reset()`. De même `FlakyCorrections`, `FlakyRequests`, `sample_corrections.dart` et `sample_requests.dart`.
- Tests du dépôt en ligne : `MemoryFirestore` (`test/support/fake_firestore.dart`), pas `FakeFirebaseFirestore`, dont les
  transactions ignorent `merge`. Cette base ne connaît pas les règles. Elle garde aussi les tris d'une requête à l'autre
  sur un même objet collection : en demander un neuf par requête.
- `test/core/catalog_test.dart` contrôle le vrai catalogue (au moins 270 pierres, champs remplis, sources, photos libres
  et présentes) ; `test/views/catalog_views_test.dart` ouvre chaque fiche sur un petit écran.
- Pas de `Future` créé d'avance dans un dépôt (`Future.value()` en champ) : attendu depuis `testWidgets`, il bloque.

## Règles Firestore

- Règles Firestore, sur l'émulateur : `cd firebase && npm ci && npm test` (environ 1 min, Java 25 ou plus). Sans Java :
  `sh installer-java.sh`, puis `PATH="$HOME/jre/bin:$PATH" npm test` (dans l'atelier, `$HOME` est gardé d'une fois à l'autre).
