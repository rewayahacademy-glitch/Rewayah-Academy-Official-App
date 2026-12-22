#!/usr/bin/env bash
# L'usine : des textes (studio/src/pubs/serie2/textes/vNN.json) aux vidéos finies. Une tâche lourde à la fois.
#   bash usine.sh voix 2 v12 v13       enregistre deux prises de chaque
#   bash usine.sh mesurer v12 v13      coupe les répliques, choisit les prises, son de studio, cale les mots
#   bash usine.sh rendre v12 v13       rend, finit le son, contrôle vite → studio/out/v12-fini.mp4
#   bash usine.sh file taches.txt      exécute chaque ligne du fichier, dans l'ordre ; on peut en ajouter pendant ce temps ;
#                                      s'arrête à la ligne « fin »
# Dossier de travail : $ATELIER (jamais dans le dépôt : il contient les voix).
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; STUDIO="$ICI/../studio"; T="$STUDIO/src/pubs/serie2/textes"
A="${ATELIER:-/tmp/atelier-videos}"; PY=/opt/outils-video/.venv/bin/python; PYD=/opt/outils-video/.venv-dialogue/bin/python
mkdir -p "$A"; faire="$1"; shift
case "$faire" in
voix)
  n="$1"; shift; "$PYD" "$ICI/enregistrer.py" "$A/serie" "$n" "$@" ;;
mesurer)
  cd "$ICI"; export OMP_NUM_THREADS=1 FILS=1; taches=()
  for v in "$@"; do for f in "$A/serie/$v"/p*.wav; do p="$(basename "$f" .wav)"; [ -f "$A/repliques/$v/bilan.$p.json" ] || taches+=("$v:$p"); done; done
  for k in 0 1 2 3; do lot=(); for i in "${!taches[@]}"; do [ $((i % 4)) = $k ] && lot+=("${taches[$i]}"); done
    [ ${#lot[@]} -gt 0 ] && "$PY" decouper.py --serie "$A/serie" "$A/repliques" "${lot[@]}" & done; wait
  "$PY" choisir.py "$A/repliques" "$@"
  printf '%s\n' "$@" | xargs -P 4 -I{} "$PY" studio_voix.py "$T/{}.json" "$A/repliques/{}" "$A/repliques/{}/choix.json" "$A/studio/{}" > /dev/null
  for k in 0 1 2; do lot=(); i=0; for v in "$@"; do [ $((i % 3)) = $k ] && lot+=("$v"); i=$((i + 1)); done
    [ ${#lot[@]} -gt 0 ] && "$PY" caler2.py --serie "$A/studio" "${lot[@]}" | grep -E "à écouter|note=0\.[0-5]|Error" & done; wait
  "$PY" index_autos.py; echo "MESURE_OK $*" ;;
rendre)
  cd "$STUDIO"; mkdir -p out; npx tsc --noEmit -p . || exit 1
  B="$(mktemp -d)"; trap 'rm -rf "$B"' EXIT; npx remotion bundle src/index.ts --out-dir "$B/b" --log=error > /dev/null 2>&1 || { echo "PAQUET RATE"; exit 1; }
  for v in "$@"; do t0=$SECONDS
    npx remotion render "$B/b" "S-$v" "out/$v.mp4" --concurrency="${FILS:-4}" --crf=18 --log=error 2>&1 | grep -v -i "memory\|docker\|cgroup"
    "$PY" "$ICI/finir.py" "out/$v.mp4" "out/$v-fini.mp4" > /dev/null && rm -f "out/$v.mp4"
    "$PY" "$ICI/srt.py" "$v" out > /dev/null
    "$PY" "$ICI/controle.py" "out/$v-fini.mp4" "$T/$v.json" --vite && echo "RENDU_OK $v $((SECONDS - t0)) s" || echo "RENDU_RATE $v"
  done ;;
file)
  i=0; while :; do i=$((i + 1)); while l="$(sed -n "${i}p" "$1")"; [ -z "$l" ]; do sleep 2; done
    [ "$l" = fin ] && break; echo "=== $(date -u +%H:%M:%S) $l"; bash "$ICI/usine.sh" $l; done; echo "=== FILE FINIE" ;;
*) echo "voix | mesurer | rendre | file"; exit 2 ;;
esac
