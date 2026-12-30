#!/bin/sh
# Refait web/partage.jpg, l'image montrée quand on partage l'adresse d'Edelsten, d'après tool/apercu.html.
# À lancer après avoir changé cette page, le logo ou une de ses photos. Demande Flutter (pour sa police) et, une première fois :
#   cd firebase && npm ci && npx playwright install --only-shell chromium
set -eu
cd "$(dirname "$0")/.."
flutter=$(flutter --version --machine | sed -n 's/.*"flutterRoot": *"\([^"]*\)".*/\1/p')
police=$(find "$flutter/bin/cache" -iname 'roboto-regular.ttf' | head -n 1)
[ -f "$police" ] || { echo "Roboto manque : flutter precache" >&2; exit 1; }
mkdir -p build/apercu
cp "$police" build/apercu/Roboto-Regular.ttf
page="file://$PWD/tool/apercu.html"
(cd firebase && npx playwright screenshot --viewport-size=1200,630 "$page" ../web/partage.jpg)
ls -l web/partage.jpg
