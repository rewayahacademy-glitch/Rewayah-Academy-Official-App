"""Le calendrier des publications : ce qui est parti, ce qui est programmé, ce qui vient ensuite.

    python3 calendrier.py                          l'état, et les prochaines vidéos à programmer
    python3 calendrier.py ajoute v36 2026-12-22T18:30 metricool 480490298      (heure de la Guinée ; pour Buffer : envoyer_buffer.py --noter)
Écrit calendrier.json. L'ordre de la suite vient de `VAL` et `INS` (page-videos/listes.py) : une utile le matin, une d'inscription le soir ;
le feuilleton « La page de maman » passe dans l'ordre. Une vidéo que le directeur n'a pas gardée sur la page ne se programme pas.
"""
import json, os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/calendrier.json"
C = json.load(open(F, encoding="utf-8")) if os.path.exists(F) else []
if sys.argv[1:2] == ["ajoute"]:
    v, quand, outil, num = sys.argv[2:6]; avant = next((x for x in C if x["video"] == v), {}); C = [x for x in C if x["video"] != v] + [{**avant, "video": v, "quand": quand, "outil": outil, "numero": num}]
    json.dump(sorted(C, key=lambda x: x["quand"]), open(F, "w", encoding="utf-8"), ensure_ascii=False, indent=1); sys.exit()
sys.path.insert(0, ICI + "/../page-videos")
from listes import ATTEND, INS, VAL  # noqa: E402
pris = {x["video"] for x in C}
for x in C: print(x["quand"].replace("T", " à "), x["video"], x["outil"], "· YouTube " + x["youtube"]["quand"].replace("T", " à ") if x.get("youtube") else "")
print("Pas encore sur YouTube (une par jour au plus) :", " ".join(x["video"] for x in C if not x.get("youtube")))
for nom, L in (("Utiles", VAL), ("Inscription", INS)): print(nom, "à programmer :", " ".join(v for v in L if v not in pris and v not in ATTEND))
print("Attendent (accord du directeur, ou site) :", " ".join(v for v in ATTEND if v not in pris))
