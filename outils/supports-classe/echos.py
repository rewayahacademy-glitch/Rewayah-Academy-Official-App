#!/usr/bin/env python3
"""Nos phrases et nos petits textes ne font entendre aucune tournure du Coran (pilote, 24/12/2026 : « Aucun mot d'un petit texte ne reprend une tournure coranique reconnaissable »).

Un eleve doit savoir, des la premiere ligne, qu'il lit une phrase ecrite pour la lecture et non un verset. On compare chaque phrase ecrite par nous (`~mot_mot`) au Mushaf, mot a mot, sans les signes, sans les alifs ni les
hamzas (les deux ecritures ne les posent pas pareil) :
- trois mots de suite qui se suivent aussi dans un verset : refuse ;
- deux mots de suite : on les relit a la main. Ceux qu'on garde sont dans `RELUS`, avec la raison. Un couple nouveau est refuse tant qu'il n'a pas ete relu.

    python3 echos.py            le controle (dans la chaine, voir LISEZ-MOI.md)
"""

import json
import re
import sys
import unicodedata
from pathlib import Path

from versets import Versets

ICI = Path(__file__).resolve().parent
LIVRES = ("lettres", "voyelles", "lecture")
RELUS = {
    "وَأَنَامُ فِي": "« je dors dans » : un autre mot (« seulement »), les alifs otes",
    "كَانَ فِي": "« il etait dans » mon cartable : deux mots de tous les jours",
    "أَذْهَبُ إِلَى": "« je vais a » l'ecole : le verset dit « va vers »",
    "إِلَى الْبَيْتِ": "« a la maison » : deux mots de tous les jours",
    "فِي يَوْمٍ": "« par un beau jour » : deux mots de tous les jours",
    "أَبَاهُ وَحَمَلَ": "« son pere, et il a porte » : deux autres mots, les alifs otes",
    "فِي سُوقِ": "« au marche » du village : deux mots de tous les jours",
    "عَلَى أُمِّهَا": "« a sa mere » : un autre mot (« une communaute »)",
    "إِلَى الْجَبَلِ": "« jusqu'a la montagne » : deux mots de tous les jours",
    "تَحْتَ شَجَرَةٍ": "« sous un grand arbre » : deux mots de tous les jours",
    "أَبِي الشَّايَ": "« mon pere, le the » : deux autres mots, les alifs otes",
    "لَامْ رَا": "les noms des lettres lam et ra, qui ouvrent des sourates : deux autres mots, les alifs otes",
}


def os_nu(mot):
    """Les consonnes seules d'un mot : ni signes, ni alifs, ni hamzas ; le ya et l'alif en forme de ya se confondent, comme la ta ronde et le ha."""
    return re.sub(r"[\u0621-\u0627\u0671\u0640]", "", lettres(mot).replace("ى", "ي").replace("ة", "ه"))


def lettres(mot):
    """Les lettres d'un mot, sans aucun signe."""
    return re.sub(r"[^\u0621-\u064a\u0671]", "", "".join(c for c in mot if not unicodedata.combining(c)))


def formes(mot):
    """Un mot, et le meme sans « et », sans « alors », sans l'article : « wa-hadha kitab » se reconnait dans « hadha kitab »."""
    F, L = {os_nu(mot)}, [lettres(mot)]
    if L[0][:1] in "وف" and len(L[0]) > 3:
        L.append(L[0][1:])
    for x in L:
        F.add(os_nu(x))
        if x[:2] in ("ال", "ٱل") and len(x) > 4:
            F.add(os_nu(x[2:]))
    return {f for f in F if f}


def phrases():
    """[(livre, leçon, ligne, [mots])] : toutes nos phrases, titres des textes compris."""
    for livre in LIVRES:
        for u in json.loads((ICI / f"{livre}.json").read_text("utf8"))["unites"]:
            for i, l in enumerate(u["lignes"], 1):
                for x in l.split(" "):
                    if x[0] == "~" and "_" in x:
                        yield livre, u["code"], i, x[1:].split("_")
            titre = (u.get("page") or {}).get("arabe")
            if titre:
                yield livre, u["code"], 0, titre.lstrip("~").split("_")


def suites(M, n):
    """Les suites de `n` mots d'une phrase, jamais par-dessus un point : deux phrases ne font pas une tournure."""
    return [M[i:i + n] for i in range(len(M) - n + 1) if not any(re.search(r"[.:؟!]", m) for m in M[i:i + n - 1])]


def controler():
    versets, ou_est = {k: [formes(w) for w in W] for k, W in Versets().V.items()}, {}
    for k, F in versets.items():
        for i, x in enumerate(F):
            for f in x:
                ou_est.setdefault(f, []).append((k, i))

    def dans_le_mushaf(X):
        """Le premier verset ou ces mots se suivent."""
        F = [formes(x) for x in X]
        for f in F[0]:
            for k, i in ou_est.get(f, ()):
                suite = versets[k][i:i + len(F)]
                if len(suite) == len(F) and all(a & b for a, b in zip(F, suite)):
                    return f"{k[0]}:{k[1]} « {' '.join(Versets().V[k][i:i + len(F)])} »"

    propre, fautes, vus, nb, tout = lambda X: re.sub(r"[.:؟!،]", "", " ".join(X)), [], set(), 0, {}
    # Un texte se lit d'une traite : ses lignes se suivent.
    for livre, code, i, M in phrases():
        nb += 1
        tout.setdefault((code, i if code[0] != "T" else ("titre" if i == 0 else "texte")), []).extend(M)
    for (code, ou), M in tout.items():
        for X in suites(M, 3):
            v = dans_le_mushaf(X)
            if v:
                fautes.append(f"{code} ({ou}) : « {propre(X)} » suit le Mushaf, {v}")
        for X in suites(M, 2):
            v = dans_le_mushaf(X)
            if v:
                vus.add(propre(X))
                if propre(X) not in RELUS:
                    fautes.append(f"{code} ({ou}) : « {propre(X)} », a relire : {v}")
    fautes += [f"« {x} » n'est plus dans nos phrases : l'enlever de RELUS" for x in RELUS if x not in vus]
    for f in fautes:
        print("  " + f)
    print(f"echos.py : {'TOUT PASSE' if not fautes else str(len(fautes)) + ' FAUTE(S)'} : {nb} phrases comparees au Mushaf, aucune suite de trois mots, {len(vus)} suites de deux mots relues une a une")
    return not fautes


if __name__ == "__main__":
    sys.exit(0 if controler() else 1)
