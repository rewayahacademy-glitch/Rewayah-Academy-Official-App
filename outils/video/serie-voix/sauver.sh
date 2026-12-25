#!/usr/bin/env bash
# L'inverse de restaurer.sh : range dans le dépôt Hugging Face PRIVÉ ce que le dépôt public ne doit jamais contenir.
# Usage : bash sauver.sh <dossier local> <chemin sous serie-2026-12/>
#   bash sauver.sh ../studio/public/audio/v06d studio-public/audio/v06d
#   bash sauver.sh ../studio/public/audio/bruits studio-public/audio/bruits
# S'arrête si le dépôt n'est pas privé.
set -euo pipefail
[ $# -eq 2 ] && [ -d "$1" ] || { echo "usage : sauver.sh <dossier local> <chemin sous serie-2026-12/>"; exit 2; }
/opt/outils-video/.venv/bin/python -I - "$(realpath "$1")" "$2" <<'PY'
import sys
from huggingface_hub import HfApi
api = HfApi(token="hf_proxyinjectedplaceholder000000000")
depot = "rewayah/voix-rewayah"
chemin = sys.argv[2].strip("/").removeprefix("serie-2026-12/")      # donné avec ou sans « serie-2026-12/ » : le 25/12/2026, le début mis deux fois a rangé un film un dossier trop loin
if not api.repo_info(depot, repo_type="dataset").private:
    sys.exit("ARRÊT : le dépôt n'est pas privé, rien n'est envoyé")
r = api.upload_folder(repo_id=depot, repo_type="dataset", folder_path=sys.argv[1],
                      path_in_repo="serie-2026-12/" + chemin,
                      commit_message="Vidéos : " + chemin, ignore_patterns=["*.log", "prises/*"])
print("SAUVE_OK", "serie-2026-12/" + chemin, len([f for f in api.list_repo_files(depot, repo_type="dataset") if f.startswith("serie-2026-12/" + chemin + "/")]), "fichiers")
PY
