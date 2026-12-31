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
# Quatre photos à la fois : moins d'une minute pour tout le catalogue
export vignettes miniatures
printf '%s\0' "$photos"/*.jpg | xargs -0 -n 1 -P 4 sh -euc '
  # reduire <filtre> <qualité> <dossier>
  reduire() {
    ffmpeg -v error -nostdin -y -threads 1 -i "$photo" -map_metadata -1 -vf "$1" \
      -c:v libwebp -quality "$2" -compression_level 6 "$3/$(basename "$photo" .jpg).webp"
  }
  photo=$1
  reduire "scale=min(640\,iw):-2:flags=lanczos" 60 "$vignettes"
  # 64 points à l’écran, 3 pixels par point sur un téléphone ; le centre de la photo, comme `BoxFit.cover`
  reduire "scale=192:192:force_original_aspect_ratio=increase:flags=lanczos,crop=192:192" 70 "$miniatures"
' sh
du -sh "$vignettes" "$miniatures"
