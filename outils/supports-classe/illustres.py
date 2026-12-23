#!/usr/bin/env python3
"""Les pages illustrees : les ablutions, la priere, les invocations de tous les jours. Une page, un geste, une parole.

Aucun texte arabe n'est ecrit ici : chaque parole est copiee, mot pour mot, de `docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md` et de
`docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md`. Si un de ces textes change, on relance ce programme ; s'il ne retrouve plus une parole, il s'arrete.
Les gestes suivent le livret du cheikh Ibn Baz, « La description de la priere du Prophete » (https://risala.prh.gov.sa/az/contents/106, lu le 23/12/2026).

    python3 illustres.py ../.. illustres.json
"""
import json, os, re, sys

NU = re.compile("[\u064b-\u065f\u0670\u0640\u200e\u200f]")
nu = lambda t: NU.sub("", t).replace("أ", "ا").replace("إ", "ا").replace("آ", "ا").replace("ٱ", "ا")

# ───────── La priere et les ablutions ─────────
# nom : (premiers mots, sans voyelles ; morceaux a garder, comptes entre les virgules ; la lecture et le sens de ces morceaux, tels qu'ils sont dans le document)
PAROLES = {
    "bismillah": ("بسم الله", None),
    "attestation-1": ("اشهد ان لا اله الا الله وحده", [0], "Ash-hadu an lâ ilâha illa-llâhu wahdahu lâ sharîka lah", "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, seul, sans associé"),
    "attestation-2": ("اشهد ان لا اله الا الله وحده", [1], "wa ash-hadu anna Muhammadan 'abduhu wa rasûluh.", "et j'atteste que Muhammad est Son serviteur et Son messager."),
    "takbir": ("الله اكبر", None),
    "refuge": ("اعوذ بالله من الشيطان الرجيم", None),
    "amin": ("امين", None),
    "ruku": ("سبحان ربي العظيم", None),
    "leve": ("سمع الله لمن حمده", None),
    "louange": ("ربنا ولك الحمد", None),
    "sujud": ("سبحان ربي الاعلي", None),
    "pardon": ("رب اغفر لي", None),
    "tachahhoud-1": ("التحيات لله", [0, 1, 2], "At-tahiyyâtu lillâh, wa-s-salawâtu, wa-t-tayyibât.", "Les salutations sont à Allah, ainsi que les prières et les bonnes paroles."),
    "tachahhoud-2": ("التحيات لله", [3], "As-salâmu 'alayka ayyuha-n-nabiyyu wa rahmatu-llâhi wa barakâtuh.", "Que la paix soit sur toi, ô Prophète, ainsi que la miséricorde d'Allah et Ses bénédictions."),
    "tachahhoud-3": ("التحيات لله", [4], "As-salâmu 'alaynâ wa 'alâ 'ibâdi-llâhi-s-sâlihîn.", "Que la paix soit sur nous et sur les serviteurs vertueux d'Allah."),
    "tachahhoud-4": ("التحيات لله", [5, 6], "Ash-hadu an lâ ilâha illa-llâh, wa ash-hadu anna Muhammadan 'abduhu wa rasûluh.", "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, et j'atteste que Muhammad est Son serviteur et Son messager."),
    "salat-1": ("اللهم صل علي محمد", [0], "Allâhumma salli 'alâ Muhammadin wa 'alâ âli Muhammad", "Ô Allah, prie sur Muhammad et sur la famille de Muhammad"),
    "salat-2": ("اللهم صل علي محمد", [1, 2], "kamâ sallayta 'alâ Ibrâhîma wa 'alâ âli Ibrâhîm, innaka hamîdun majîd.", "comme Tu as prié sur Ibrâhîm et sur la famille d'Ibrâhîm ; Tu es digne de louange et de gloire."),
    "salat-3": ("اللهم صل علي محمد", [3], "Wa bârik 'alâ Muhammadin wa 'alâ âli Muhammad", "Et bénis Muhammad et la famille de Muhammad"),
    "salat-4": ("اللهم صل علي محمد", [4, 5], "kamâ bârakta 'alâ Ibrâhîma wa 'alâ âli Ibrâhîm, innaka hamîdun majîd.", "comme Tu as béni Ibrâhîm et la famille d'Ibrâhîm ; Tu es digne de louange et de gloire."),
    "salut": ("السلام عليكم ورحمه الله", None),
}

