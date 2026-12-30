#!/bin/sh
# Toute la suite de tests de l'appli : sh tool/tester.sh [options de flutter test]
# Chaque fichier garde sa propre mémoire, mais tous sont compilés en une fois (--experimental-faster-testing) : bien moins de
# processeur. Ce mode n'occupe guère plus d'un cœur et écrit toujours dans build/isolate_spawning_tester : la suite
# est donc coupée en deux moitiés simultanées, la seconde sur une copie jetable du dossier.
set -eu
cd "$(dirname "$0")/.."

copie=$(mktemp -d)
trap 'rm -rf "$copie"' EXIT
trap 'exit 130' INT TERM

flutter pub get
tar -cf - --exclude=./build --exclude=./.git --exclude=node_modules --exclude=./firebase/public . | tar -xf - -C "$copie"

moitie() { # <0 ou 1> [options]
  index=$1
  shift
  flutter test --no-pub --experimental-faster-testing --timeout 30s --reporter failures-only \
    --total-shards 2 --shard-index "$index" "$@"
}

(cd "$copie" && moitie 1 "$@") &
seconde=$!
echec=0
moitie 0 "$@" || echec=1
wait "$seconde" || echec=1
[ "$echec" -eq 0 ] || echo "Des tests ont échoué : voir plus haut." >&2
exit "$echec"
