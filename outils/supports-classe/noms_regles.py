#!/usr/bin/env python3
"""Les neuf noms arabes des regles : une liste fermee (directeur, 23/12/2026 : « Oui, tous » ; pilote, 24/12/2026 : « toujours a cote du titre francais, jamais dans une ligne numerotee, une revision ni un petit texte »).

    python3 noms_regles.py            relit la liste, les quatre livres et la feuille « A dire » : chaque nom est a sa place, au signe pres, et nulle part ailleurs
    python3 noms_regles.py source     compare d'abord la liste, signe pour signe, aux sources d'ou elle a ete copiee (le commit de claude/supports-vivants que nomme `COMMIT`)

La liste est dans `noms-des-regles.json`. Un nom de regle est un titre, pas un exercice de lecture : il a son propre champ, `regle`, a cote du titre d'une lecon ou d'un petit titre. Il suit pourtant la regle de fer, comme
un titre (`progression.py`), sauf un seul, nomme la-bas. Il s'ecrit dans l'ecriture de tous les jours, jamais dans celle du Coran : son ya final a ses deux points.
Dans la feuille « A dire », l'application reconnait ces noms a leur soukoun, le petit rond ferme pose sur une consonne (`feuille_a_dire.dart`) : aucun autre mot de la feuille ne doit le porter.
"""
import hashlib, json, os, re, subprocess, sys

ICI = os.path.dirname(os.path.abspath(__file__))
FEUILLE = os.path.join(ICI, "../../docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md")
LIVRES, COMMIT, COMBIEN = ("lettres", "voyelles", "lecture", "sourates"), "4960b6270", 9
JOURS = re.compile("[^\u0627\u0648]\u0652")  # le soukoun de tous les jours ; dans le Mushaf, ce signe n'est que sur un alif ou un waw qu'on ne dit pas


def liste():
    return json.load(open(os.path.join(ICI, "noms-des-regles.json"), encoding="utf8"))


def unites(livre):
    return json.load(open(os.path.join(ICI, f"{livre}.json"), encoding="utf8"))["unites"]


def poses(u):
    """[(la ligne de son petit titre, ou 0 a cote du titre de la lecon ; le titre francais ; le nom arabe)] : les noms de regles que porte une page du livre."""
    return [(ligne, x.get("titre"), x["regle"]) for ligne, x in [(0, u), *((g["de"], g) for g in u.get("groupes", ()))] if "regle" in x]


def chaines(x):
    """Tout ce qu'une page ecrit, sauf les noms de regles a leur place."""
    if isinstance(x, str):
        yield x.replace("~", "").replace("=", "").replace("_", " ")
    elif isinstance(x, list):
        for y in x:
            yield from chaines(y)
    elif isinstance(x, dict):
        for k, y in x.items():
            if k != "regle":
                yield from chaines(y)


def source(L):
    """La liste, comparee a l'ancienne source : le nom et le titre francais, signe pour signe."""
    F, lus = [], {}
    for x in L["noms"]:
        livre, code = x["avant"]
        if livre not in lus:
            r = subprocess.run(["git", "-C", ICI, "show", f"{COMMIT}:./{livre}.json"], capture_output=True, text=True, encoding="utf8")
            if r.returncode:
                sys.exit(f"le commit {COMMIT} n'est pas dans cette copie : git fetch origin claude/supports-vivants")
            lus[livre] = {u["code"]: u for u in json.loads(r.stdout)["unites"]}
        u = lus[livre][code]
        if [ord(c) for c in u["regle"]] != [ord(c) for c in x["nom"]] or u["titre"] != x["francais"]:
            F.append(f"{x['nom']} n'est pas le nom ecrit dans {livre}.json, {code} : {u['regle']}")
    anciens = sum("regle" in u for V in lus.values() for u in V.values())
    if anciens != COMBIEN:
        F.append(f"l'ancienne source a {anciens} noms de regles, pas {COMBIEN}")
    return F


