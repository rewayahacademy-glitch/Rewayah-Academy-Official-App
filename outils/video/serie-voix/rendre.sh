#!/usr/bin/env bash
# Rend une ou plusieurs vidéos de la deuxième série, puis finit leur son. Jamais pendant que des voix se fabriquent.
# Usage : bash rendre.sh V06D V06S V11      → studio/out/v06d-fini.mp4 …
# Une vidéo à la fois ; le paquet n'est fait qu'une fois.
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; STUDIO="$ICI/../studio"; PY=/opt/outils-video/.venv/bin/python
# (Dans une session cloud, mettre une tâche en pause avec kill -STOP l'arrête pour de bon : on attend, c'est tout.)
if ps -eo comm,args | awk '$1 ~ /^python/ && /voix_lot.py|dialogue.py|timbre.py/' | grep -q .; then echo "Des voix se fabriquent : attendre avant de rendre."; exit 3; fi
cd "$STUDIO"; mkdir -p out
npx tsc --noEmit -p .
PAQUET="$(mktemp -d)"; trap 'rm -rf "$PAQUET"' EXIT
npx remotion bundle src/index.ts --out-dir "$PAQUET/b" --log=error > /dev/null 2>&1
for v in "$@"; do
  n="$(echo "$v" | tr '[:upper:]' '[:lower:]')"
  npx remotion render "$PAQUET/b" "$v" "out/$n.mp4" --concurrency="${FILS:-3}" --crf=17 --log=error 2>&1 | grep -v -i "memory\|docker\|cgroup" || true
  "$PY" "$ICI/finir.py" "out/$n.mp4" "out/$n-fini.mp4"
  "$PY" "$ICI/srt.py" "$n" out > /dev/null
  echo "RENDU_OK $v $(ffprobe -v error -show_entries format=duration,size -of csv=p=0 "out/$n-fini.mp4")"
done
