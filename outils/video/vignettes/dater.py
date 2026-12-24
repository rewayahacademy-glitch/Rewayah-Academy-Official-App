"""Remet à jour toutes les dates de la page des vignettes d'après le plan. À lancer après chaque déplacement :
    python3 ../serie-voix/publication/calendrier.py --plan && python3 dater.py
Change dans page.html : le jour écrit sous chaque vignette, l'ordre des listes, et la table S des sorties (Facebook, YouTube). Ne touche à aucun autre texte."""
import json, os, re
from datetime import datetime
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/page.html"; PLAN = json.load(open(ICI + "/../serie-voix/publication/plan.json", encoding="utf-8")); t = open(F, encoding="utf-8").read()
J = "Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche".split(); M = "janvier février mars avril mai juin juillet août septembre octobre novembre décembre".split()
fb = lambda n: PLAN["v" + n].get("facebook") or PLAN["v" + n]["quand"]      # l'heure de Facebook, quand elle n'est pas celle de TikTok
q = lambda n: datetime.fromisoformat(fb(n)); num = lambda d: "1er" if d.day == 1 else str(d.day)
heure = lambda d: f"{d.hour} h" + (f" {d.minute:02d}" if d.minute else "")
precis = lambda d: f"{J[d.weekday()]} {num(d)}{'' if d.month == 12 else ' ' + M[d.month - 1]}, {heure(d)}"
for nom, court in (("P", False), ("X", False), ("T", True)):
    m = re.search(rf"const {nom}=(\[\[.*?\]\]);", t, re.S); L = json.loads(m[1])
    for x in L: x[2] = f"Le {num(q(x[0]))} {M[q(x[0]).month - 1]}" if court and x[0] != "02" else precis(q(x[0]))
    L.sort(key=lambda x: q(x[0])); t = t[:m.start(1)] + "[" + ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in L) + "]" + t[m.end(1):]
m = re.search(r"const S=\{(.*?)\};", t, re.S); noms = re.findall(r'(?:"(\d+)"|(\d+)):\[', m[1]); noms = [a or b for a, b in noms]
cle = lambda n: f'"{n}"' if n.startswith("0") else n
t = t[:m.start(1)] + ",".join(f'{cle(n)}:["{fb(n)}","{PLAN["v" + n]["youtube"]}"]' for n in sorted(noms, key=fb)) + t[m.end(1):]
open(F, "w", encoding="utf-8").write(t); print(len(noms), "sorties datées,", "Facebook jusqu'au", max(map(fb, noms)), ", YouTube jusqu'au", max(PLAN["v" + n]["youtube"] for n in noms))
