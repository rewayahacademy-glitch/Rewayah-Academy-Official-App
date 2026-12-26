#!/usr/bin/env bash
# Range les sons dans le dépôt Hugging Face PRIVÉ (jamais ici : ce dépôt est public), ou reprend de quoi refaire la page. N'efface jamais rien.
#   bash voix/ranger.sh garder    <dossier de la page>    <page>/voix et <page>/lecteur  ->  supports-2026-12/page/
#                                                         $ATELIER/<leçon>               ->  supports-2026-12/<leçon>/ (répliques, prises, mesures)
#   bash voix/ranger.sh reprendre <dossier de la page>    supports-2026-12/page/         ->  <page>/voix et <page>/lecteur
# S'arrête si le dépôt n'est pas privé.
set -euo pipefail
[ $# -eq 2 ] || { echo "usage : ranger.sh garder|reprendre <dossier de la page>"; exit 2; }
/opt/outils-video/.venv/bin/python -I - "$1" "$(realpath -m "$2")" "${ATELIER:-/tmp/atelier-supports}" <<'PY'
import os, sys, shutil, tempfile
from huggingface_hub import HfApi, snapshot_download
geste, page, atelier = sys.argv[1:]; jeton = "hf_proxyinjectedplaceholder000000000"; depot = "rewayah/voix-rewayah"; coin = "supports-2026-12"; api = HfApi(token=jeton)
if not api.repo_info(depot, repo_type="dataset").private: sys.exit("ARRÊT : le dépôt n'est pas privé")
if geste == "reprendre":
    d = snapshot_download(depot, repo_type="dataset", token=jeton, allow_patterns=[f"{coin}/page/*"], local_dir=tempfile.mkdtemp())
    for x in ("voix", "lecteur"): shutil.copytree(f"{d}/{coin}/page/{x}", f"{page}/{x}", dirs_exist_ok=True)
    print("REPRIS", {x: len(os.listdir(f"{page}/{x}")) for x in ("voix", "lecteur")}); sys.exit()
envoie = lambda src, dst, mot, **o: api.upload_folder(repo_id=depot, repo_type="dataset", folder_path=src, path_in_repo=f"{coin}/{dst}", commit_message=f"Supports : {mot}", **o)
for x in ("voix", "lecteur"): envoie(f"{page}/{x}", f"page/{x}", f"la page, {x}", allow_patterns=["*.mp4", "*.json"])
for l in sorted(os.listdir(atelier)) if os.path.isdir(atelier) else []:
    A = f"{atelier}/{l}"
    for src, dst in ((f"{A}/studio/public/audio", "repliques"), (f"{A}/serie", "prises"), (f"{A}/studio/src/pubs/serie2/mesures", "mesures")):
        if os.path.isdir(src): envoie(src, f"{l}/{dst}", f"{l}, {dst}", ignore_patterns=["bruits/*"])
print("RANGE_OK", len([f for f in api.list_repo_files(depot, repo_type="dataset") if f.startswith(coin + "/")]), "fichiers dans", coin)
PY
