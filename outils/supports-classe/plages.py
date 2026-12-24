#!/usr/bin/env python3
"""HORS DE LA CHAINE depuis le 24/12/2026 : il suit l'ancien plan d'« Apprendre a lire », et s'arrete donc sur le nouveau. A reprendre quand le programme sera reecrit
(docs/current/SUPPORTS-BIBLIOTHEQUE/PLAN-APPRENDRE-A-LIRE-2026-12-24.md, « Les 312 seances ») : il sait deja lire PROGRAMME-SEANCE-PAR-SEANCE.md.

Quelles lignes de quel livre, a chaque seance : la colonne « Plage » du programme, qui disait « a fixer par le livre », pour les quatre etapes et les quatre tranches d'age.

    python3 plages.py            ecrit livres/plages.json, et s'arrete si le programme et les livres ne se suivent plus

Les livres suivent les seances des 6 a 9 ans : une lecon du programme, une lecon du livre. Les plus grands vont plus vite : une seance y prend une, deux ou trois lecons du livre, dites dans les memes mots
(« ج ح · خ, puis… »). Une revision du livre va a la premiere consolidation ou toutes ses lecons ont ete faites ; s'il n'y en a pas, on relit les lecons. Rien ne se repete, rien ne manque, tout reste dans l'ordre.
Une plage se dit en lecon et en lignes, les memes pour tous ; la page depend de la taille des mots (la premiere page de la lecon, dans le livre de l'age).
A l'etape 4, une lecon est une sourate (deux pour Al-'Adiyat), et sa page est celle du Coran aux grands mots ; la derniere seance ouvre aussi la liste des dix-sept sourates.
Le jour ou le programme donne son nom a une regle, la classe ouvre bien la page qui la nomme, a tout age (depuis le 23/12/2026 : la revision des 28 lettres est a la derniere consolidation de l'etape 1, des 10 ans).
"""
import json, os, re

ICI = os.path.dirname(os.path.abspath(__file__))
LIVRE = {1: "lettres", 2: "voyelles", 3: "lecture", 4: "sourates"}
TAILLE = {"6-9 ans": "enfants", "10-13 ans": "enfants", "14-17 ans": "adolescents", "Adultes": "adultes"}
REGLES = {2: (1, "R4"), 1: (1, "R7"), 3: (2, "L14"), 5: (2, "L17"), 4: (2, "L24"), 6: (3, "L6"), 7: (3, "L8"), 9: (4, "N9"), 8: (4, "N8")}  # ou le livre donne son nom a chaque regle
SOURATES = {"d'Ad-Duhâ": 93, "d'Ash-Sharh": 94, "d'At-Tîn": 95, "d'Al-'Alaq": 96, "d'Al-Qadr": 97, "d'Al-Bayyina": 98, "d'Al-A'lâ": 87, "d'Al-Ghâshiya": 88}
lire = lambda f: json.load(open(os.path.join(ICI, f), encoding="utf8"))


def programme():
    """{(age, etape): [(seance, sorte, contenu, les regles nommees ce jour-la, la plage)]}"""
    T, age, etape = {}, None, None
    for l in open(os.path.join(ICI, "../../docs/current/pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md"), encoding="utf8"):
        if l.startswith("## "):
            age = l[3:].strip()
        elif l.startswith("### "):
            m = re.match(r"### Étape (\d)", l)
            etape = int(m[1]) if m else None
        elif etape in LIVRE and re.match(r"\| \d", l):
            c = [x.strip() for x in l.split("|")]
            T.setdefault((age, etape), []).append((int(c[1]), c[2], c[3], [int(n) for x in c[7].split(";") if "nommée" in x for n in re.findall(r"\d", x)], c[4]))
    return T


