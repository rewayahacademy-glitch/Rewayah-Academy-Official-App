"""Remplace quelques répliques sans refaire leur scène.

Usage : python poser.py <atelier>/<leçon> <repliques.json> essai z1 e42 e18 e43     écrit la scène d'essai z1 (mettre des répliques voisines : le ton vient du dialogue)
        python poser.py <atelier>/<leçon> <repliques.json> poser z1 e18 e43        après « atelier.sh voix » et « mesurer » : pose e18 et e43 dans leur vraie scène
"""
import json, os, shutil, sys
A, R, geste, z, ids = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8"))["scenes"], sys.argv[3], sys.argv[4], sys.argv[5:]
S = f"{A}/studio/src/pubs/serie2"; de = {l["id"]: s for s, L in R.items() for l in L}; L = {l["id"]: l for v in R.values() for l in v}
if geste == "essai":
    json.dump({"video": z, "lignes": [L[i] for i in ids]}, open(f"{S}/textes/{z}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1); print("ESSAI", z, len(ids), "répliques")
else:
    M = json.load(open(f"{S}/mesures/{z}.json"))
    for i in ids:
        v = de[i]; f = f"{S}/mesures/{v}.json"; m = json.load(open(f)); m[i] = M[i]; json.dump(m, open(f, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":")); shutil.copy(f"{A}/studio/public/audio/{z}/{i}.wav", f"{A}/studio/public/audio/{v}/{i}.wav"); print("POSÉ", i, "dans", v, f"{M[i]['duree']} s")
