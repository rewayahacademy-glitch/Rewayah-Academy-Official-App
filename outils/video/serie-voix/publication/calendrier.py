"""Le calendrier des publications : ce qui est parti, ce qui est programmé, ce qui vient ensuite.

    python3 calendrier.py                          l'état, et les prochaines vidéos à programmer
    python3 calendrier.py --suite 8 4              les 8 prochains créneaux de TikTok et Facebook, les 4 prochains de YouTube : vidéo, jour, heure
    python3 calendrier.py ajoute v36 2026-12-22T18:30 metricool 480490298      (heure de la Guinée ; pour Buffer : envoyer_buffer.py --noter)
Écrit calendrier.json. L'ordre de la suite vient de `VAL` et `INS` (page-videos/listes.py) : une utile le matin, une d'inscription le soir ;
le feuilleton « La page de maman » passe dans l'ordre. Une vidéo que le directeur n'a pas gardée sur la page ne se programme pas.
"""
import html, json, os, sys, urllib.request
from datetime import datetime, timedelta
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/calendrier.json"
C = json.load(open(F, encoding="utf-8")) if os.path.exists(F) else []
if sys.argv[1:2] == ["ajoute"]:
    v, quand, outil, num = sys.argv[2:6]; avant = next((x for x in C if x["video"] == v), {}); C = [x for x in C if x["video"] != v] + [{**avant, "video": v, "quand": quand, "outil": outil, "numero": num}]
    json.dump(sorted(C, key=lambda x: x["quand"]), open(F, "w", encoding="utf-8"), ensure_ascii=False, indent=1); sys.exit()
sys.path.insert(0, ICI + "/../page-videos")
from listes import ATTEND, INS, SITE, VAL  # noqa: E402


def site_dit_vrai():
    """Le site en ligne dit-il que le premier mois se paie avec la demande ? Sinon, les vidéos qui parlent du paiement attendent."""
    try: page = urllib.request.urlopen(urllib.request.Request("https://rewayahacademy.com/fr/tarifs", headers={"User-Agent": "Mozilla/5.0"}), timeout=20).read().decode("utf-8", "ignore")
    except OSError: return False
    return "se paie avec la demande" in " ".join(html.unescape(page).split())     # le site met des espaces insécables


pris = {x["video"] for x in C if x.get("quand")}; bloque = set(ATTEND) | (set() if site_dit_vrai() else set(SITE))
libres = lambda L: [v for v in L if v not in pris and v not in bloque]
if sys.argv[1:2] == ["--suite"]:
    n, y = int(sys.argv[2]), int(sys.argv[3]); matin, soir = libres(VAL), libres(INS); t = datetime.fromisoformat(max(x["quand"] for x in C if x.get("quand")))
    print("TikTok et Facebook (heure de la Guinée, donc +00:00) :")
    for _ in range(n):
        t = t.replace(hour=18, minute=30) if t.hour == 9 else (t + timedelta(days=1)).replace(hour=9, minute=0)
        L = matin if t.hour == 9 else soir; print(" ", t.isoformat(timespec="minutes"), L.pop(0) if L else "RIEN DE PRÊT")
    a = [x["video"] for x in C if not x.get("youtube")] + libres(VAL); t = datetime.fromisoformat(max(x["youtube"]["quand"] for x in C if x.get("youtube"))); print("YouTube (une par jour au plus) :")
    for v in a[:y]: t = (t + timedelta(days=1)).replace(hour=18, minute=30); print(" ", t.isoformat(timespec="minutes"), v)
    sys.exit()
for x in C: print(x["quand"].replace("T", " à "), x["video"], x["outil"], "· YouTube " + x["youtube"]["quand"].replace("T", " à ") if x.get("youtube") else "")
print("Pas encore sur YouTube (une par jour au plus) :", " ".join(x["video"] for x in C if not x.get("youtube")))
for nom, L in (("Utiles", VAL), ("Inscription", INS)): print(nom, "à programmer :", " ".join(libres(L)))
print("Attendent son « Je garde » :", " ".join(ATTEND), "| attendent le site :", " ".join(v for v in SITE if v in bloque) or "aucune")
