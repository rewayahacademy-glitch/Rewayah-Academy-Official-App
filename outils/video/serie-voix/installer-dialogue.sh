#!/usr/bin/env bash
# Installe, à part, l'outil qui joue un dialogue d'un seul souffle (Kyutai TTS 1.6B, paquet `moshi`). Environ une minute.
# Usage : bash installer-dialogue.sh   → /opt/outils-video/.venv-dialogue ; le modèle (4 Go) se télécharge au premier usage.
set -euo pipefail
ICI=/opt/outils-video/.venv-dialogue
command -v uv > /dev/null || export PATH="$PATH:/root/.local/bin"
uv venv -q --python 3.12 "$ICI"
uv pip install -q --python "$ICI/bin/python" --index-strategy unsafe-best-match --extra-index-url https://download.pytorch.org/whl/cpu \
  "torch==2.6.0+cpu" "moshi==0.2.13" soundfile
"$ICI/bin/python" -c "import moshi, torch; print('DIALOGUE_OK', torch.__version__)"
