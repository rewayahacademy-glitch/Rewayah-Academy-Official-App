#!/usr/bin/env python3
"""Lire avec les voyelles : l'etape 2 du programme, seance par seance (28 lecons, 14 revisions). Des pages normales, a partager en classe.

Les lignes sont dans `voyelles.json`, qui fait foi ; on les corrige la, a la main. Une fois le livre en service, une ligne ne change plus jamais de numero.

    python3 voyelles.py controler voyelles.json points.json        relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit
    python3 voyelles.py livres voyelles.json livres                ecrit les pages des trois tailles

« =mot » : un mot copie du Mushaf de l'application, au signe pres. Le reste : nos syllabes (une lettre et sa voyelle, une syllabe fermee, un mot coupe en morceaux).
L'ordre est celui de docs/current/pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md. Rien n'est copie d'un livre. Les regles :
 1. rien avant sa lecon : ni une lettre, ni une voyelle, ni un signe ; 2. chaque syllabe neuve ouvre sa lecon, y revient, et revient dans les revisions ;
 3. la derniere ligne d'une lecon est toujours une ligne d'avant ; 4. jamais deux fois la meme ligne dans une seance ;
 5. deux mots cote a cote se suivent vraiment dans le Mushaf, et suivent alors la regle des morceaux de versets (versets.py), ou n'y ressemblent a aucun verset (la meme regle, point 4) ;
    lus d'un souffle, ils gardent le son qu'on leur apprend : apres un tanwin ou un noun ferme, seulement une lettre de la gorge (les autres changent le son, c'est l'etape 4) ;
 6. aucune suite genante, a l'oeil ou a l'oreille, dans une ligne ou d'une ligne a la suivante ; ni le nom d'Allah (l'etape 3 apprend son lam), ni un nom de prophete ;
 7. toute ligne tient sur la page d'un enfant : des mots, assez ecartes pour se lire un par un ; une phrase, d'un trait ; 8. la lecon 28 prend une ligne a chaque lecon, dans l'ordre ; la revision 14 (le petit bilan) n'a que des lignes jamais lues.
Ce qu'aucun programme ne voit : le sens d'un verset coupe. « Bikulli chay' », sans « 'alim », dit autre chose que le Coran. Chaque groupe de mots se relit donc a la main, dans son verset (livres/morceaux.json).
"""
import json, sys, unicodedata
from collections import Counter

from lettres import GENANTES, livres
from versets import Versets

A, I, U, S, C = "\u064e", "\u0650", "\u064f", "\u06e1", "\u0651"  # fatha, kasra, damma, soukoun, chadda
AN, IN, UN = "\u064b", "\u064d", "\u064c"
DEBUT, FIN = "ءبتثجحخدذرزسش", "صضطظعغفقكلمنهوي"  # le programme coupe l'alphabet en deux, pour chaque voyelle
SEANCES = "L1 L2 R1 L3 L4 R2 L5 L6 R3 L7 L8 R4 L9 L10 R5 L11 L12 R6 L13 L14 R7 L15 L16 R8 L17 L18 R9 L19 L20 R10 L21 L22 R11 L23 L24 R12 L25 L26 R13 L27 L28 R14".split()
NEUVES = {1: ("ءبتثجحخ", A), 2: ("دذرزسش", A), 3: (FIN, A), 4: (DEBUT, I), 5: (FIN, I), 6: (DEBUT, U), 7: (FIN, U)}
SEUL = {"مَٰلِكِ"}  # le seul petit alif de l'etape : le programme le demande a la lecon 14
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
GORGE = set("ءأإهعحغخ")
ECART, MOTS, PHRASE = 0.5, 1.05, 0.7  # entre deux mots, au moins (en cadratins) ; la plus petite taille de mots qui se lisent un par un, et d'une longue phrase, sur la page d'un enfant (1,2 d'ordinaire)


def lettres_de(m):
    """[(lettre, ses signes)]."""
    L = []
    for c in m:
        if c in {A, I, U, S, C, AN, IN, UN}:
            L[-1][1] += c
        else:
            L.append([c, ""])
    return L


