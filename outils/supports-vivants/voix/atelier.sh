#!/usr/bin/env bash
# Les voix d'une leçon vivante. Reprend l'usine des vidéos (outils/video/serie-voix) sans la modifier : elle est copiée dans l'atelier.
#   bash atelier.sh preparer e1-l02            copie l'usine et écrit un texte par scène
#   bash atelier.sh voix e1-l02 3 [e1 a2 …]    trois prises de chaque scène (toutes, ou celles qu'on nomme)
#   bash atelier.sh mesurer e1-l02 [e1 a2 …]   coupe, choisit la meilleure prise, son de studio, mots et lèvres
# Refaire quelques répliques seulement : poser.py (essai), puis voix et mesurer sur la scène d'essai, puis poser.py (poser).
# Atelier : $ATELIER (jamais dans le dépôt : il contient les voix). Une session neuve : bash ../../video/serie-voix/installer-dialogue.sh
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; A="${ATELIER:-/tmp/atelier-supports}/$2"; L="$ICI/../lecons/$2"
PY=/opt/outils-video/.venv/bin/python; PYD=/opt/outils-video/.venv-dialogue/bin/python; T="$A/studio/src/pubs/serie2/textes"
scenes() { if [ $# -gt 0 ]; then echo "$@"; else python3 -c "import json;print(*json.load(open('$L/repliques.json'))['scenes'])"; fi; }
case "$1" in
preparer)
  mkdir -p "$T" "$A/studio/src/pubs/serie2/mesures" "$A/studio/public/audio"; cp -r "$ICI/../../video/serie-voix" "$A/"
  python3 "$L/repliques.py" && python3 - "$L/repliques.json" "$T" <<'PY'
import json, sys
R = json.load(open(sys.argv[1]))
for s, l in R["scenes"].items(): json.dump({"video": s, "lignes": l}, open(f"{sys.argv[2]}/{s}.json", "w"), ensure_ascii=False, indent=1)
print("PRET", len(R["scenes"]), "scènes")
PY
  ;;
voix) n="$3"; shift 3; "$PYD" "$A/serie-voix/enregistrer.py" "$A/serie" "$n" $(scenes "$@") ;;
mesurer)
  shift 2; S=($(scenes "$@")); cd "$A/serie-voix"; export OMP_NUM_THREADS=1 FILS=1; taches=()
  for v in "${S[@]}"; do for f in "$A/serie/$v"/p*.wav; do p="$(basename "$f" .wav)"; [ -f "$A/repliques/$v/bilan.$p.json" ] || taches+=("$v:$p"); done; done
  for k in 0 1 2 3; do lot=(); for i in "${!taches[@]}"; do [ $((i % 4)) = $k ] && lot+=("${taches[$i]}"); done
    [ ${#lot[@]} -gt 0 ] && "$PY" decouper.py --serie "$A/serie" "$A/repliques" "${lot[@]}" & done; wait
  "$PY" "$ICI/sons.py" "$A/repliques" "$L/repliques.json" "${S[@]}"
  "$PY" choisir.py "$A/repliques" "${S[@]}"
  printf '%s\n' "${S[@]}" | xargs -P 4 -I{} "$PY" studio_voix.py "$T/{}.json" "$A/repliques/{}" "$A/repliques/{}/choix.json" "$A/studio-voix/{}" > /dev/null
  for k in 0 1 2; do lot=(); i=0; for v in "${S[@]}"; do [ $((i % 3)) = $k ] && lot+=("$v"); i=$((i + 1)); done
    [ ${#lot[@]} -gt 0 ] && "$PY" caler2.py --serie "$A/studio-voix" "${lot[@]}" | grep -E "à écouter|note=0\.[0-5]|Error" & done; wait
  echo "MESURE_OK ${S[*]}" ;;
*) echo "preparer | voix | mesurer"; exit 2 ;;
esac