# page : (dessin, geste, parole, combien de fois)
ABLUTIONS = [
    ("coeur", "L'intention est dans le cœur : on ne la dit pas. On commence en disant :", "bismillah", 0),
    ("mains", "On lave les mains, jusqu'aux poignets.", None, 3),
    ("bouche-nez", "On se rince la bouche, puis on aspire l'eau par le nez et on la rejette.", None, 3),
    ("visage", "On lave le visage : du haut du front au menton, d'une oreille à l'autre.", None, 3),
    ("bras-droit", "On lave le bras droit, du bout des doigts au coude compris.", None, 3),
    ("bras-gauche", "Puis le bras gauche, de la même façon.", None, 3),
    ("tete", "On passe les mains mouillées sur la tête : du front à la nuque, puis on revient au front.", None, 1),
    ("oreilles", "On passe les doigts mouillés dans les oreilles, et derrière.", None, 1),
    ("pied-droit", "On lave le pied droit, la cheville comprise.", None, 3),
    ("pied-gauche", "Puis le pied gauche, de la même façon.", None, 3),
    (None, "Quand on a fini, on dit :", "attestation-1", 0),
    (None, "Et on continue :", "attestation-2", 0),
    ("ordre", "Les gestes, dans l'ordre. Laver une fois suffit ; trois fois, c'est le plus complet. On enchaîne, sans longue pause.", None, 0),
]
PRIERE = [
    ("debout", "Debout, tourné vers la Kaaba. L'intention est dans le cœur : on ne la dit pas.", None, 0),
    ("leve", "On lève les mains à hauteur des épaules ou des oreilles, et on dit :", "takbir", 0),
    ("poitrine", "La main droite sur la main gauche, sur la poitrine. On dit tout bas :", "refuge", 0),
    ("poitrine", "On récite Al-Fatiha, à chaque unité. À la fin, on dit :", "amin", 0),
    ("poitrine", "Puis, dans les deux premières unités, une sourate que l'on connaît.", None, 0),
    ("incline", "On lève les mains en disant « Allâhu akbar », et on s'incline : le dos droit, la tête au niveau du dos, les mains sur les genoux. On dit :", "ruku", 3),
    ("leve", "On se relève en levant les mains. Celui qui prie seul, et l'imam, disent :", "leve", 0),
    ("poitrine", "Debout, les mains sur la poitrine, tous disent :", "louange", 0),
    ("appuis", "On dit « Allâhu akbar », sans lever les mains, et on se prosterne sur sept appuis : le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds. On dit :", "sujud", 3),
    ("assis", "On dit « Allâhu akbar » et on s'assoit sur le pied gauche, le pied droit dressé, les mains sur les cuisses. On dit :", "pardon", 0),
    ("prosterne", "On dit « Allâhu akbar » et on se prosterne une seconde fois. On dit :", "sujud", 3),
    ("poitrine", "On se relève pour la deuxième unité, et on recommence à Al-Fatiha. En se levant, on dit :", "takbir", 0),
    ("doigt", "Après la deuxième unité, on s'assoit. La main droite est fermée, l'index montre la direction de la Kaaba. On dit :", "tachahhoud-1", 0),
    ("doigt", "Puis :", "tachahhoud-2", 0),
    ("doigt", "Puis :", "tachahhoud-3", 0),
    ("doigt", "Et l'on termine par l'attestation :", "tachahhoud-4", 0),
    ("doigt", "Dans la dernière assise, on prie ensuite sur le Prophète :", "salat-1", 0),
    ("doigt", "Puis :", "salat-2", 0),
    ("doigt", "Puis :", "salat-3", 0),
    ("doigt", "Et l'on termine ainsi :", "salat-4", 0),
    ("droite", "On tourne la tête à droite, et on dit :", "salut", 0),
    ("gauche", "Puis à gauche, et on dit encore :", "salut", 0),
    ("unites", "Quand il y a trois ou quatre unités : après la première assise, on se relève en levant les mains, et on ne récite plus qu'Al-Fatiha.", None, 0),
]
UNITES = [["L'aube", 2], ["Le midi", 4], ["L'après-midi", 4], ["Le coucher du soleil", 3], ["La nuit", 4]]

# Les invocations : le numero dans la liste, et le dessin. « Quand » vient de la liste ; ici, seulement le geste, dit en une phrase.
INVOCATIONS = {
    1: ("table", "Avant de manger ou de boire, on dit :"), 2: ("table-oubli", "Si on a oublié au début, on dit :"), 3: ("table-finie", "Après avoir mangé ou bu, on dit :"),
    4: ("salut-mains", "Quand on rencontre quelqu'un, on dit :"), 5: ("eternuer", "Quand on éternue, on dit :"), 6: ("entendre", "Celui qui l'entend lui répond :"), 7: ("repondre", "Et celui qui a éternué lui répond :"), 8: ("cadeau", "Pour remercier quelqu'un, on dit :"),
    9: ("reveil", "Au réveil, on dit :"), 10: ("nuit", "Avant de dormir, on dit :"),
    11: ("porte-fermee", "Avant d'entrer aux toilettes, on dit :"), 12: ("porte-ouverte", "En sortant des toilettes, on dit :"), 13: ("maison-sortie", "En sortant de la maison, on dit :"), 14: ("maison-entree", "En rentrant à la maison, on dit, puis on salue :"),
    15: ("mosquee-entree", "En entrant à la mosquée, on dit :"), 16: ("mosquee-sortie", "En sortant de la mosquée, on dit :"),
    17: ("colere", "Quand la colère monte, on dit :"), 18: ("parents", "Pour ses parents, on dit :"), 19: ("livre", "Avant d'apprendre, on dit :"),
}