def controler(L):
    F, noms = [], [x["nom"] for x in L["noms"]]
    if len(set(noms)) != COMBIEN or hashlib.sha256("\n".join(noms).encode()).hexdigest() != L["empreinte"]:
        F.append("la liste n'est plus celle que le directeur a validee")
    F += [f"{n} : son soukoun ne le distingue pas d'un mot du Mushaf" for n in noms if not JOURS.search(n)]

    # Dans les livres : chaque nom a sa place, et nulle part ailleurs.
    veut, a = {(*p, x["nom"]) for x in L["noms"] for p in map(tuple, x["ici"])}, set()
    for livre in LIVRES:
        for u in unites(livre):
            for ligne, francais, nom in poses(u):
                a.add((livre, u["code"], ligne, nom))
                if not francais:
                    F.append(f"{livre}, {u['code']} : {nom} n'est pas a cote d'un titre francais")
                if u["code"][0] not in "LN":
                    F.append(f"{livre}, {u['code']} : un nom de regle hors d'une lecon")
            F += [f"{livre}, {u['code']} : {nom} est ecrit hors de sa place" for t in chaines(u) for nom in noms if nom in t]
    F += [f"{livre}, {code}, ligne {ligne} : il manque {nom}" for livre, code, ligne, nom in sorted(veut - a)]
    F += [f"{livre}, {code}, ligne {ligne} : {nom} n'est pas dans la liste, ou pas a cette place" for livre, code, ligne, nom in sorted(a - veut)]

    # Dans la feuille « A dire » : le meme nom, au meme endroit, juste apres son nom francais ; et aucun autre mot dans l'ecriture de tous les jours.
    parties = {"Les lettres et les voyelles brèves": "lettres", "De l'allongement à la chadda": "voyelles", "Les règles de récitation et l'écriture du Mushaf": "lecture", "Les sourates courtes": "sourates"}
    partie, titre, blocs = None, "", {}
    for l in open(FEUILLE, encoding="utf8"):
        if l.startswith("## "):
            partie, titre = parties.get(l[3:].strip()), ""
        elif m := re.match(r"\*\*(.+?)\*\*", l):
            titre = m[1]
        blocs[partie, titre] = blocs.get((partie, titre), "") + l
    vus = 0
    for x in L["noms"]:
        for livre, code, _ in x["ici"]:
            endroit = re.compile(rf"^{'Leçon' if code[0] == 'L' else 'Règle'} {code[1:]}\b")
            B = [t for (p, titre), t in blocs.items() if p == livre and endroit.match(titre)]
            if len(B) != 1 or B[0].count(f"« {x['francais']} », {x['nom']}") != 1:
                F.append(f"la feuille « A dire » n'ecrit pas « {x['francais']} », {x['nom']} a l'endroit {livre} {code}")
            vus += 1
    tout = "".join(blocs.values())
    for m in re.finditer("[\u0600-\u06ff\u08a0-\u08ff][\u0600-\u06ff\u08a0-\u08ff ]*", tout):
        mot = m[0].rstrip()
        if (mot in noms) != bool(JOURS.search(mot)):
            F.append(f"la feuille « A dire » : {mot} changerait d'ecriture dans l'application")
    if sum(tout.count(n) for n in noms) > vus:
        F.append("la feuille « A dire » ecrit un nom de regle a un endroit de trop")
    return F


if __name__ == "__main__":
    L = liste()
    F = (source(L) if sys.argv[1:] == ["source"] else []) + controler(L)
    print("\n".join(F) or f"PASS : {COMBIEN} noms de regles, {sum(len(x['ici']) for x in L['noms'])} places dans les livres et autant dans la feuille « A dire »" + (f" ; les memes, signe pour signe, qu'au commit {COMMIT}" if sys.argv[1:] == ["source"] else ""))
    sys.exit(1 if F else 0)
