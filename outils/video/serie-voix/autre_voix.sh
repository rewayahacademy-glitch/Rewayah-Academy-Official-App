#!/usr/bin/env bash
# La même vidéo, déjà rendue, avec une autre paire de voix (mêmes mots, mêmes instants) : l'image n'est pas refaite.
# Usage : bash autre_voix.sh V06D v06d-timbre      → studio/out/v06d-timbre-fini.mp4
# Il faut out/v06d.mp4 (rendre.sh) et public/audio/v06d-timbre/ (meme_coupe.py).
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; cd "$ICI/../studio"; v="$1"; d="$2"; n="$(echo "$v" | tr '[:upper:]' '[:lower:]')"
[ -f "out/$n.mp4" ] && [ -d "public/audio/$d" ] || { echo "manque out/$n.mp4 ou public/audio/$d"; exit 2; }
mkdir -p out/son
npx remotion render src/index.ts "$v" "out/son/$d.wav" --codec=wav --concurrency="${FILS:-2}" --log=error --props="{\"dossier\":\"$d\"}" 2>&1 | grep -v -i "memory\|docker\|cgroup" || true
ffmpeg -nostdin -loglevel error -y -i "out/$n.mp4" -i "out/son/$d.wav" -map 0:v -map 1:a -c copy -shortest "out/son/$d.mkv"
/opt/outils-video/.venv/bin/python "$ICI/finir.py" "out/son/$d.mkv" "out/$d-fini.mp4"
echo "AUTRE_VOIX_OK $(ffprobe -v error -show_entries format=duration,size -of csv=p=0 "out/$d-fini.mp4")"
