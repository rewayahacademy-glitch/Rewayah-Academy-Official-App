#!/usr/bin/env bash
# Installe la boîte à outils vidéo (testée le 19/12/2026 dans une session cloud, sans carte graphique).
# Usage : bash outils/video/installer.sh   (depuis la racine du dépôt)
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
python3 -m venv "$ICI/.venv"
"$ICI/.venv/bin/pip" install -q --upgrade pip
"$ICI/.venv/bin/pip" install -q torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu
"$ICI/.venv/bin/pip" install -q chatterbox-tts==0.1.7 faster-whisper==1.2.1
(cd "$ICI/studio" && npm ci)
echo "Prêt. Voix : $ICI/.venv/bin/python -I $ICI/voix.py \"Texte\" voix.wav"
echo "Vidéo : cd $ICI/studio && node src/serie-animee/outils/courte.mjs liste   (un film : … courte.mjs S-v36 film.mp4)"
