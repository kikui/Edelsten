#!/bin/sh
# Firefox et WebKit (le moteur de Safari) pour npm run essai-navigateurs, avec les bibliothèques qui leur manquent dans
# ~/navigateurs. Pour un Debian ou un Ubuntu où apt marche mais où rien ne s'installe (un conteneur) ; ailleurs :
#   npx playwright install --with-deps firefox webkit
set -eu
dossier="$HOME/navigateurs"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
apt="-q -o APT::Sandbox::User=root -o Dir::Cache=$tmp -o Dir::Cache::archives=$tmp/paquets"
mkdir -p "$tmp/paquets/partial"
# Sans droit sur son cache, apt finit en erreur même quand il a tout lu : un paquet introuvable arrête la ligne suivante
apt-get $apt update || true
# Playwright sort en erreur quand il manque des paquets, et les nomme, dépendances comprises, un par ligne en retrait
if npx playwright install-deps --dry-run firefox webkit > "$tmp/liste" 2>&1; then
  paquets=
else
  paquets=$(sed -n 's/^  \([a-z0-9][a-z0-9.+-]*\)$/\1/p' "$tmp/liste")
  [ -n "$paquets" ] || { cat "$tmp/liste" >&2; exit 1; }
fi
rm -rf "$dossier"
mkdir "$dossier"
if [ -n "$paquets" ]; then
  (cd "$tmp/paquets" && apt-get $apt download $paquets)
  for paquet in "$tmp"/paquets/*.deb; do dpkg-deb -x "$paquet" "$dossier"; done
  # Le https de WebKit seulement : ses voisins cherchent des réglages de bureau et font planter son réseau
  find "$dossier"/usr/lib/*/gio/modules -type f ! -name 'libgiognutls.so' -delete
fi
PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS=1 npx playwright install firefox webkit
# Le lanceur de WebKit oublie le chemin de bibliothèques qu'on lui donne (voir launch, dans navigateur.js)
sed -i 's#/sys/lib"$#/sys/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"#' "$HOME"/.cache/ms-playwright/webkit-*/minibrowser-*/MiniBrowser
