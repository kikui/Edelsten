# Ouverture, partage et installation de la version web

Détail sorti de `CLAUDE.md`, qui en garde l'essentiel et le sommaire. Ce qu'on apprend de nouveau sur ce sujet s'écrit ici.

## Écran d'ouverture

- `web/index.html` : l'écran d'ouverture (logo, nom, barre), en HTML et CSS dans la page pour s'afficher avant le code de
  l'appli ; `web/logo.png` est une copie de celui de l'appli, dont le nom en ligne change, et `LogoWidget` montre cette copie dans un navigateur pour ne pas télécharger les deux. Il part à l'événement `flutter-first-frame`. Une panne avant (script, moteur de dessin) y montre un message et
  « Réessayer ». Couleurs recopiées de `GradientBackground` et `LogoWidget`, contrôlées par `test/web_splash_test.dart`.
  Script et style sont dans la page : un en-tête `Content-Security-Policy` chez l'hébergeur devrait les autoriser.
  L'essayer : servir `build/web` et ralentir le réseau (outils du navigateur).

## Aperçu d'un lien partagé

- Aperçu d'un lien partagé (messageries, réseaux sociaux) : les balises `og:` de `web/index.html`, lues sans lancer l'appli. L'image,
  `web/partage.jpg`, est la photo de `tool/apercu.html` prise par `sh tool/apercu.sh` : changer la page, le logo ou une de ses photos
  = la refaire. Photos CC0 ou du domaine public seulement. Son adresse doit être complète : `--web-define=SITE_ADDRESS=https://…/`, mis
  par `tool/publier.sh` (un autre domaine que `…web.app` : le changer là et dans `verifier-site.js`) ; sans lui, Flutter avertit et
  l'aperçu n'a pas d'image. L'adresse d'une fiche (`…/#/stones/ruby`) a ce même aperçu : ce qui suit `#` n'est jamais envoyé au site.
- Aperçu du lien d'une pierre : `…/pierre/ruby.html`, son nom, sa photo, l'auteur et la licence dans la description, puis la fiche
  s'ouvre (`location.replace`). `tool/pages.mjs` fait ces pages sur le site compilé, lancé par `tool/publier.sh`.
  - Des liens partagés y mènent : ne plus renommer le dossier `pierre/`, écrit aussi dans `stone_sharing.dart` et `service_worker.js`.
  - Pas de balise « refresh » : des messageries la suivent et montreraient l'accueil. `og:image` prend la photo publiée, au nom changeant.
  - « Partager » ne donne cette adresse qu'avec `--dart-define=STONE_PAGES=true` (mis par `tool/publier.sh`) ; sinon `…/#/stones/ruby`,
    qui marche toujours. À mettre aussi pour une version native, avec `WEB_ADDRESS`, une fois le site en ligne.
  - Appli déjà gardée sur l'appareil : le service worker ouvre la fiche sans lire la page, donc sans réseau aussi.
  - Tests : `firebase/pages.test.js` (sans émulateur), `verifier-site.js`, `essai.parcours.js`, `essai.hors-ligne.js`.
  Tests : `test/web_sharing_test.dart`, et `verifier-site.js` sur le site compilé.

## Bouton « Partager »

- `shareOrCopy` (`views/widgets/common/share_or_copy.dart`) : partager une adresse ou un texte, commun aux fiches et aux notes. Android et
  iOS, navigateur compris : le menu de partage (`core/services/share_sheet.dart`, `share_plus`) ; ailleurs, ou s'il échoue : copié, et
  l'appli le dit. Tests : `test/views/share_test.dart`, et `essai.parcours.js`, où un faux téléphone reçoit ce que la page donne au menu.
- `core/services/stone_sharing.dart` : l'adresse complète d'une fiche, pour le
  bouton « Partager » (`views/widgets/stones/share_button.dart`). Sur le web, elle part de la page ouverte ; une version native a besoin de
  `--dart-define=WEB_ADDRESS=https://…`, sinon pas de bouton (donc pas dans les tests, sauf
  `setupLocator(stoneSharing: StoneSharing(site: …))`). Rien d'attendu entre l'appui et `openShareSheet` : le navigateur refuserait.

## Installer sur l'écran d'accueil

- Installer la version web sur l'écran d'accueil : `core/services/app_install.dart` (`AppInstall`, `InstallWay`), proposé sur
  l'accueil (`InstallOffer`, une ligne qu'on masque pour de bon) et dans « À propos ».
  - Chrome et ses cousins : `web/index.html` garde l'événement `beforeinstallprompt`, qui peut venir avant l'appli, pour notre
    bouton. Il ne sert qu'une fois, dans l'appui même (rien d'attendu avant `ask`). Déjà installée : le navigateur ne l'envoie pas.
  - iPhone et iPad : la marche à suivre, par le menu de partage (`addsFromShareMenu`, d'après le nom du navigateur). Safari ne dit
    pas à la page si l'appli est déjà installée : d'où « Ne plus proposer ». L'appli installée y a son propre stockage, vide au
    départ (notes, favoris, compte anonyme) : la marche à suivre le dit, et mène à la sauvegarde.
  - Ouverte depuis l'écran d'accueil, ou dans un navigateur sans l'un ni l'autre (Firefox) : rien.
  - Dans les tests : `setupLocator(appInstall: AppInstall(InstallWay.shareMenu))`. Pas essayé : un vrai téléphone.
