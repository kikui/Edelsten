# La version web sans réseau

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Service worker et miniatures

- Sans réseau (web) : `web/service_worker.js`, écrit à la main, garde l'appli sur l'appareil. `web/index.html` l'enregistre 2 s
  après la première image et lui dit ce que la page a chargé.
  - Il lit `precache_manifest.json`, que Flutter n'écrit qu'avec `--web-content-hash` (mis par `tool/publier.sh`) : les noms
    des fichiers changent avec leur contenu, donc un fichier gardé est toujours bon et deux versions ne se mêlent pas.
  - Le code est publié en WebAssembly et en JavaScript (`publier.md`) : seul celui que la page a chargé est gardé, avec son moteur de dessin. Un navigateur
    qui change de code (mis à jour, par exemple) garde le nouveau et jette l'autre à sa première visite en ligne. Limite connue : s'il change
    alors qu'il est hors connexion, l'appli ne s'ouvre qu'au retour du réseau.
  - La page et `logo.png` gardent leur nom : pris au réseau d'abord, la copie gardée servant s'il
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
  - Le réseau revient : ce qui était flou ou manquait se redemande seul, sans recharger (`core/services/lacking_pictures.dart`). Flutter garde
    en mémoire ce qu'il a reçu : `StoneImage` change donc la clé de l'image (`RetriedImage`, `attemptOf`), et l'ancienne reste à l'écran
    jusqu'à la nouvelle. Le service worker dit à la page ce qu'il a remplacé (`image-remplacee`) et ce qui vient d'être gardé
    (`image-gardee`), lus par `browser_pictures.dart` : changer ces mots des deux côtés.
    - Trois signes que le réseau marche : ce qu'en dit le navigateur, une image qui arrive, et sinon un essai après 10, 30 puis 90 s (un wifi
      sans Internet qui se remet à marcher ne le dit pas). Une vignette déjà en route n'est pas téléchargée deux fois (`coming`).
    - Toute image d'une pierre passe par `StoneImage`, sinon elle reste floue. Tests : `test/views/lacking_pictures_test.dart`.
  - Essayé le 01/01/2027 et gardé : les miniatures d'avance à la place des vignettes (15 par jour, 5,3 Mo en dix jours de retour) ; un
    retour coûte 0,35 Mo au lieu de 0,56 et chaque pierre a son image sans réseau au bout de 3 jours de retour au lieu de 11.
    Ne pas garder de nouveau les vignettes d'avance sans du neuf : c'est ce que coûtait le plus une personne fidèle.
  - Moteur de dessin, police et SDK Firebase viennent de Google : gardés aussi, reconnus par leur adresse (`versioned`). Si
    Flutter ou Firebase en change, l'appli ne s'ouvre plus sans réseau : seul l'essai ci-dessous le voit.
  - `firebase/essai.hors-ligne.js` (`npm run essai-hors-ligne`, 1 min 30, sur `firebase/public` compilé avec n'importe quelle
    configuration) : deux visites dans Chromium, le réseau coupé, puis accueil, liste, fiche et notes, et les vignettes jamais vues que remplace leur miniature (`miniaturesADay`, à changer avec `MINIATURES_A_DAY`), puis le réseau rétabli : la netteté de la fiche et de la liste, mesurée sur des
    captures (`CAPTURES=dossier` les garde), doit égaler celle de la page rechargée. Sur un serveur chargé, l’étape du wifi sans Internet a échoué une fois le
    02/01/2027 (8,03 au retour contre 8,88 rechargée), puis réussi à la relance : relancer avant de chercher un défaut. `tool/publier.sh` le lance
    et ne publie rien s'il échoue. À lancer aussi après une montée de version de Flutter ou de Firebase, ou un changement de
    `web/`. Tout passe par un relais qui n'autorise que le site et Google : charger quelque chose d'un autre site pour
    ouvrir l'appli = l'ajouter à `outside`, et au service worker.
  - `web/flutter_bootstrap.js` : le nôtre, pour que celui de Flutter n'enregistre pas son service worker à la place. Flutter l'écrit dans la
    page (`{{flutter_bootstrap_js}}`), qui dit donc elle-même quel code elle charge ; le fichier publié à part ne sert plus.
  - Rien de la communauté en ligne n'est gardé : elle passerait pour à jour. Tests : `firebase/hors-ligne.test.js`
    (`node --test hors-ligne.test.js`, sans émulateur).

## D'une version publiée à la suivante

Chez Firebase, publier retire aussitôt les fichiers de la version d'avant : tout fichier changé répond 404 à une page restée dessus.
Essayé par `npm run essai-version` (détail dans `essais.md`).

- L'appli ouverte continue sur sa version, sans se recharger : code et textes sont gardés depuis la première visite. Une image ou les licences
  changées : le service worker cherche le même nom dans la liste en ligne et donne la nouvelle (`inCurrentVersion`), jamais du code ni des données.
- La personne qui revient a la nouvelle version tout de suite. Notes, favoris et pseudo ne sont pas dans les caches du service worker : rien n'y touche.
- Le réseau tarde (4 s) : la version gardée s'ouvre, et la nouvelle se garde derrière. La page qui parle au service worker est alors l'ancienne,
  avec l'ancien moteur de dessin. Jusqu'au 01/01/2027, après une montée de version de Flutter, la nouvelle page était gardée sans son moteur et
  l'appli ne s'ouvrait plus sans réseau. Le service worker lit donc `engineRevision` dans la page qu'il garde.
  Le SDK Firebase n'a pas ce soin : sa version est dans le code, et l'appli s'ouvre sans lui.
- Le réseau coupe au milieu : la version d'avant reste entière et s'ouvre.
- La publication tombe pendant une première ouverture, sans service worker encore : il manquait le code (« n'a pas pu s'ouvrir, vérifie ta
  connexion ») ou le catalogue (« Pierres indisponibles »). `index.html` relit la page en ligne et, si elle demande un autre code, se
  recharge, une fois par version (`reloadIfReplaced`). Le catalogue manquant, c'est l'appli qui le dit à la page (`newer_version.dart`) : WebKit ne donne
  pas à la page le statut 404 d'un fichier, un `PerformanceObserver` n'y voit rien.
- `service_worker.js` changé par la publication : celui d'avant est arrêté au milieu de ce qu'il gardait. La page reparle au nouveau
  (`controllerchange`).

## Savoir si le réseau est là

- `core/services/network_status.dart` : vrai si le navigateur se dit hors connexion (jamais hors du web). Relu toutes les 3 s
  tant qu'il l'est : Firefox, piloté par Playwright, n'annonce pas le retour du réseau à une page ouverte sans lui. `OnlineConnection`
  échoue alors tout de suite, sans attendre Firebase. Un écran qui lit la communauté : `RetryMessage(online: !isSample)`, qui
  parle du réseau et se relit seul à son retour ; une action ratée : `failureText`. Avec la communauté d'exemple, tout est sur
  l'appareil : ne pas y accuser le réseau.
