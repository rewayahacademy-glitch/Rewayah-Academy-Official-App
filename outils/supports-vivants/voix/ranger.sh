#!/usr/bin/env bash
# Range les voix d'une leçon dans le dépôt Hugging Face PRIVÉ (jamais ici : ce dépôt est public), ou les reprend.
#   bash ranger.sh garder   e1-l02 <dossier de la page>     $ATELIER et <page>/voix  ->  supports-2026-12/e1-l02/
#   bash ranger.sh reprendre e1-l02 <dossier de la page>    supports-2026-12/e1-l02/voix  ->  <page>/voix (assez pour reconstruire la page)
# S'arrête si le dépôt n'est pas privé.
set -euo pipefail
[ $# -eq 3 ] || { echo "usage : ranger.sh garder|reprendre <leçon> <dossier de la page>"; exit 2; }
/opt/outils-video/.venv/bin/python -I - "$1" "$2" "$(realpath -m "$3")" "${ATELIER:-/tmp/atelier-supports}" <<'PY'
import os, sys, shutil, tempfile
from huggingface_hub import HfApi, snapshot_download
geste, lecon, page, atelier = sys.argv[1:]; jeton = "hf_proxyinjectedplaceholder000000000"; depot = "rewayah/voix-rewayah"; sous = f"supports-2026-12/{lecon}"
api = HfApi(token=jeton)
if not api.repo_info(depot, repo_type="dataset").private: sys.exit("ARRÊT : le dépôt n'est pas privé")
if geste == "reprendre":
    d = snapshot_download(depot, repo_type="dataset", token=jeton, allow_patterns=[f"{sous}/voix/*"], local_dir=tempfile.mkdtemp())
    os.makedirs(f"{page}/voix", exist_ok=True)
    for f in os.listdir(f"{d}/{sous}/voix"): shutil.copy(f"{d}/{sous}/voix/{f}", f"{page}/voix/{f}")
    print("REPRIS", sorted(os.listdir(f"{page}/voix"))); sys.exit()
t = tempfile.mkdtemp(); A = f"{atelier}/{lecon}"
shutil.copytree(f"{page}/voix", f"{t}/voix"); shutil.copytree(f"{A}/studio/public/audio", f"{t}/repliques", ignore=shutil.ignore_patterns("bruits")); shutil.copytree(f"{A}/serie", f"{t}/prises"); shutil.copytree(f"{A}/studio/src/pubs/serie2/mesures", f"{t}/mesures")
api.upload_folder(repo_id=depot, repo_type="dataset", folder_path=t, path_in_repo=sous, commit_message=f"Supports : voix de la leçon {lecon}")
print("RANGE_OK", len([f for f in api.list_repo_files(depot, repo_type="dataset") if f.startswith(sous + "/")]), "fichiers dans", sous)
PY