def etape_4(S, taille):
    """Les sourates courtes : la lecon de chaque sourate du jour, puis la page de la regle que le programme nomme ; en consolidation, les revisions dont les deux lecons sont faites ; a la derniere, les dix-sept."""
    U, debuts = {"S": {"seance": 0, "lignes": [0] * 17}, **{u["code"]: u for u in lire("sourates.json")["unites"]}}, lire(f"livres/sourates-{taille}.json")["debuts"]
    lecon, faites, revues, L = {(u["sourate"], *u["versets"]): c for c, u in U.items() if "sourate" in u}, [], 0, []
    for seance, sorte, _, nommees, plage in S:
        Q = [lecon[int(s), int(a), int(b)] for s, a, b in re.findall(r"sourate (\d+), versets (\d+) à (\d+)", plage)]
        assert bool(Q) == sorte.startswith("Leçon"), f"etape 4, seance {seance} : quelle sourate ?"
        if Q:
            faites += Q
            Q = sorted(Q + [REGLES[r][1] for r in nommees], key=lambda c: U[c]["seance"])
        else:
            Q = ["S"] if "17 sourates" in plage else []
            while f"R{revues + 1}" in U and 2 * (revues + 1) <= len(faites):
                revues += 1
                Q.append(f"R{revues}")
        assert Q, f"etape 4, seance {seance} : une seance sans rien a ouvrir"
        L.append({"seance": seance, "sorte": sorte, "plages": [{"livre": "sourates", "partie": c, "lignes": [1, len(U[c]["lignes"])], "page": debuts[str(U[c]["seance"])]} for c in Q]})
    assert faites == list(lecon.values()) and f"R{revues + 1}" not in U and L[-1]["plages"][0]["partie"] == "S", "etape 4 : une lecon ou une revision manque, ou n'est pas a sa place"
    return L


def plages():
    T, R = programme(), {}
    lecons = {e: [c for _, s, c, *_ in T["6-9 ans", e] if s.startswith("Leçon")] for e in (1, 2, 3)}
    for (age, e), S in T.items():
        if e == 4:
            R.setdefault(age, {})["4"] = etape_4(S, TAILLE[age])
            assert sorted(r for x in S for r in x[3]) == [8, 9], f"{age} : l'etape 4 ne nomme pas les regles 8 et 9"
            continue
        U = {u["code"]: u for u in lire(LIVRE[e] + ".json")["unites"]}
        debuts, coran = (lire(f"livres/{x}-{TAILLE[age]}.json")["debuts"] for x in (LIVRE[e], "grands-mots"))
        du_livre = lambda code: {"livre": LIVRE[e], "partie": code, "lignes": [1, len(U[code]["lignes"])], "page": debuts[str(U[code]["seance"])]}

        def lecon(n):
            if f"L{n}" in U:
                return [du_livre(f"L{n}")]
            c = lecons[e][n - 1]
            assert c.startswith("Mushaf : "), c
            return [{"livre": "grands-mots", "sourate": s, "page": coran[str(s)]} for x, s in SOURATES.items() if x in c] or [{"livre": "grands-mots", "au hasard": True}]

        faites, depuis, revues, L = 0, 0, 0, []
        for seance, sorte, contenu, nommees, _ in S:
            if sorte.startswith("Leçon"):
                Q = []
                for c in contenu.split(" · "):
                    faites += 1
                    assert lecons[e][faites - 1] == c, f"{age}, etape {e}, seance {seance} : « {c} » n'est pas la lecon {faites} du livre"
                    Q += lecon(faites)
            else:
                Q, k = [], revues
                while f"R{revues + 1}" in U and 2 * (revues + 1) <= faites:
                    revues += 1
                    Q.append(du_livre(f"R{revues}"))
                # Les lecons vues depuis la derniere consolidation, quand aucune revision du livre ne les reprend encore.
                Q += [x for n in range(max(depuis, 2 * revues) + 1, faites + 1) for x in lecon(n)] if not Q or f"L{faites}" not in U else []
                depuis = faites
            for r in nommees:
                assert "regle" in U[REGLES[r][1]], f"la partie {REGLES[r][1]} du livre {LIVRE[e]} ne nomme plus sa regle"
                assert any(q.get("partie") == REGLES[r][1] for q in Q), f"{age}, etape {e}, seance {seance} : la regle {r} recoit son nom, mais pas dans ce que la classe ouvre"
            L.append({"seance": seance, "sorte": sorte, "plages": Q})
        assert faites == len(lecons[e]) and f"R{revues + 1}" not in U, f"{age}, etape {e} : il manque {len(lecons[e]) - faites} lecons, ou une revision"
        assert all(x["plages"] for x in L), f"{age}, etape {e} : une seance sans rien a ouvrir"
        R.setdefault(age, {})[str(e)] = L
    return R


if __name__ == "__main__":
    R = plages()
    json.dump({"quoi": "Pour chaque age, chaque etape et chaque seance du programme : ce que la classe ouvre. « page » : la premiere, dans le livre de l'age (« tailles »). Ecrit par plages.py.", "tailles": TAILLE, "plages": R},
              open(os.path.join(ICI, "livres/plages.json"), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
    for age, E in R.items():
        print(f"{age} :", ", ".join(f"etape {e}, {len(L)} seances" for e, L in E.items()))
