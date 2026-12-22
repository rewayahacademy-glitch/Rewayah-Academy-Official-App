#!/usr/bin/env bash
# Mini-série animée : l'épisode fini, d'une seule commande (image plan par plan, son, niveau de la voix, vérification). Jamais pendant un enregistrement de voix.
# Usage : bash src/serie-animee/outils/rendre.sh ep01 <dossier des voix coupées> [dossier de sortie, privé] [plans à refaire "vol,classe" | tout | son]      (depuis outils/video/studio)
# Sans quatrième mot : les plans qui manquent ou dont la durée a changé. « son » : l'image déjà faite, avec un nouveau mélange.
set -euo pipefail
ep="$1"; voix="$2"; out="${3:-out/serie-animee}"; quoi="${4:-}"; ici="src/serie-animee"; mkdir -p "$out"
pgrep -f "dialogue.py|voix_decrite.py|enregistrer.py|meme_voix.py" > /dev/null && { echo "ARRÊT : une voix s'enregistre"; exit 1; }
t=$SECONDS
/opt/outils-video/.venv/bin/python "$ici/outils/melange.py" "$ici/prive/$ep.json" "$voix" "$ici/prive/$ep.mesures.json" "$out/$ep.wav"
[ "$quoi" = son ] || node "$ici/outils/plans.mjs" "$ep" "$out" "$quoi" 2>&1 | grep --line-buffered -v -i "memory\|docker"
ffmpeg -nostdin -y -loglevel error -i "$out/$ep-image.mp4" -i "$out/$ep.wav" -map 0:v -map 1:a -c:v copy -c:a pcm_s16le -shortest "$out/$ep-brut.mov"
/opt/outils-video/.venv/bin/python ../serie-voix/finir.py "$out/$ep-brut.mov" "$out/$ep-fini.mp4"
rm -f "$out/$ep-brut.mov"; ls -la "$out/$ep-fini.mp4"; echo "RENDU_OK $((SECONDS - t)) s"
