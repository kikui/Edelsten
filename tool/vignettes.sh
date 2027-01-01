#!/bin/sh
# Refait les images légères des photos, pour la version web : les vignettes (assets/images/thumbnails/<id>.webp, 640 px) des
# listes, et les miniatures (assets/images/miniatures/<id>.webp, carrées, 192 px) des petites cartes, comme celles de l'accueil.
# À lancer après avoir ajouté ou changé une photo, depuis la racine du dépôt. Demande ffmpeg avec WebP.
set -eu
photos=assets/images/stones
vignettes=assets/images/thumbnails
miniatures=assets/images/miniatures
command -v ffmpeg >/dev/null || { echo "ffmpeg manque." >&2; exit 1; }
mkdir -p "$vignettes" "$miniatures"
rm -f "$vignettes"/*.webp "$miniatures"/*.webp
essais=$(mktemp -d)
trap 'rm -rf "$essais"' EXIT
# Quatre photos à la fois : environ deux minutes pour tout le catalogue
export vignettes miniatures essais
printf '%s\0' "$photos"/*.jpg | xargs -0 -n 1 -P 4 sh -euc '
  photo=$1
  id=$(basename "$photo" .jpg)
  # reduire <filtre> <sortie> [options…]
  reduire() {
    filtre=$1 sortie=$2
    shift 2
    ffmpeg -v error -nostdin -y -threads 1 -i "$photo" -map_metadata -1 -vf "$filtre" "$@" "$sortie"
  }
  webp="-c:v libwebp -compression_level 6 -quality"
  reduire "scale=min(640\,iw):-2:flags=lanczos" "$vignettes/$id.webp" $webp 60

  # 64 points à l’écran, 3 pixels par point sur un téléphone ; le centre de la photo, comme `BoxFit.cover`. Coupée à un pixel
  # pair, comme le demandent les couleurs du WebP : sinon la miniature serait décalée du modèle, et la comparaison fausse.
  taille="scale=192:192:force_original_aspect_ratio=increase:flags=lanczos"
  centre="crop=192:192:2*trunc((iw-192)/4):2*trunc((ih-192)/4)"
  modele=$essais/$id.png
  reduire "$taille,format=rgb24,$centre" "$modele"
  # La plus légère qui reste fidèle au modèle (SSIM de la lumière) : une pierre grenue supporte 50, un dégradé ou une gravure
  # fine demande plus. Sous 50, les couleurs se ternissent, ce que cette mesure ne voit pas (docs/catalogue.md).
  for qualite in 50 55 60 70; do
    reduire "$taille,$centre" "$miniatures/$id.webp" $webp "$qualite"
    fidelite=$(ffmpeg -nostdin -threads 1 -i "$miniatures/$id.webp" -i "$modele" \
      -lavfi "[0]format=yuv444p[a];[1]format=yuv444p[b];[a][b]ssim" -f null - 2>&1 | sed -n "s/.*SSIM Y:\([0-9.]*\).*/\1/p")
    [ -n "$fidelite" ] || { echo "$id : fidélité illisible." >&2; exit 255; }
    if awk "BEGIN { exit !($fidelite >= 0.94) }"; then break; fi
  done
' sh
du -sh "$vignettes" "$miniatures"
