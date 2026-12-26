#!/usr/bin/env python3
"""Ce que coute une ligne qui finit sur chaque mot, et une page : la part du sens dans la composition des pages (moteur/composer.ts fait le reste, dans le navigateur qui dessine).

    python3 couts.py ../.. couts.json

Une fin de ligne n'est pas un arret, mais un eleve y reprend son souffle : ce qu'il vient de lire, ou ce qu'il va lire, ne doit pas dire autre chose (versets.py, `coupes`). La ou deux mots ne se separent pas (`separe`, 12 et plus), la ligne ne finit jamais : -1.
Une page finit avec un verset, ou a un signe d'arret du Mushaf ; jamais ailleurs, ni au milieu d'une suite de serments, entre un « quand » ou une question et sa reponse (-1 ; `LIES`, dans grands_mots.py). `r` : la suite qui ne tient
pas toujours sur une page, et la seule place ou l'on peut alors la tourner (`RAPPELS`) ; `c` : a cet age, le verset qui ferme la premiere page, comme en ligne (`EN_LIGNE`).
Dans le Coran, un petit mot qui attend la suite (« de », « que », « comment ») va sur la ligne d'apres chaque fois que c'est possible (`ATTENTE`, pilote, 24/12/2026).
"""
import json, os, sys

import lecture, regles, sourates
from grands_mots import EN_LIGNE, FIN_DE_PAGE, RAPPELS, colles, lien, liee, lire
from versets import ATTEND, coupes, nu, separe, sujet

ICI = os.path.dirname(os.path.abspath(__file__))
ATTENTE = 4  # au-dela, rien ne change plus : ce qui reste laisserait un trou dans la ligne, ou un mot seul (composer.ts, TROU et SEUL)


def lignes(v, souffles=(), attente=ATTENTE):
    """Ce que coute une ligne qui finit sur chaque mot d'un verset ; -1 : jamais, et le signe du quart (une etoile, devant 100:9) reste devant son verset. La ou le cheikh al-Minshawi reprend son souffle, elle est un peu meilleure."""
    return [-1 if a == "\u06de" or separe(a, b)[0] >= 12 else max(0, c * (attente if attend else 1) - (0.6 if i in souffles else 0)) for i, (a, b, c, (attend, _)) in enumerate(zip(v, v[1:], colles(v), coupes(v)))] + [0]


def parole(ar):
    """Une parole qui n'est pas du Coran : les memes regles, ses mots ecrits comme le Mushaf les ecrit, le temps de les comparer. Une virgule est une pause : la ligne y finit de preference."""
    W = ar.split(" ")
    M = [("ٱ" + w[1:] if w.startswith("ال") else w).rstrip("،").replace("\u0652", "\u06e1") for w in W]
    attend = [m.removeprefix("وَ") in ATTEND or m.removeprefix("وَ") in ("أَيُّهَا", "أَشۡهَدُ") for m in M]  # « et sur… », « ô toi… », « et j'atteste… » : le mot suivant ne va pas a la ligne
    return [-0.8 if w.endswith("،") else 12 if c < 0 else max(c * (2 if 0 < c < 5 else 1) * (not sujet(m)), 6 * a) for w, m, c, a in zip(W, M, lignes(M, attente=1), attend)]  # « certes, Tu… » : ces lignes ont deja ete relues, elles ne bougent pas


def couts(depot):
    V, _ = lire(depot)
    L = json.load(open(os.path.join(depot, "outils/supports-vivants/lecons/lecteur-mesures.json"), encoding="utf8"))["coran"]
    souffles = {int(a): {int(b): set(x) for b, x in d.get("p", {}).items()} for a, d in L.items()}
    coran = {}
    for s, versets in V.items():
        l, p = [], []
        for k, v in enumerate(versets, 1):
            # Dans les sourates des bases, une ligne evite de finir la ou l'une des deux dernieres regles s'entend, entre deux mots : le premier dirait ce que le second change.
            entre = {i for i, _, ou, *_ in regles.places([nu(m) for m in v]) if ou == "entre"} if s in regles.LES_17 else ()
            l.append([c + 4 * (i in entre) if c >= 0 else c for i, c in enumerate(lignes(v, souffles.get(s, {}).get(k, ())))])
            fin = liee(s, k, versets)
            p.append([min((c_ for signe, c_ in FIN_DE_PAGE.items() if signe in m), default=-1) if i > 1 and not lien(s, k, True) else -1 for i, m in enumerate(v[:-1])] + [-1 if fin >= 1e6 else fin])  # jamais sur le premier ou le deuxieme mot d'un verset (« Non ! », 89:21)
        coran[s] = {"l": l, "p": p, **({"r": RAPPELS[s]} if s in RAPPELS else {}), **({"c": c} if (c := {age: v for (q, age), v in EN_LIGNE.items() if q == s}) else {})}
    # Les livres de lecture : dans les voyelles, un verset tient presque toujours d'un trait ; ensuite, ou il va a la ligne est choisi a la main (lecture.py, sourates.py).
    phrases = {"voyelles": {f"{u['seance']}:{i}": lignes([x[1:] for x in t.split(" ")]) for u in json.load(open(os.path.join(ICI, "voyelles.json"), encoding="utf8"))["unites"] for i, t in enumerate(u["lignes"], 1) if all(x[0] == "=" for x in t.split(" "))},
               "lecture": lecture.couts(os.path.join(ICI, "lecture.json")), "sourates": sourates.couts()}
    return {"coran": coran, "phrases": phrases, "paroles": {n: parole(p["ar"]) for n, p in json.load(open(os.path.join(ICI, "illustres.json"), encoding="utf8"))["paroles"].items()}}


if __name__ == "__main__":
    json.dump(couts(sys.argv[1]), open(sys.argv[2], "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
