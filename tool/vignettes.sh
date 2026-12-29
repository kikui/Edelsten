#!/bin/sh
# Refait les vignettes des photos (assets/images/thumbnails/<id>.webp), montrées partout où une pierre apparaît en petit.
# À lancer après avoir ajouté ou changé une photo, depuis la racine du dépôt. Demande ffmpeg avec WebP.
set -eu
photos=assets/images/stones
vignettes=assets/images/thumbnails
command -v ffmpeg >/dev/null || { echo "ffmpeg manque." >&2; exit 1; }
mkdir -p "$vignettes"
rm -f "$vignettes"/*.webp
for photo in "$photos"/*.jpg; do
  ffmpeg -v error -nostdin -y -i "$photo" -map_metadata -1 -vf "scale='min(640,iw)':-2:flags=lanczos" \
    -c:v libwebp -quality 60 -compression_level 6 "$vignettes/$(basename "$photo" .jpg).webp"
done
du -sh "$vignettes"