def niveau(m):
    """La premiere lecon ou ce mot du Mushaf peut se lire ; None s'il porte un signe que l'etape 2 n'enseigne pas."""
    if m in SEUL:
        return 14
    L, k, longue, double = lettres_de(m), 0, False, 0
    for i, (c, s) in enumerate(L):
        if c not in set(DEBUT + FIN) | set("اأإ"):
            return None
        av = L[i - 1][1] if i else ""
        if s == "":
            if i and c == "ا" and A in av:
                k, longue = max(k, 11), True
            elif i and c == "ي" and I in av:
                k, longue = max(k, 12), True
            elif i and c == "و" and U in av:
                k, longue = max(k, 13), True
            elif not (c == "ا" and AN in av and i == len(L) - 1):
                return None  # une lettre sans signe : une fusion, une liaison
            continue
        if c == "ا" or (C in s and i == 0):
            return None
        if C in s:
            double = max(double, 23 if c in "نم" else 21)
            s = s.replace(C, "")
        if s not in (A, I, U, S, AN, IN, UN):
            return None
        k = max(k, 9 if len(L) == 2 else 10, {S: 16 if c in "قطبجد" else 15, AN: 18, IN: 19, UN: 19}.get(s, 0))
    return max(k, double + 1 if double == 21 and longue else double)


def niveau_syllabe(x):
    """La premiere lecon ou ce morceau, ecrit par nous, peut se lire."""
    L = lettres_de(x)
    if len(L) == 1:
        c, s = L[0]
        c = "ء" if c in "أإ" else c
        if s == "":
            return 0  # une lettre seule : l'etape 1
        return next((k for k, (T, v) in NEUVES.items() if v == s and c in T), {IN: 19, UN: 19}.get(s))
    s = L[-1][1]
    if s == "" and L[-1][0] == "ا" and L[-2][1] == AN:
        return 18
    if s == S and len(L) == 2:
        return 16 if L[-1][0] in "قطبجد" else 15
    return niveau(x)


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


def fin_fermee(m):
    """La lettre sans voyelle qui finit un mot ; un tanwin finit par un noun."""
    L = lettres_de(m[:-1] if m.endswith(AN + "ا") else m)
    return "ن" if set(L[-1][1]) & {AN, IN, UN} else L[-1][0] if S in L[-1][1] else None


