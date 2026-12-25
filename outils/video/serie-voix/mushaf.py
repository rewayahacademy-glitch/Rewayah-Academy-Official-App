"""Le Mushaf du dépôt (Médine, 15 lignes, texte KFGQPC UthmanicHafs), verset par verset ; et la comparaison de la banque des vidéos avec lui.

Usage : python3 mushaf.py                 compare chaque parole du Coran de sources.json : identique, ou montrée avec sa différence (sort 1)
        python3 mushaf.py 112:1 2:286     le texte de ces versets, mots numérotés, pour choisir un extrait
Le pilote, 25/12/2026 : « texte arabe comparé au Mushaf du dépôt pour le Coran, référence exacte, traduction publiée et nommée ».
"""
import glob, json, os, re, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../"); _M = {}


def mushaf():
    """Une page est une suite de lignes « T;0;51:7:3:texte¦51:8:3:texte » : sourate, verset, place dans la ligne, texte."""
    if not _M:
        for f in sorted(glob.glob(R + "web/livres/madina15-p*.json")):
            for page in json.load(open(f, encoding="utf-8"))["donnees"]:
                for ligne in page.split("\n"):
                    if ligne.startswith("T;"):
                        for x in ligne.split(";", 2)[2].split("¦"):
                            m = re.match(r"(\d+):(\d+):\d+:(.*)", x)
                            if m: _M.setdefault(f"{m[1]}:{m[2]}", []).append(m[3].strip())
    return _M


verset = lambda ref: " ".join(mushaf()[ref])

if __name__ == "__main__":
    if sys.argv[1:]:
        for r in sys.argv[1:]: print(r, " ".join(f"{i}:{m}" for i, m in enumerate(verset(r).split(" "))))
        sys.exit()
    S = json.load(open(R + "outils/video/studio/src/pubs/serie2/sources.json", encoding="utf-8")); faute = n = 0
    for k, x in S.items():
        if not x.get("coran"): continue
        v = verset(x["ref"].removeprefix("Coran ").split(" ")[0]); n += 1
        if f" {x['ar']} " not in f" {v} ": faute += 1; print(f"DIFFÈRE {k} ({x['ref']})\n   banque : {x['ar']}\n   Mushaf : {v}")
    print(f"MUSHAF {n} paroles du Coran comparées, {n - faute} identiques au Mushaf du dépôt ({len(mushaf())} versets lus)"); sys.exit(1 if faute else 0)
