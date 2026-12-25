#!/usr/bin/env bash
# L'usine : des textes (studio/src/pubs/serie2/textes/vNN.json) aux vidéos finies. Une tâche lourde à la fois.
#   bash usine.sh voix 2 v12 v13       enregistre deux prises de chaque
#   bash usine.sh mesurer v12 v13      coupe les répliques, choisit les prises, son de studio, cale les mots
#   bash usine.sh rendre v12 v13       rend, finit le son, contrôle vite → studio/out/v12-fini.mp4
#   bash usine.sh planche p.png v12 …  une rangée par vidéo, une image par phrase : à regarder avant de rendre
#   bash usine.sh pellicule p.png v24  les passages où la voix se tait, image par image, dans la vidéo finie (v97:l10 : une réplique précise)
#   bash usine.sh entendre v12 v13     réécoute les vidéos finies et compare avec le texte ; dit si l'on entend le nom d'Allah
#   bash usine.sh prononciation v12 …  les sons mal dits que `entendre` laisse passer (« pluss un bruit ») ; --prises v12:l6 : prise par prise
#   bash usine.sh formule v12 …        « paix et salut sur lui » : bien prononcé, ou à refaire (condition du directeur, 25/12/2026) ; --prises v12:l6 aussi
#   python3 traductions.py c54_17      la traduction publiée d'un verset, lue dans deux éditions ; puis python3 sources.py, et "muet": "c54_17" dans la phrase
#   bash usine.sh page dossier         la page « Vos vidéos, à valider » et ses aperçus légers, pour toutes les vidéos rendues
#   bash usine.sh file taches.txt      exécute chaque ligne du fichier, dans l'ordre ; on peut en ajouter pendant ce temps ;
#                                      s'arrête à la ligne « fin »
# Dossier de travail : $ATELIER (jamais dans le dépôt : il contient les voix).
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; STUDIO="$ICI/../studio"; T="$STUDIO/src/pubs/serie2/textes"
A="${ATELIER:-/tmp/atelier-videos}"; PY=/opt/outils-video/.venv/bin/python; PYD=/opt/outils-video/.venv-dialogue/bin/python
mkdir -p "$A"; faire="$1"; shift
case "$faire" in
voix)
  while [[ "$1" == *=* ]]; do export "${1?}"; shift; done   # réglages d'un soir : voix CHALEUR=0.7 3 v70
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
  cd "$STUDIO"; mkdir -p out; npx tsc --noEmit -p . || exit 1   # les types sont ceux de notre moteur : un réglage qu'il ne connaît pas s'arrête ici
  for v in "$@"; do t0=$SECONDS
    grep -q '"muet"' "$T/$v.json" && "$PY" "$ICI/muet.py" "$v"   # la voix se tait à ces phrases : aucun son ne doit y rester
    "$PY" "$ICI/complet.py" "$v" || { echo "RENDU_RATE $v"; continue; }
    case "$v" in v06d|v11) id="$(echo "$v" | tr a-z A-Z)" ;; *) id="S-$v" ;; esac
    node src/serie-animee/outils/courte.mjs "$id" "out/$v-fini.mp4" "${FILS:-4}" | grep "À REVOIR"   # l'image, le son, le volume : tout est fait
    "$PY" "$ICI/srt.py" "$v" out > /dev/null
    "$PY" "$ICI/controle.py" "out/$v-fini.mp4" "$T/$v.json" --vite && echo "RENDU_OK $v $((SECONDS - t0)) s" || echo "RENDU_RATE $v"
  done ;;
planche)
  python3 "$ICI/index_autos.py" --tout > /dev/null; FILS="${FILS:-4}" node "$ICI/planche_serie.mjs" "$1" 200 "${@:2}" 2>&1 | grep "RATE\|images"; python3 "$ICI/index_autos.py" > /dev/null; echo "PLANCHE_OK $1" ;;
pellicule) "$PY" "$ICI/pellicule.py" "$@" ;;
entendre) FILS="${FILS:-4}" "$PY" "$ICI/controle.py" --entendre "$@"; echo "ENTENDU_OK" ;;
prononciation|formule)
  command -v uv > /dev/null || export PATH="$PATH:/root/.local/bin"
  "$PY" -c "import phonemizer, espeakng_loader" 2> /dev/null || uv pip install -q --python "$PY" phonemizer-fork espeakng-loader
  prises=(); [ "${1:-}" = --prises ] && { prises=(--prises "$A/repliques"); shift; }
  "$PY" "$ICI/$faire.py" "${prises[@]}" "$@" ;;
page) python3 "$ICI/page-videos/faire.py" "$@" && echo "PAGE_OK $1" ;;
file)
  i=0; while :; do i=$((i + 1)); while l="$(sed -n "${i}p" "$1")"; [ -z "$l" ]; do sleep 2; done
    [ "$l" = fin ] && break; echo "=== $(date -u +%H:%M:%S) $l"; bash "$ICI/usine.sh" $l; done; echo "=== FILE FINIE" ;;
*) echo "voix | mesurer | planche | rendre | pellicule | entendre | prononciation | formule | page | file"; exit 2 ;;
esac
