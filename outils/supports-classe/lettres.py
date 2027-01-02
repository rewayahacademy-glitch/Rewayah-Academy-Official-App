#!/usr/bin/env python3
"""Les chapitres 1 et 2 d'« Apprendre a lire » : les lettres et les voyelles breves (onze lecons, une revision, la page de tout l'alphabet, l'ouverture du livre, l'annonce et la fin de chaque chapitre).

Les lignes sont dans `lettres.json`, qui fait foi ; on les corrige la, a la main. Une fois le livre en service, une ligne ne change plus jamais de numero.

    python3 lettres.py controler lettres.json points.json           relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit

Ce qu'une page a le droit de montrer (rien avant sa lecon) : `progression.py`, pour tout le livre. Ici, le reste :
 1. le plan : `PLAN`, dans l'ordre de docs/current/SUPPORTS-BIBLIOTHEQUE/STRUCTURE-METHODE-LECTURE-2026-12-24.md ;
 2. la lecon 1 et la page A montrent les vingt-huit lettres, une fois chacune, dans l'ordre ; la lecon 1 les reprend une fois chacune dans le desordre, jamais une lettre a cote de celle qui la suit, ni de celle qui lui ressemble ;
 3. la page A dessine les trois formes de chaque lettre ; la lecon 2 en fait lire une par famille, au debut, au milieu, a la fin (les points changent, pas le trait), et les six qui ne s'attachent pas a la suivante ;
 4. chaque lettre vient avec la fatha (lecon 4), la kasra (lecon 7) et la damma (lecon 10) ; 5. les regles de toutes les lignes (`voyelles.py`, `relire`) : jamais deux fois la meme ligne dans une lecon, aucune suite
    genante, a l'oeil ou a l'oreille, chaque mot du Coran au signe pres.
"""
import json, sys
from collections import Counter

Z = "\u200d"
ORDRE = "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"
PLAN = "O C1 L1 L2 L3 A F1 C2 L4 L5 L6 L7 L8 L9 L10 L11 R1 F2".split()
SANS_SUITE = "ادذرزو"  # elles ne s'attachent jamais a la suivante
RESSEMBLENT = ["بتث", "جحخ", "دذ", "رز", "سش", "صض", "طظ", "عغ", "فق"]
GENANTES = "كس زب طز نيك ناك قحب شرم عرص خرا زنا زني لوط بظر فرج سكس جنس خصي خنث لحس مص دبر تف طيز اير زق شخ مني بول حيض اف قح رب الله اله موت قتل كفر خمر نار يهو كلب بز خول علق شرج نهد فخذ عهر سحق نكح وطي قذر بعص فسا ضرط زفت خنز نتن عير جحش حمر تيس بقر قرد خنزر سفل نجس برص جرب جذم عور عرج حمق غبي طيظ زط عبد زنج خرق".split()
# A l'oreille : les noms ou les sons, dits a la suite, donnent un mot grossier dans un dialecte (relecture du 23/12/2026). Une lettre peut y sonner comme une autre.
GENANTES += "خر نك فس فص اح كك كث ذب بذ بظ ظب كخ راث قلف جحب".split()


def forme(c, place):
    if place == "debut":
        return c if c in SANS_SUITE else c + Z
    if place == "milieu":
        return Z + c if c in SANS_SUITE else Z + c + Z
    return Z + c


def genante(l):
    """Des lettres seules, dites l'une apres l'autre : le mot grossier qu'elles ecriraient."""
    t = "".join(l).replace(Z, "").replace("ء", "ا")
    return next((g for g in GENANTES if g in t), None)


def controler(fichier, points):
    from voyelles import relire

    U = json.load(open(fichier, encoding="utf8"))["unites"]
    par, F = {u["code"]: u for u in U}, []
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U] != PLAN or [u["seance"] for u in U] != list(range(1, len(PLAN) + 1)):
        F.append("le plan du chapitre n'est plus le meme, ou une place a bouge")
    sortes = relire(U, points, dit)
    for u in U:
        for i, l in enumerate(u["lignes"], 1):
            X = l.split(" ")
            if all(len(x.replace(Z, "")) == 1 for x in X) and u["code"] not in ("L2", "L3") and genante(X):
                dit(u, f"ligne {i} : une suite genante, {l}")
    lignes = lambda c, a=1, b=99: " ".join(par[c]["lignes"][a - 1:b]).split(" ")
    if lignes("L1", 1, 7) != list(ORDRE) or lignes("A") != list(ORDRE):
        F.append("L1, A : les vingt-huit lettres n'y sont pas toutes, dans l'ordre")
    D = [l.split(" ") for l in par["L1"]["lignes"][8:]]
    if sorted(c for l in D for c in l) != sorted(ORDRE):
        F.append("L1 : dans le desordre, il manque une lettre, ou l'une revient deux fois")
    for l in D:
        for a, b in zip(l, l[1:]):
            if abs(ORDRE.index(a) - ORDRE.index(b)) == 1 or any(a in f and b in f for f in RESSEMBLENT):
                F.append(f"L1 : {a} et {b} sont cote a cote : elles se suivent, ou se ressemblent")
    L2 = [l.split(" ") for l in par["L2"]["lignes"]]
    for l in L2[:14]:
        if l != [forme(l[1].replace(Z, ""), p) for p in ("debut", "milieu", "fin")]:
            F.append(f"L2 : {' '.join(l)} n'est pas une lettre au debut, au milieu, a la fin")
    if "".join(x for l in L2[14:17] for x in l) != "".join(c + Z + c for c in SANS_SUITE):
        F.append("L2 : les six lettres qui ne s'attachent pas a la suivante")
    vues = {x.replace(Z, "") for l in L2 for x in l} | {c for f in RESSEMBLENT for c in f if f[0] in {x.replace(Z, "") for l in L2 for x in l}}
    if set(ORDRE) - vues:
        F.append(f"L2 : aucune forme pour {' '.join(sorted(set(ORDRE) - vues))}")
    for c, v in (("L4", "\u064e"), ("L7", "\u0650"), ("L10", "\u064f")):
        n = Counter(lignes(c))
        for x in ORDRE:
            y = {"\u064e": "أ", "\u0650": "إ", "\u064f": "أ"}[v] + v if x == "ا" else x + v
            if not n[y]:
                F.append(f"{c} : {y} n'y est pas")
    print("\n".join(F) or f"TOUT PASSE : {len(U)} unites, {sum(len(u['lignes']) for u in U)} lignes ; {sortes['liste']} lignes de mots du Coran, {sortes['ecrites']} de nos mots et phrases")
    return not F


if __name__ == "__main__":
    sys.exit(0 if controler(*sys.argv[2:4]) else 1)
