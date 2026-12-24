#!/usr/bin/env python3
"""Les chapitres 2 a 5 d'« Apprendre a lire » : les allongements, le soukoun, le tanwin, la chadda (vingt-cinq lecons, cinq revisions, dix petits textes), et les regles que suivent toutes les lignes de syllabes et de mots.

Les lignes sont dans `voyelles.json`, qui fait foi ; on les corrige la, a la main. Ou finissent les pages : moteur/composer.ts. Une fois le livre en service, une ligne ne change plus jamais de numero.

    python3 voyelles.py controler voyelles.json points.json        relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit

« =mot » : un mot copie du Mushaf de l'application, au signe pres. « ~mot » : l'ecriture de tous les jours ; « ~mot_mot » : une phrase ecrite par nous. Le reste : nos syllabes, et un mot coupe en morceaux.
Ce qu'une page a le droit de montrer (rien avant sa lecon) : `progression.py`, pour tout le livre. Rien n'est copie d'un livre. Les regles d'ici :
 1. le plan : `PLAN`, dans l'ordre de docs/current/SUPPORTS-BIBLIOTHEQUE/STRUCTURE-METHODE-LECTURE-2026-12-24.md ;
 2. les trois lecons qui ouvrent un allongement le montrent sur vingt lettres au moins ; 3. jamais deux fois la meme ligne dans une lecon ;
 4. des mots cote a cote ne se suivent pas dans le Mushaf : ce sont des mots, chacun dans sa case et lu seul, ou un verset entier, jamais un morceau (versets.py) ;
 5. aucune suite genante, a l'oeil ou a l'oreille, dans une ligne ou d'une ligne a la suivante ; ni le nom d'Allah (le chapitre 6 apprend son lam), ni un nom de prophete ;
 6. un petit texte n'a que nos phrases, de trois a sept, un titre, et chacune finit par son point.
Ce que la page dessinee montre (chaque mot a sa place, assez grand, rien qui deborde) se relit dans le navigateur : outils/supports-vivants/essais/classe.js.
"""
import json, sys, unicodedata
from collections import Counter

from lettres import GENANTES
from versets import Versets

A, I, U, S, C = "\u064e", "\u0650", "\u064f", "\u06e1", "\u0651"  # fatha, kasra, damma, soukoun, chadda
AN, IN, UN = "\u064b", "\u064d", "\u064c"
DEBUT, FIN = "ءبتثجحخدذرزسش", "صضطظعغفقكلمنهوي"
PLAN = ("C2 L12 L13 L14 L15 L16 L17 L18 L19 L20 L21 L22 L23 R2 T1 T2 F2 C3 L24 L25 L26 L27 L28 R3 T3 T4 F3 C4 L29 L30 L31 R4 T5 T6 F4 "
        "C5 L32 L33 L34 T7 T8 L35 R5 T9 T10 L36 R6 F5").split()
