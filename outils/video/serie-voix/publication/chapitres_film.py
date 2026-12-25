"""Chapitres et sous-titres d'un film de la fabrique, tirés de sa fiche (les phrases, leurs temps et ceux de chaque mot).

Usage : python3 chapitres_film.py <fiche.json> <sortie.srt>
Les titres des chapitres sont dans sortie-film-parents.json (`chapitres` : la phrase qui ouvre chacun, et son titre). Le programme écrit leurs temps dans ce fichier, et les sous-titres français à côté.
`a_la_main` : le temps, en secondes, quand l'image du chapitre arrive après sa première phrase (regarder l'image, pas seulement la voix).
YouTube demande : le premier chapitre à 0:00, trois au moins, dix secondes au moins chacun. Il s'arrête si ce n'est pas le cas.
"""
import json, os, re, sys
ICI = os.path.dirname(os.path.abspath(__file__)) + "/sortie-film-parents.json"
fiche, sortie = sys.argv[1:3]; d = json.load(open(fiche, encoding="utf-8")); lignes = {l["id"]: l for l in d["lignes"]}; total = sum(p["d"] for p in d["plans"])

tout = json.load(open(ICI, encoding="utf-8")); film = next(f for f in tout["films"] if f["film"] == "film"); chap = film["chapitres"]
for i, c in enumerate(chap): c["s"] = 0 if i == 0 else c.get("a_la_main") or int(lignes[c["ligne"]]["abs"]); c["temps"] = f"{c['s'] // 60}:{c['s'] % 60:02d}"
bornes = [c["s"] for c in chap] + [int(total)]
assert len(chap) >= 3 and min(b - a for a, b in zip(bornes, bornes[1:])) >= 10, bornes
json.dump(tout, open(ICI, "w", encoding="utf-8"), ensure_ascii=False, indent=1); open(ICI, "a").write("\n")
print("\n".join(f"{c['temps']} {c['titre']}" for c in chap)); print("durée", round(total, 2))

t = lambda s: f"{int(s // 3600):02d}:{int(s // 60 % 60):02d}:{int(s % 60):02d},{int(round(s % 1 * 1000)) % 1000:03d}"
blocs = []
for l in d["lignes"]:
    mots, m = l["texte"].split(), d["mesures"][l["id"]]; n = len(mots); temps = m["mots"] if len(m["mots"]) == n else [[m["duree"] * i / n, m["duree"] * (i + 1) / n] for i in range(n)]
    i = 0
    while i < n:      # un bloc : une ou deux phrases entières, quatre-vingts signes au plus
        j, coupe = i, None
        while j < n and len(" ".join(mots[i:j + 1])) <= 80:
            if re.search(r"[.!?…]$|[.!?]\s*»$", mots[j]): coupe = j
            j += 1
        fin = j - 1 if j >= n else coupe if coupe is not None else j - 1
        blocs.append([l["abs"] + temps[i][0], l["abs"] + temps[fin][1] + .25, " ".join(mots[i:fin + 1])]); i = fin + 1
for a, b in zip(blocs, blocs[1:]): a[1] = min(max(a[1], a[0] + .9), b[0] - .02)


def deux(x):      # deux lignes au plus, coupées au plus près du milieu
    if len(x) <= 42: return x
    e = [i for i, c in enumerate(x) if c == " " and x[i + 1] not in ":;?!»" and x[i - 1] != "«"]; k = min(e, key=lambda i: abs(i - len(x) / 2)); return x[:k] + "\n" + x[k + 1:]


open(sortie, "w", encoding="utf-8").write("\n".join(f"{i}\n{t(a)} --> {t(b)}\n{deux(x)}\n" for i, (a, b, x) in enumerate(blocs, 1)))
print(len(blocs), "sous-titres ; ligne la plus longue :", max(len(y) for _, _, x in blocs for y in deux(x).split("\n")), "; le plus court dure", round(min(b - a for a, b, _ in blocs), 2), "s")
