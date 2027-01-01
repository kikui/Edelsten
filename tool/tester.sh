#!/bin/sh
# Les tests de l'appli que les changements touchent : sh tool/tester.sh
# Un fichier de test est sauté s'il a déjà réussi, dans ce dossier ou un autre, avec exactement le code, les constantes et les données
# dont il se sert (tool/tests_touches.dart ; docs/tests.md dit comment, et ce que cela ne voit pas).
# Toute la suite : sh tool/tester.sh --tout, ou avec des options de flutter test : sh tool/tester.sh --name …
# Chaque fichier garde sa propre mémoire, mais tous sont compilés en une fois (--experimental-faster-testing) : bien moins de
# processeur. Ce mode n'occupe guère plus d'un cœur et écrit toujours dans build/isolate_spawning_tester : la suite
# est donc coupée en deux moitiés simultanées, chacune dans son dossier (des copies jetables).
# Flutter garde ses compilateurs ouverts pendant tous les tests (1,5 Go par moitié) : le script les ferme dès que les tests partent.
# Une moitié arrêtée par manque de mémoire, sans test en échec, est relancée une fois, seule, quand l'autre a fini.
set -eu
cd "$(dirname "$0")/.."

tout=
if [ "${1:-}" = --tout ]; then
  tout=oui
  shift
fi

travail=$(mktemp -d)
trap 'rm -rf "$travail"' EXIT
trap 'exit 130' INT TERM

copier() { # <dossier à créer>
  mkdir "$1"
  tar -cf - --exclude=./build --exclude=./.git --exclude=node_modules --exclude=./firebase/public . | tar -xf - -C "$1"
}

flutter pub get
moities="0 1"
dossier0=.
dossier1=$travail/copie1

# Le tri demande l'analyseur de code livré avec Flutter. Avec des options (--name…), un test réussi ne dirait rien de son fichier entier.
paquets=$(sed -n 's|^ *"flutterRoot": "file://\(.*\)",*$|\1/packages/flutter_tools/.dart_tool/package_config.json|p' .dart_tool/package_config.json 2>/dev/null || true)
memoire=${EDELSTEN_TESTS:-${XDG_CACHE_HOME:-$HOME/.cache}/edelsten-tests}
# Compiler l'outil et l'analyseur prend 20 s : fait une fois, puis gardé tant que ni l'un ni l'autre ne change.
preparer_tri() {
  outil=$memoire/outil-$(cat tool/tests_touches.dart "$paquets" "${paquets%/packages/*}/bin/cache/flutter.version.json" 2>/dev/null | cksum | tr ' ' -).dill
  [ ! -f "$outil" ] || return 0
  mkdir -p "$memoire" && find "$memoire" -maxdepth 1 -name 'outil-*.dill' -mtime +30 -exec rm -f {} + &&
    dart --packages="$paquets" --snapshot-kind=kernel --snapshot="$travail/outil.dill" tool/tests_touches.dart &&
    cp "$travail/outil.dill" "$outil.$$" && mv "$outil.$$" "$outil"
}
trier() {
  dart "$outil" "$@"
}

tri=
if [ $# -eq 0 ] && [ -f "$paquets" ]; then
  mkdir "$travail/traces"
  copier "$travail/original"
  if preparer_tri && trier choisir "$travail/original" "$travail/etat.json" "$memoire" > "$travail/choix"; then
    duree=$(head -n 1 "$travail/choix")
    if [ -z "$tout" ]; then
      set -- $(tail -n +2 "$travail/choix")
      [ $# -gt 0 ] || exit 0
      # Peu de tests : une seule moitié, tout compiler deux fois coûterait plus que ce que la seconde fait gagner.
      if [ "$duree" -lt 120 ]; then moities=0; fi
    fi
    for index in $moities; do
      cp -R "$travail/original" "$travail/copie$index"
      eval "dossier$index=\$travail/copie$index"
    done
    if [ "$moities" = 0 ]; then copies=$travail/copie0; else copies="$travail/copie0 $travail/copie1"; fi
    trier marquer "$travail/etat.json" "$travail/traces" "$travail/original" $copies && tri=oui
  fi
  if [ -z "$tri" ]; then
    echo "Le tri des tests n'a pas marché (voir plus haut) : toute la suite est lancée." >&2
    rm -rf "$travail/copie0" "$travail/copie1"
    moities="0 1"
    dossier0=.
    dossier1=$travail/copie1
    set --
  fi
fi
[ -n "$tri" ] || copier "$dossier1"

# Le compilateur de Flutter s'arrête proprement quand il lit « quit » ; tué, il ferait échouer Flutter. Écrire dans l'entrée d'un
# autre programme n'est possible que sous Linux : ailleurs, il reste ouvert et la suite tourne comme sans cette étape.
# Les crochets ([f]) évitent qu'un pgrep en trouve un autre, dont la ligne de commande contient le même motif.
fermer_compilateurs() { # <dossier> : attend que ses tests partent, donc que tout soit compilé
  sortie=$1/build/isolate_spawning_tester/
  while [ -d "$travail" ]; do
    if pgrep -f "[f]lutter_tester .*$sortie"; then
      for pid in $(pgrep -f "[f]rontend_server.* --output-dill $sortie"); do
        [ ! -p "/proc/$pid/fd/0" ] || echo quit > "/proc/$pid/fd/0" || true
      done
      return
    fi
    sleep 1
  done
}

moitie() { # <0 ou 1> [options] : montre la sortie et la garde, avec le code de fin
  index=$1
  shift
  eval "dossier=\$dossier$index"
  [ "$moities" = 0 ] || set -- --total-shards 2 --shard-index "$index" "$@"
  [ -z "$tri" ] || set -- --file-reporter "json:$travail/rapport$index" "$@"
  {
    code=0
    fermer_compilateurs "$(cd "$dossier" && pwd -P)" > /dev/null 2>&1 &
    veille=$!
    (cd "$dossier" && flutter test --no-pub --experimental-faster-testing --timeout 30s --reporter failures-only "$@") || code=$?
    kill "$veille" 2>/dev/null || true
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

seconde=
if [ "$moities" != 0 ]; then
  moitie 1 "$@" &
  seconde=$!
fi
moitie 0 "$@"
[ -z "$seconde" ] || wait "$seconde" || true

echec=0
incomplete=0
for index in $moities; do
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
if [ -n "$tri" ]; then
  set --
  for index in $moities; do set -- "$@" "$travail/rapport$index"; done
  trier noter "$travail/etat.json" "$travail/traces" "$memoire" "$@" ||
    echo "Les réussites n'ont pas été gardées : la prochaine suite les relancera." >&2
fi
[ "$echec" -eq 0 ] || echo "Des tests ont échoué : voir plus haut." >&2
[ "$incomplete" -eq 0 ] || echo "La suite n'est pas complète : une moitié s'est encore arrêtée, même seule." >&2
[ "$((echec + incomplete))" -eq 0 ] || exit 1