# Deux mots tres courts, ecrits ailleurs dans le Mushaf avec une petite lettre ou un autre signe : relus, ils ne trompent personne.
RELUS = {("إِنَّا", "إِلَّا"), ("عَلِمَ", "عَلِيمٌ")}
SANS = "ٱللَّه لِلَّه نُوح هُود لُوط شُعَيۡب صَالِح يُوسُف يُونُس ءَادَم مُحَمَّد أَيُّوب يَعۡقُوب مُوسَ عِيسَ إِبۡلِيس فِرۡعَوۡن جَهَنَّم سَقَر عَذَاب ثَمُود لَعۡن قَتَل قُتِل كَفَر رَفَث".split()
# A l'oeil : les suites de `lettres.py`, et ce que des lettres avec leur voyelle ajoutent (mots grossiers, ou tristes, qu'une classe entendrait).
GENANTES_2 = """زك زن زق فرخ صرم جلق جلخ قود ديث لعن شيط صنم وثن شرك سحر صلب ذبح سرق كذب طبن تبن كحب كهب قهب بغي فجر رجس نحس ظلم حرق قرف دنس خبث غضب بغض هلك ذنب عذب سجن شام باس مرض وجع وسخ قمل دود جيف دفن قبر
خطف نهب ضرب جرح دمر هدم خسر فشل كسل جهل حقر خجل ندم خوف رعب فزع هرب غرق شنق خنق ذعر جبن بخل طمع حسد غيظ كره مكر غدر خدع زور عيب عار سوا مات شيع يسه يسع""".split()
# A l'oreille : ce qu'une classe entend si l'on lit la ligne d'un trait (francais, anglais, arabe parle, wolof). Trois oreilles, parce qu'on ne confond pas les memes lettres partout :
# le debutant francophone (tha = s, ghayn = g) ; l'Afrique de l'Ouest et le Maghreb (tha = t, dhal et dha = d, ghayn = r, qaf = g) ; et tha = t avec dha = z.
SON = dict(zip("ءبتثجحخدذرزسشصضطظعغفقكلمنهوي", ["", "b", "t", "s", "j", "h", "x", "d", "z", "r", "z", "s", "S", "s", "d", "t", "z", "", "g", "f", "k", "k", "l", "m", "n", "h", "w", "y"]))
OREILLES = [SON, {**SON, "ث": "t", "ذ": "d", "ظ": "d", "غ": "r", "ق": "g"}, {**SON, "ث": "t", "ذ": "d", "غ": "r"}]
OREILLE = """kaka kiki zizi zuzu bita biti bitu buta buti Sata Sati Siya Siyi Siyu Sia Sita Siti Situ Sida futa futu futi nika niki niku naka naku nuka nuku kuya kuyi kuyu sida dika diki diku faka faki faku fuka fuki
fika tuti niga nigi nigu naga nazi nazu kata kati katu kita kuta kusa kusi kusu kasa kisa zuba zubi zubu ziba zibi zibu zaba zabi zabu tiza tizi tizu tuzu zuka zuku zuki zika zaka zana zina zuna
bubu baza bazi buza buzu biza bizi jiza jizi juza xara xari xaru xura xiri xaya fasa fasu suka suki siki pipi kaga kagi kugi kiga tufu tafa tafi tufa""".split()
RIEN = {"بُ بُو", "ذُ ذُو"}  # « boubou », « zouzou » : rien de genant, et ces deux lignes ouvrent la lecon du waw


def lettres_de(m):
    """[(lettre, ses signes)]."""
    L = []
    for c in m:
        if c in {A, I, U, S, C, AN, IN, UN}:
            L[-1][1] += c
        else:
            L.append([c, ""])
    return L


def syllabe(x):
    """(la lettre, sa voyelle) d'une syllabe ouverte, courte ou longue ; None pour le reste."""
    L = lettres_de(x)
    if x[0] == "=" or L[0][1] not in (A, I, U) or len(L) > 2 or (len(L) == 2 and (L[1][1] or L[1][0] not in "اوي")):
        return None
    return ("ء" if L[0][0] in "أإ" else L[0][0], {A: "a", I: "i", U: "u"}[L[0][1]])


def genante(l):
    """Des syllabes lues l'une apres l'autre : ce qu'elles donnent a l'oeil, et a l'oreille."""
    s = "".join("ا" if c == "ء" else c for c, _ in l)
    if len(set(s)) == 1:
        s = ""  # la meme lettre, ses trois voyelles : seule l'oreille compte
    vu = next((g for g in GENANTES + GENANTES_2 if g in s), None)
    return vu or next((g for o in OREILLES for g in OREILLE if g in "".join(o[c] + v for c, v in l)), None)