def blocs(texte):
    """Les paroles du document : trois lignes citees, l'arabe, la lecture, le sens."""
    B, L = [], texte.split("\n")
    for i, l in enumerate(L[:-2]):
        if l.startswith("> ") and re.search("[\u0621-\u064a]", l) and L[i + 1].startswith("> *"):
            B.append((l[2:].strip(), L[i + 1][2:].strip().strip("*"), L[i + 2][2:].strip()))
    return B


def paroles(depot):
    t = open(os.path.join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), encoding="utf8").read()
    B, R = blocs(t), {}
    plat = lambda x: re.sub(r"[\s]+", " ", x)
    for nom, (debut, morceaux, *sens) in PAROLES.items():
        c = [b for b in B if nu(b[0]).replace("ى", "ي").replace("ة", "ه").startswith(debut) and (morceaux or len(nu(b[0]).split()) <= len(debut.split()))]
        if not c:
            raise SystemExit(f"parole introuvable dans le document : {nom}")
        ar, lit, fr = c[0]
        if morceaux:
            P = [x.strip() for x in ar.split("،")]
            ar = "، ".join(P[i] for i in morceaux)
            for x, ou in zip(sens, (lit, fr)):
                if plat(x) not in plat(ou):
                    raise SystemExit(f"{nom} : « {x} » n'est pas dans le document")
            lit, fr = sens
        R[nom] = dict(ar=ar, lit=lit.rstrip("."), fr=fr.rstrip("."))
    # Rien d'oublie : les morceaux, mis bout a bout, refont la parole entiere.
    for base, n in (("attestation", 2), ("tachahhoud", 4), ("salat", 4)):
        entier = next(b[0] for b in B if nu(b[0]).replace("ى", "ي").replace("ة", "ه").startswith(PAROLES[base + "-1"][0]))
        if "، ".join(R[f"{base}-{i}"]["ar"] for i in range(1, n + 1)) != entier:
            raise SystemExit(f"{base} : il manque un morceau")
    return R


def invocations(depot):
    t = open(os.path.join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md"), encoding="utf8").read()
    P, moment = [], ""
    for l in t.split("\n"):
        if l.startswith("### "):
            moment = l[4:].strip()
        m = re.match(r"\| (\d+) \| ", l)
        if not m:
            continue
        n, (_, quand, ar, lit, fr, source) = int(m[1]), [x.strip() for x in l.strip().strip("|").split(" | ")]
        formes = [re.sub(r"^(Entier|Court|ou) : ", "", x).strip() for x in ar.split("<br>")]
        dessin, geste = INVOCATIONS[n]
        P.append(dict(n=n, moment=moment, dessin=dessin, geste=geste, ar=formes[0], lit=lit.split(" ; court")[0].replace(" (ou : khubthi)", ""), fr=fr.rstrip("."), confirmer="à confirmer" in quand, coran="Coran " in source and n in (18, 19)))
    if [p["n"] for p in P] != list(range(1, 20)):
        raise SystemExit("la liste des invocations n'a pas ses dix-neuf paroles, dans l'ordre")
    return P


def main(depot, sortie):
    R = paroles(depot)
    page = lambda P: [dict(dessin=d, geste=g, parole=p, fois=f) for d, g, p, f in P]
    for P in (ABLUTIONS, PRIERE):
        for _, _, p, _ in P:
            assert p is None or p in R, p
    json.dump(dict(quoi="Les pages illustrees, ecrites par illustres.py : ne pas modifier a la main. Rien n'est juste avant la relecture d'un enseignant.",
                   paroles=R, ablutions=page(ABLUTIONS), priere=page(PRIERE), unites=UNITES, invocations=invocations(depot)),
              open(sortie, "w", encoding="utf8"), ensure_ascii=False, indent=1)
    print(len(R), "paroles ;", len(ABLUTIONS), "pages d'ablutions ;", len(PRIERE), "de prière ;", len(INVOCATIONS), "d'invocations")


if __name__ == "__main__":
    main(*sys.argv[1:3])
