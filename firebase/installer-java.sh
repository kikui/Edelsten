#!/bin/sh
# Un Java 25 portable dans ~/jre, pour l'émulateur Firestore, là où Java manque :
#   sh installer-java.sh && PATH="$HOME/jre/bin:$PATH" npm test
set -eu
api='https://api.adoptium.net/v3/assets/latest/25/hotspot?architecture=x64&image_type=jre&os=linux&vendor=eclipse'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "$api" > "$tmp/jre.json"
curl -fsSL -o "$tmp/jre.tgz" "$(jq -r '.[0].binary.package.link' "$tmp/jre.json")"
echo "$(jq -r '.[0].binary.package.checksum' "$tmp/jre.json")  $tmp/jre.tgz" | sha256sum -c -
rm -rf "$HOME/jre"
mkdir "$HOME/jre"
tar -xzf "$tmp/jre.tgz" -C "$HOME/jre" --strip-components=1 --no-same-owner
"$HOME/jre/bin/java" -version
