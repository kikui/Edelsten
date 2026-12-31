#!/bin/sh
# Refait docs/apercu.jpg, la planche des principaux écrans au format téléphone, avec la communauté d'exemple.
# À lancer après avoir changé l'allure d'un de ces écrans. Demande Flutter et, une première fois :
#   cd firebase && npm ci && npx playwright install --only-shell chromium
# --sans-compiler : garde le build/web déjà là. CAPTURES=dossier : garde aussi chaque écran seul.
set -eu
cd "$(dirname "$0")/.."
# Sans projet Firebase : c'est ce qui montre la communauté d'exemple
[ "${1:-}" = --sans-compiler ] || flutter build web --no-web-resources-cdn
flutter=$(flutter --version --machine | sed -n 's/.*"flutterRoot": *"\([^"]*\)".*/\1/p')
POLICE=$(find "$flutter/bin/cache" -iname 'roboto-regular.ttf' | head -n 1)
[ -f "$POLICE" ] || { echo "Roboto manque : flutter precache" >&2; exit 1; }
export POLICE
mkdir -p docs
(cd firebase && node ecrans.js)
ls -l docs/apercu.jpg
