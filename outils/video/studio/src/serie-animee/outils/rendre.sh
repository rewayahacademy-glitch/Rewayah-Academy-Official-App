#!/usr/bin/env bash
# Mini-série animée : l'épisode fini, d'une seule commande (image, son, niveau de la voix, vérification). Jamais pendant un enregistrement de voix.
# Usage : bash src/serie-animee/outils/rendre.sh ep01 <dossier des voix coupées> [dossier de sortie, privé]      (depuis outils/video/studio)
set -euo pipefail
ep="$1"; voix="$2"; out="${3:-out/serie-animee}"; ici="src/serie-animee"; mkdir -p "$out"
pgrep -f "dialogue.py|voix_decrite.py|enregistrer.py" > /dev/null && { echo "ARRÊT : une voix s'enregistre"; exit 1; }
t=$SECONDS
/opt/outils-video/.venv/bin/python "$ici/outils/melange.py" "$ici/prive/$ep.json" "$voix" "$ici/prive/$ep.mesures.json" "$out/$ep.wav"
npx remotion render "$ici/index.tsx" "$ep" "$out/$ep-image.mp4" --concurrency=4 --crf=16 --pixel-format=yuv420p --muted --log=error
echo "image en $((SECONDS - t)) s"
ffmpeg -nostdin -y -loglevel error -i "$out/$ep-image.mp4" -i "$out/$ep.wav" -map 0:v -map 1:a -c:v copy -c:a pcm_s16le -shortest "$out/$ep-brut.mov"
/opt/outils-video/.venv/bin/python ../serie-voix/finir.py "$out/$ep-brut.mov" "$out/$ep-fini.mp4"
rm -f "$out/$ep-brut.mov"; ls -la "$out/$ep-fini.mp4"; echo "RENDU_OK $((SECONDS - t)) s"
