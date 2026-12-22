#!/usr/bin/env bash
# Remet en place, dans une session neuve, ce que le dépôt public ne contient pas :
# public/ du studio (voix des vidéos, sons, logos), les 11 vidéos du 21/12, les références de voix de synthèse.
# Source : dépôt Hugging Face PRIVÉ rewayah/voix-rewayah (clé ajoutée par le proxy de la session).
set -euo pipefail
RACINE="$(cd "$(dirname "$0")/../../.." && pwd)"
DEST="${1:-/tmp/serie-videos}"
mkdir -p "$DEST"
/opt/outils-video/.venv/bin/python -I - "$DEST" <<'PY'
import sys
from huggingface_hub import snapshot_download
p = snapshot_download("rewayah/voix-rewayah", repo_type="dataset", allow_patterns=["serie-2026-12/*"],
                      local_dir=sys.argv[1], token="hf_proxyinjectedplaceholder000000000")
print(p)
PY
mkdir -p "$RACINE/outils/video/studio/public"
cp -rn "$DEST/serie-2026-12/studio-public/." "$RACINE/outils/video/studio/public/"
mkdir -p "$RACINE/outils/video/serie-voix/refs"
cp -n "$DEST"/serie-2026-12/references-voix/*.wav "$RACINE/outils/video/serie-voix/refs/"
(cd "$RACINE/outils/video/studio" && [ -d node_modules ] || npm ci --no-audit --no-fund)
echo "Vidéos du 21/12 : $DEST/serie-2026-12/videos-finales-2026-12-21"
echo RESTAURE_OK