def relire(U, points, dit):
    """Les regles de toute ligne de syllabes, de mots du Mushaf ou de mots a nous ; `dit(unite, faute)`. Rend combien de lignes de chaque sorte."""
    boites, M = json.load(open(points, encoding="utf8"))["boites"], Versets()
    rang = lambda m: unicodedata.normalize("NFC", m)  # le Mushaf ecrit la chadda avant sa voyelle ; un clavier, souvent apres
    relus = {tuple(map(rang, p)) for p in RELUS}
    nu = lambda m: "".join("ا" if c in "أإٱآ" else c for c in m if unicodedata.category(c) == "Lo")
    mots, suites, presque, sortes = {m for X in M.V.values() for m in X}, set(), {}, Counter()
    for (s, v), X in M.V.items():
        suites.update(tuple(X[i:i + n]) for n in (2, 3, 4) for i in range(len(X) - n + 1))
        for p in zip(X, X[1:]):
            presque.setdefault(tuple(map(nu, p)), f"{' '.join(p)} ({s}:{v})")
    for u in U:
        L, lieux, precedent = [l.split(" ") for l in u["lignes"]], M.lieux(u["lignes"]), None
        if len(set(u["lignes"])) != len(L):
            dit(u, "une ligne revient deux fois")
        for i, l in enumerate(L, 1):
            for x in l:
                if x[0] == "=" and x[1:] not in mots:
                    dit(u, f"ligne {i} : {x[1:]} n'est pas dans le Mushaf")
                if x[0] == "=" and any(rang(s) in rang(x[1:]) for s in SANS):
                    dit(u, f"ligne {i} : {x[1:]} n'a pas sa place ici")
            nous = [x for x in l if x[0] == "~"]
            if [x for x in l if x[0] != "~" and x not in boites]:
                dit(u, f"ligne {i} : pas encore mesuree ; relancer points.py")
                continue
            if nous:
                sortes["ecrites"] += 1
                if any("_" in x for x in nous) and len(l) > 1:
                    dit(u, f"ligne {i} : une phrase a nous est seule sur sa ligne")
                continue  # l'ecriture de tous les jours se mesure sur la page (supports-vivants/essais/classe.js)
            phrase = M.phrase(l)
            Y = [syllabe(x) for x in l]
            g = genante(Y) if None not in Y and u["lignes"][i - 1] not in RIEN else None
            if g:
                dit(u, f"ligne {i} : une suite genante, {' '.join(l)} ({g})")
            avant = [syllabe(x) for x in L[i - 2]] if i > 1 else [None]
            if not g and None not in Y + avant and len({c for c, _ in Y}) > 1 and len({c for c, _ in avant}) > 1:
                g = next((g for a in (1, 2) for b in (1, 2) for g in [genante(avant[-a:] + Y[:b])] if g), None)
                if g:
                    dit(u, f"de la ligne {i - 1} a la ligne {i} : une suite genante ({g})")
            if len(l) > 1 and all(x[0] == "=" for x in l):
                W = tuple(x[1:] for x in l)
                lieu = lieux[i - 1] if phrase else M.situer(W)
                sortes["verset" if phrase else lieu[0] if lieu else "liste"] += 1
                for f in M.fautes(W, lieu, precedent) if lieu else M.fautes_liste(W):
                    dit(u, f"ligne {i}, « {' '.join(W)} »{f' ({lieu[1][0]}:{lieu[1][1]})' if lieu else ''} : {f}")
                for p in zip(W, W[1:]):
                    if W not in suites and p not in suites and tuple(map(nu, p)) in presque and tuple(map(rang, p)) not in relus:
                        dit(u, f"ligne {i} : le Mushaf ecrit {presque[tuple(map(nu, p))]}")
                precedent = lieu[1] if phrase else None
            elif all(x[0] != "=" for x in l):
                sortes["syllabes"] += 1
    return sortes


def controler(fichier, points):
    OU = "\u064f"
    U = json.load(open(fichier, encoding="utf8"))["unites"]
    F, par = [], {u["code"]: u for u in U}
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U] != PLAN or [u["seance"] for u in U] != list(range(1, len(PLAN) + 1)):
        F.append("le plan des chapitres n'est plus le meme, ou une place a bouge")
    sortes = relire(U, points, dit)
    for code, v, longue in (("L12", A, "ا"), ("L16", I, "ي"), ("L20", OU, "و")):
        T = set(" ".join(par[code]["lignes"]).split(" "))
        n = sum(({A: "ءَا", I: "إِي", OU: "أُو"}[v] if c == "ء" else c + v + longue) in T for c in DEBUT + FIN)
        if n < 20:
            F.append(f"{code} : l'allongement n'est montre que sur {n} lettres")
    for u in U:
        if u["code"][0] != "T":
            continue
        if not 3 <= len(u["lignes"]) <= 7 or not u["page"].get("arabe", "").startswith("~"):
            dit(u, "un petit texte a un titre, et de trois a sept phrases")
        for i, l in enumerate(u["lignes"], 1):
            if l[0] != "~" or " " in l or l[-1] not in ".؟!":
                dit(u, f"ligne {i} : une phrase a nous, finie par son point")
    print("\n".join(F) or f"TOUT PASSE : {len(U)} unites, {sum(len(u['lignes']) for u in U)} lignes ; {len({x for u in U for l in u['lignes'] for x in l.split(' ') if x[0] == '='})} mots du Mushaf ; {sortes['verset']} versets entiers, {sortes['liste']} lignes de mots, {sortes['syllabes']} de syllabes, {sortes['ecrites']} de nos mots et phrases")
    return not F


if __name__ == "__main__":
    sys.exit(0 if controler(*sys.argv[2:4]) else 1)
