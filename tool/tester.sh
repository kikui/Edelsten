#!/bin/sh
# Toute la suite de tests de l'appli : sh tool/tester.sh [options de flutter test]
# Chaque fichier garde sa propre mémoire, mais tous sont compilés en une fois (--experimental-faster-testing) : bien moins de
# processeur. Ce mode n'occupe guère plus d'un cœur et écrit toujours dans build/isolate_spawning_tester : la suite
# est donc coupée en deux moitiés simultanées, la seconde sur une copie jetable du dossier.
# Une moitié arrêtée par manque de mémoire, sans test en échec, est relancée une fois, seule, quand l'autre a fini.
set -eu
cd "$(dirname "$0")/.."

travail=$(mktemp -d)
copie=$travail/copie
trap 'rm -rf "$travail"' EXIT
trap 'exit 130' INT TERM

flutter pub get
mkdir "$copie"
tar -cf - --exclude=./build --exclude=./.git --exclude=node_modules --exclude=./firebase/public . | tar -xf - -C "$copie"

moitie() { # <0 ou 1> [options] : montre la sortie et la garde, avec le code de fin
  index=$1
  shift
  [ "$index" -eq 0 ] && dossier=. || dossier=$copie
  {
    code=0
    (cd "$dossier" && flutter test --no-pub --experimental-faster-testing --timeout 30s --reporter failures-only \
      --total-shards 2 --shard-index "$index" "$@") || code=$?
    echo "$code" > "$travail/code$index"
  } 2>&1 | tee "$travail/sortie$index"
}

reussie() { # <0 ou 1>
  [ "$(cat "$travail/code$1" 2>/dev/null)" = 0 ]
}

# Le système tue un programme quand la mémoire manque : le compilateur (Flutter l'écrit, aucun test n'a encore tourné),
# le moteur des tests (code 247) ou Flutter lui-même (137). Un test en échec n'est jamais relancé.
memoire_manquait() { # <0 ou 1>
  ! grep -qE '\[E\]|Some tests failed' "$travail/sortie$1" || return 1
  case "$(cat "$travail/code$1" 2>/dev/null)" in 137 | 247) return 0 ;; esac
  grep -qx 'The Dart compiler exited unexpectedly\.' "$travail/sortie$1"
}

moitie 1 "$@" &
seconde=$!
moitie 0 "$@"
wait "$seconde" || true

echec=0
incomplete=0
for index in 0 1; do
  if reussie "$index"; then continue; fi
  if memoire_manquait "$index"; then
    echo "Moitié $((index + 1)) sur 2 arrêtée sans test en échec, sans doute par manque de mémoire : relancée seule." >&2
    moitie "$index" "$@"
    if reussie "$index"; then
      echo "Moitié $((index + 1)) sur 2 : passée, relancée seule." >&2
      continue
    fi
  fi
  if memoire_manquait "$index"; then incomplete=1; else echec=1; fi
done
[ "$echec" -eq 0 ] || echo "Des tests ont échoué : voir plus haut." >&2
[ "$incomplete" -eq 0 ] || echo "La suite n'est pas complète : une moitié s'est encore arrêtée, même seule." >&2
[ "$((echec + incomplete))" -eq 0 ] || exit 1