def controler(fichier, points):
    U_ = json.load(open(fichier, encoding="utf8"))["unites"]
    boites, M = json.load(open(points, encoding="utf8"))["boites"], Versets()
    V = M.V
    rang = lambda m: unicodedata.normalize("NFC", m)  # le Mushaf ecrit la chadda avant sa voyelle ; un clavier, souvent apres
    relus = {tuple(map(rang, p)) for p in RELUS}
    nu = lambda m: "".join("ا" if c in "أإٱآ" else c for c in m if unicodedata.category(c) == "Lo")
    mots, suites, presque = {m for X in V.values() for m in X}, {}, {}
    for (s, v), X in V.items():
        for n in (2, 3, 4):
            for i in range(len(X) - n + 1):
                suites.setdefault(tuple(X[i:i + n]), f"{s}:{v}")
        for p in zip(X, X[1:]):
            presque.setdefault(tuple(map(nu, p)), f"{' '.join(p)} ({s}:{v})")
    F, total, sortes = [], Counter(), Counter()
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U_] != SEANCES or [u["seance"] for u in U_] != list(range(1, 43)):
        F.append("l'ordre des seances n'est pas celui du programme")
    par = {u["code"]: u for u in U_}
    for u in U_:
        lecon, k = u["code"][0] == "L", int(u["code"][1:])
        jusque, L = k if lecon else 2 * k, [l.split(" ") for l in u["lignes"]]
        if len(set(u["lignes"])) != len(L):
            dit(u, "une ligne revient deux fois")
        niv = []
        for i, l in enumerate(L, 1):
            N = [niveau(x[1:]) if x[0] == "=" else niveau_syllabe(x) for x in l]
            niv.append(max(n if n is not None else 99 for n in N))
            for x, n in zip(l, N):
                if x[0] == "=" and x[1:] not in mots:
                    dit(u, f"ligne {i} : {x[1:]} n'est pas dans le Mushaf")
                if x[0] == "=" and any(rang(s) in rang(x[1:]) for s in SANS):
                    dit(u, f"ligne {i} : {x[1:]} n'a pas sa place ici")
                if n is None or n > jusque:
                    dit(u, f"ligne {i} : {x.lstrip('=')} arrive trop tot (lecon {n})")
            if any(x not in boites for x in l):
                dit(u, f"ligne {i} : pas encore mesuree ; relancer points.py")
            phrase, large = M.phrase(l), lambda x: boites[x][2] - boites[x][0]
            if phrase and ("=" + phrase not in boites or large("=" + phrase) * PHRASE > 5.29):
                dit(u, f"ligne {i} : cette phrase est trop longue pour la page d'un enfant, ou pas encore mesuree")
            elif not phrase and all(x in boites for x in l) and sum(map(large, l)) * MOTS + ECART * (len(l) - 1) > 5.32:
                dit(u, f"ligne {i} : trop large pour la page d'un enfant")
            if all(x[0] != "=" and len(lettres_de(x)) == 1 for x in l):
                total.update(l)
            Y = [syllabe(x) for x in l]
            g = genante(Y) if None not in Y and u["lignes"][i - 1] not in RIEN else None
            if g:
                dit(u, f"ligne {i} : une suite genante, {' '.join(l)} ({g})")
            avant = [syllabe(x) for x in L[i - 2]] if i > 1 else [None]
            if not g and None not in Y + avant and len({c for c, _ in Y}) > 1 and len({c for c, _ in avant}) > 1:
                g = next((g for a in (1, 2) for b in (1, 2) for g in [genante(avant[-a:] + Y[:b])] if g), None)
                if g:
                    dit(u, f"de la ligne {i - 1} a la ligne {i} : une suite genante ({g})")
            for x, y in zip(l, l[1:]):
                if x[0] == y[0] == "=" and fin_fermee(x[1:]) == "ن" and y[1] not in GORGE:
                    dit(u, f"ligne {i} : lu d'un souffle, le noun de {x[1:]} change devant {y[1:]}")
            if len(l) > 1 and all(x[0] == "=" for x in l):
                W = tuple(x[1:] for x in l)
                lieu = M.situer(W)
                sortes[lieu[0] if lieu else "liste"] += 1
                for f in M.fautes(W, lieu) if lieu else M.fautes_liste(W):
                    dit(u, f"ligne {i}, « {' '.join(W)} »{f' ({lieu[1][0]}:{lieu[1][1]})' if lieu else ''} : {f}")
                for p in zip(W, W[1:]):
                    if W not in suites and p not in suites and tuple(map(nu, p)) in presque and tuple(map(rang, p)) not in relus:
                        dit(u, f"ligne {i} : le Mushaf ecrit {presque[tuple(map(nu, p))]}")
        if lecon and k < 27 and niv[-1] >= k:
            dit(u, "la derniere ligne doit etre une ligne d'avant")
        if lecon and k in NEUVES:
            T, v = NEUVES[k]
            vues = Counter(x for l in L for x in l)
            for c in T:
                x = {A: "أ", I: "إ", U: "أ"}[v] + v if c == "ء" else c + v
                if not any(x in l for l in L[:6]):
                    dit(u, f"{x} n'ouvre pas la lecon")
                if vues[x] < 2:
                    dit(u, f"{x} ne vient qu'une fois")
    for v in (A, I, U):
        for c in DEBUT + FIN:
            x = {A: "أ", I: "إ", U: "أ"}[v] + v if c == "ء" else c + v
            if total[x] < 4:
                F.append(f"{x} : {total[x]} fois en tout, c'est trop peu")
    for n, l in enumerate(par["L28"]["lignes"], 1):
        if l not in par[f"L{n}"]["lignes"]:
            F.append(f"L28 : la ligne {n} ne vient pas de la lecon {n}")
    for l in par["R14"]["lignes"]:
        if any(l in u["lignes"] for u in U_ if u["code"] != "R14"):
            F.append(f"R14 : une ligne deja lue, {l}")
    print("\n".join(F) or f"TOUT PASSE : {len(U_)} seances, {sum(len(u['lignes']) for u in U_)} lignes, {len({x for u in U_ for l in u['lignes'] for x in l.split(' ') if x[0] == '='})} mots du Mushaf ; {sortes['verset']} versets entiers, {sortes['phrase']} phrases entieres, {sortes['mots']} groupes de mots d'un verset, {sortes['liste']} lignes de mots sans suite")
    return not F


if __name__ == "__main__":
    if sys.argv[1] == "controler":
        sys.exit(0 if controler(*sys.argv[2:4]) else 1)
    livres(sys.argv[2], sys.argv[3], "voyelles", "Lire avec les voyelles")
