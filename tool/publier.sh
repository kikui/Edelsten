#!/bin/sh
# Met Edelsten en ligne chez Firebase : teste, compile, vérifie le site sur l'émulateur, l'ouvre réseau coupé dans Chromium, puis
# publie les règles, les index et le site, et revérifie le site en ligne. Une erreur avant la publication arrête tout : rien n'est
# alors publié.
#   sh tool/publier.sh           publie dans le projet de firebase/config.json
#   sh tool/publier.sh --essai   fait tout sauf publier, avec le projet inventé de firebase/config.essai.json
set -eu
cd "$(dirname "$0")/.."

etape() { printf '\n== %s\n' "$1"; }
arret() { printf '%s\n' "$1" >&2; exit 1; }

case "${1:-}" in
  '') config=config.json ;;
  --essai) config=config.essai.json ;;
  *) arret "Option inconnue : $1 (seule --essai existe)." ;;
esac
[ $# -le 1 ] || arret "Une seule option à la fois."

[ -f "firebase/$config" ] || arret "firebase/$config manque : copier firebase/config.example.json et y mettre les valeurs du projet."
projet=$(node -e '
  const [file, trial] = process.argv.slice(1);
  let config;
  try { config = JSON.parse(require("fs").readFileSync(file, "utf8")); }
  catch { console.error(`${file} est illisible : ce n’est pas du JSON.`); process.exit(1); }
  const names = Object.keys(JSON.parse(require("fs").readFileSync("firebase/config.example.json", "utf8")));
  const missing = names.filter((name) => !config[name]);
  const stop = (message) => { console.error(`${file} : ${message}`); process.exit(1); };
  if (missing.length) stop(`il manque ${missing.join(", ")}.`);
  if (!trial && config.FIREBASE_EMULATORS) stop("FIREBASE_EMULATORS est réservé aux essais, le site publié chercherait un émulateur.");
  if (!trial && config.FIREBASE_PROJECT_ID.startsWith("demo-")) stop("« demo-… » est un projet inventé, rien ne peut y être publié.");
  console.log(config.FIREBASE_PROJECT_ID);
' "firebase/$config" "${1:-}")

# L'émulateur Firestore demande Java ; installer-java.sh le met dans ~/jre
command -v java >/dev/null || PATH="$HOME/jre/bin:$PATH"
command -v java >/dev/null || arret "Java manque : sh firebase/installer-java.sh"

etape "Outils Firebase"
(cd firebase && npm ci)
# Chromium, pour l'essai réseau coupé : installé dès maintenant, pour ne pas découvrir à la fin qu'il manque
(cd firebase && npm run navigateur)
if [ $# -eq 0 ]; then
  etape "Accès au projet $projet"
  (cd firebase && npx firebase hosting:sites:list --project "$projet" --non-interactive) ||
    arret "Projet $projet inaccessible. Se connecter : cd firebase && npx firebase login --no-localhost"
fi

etape "Tests de l'appli"
flutter pub get
flutter analyze
flutter test --timeout 30s

etape "Tests des règles"
(cd firebase && npm test)

etape "Compilation"
rm -rf firebase/public
site="https://$projet.web.app/"
# SITE_ADDRESS : l'image de l'aperçu d'un lien partagé veut une adresse complète
# Des noms de fichiers qui changent avec leur contenu : le navigateur les garde, et l'appli s'ouvre sans réseau
# STONE_PAGES : « Partager » donne l'adresse des pages faites juste après
# --wasm : le code en WebAssembly, plus rapide, pour Chromium, et en JavaScript pour les autres (docs/publier.md)
flutter build web --wasm --web-content-hash --output=firebase/public --web-define=SITE_ADDRESS="$site" --dart-define=STONE_PAGES=true --dart-define-from-file="firebase/$config"
# Le moteur de dessin vient de Google (voir docs/publier.md) : sa copie locale ne servirait qu'à remplir l'hébergement
rm -rf firebase/public/canvaskit
# Une page par pierre : son nom et sa photo dans l'aperçu de son lien
node tool/pages.mjs firebase/public "$site"

etape "Vérification du site sur l'émulateur"
(cd firebase && PROJET="$projet" npm run verifier-site)

etape "Ouverture réseau coupé, dans Chromium"
(cd firebase && npm run essai-hors-ligne) ||
  arret "L'essai réseau coupé a échoué (détail plus haut) : rien n'est publié. Voir « Sans réseau » dans docs/hors-ligne.md."

if [ $# -gt 0 ]; then
  etape "Essai réussi, rien n'est publié"
  echo "Pour ouvrir le site : cd firebase && npm run site, puis http://127.0.0.1:5005"
  exit
fi

# Les règles d'abord : un site neuf peut avoir besoin d'une règle neuve, jamais l'inverse
etape "Publication dans $projet"
cd firebase
npx firebase deploy --only firestore --project "$projet" --non-interactive
npx firebase deploy --only hosting --project "$projet" --non-interactive

etape "Vérification du site en ligne"
SITE="https://$projet.web.app" PROJET="$projet" node --test verifier-site.js ||
  arret "Le site est publié, mais https://$projet.web.app ne répond pas comme prévu. Revenir à la version d'avant : console Firebase, Hosting."
echo "En ligne : https://$projet.web.app"
