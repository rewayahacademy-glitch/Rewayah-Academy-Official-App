"""Le calendrier des publications : ce qui est parti, ce qui est programmé, ce qui vient ensuite.

    python3 calendrier.py                          l'état, et les prochaines vidéos à programmer
    python3 calendrier.py --suite 8 4              les 8 prochains créneaux de TikTok et Facebook, les 4 prochains de YouTube : vidéo, jour, heure
    python3 calendrier.py ajoute v36 2026-12-22T18:30 metricool 480490298      (heure de la Guinée ; pour Buffer : envoyer_buffer.py --noter)
    python3 calendrier.py --plan                   écrit plan.json : la date de toutes les vidéos, jusqu'à la dernière (si le directeur garde les nouvelles) ;
                                                   celles mises de côté (`RETENUES`) y sont sans date
Écrit calendrier.json. L'ordre de la suite vient de `MATINS` et `SOIRS` (page-videos/listes.py) ; le feuilleton « La page de maman » passe dans
l'ordre, le soir. Une vidéo que le directeur n'a pas gardée sur la page ne se programme pas : la suivante prend sa place.
"""
import html, json, os, sys, urllib.request
from datetime import datetime, timedelta
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/calendrier.json"
C = json.load(open(F, encoding="utf-8")) if os.path.exists(F) else []
if sys.argv[1:2] == ["ajoute"]:
    v, quand, outil, num = sys.argv[2:6]; avant = next((x for x in C if x["video"] == v), {}); C = [x for x in C if x["video"] != v] + [{**avant, "video": v, "quand": quand, "outil": outil, "numero": num}]
    json.dump(sorted(C, key=lambda x: x["quand"]), open(F, "w", encoding="utf-8"), ensure_ascii=False, indent=1); sys.exit()
sys.path.insert(0, ICI + "/../page-videos")
from listes import ATTEND, INS, MATINS, RETENUES, SITE, SOIRS, VAL, suite, suite_youtube  # noqa: E402


def site_dit_vrai():
    """Le site en ligne dit-il que le premier mois se paie avec la demande ? Sinon, les vidéos qui parlent du paiement attendent."""
    try: page = urllib.request.urlopen(urllib.request.Request("https://rewayahacademy.com/fr/tarifs", headers={"User-Agent": "Mozilla/5.0"}), timeout=20).read().decode("utf-8", "ignore")
    except OSError: return False
    return "se paie avec la demande" in " ".join(html.unescape(page).split())     # le site met des espaces insécables


pris = {x["video"] for x in C if x.get("quand")}; attend_site = set() if site_dit_vrai() else set(SITE); bloque = set(ATTEND) | attend_site | set(RETENUES)
libres = lambda L: [v for v in L if v not in pris and v not in bloque]
dernier = datetime.fromisoformat(max(x["quand"] for x in C if x.get("quand"))); dernier_yt = datetime.fromisoformat(max(x["youtube"]["quand"] for x in C if x.get("youtube")))
if sys.argv[1:2] == ["--plan"]:
    # Le plan suppose qu'il garde les nouvelles et que le site est corrigé ; `attend` dit ce qui manque encore à chaque vidéo pour partir. Une date affichée est une date vraie :
    # une vidéo mise de côté n'en a pas.
    P = {x["video"]: {"quand": x["quand"], "etat": "programmée"} | ({"facebook": x["facebook"]} if x.get("facebook") else {}) for x in C if x.get("quand")}      # `facebook` : son heure, quand elle n'est pas celle de TikTok
    for t, v in suite(set(P), set(RETENUES), dernier, len(MATINS) + len(SOIRS)):     # une vidéo de côté ne prend la place de personne
        if v: P[v] = {"quand": t.isoformat(timespec="minutes"), "etat": "prévue"}
    yt = {x["video"]: x["youtube"]["quand"] for x in C if x.get("youtube")}
    for t, v in suite_youtube(sorted((v for v in P if v not in yt), key=lambda v: P[v]["quand"]), dernier_yt, 999): yt[v] = t.isoformat(timespec="minutes")
    for v, x in P.items(): x["youtube"] = yt[v]; x["attend"] = "" if x["etat"] == "programmée" else "site" if v in attend_site else "garder" if v in ATTEND else ""
    d = sorted(x["quand"] for x in P.values()); datees = len(P)
    P |= {v: {"quand": "", "etat": "de côté", "youtube": "", "attend": r} for v, r in RETENUES.items() if v not in P}
    if set(P) != set(VAL + INS): sys.exit("Vidéos sans date ni raison : " + " ".join(sorted(set(VAL + INS) ^ set(P))))
    json.dump(dict(sorted(P.items(), key=lambda x: x[1]["quand"] or "9")), open(ICI + "/plan.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(datees, "vidéos datées,", len(P) - datees, "mises de côté ; TikTok et Facebook jusqu'au", d[-1], "; YouTube jusqu'au", max(yt.values())); sys.exit()
if sys.argv[1:2] == ["--suite"]:
    n, y = int(sys.argv[2]), int(sys.argv[3]); print("TikTok et Facebook (heure de la Guinée, donc +00:00) :"); S = suite(pris, bloque, dernier, n)
    for t, v in S: print(" ", t.isoformat(timespec="minutes"), v or "RIEN DE PRÊT")
    a = [x["video"] for x in C if not x.get("youtube")] + [v for _, v in suite(pris, bloque, dernier, 200) if v]; print("YouTube (une par jour au plus) :")
    for t, v in suite_youtube(a, dernier_yt, y): print(" ", t.isoformat(timespec="minutes"), v)
    sys.exit()
for x in C: print(x["quand"].replace("T", " à "), x["video"], x["outil"], "· YouTube " + x["youtube"]["quand"].replace("T", " à ") if x.get("youtube") else "")
print("Pas encore sur YouTube (une par jour au plus) :", " ".join(x["video"] for x in C if not x.get("youtube")))
for nom, L in (("Le matin", MATINS), ("Le soir", SOIRS)): print(nom, "à programmer :", " ".join(libres(L)))
print("Mises de côté :", " ".join(f"{v} ({r})" for v, r in RETENUES.items())); print("Attendent son « Je garde » :", " ".join(v for v in ATTEND if v not in RETENUES), "| attendent le site :", " ".join(v for v in SITE if v in attend_site) or "aucune")
