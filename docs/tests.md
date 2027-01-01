# Les tests de l'appli et des règles

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Suite Flutter

- Toute la suite : `sh tool/tester.sh` (environ 8 min pour 978 tests). Il compile tous les fichiers en une fois, chacun gardant sa propre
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

## Écrire un test

- Tests : les écrans se testent sur `test/support/sample_catalog.dart` (5 fiches d'exemple), pas sur le vrai catalogue ;
  `test/support/fake_data.dart` donne un stockage en mémoire (`useMemoryStore()`, avant `setupLocator()`), un catalogue
  au choix (`FakeBundle`), un stockage en panne (`FlakyUsers`) et des ressentis ou des notes en panne (`FlakyFeelings`,
  `FlakyNotes`) ;
  finir par `locator.reset()`. De même `FlakyCorrections`, `FlakyRequests`, `sample_corrections.dart` et `sample_requests.dart`.
- Tests du dépôt en ligne : `MemoryFirestore` (`test/support/fake_firestore.dart`), pas `FakeFirebaseFirestore`, dont les
  transactions ignorent `merge`. Cette base ne connaît pas les règles. Elle garde aussi les tris d'une requête à l'autre
  sur un même objet collection : en demander un neuf par requête.
- `test/core/catalog_test.dart` contrôle le vrai catalogue (au moins 190 pierres, champs remplis, sources, photos libres
  et présentes) ; `test/views/catalog_views_test.dart` ouvre chaque fiche sur un petit écran.
- Pas de `Future` créé d'avance dans un dépôt (`Future.value()` en champ) : attendu depuis `testWidgets`, il bloque.

## Règles Firestore

- Règles Firestore, sur l'émulateur : `cd firebase && npm ci && npm test` (environ 1 min, Java 25 ou plus). Sans Java :
  `sh installer-java.sh`, puis `PATH="$HOME/jre/bin:$PATH" npm test` (dans l'atelier, `$HOME` est gardé d'une fois à l'autre).
