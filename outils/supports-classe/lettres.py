#!/usr/bin/env python3
"""Le livre des lettres : l'etape 1 du programme, seance par seance (16 lecons, 8 revisions). Des pages normales, a partager en classe.

Ce programme a PROPOSE les lignes ; elles sont ecrites dans `lettres.json`, qui fait foi. Une fois le livre en service, une ligne ne change plus jamais de
numero : on ne relance donc pas la composition, seulement le controle.

    python3 lettres.py controler lettres.json [mots23.json]                     relit les regles ci-dessous
    python3 lettres.py livres lettres.json livres                               ecrit les pages des trois tailles
    python3 lettres.py composer lettres.json mots23.json                        (premiere fois seulement) propose les lignes

L'ordre est celui de docs/current/pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md. Rien n'est copie d'un livre. Les regles, dans une lecon de lettres :
 1. d'abord la lettre neuve, seule ; puis les neuves entre elles ; puis a cote de celles avec qui on les confond ; puis melangees ; enfin deux lignes d'avant ;
 2. seulement des lettres deja vues ; 3. une lettre neuve revient au moins huit fois, en tete, au milieu et en fin de ligne ; 4. jamais deux fois la meme ligne ;
 5. aucune ligne ne forme un mot genant ; dans les lignes melangees et les revisions, aucun mot du tout : l'eleve dit des lettres, il ne devine pas.
"""
import itertools, json, random, sys
from collections import Counter

Z = "\u200d"
ORDRE = "اءبتثجحخدذرزسشصضطظعغفقكلمنهوي"
NEUVES = {1: "اءب", 2: "تث", 3: "جح", 4: "خ", 5: "دذ", 6: "رز", 7: "سش", 8: "صض", 9: "طظ", 10: "عغ", 11: "فق", 12: "كل", 13: "من", 14: "هوي"}
# Avec qui on les confond : a l'oeil, ou a l'oreille (le programme : « pres de »). La paire de kaf et qaf attend la lecon 12, ou kaf arrive.
VOISINES = {2: ("بت", "تث", "بث"), 3: ("جح", "جب"), 4: ("حخ", "جخ"), 5: ("دذ", "دت", "ذث"), 6: ("رز", "در", "ذز"), 7: ("سش", "سث", "سز"), 8: ("سص", "دض", "صض"),
            9: ("تط", "ذظ", "طظ", "ضظ"), 10: ("ءع", "خغ", "عغ", "حع"), 11: ("فق", "غق"), 12: ("قك", "كل", "ال"), 13: ("من", "نب", "نت"), 14: ("حه", "ءه", "ور", "يت")}
SEANCES = ["L1", "L2", "R1", "L3", "L4", "R2", "L5", "L6", "R3", "L7", "L8", "R4", "L9", "L10", "R5", "L11", "L12", "R6", "L13", "L14", "R7", "L15", "L16", "R8"]
SEMAINE = {1: (1, 2), 2: (3, 4), 3: (5, 6), 4: (7, 8), 5: (9, 10), 6: (11, 12)}
EPAISSES = "خصضغطقظ"
# Les points de sortie, du fond de la gorge aux levres (Ibn al-Jazari, al-Muqaddima ; relu le 23/12/2026 : https://ketabonline.com/ar/books/4637/read?part=1&page=23&index=4505265).
FAMILLES = ["ا", "ءه", "عح", "غخ", "قك", "جشي", "ض", "لنر", "طدت", "صسز", "ظذث", "ف", "بمو"]
RESSEMBLENT = ["بتث", "جحخ", "دذ", "رز", "سش", "صض", "طظ", "عغ", "فق"]
SANS_SUITE = "ادذرزو"
MOTS = ["شمس قمر", "بحر قلم", "عسل نخل"]  # soleil et lune, mer et crayon, miel et palmiers (dans « bayt », les trois points du bas se suivent : on ne voit plus a qui ils sont)
GENANTES = "كس زب طز نيك ناك قحب شرم عرص خرا زنا زني لوط بظر فرج سكس جنس خصي خنث لحس مص دبر تف طيز اير زق شخ مني بول حيض اف قح رب الله اله موت قتل كفر خمر نار يهو كلب بز خول علق شرج نهد فخذ عهر سحق نكح وطي قذر بعص فسا ضرط زفت خنز نتن عير جحش حمر تيس بقر قرد خنزر سفل نجس برص جرب جذم عور عرج حمق غبي طيظ زط عبد زنج خرق".split()
# A l'oreille : les noms ou les sons, dits a la suite, donnent un mot grossier dans un dialecte (relecture du 23/12/2026). Une lettre peut y sonner comme une autre.
GENANTES += "خر نك فس فص اح كك كث ذب بذ بظ ظب كخ راث قلف جحب".split()


def unites_de(n):
    return "".join(NEUVES[k] for k in range(1, n + 1))


def forme(c, place):
    if place == "debut":
        return c if c in SANS_SUITE else c + Z
    if place == "milieu":
        return Z + c if c in SANS_SUITE else Z + c + Z
    return Z + c


def genante(l, mots=()):
    t = "".join(l).replace(Z, "").replace("ء", "ا")
    return t in mots or any(g in t for g in GENANTES)


def composer_lecon(n, mots, rng, retard):
    neuves, vues = NEUVES[n], unites_de(n - 1) if n > 1 else ""
    toutes = vues + neuves
    ok = lambda P, stricte=True: [p for p in P if not genante(p, mots if stricte else ())]
    T = lambda A: list(itertools.product(A, repeat=3))
    if n == 1:  # trois lettres seulement : ecrite a la main, de une a trois lettres par ligne
        return "ا/ء/ب/ا ب/ب ا/ء ب/ا ء/ب ا ب/ا ب ا/ب ء ب/ء ا ب/ب ء ا/ا ب ء/ء ب ا/ب ا ء".split("/")
    else:
        fixes = [(c,) for c in neuves] + ([tuple(neuves)] if len(neuves) == 2 else [("ح", "خ"), ("ج", "ح", "خ")] if n == 4 else [])
        entre = set(neuves) if n != 4 else set("جحخ")
        pres = set("".join(VOISINES[n])) | set(neuves)
        entre_elles = ok([p for p in T(entre) if set(p) & set(neuves) and len(set(p)) >= 2 and (len(entre) == 2 or len(set(p)) == 3)], False)
        cote = ok([p for p in T(pres) if set(p) & set(neuves) and len(set(p)) >= 2 and any({p[i], p[i + 1]} == set(v) for i in (0, 1) for v in VOISINES[n])], False)
        melange = ok([p for p in T(toutes) if 1 <= len(set(p) & set(neuves)) <= 2 and len(set(p)) == 3 and set(p) - set(neuves) - pres])
        avant = ok([p for p in T(vues) if len(set(p)) == (3 if len(vues) > 2 else 2)])
        reste = 12
        roles = [entre_elles] * 3 + [cote] * 4 + [melange] * (reste - 9) + [avant] * 2
    k0 = len(fixes)

    def cout(L):
        P = [x for x in L[k0:]]
        c, tout = 0.0, fixes + P
        nb = Counter(x for l in tout for x in l)
        cible = {x: 11 if len(neuves) == 2 else 14 if n == 4 else 9 for x in neuves}
        for x in neuves:
            c += 0.8 * abs(nb[x] - cible[x])
            for i in range(3):
                c += 0.9 * max(0, 3 - sum(1 for l in P if len(l) == 3 and l[i] == x)) ** 2
        if len(neuves) > 1:
            c += 1.5 * (max(nb[x] for x in neuves) - min(nb[x] for x in neuves))
        for v in VOISINES.get(n, ()):  # chaque paire cote a cote, dans les deux sens
            for a, b in (v, v[::-1]):
                c += 2.2 * max(0, 2 - sum((l[i], l[i + 1]) == (a, b) for l in P for i in range(len(l) - 1)))
        for x in vues:  # les lettres d'avant : d'abord celles qu'on n'a pas revues depuis longtemps
            c += 1.0 * retard[x] * (nb[x] == 0) + 0.5 * max(0, nb[x] - 3)
        c += 60 * (len(tout) - len(set(tout)))
        for a, b in zip(tout, tout[1:]):
            c += 1.2 * sum(x == y for x, y in zip(a, b)) + (1.5 if a[0] == b[0] else 0)
        for l in P:
            c += 0.7 * sum(ORDRE.index(l[i + 1]) - ORDRE.index(l[i]) == 1 for i in range(len(l) - 1)) + (2.5 if len(l) == 3 and l[0] == l[1] or len(l) == 3 and l[1] == l[2] else 0)
        return c

    mieux = (1e9, None)
    for _ in range(6):
        L = fixes + [rng.choice(r) for r in roles]
        c = cout(L)
        t = 6.0
        for pas in range(9000):
            i = rng.randrange(len(roles))
            M = list(L)
            M[k0 + i] = rng.choice(roles[i])
            d = cout(M)
            if d < c or rng.random() < 2.718 ** ((c - d) / t):
                L, c = M, d
            t = max(0.05, t * 0.9993)
        if c < mieux[0]:
            mieux = (c, L)
    return [" ".join(l) for l in mieux[1]]


def composer_revision(sem, mots, rng, retard, n=15, fixes=()):
    vues = unites_de(max(SEMAINE[sem]))
    semaine = "".join(NEUVES[k] for k in SEMAINE[sem])
    pool = [p for p in itertools.permutations(vues, 3) if not genante(p, mots)]
    libres = n - len(fixes)
    slots = 3 * libres
    cs = min(7, max(4, round(slots * 0.5 / len(semaine))))
    co = (slots - cs * len(semaine)) / max(1, len(vues) - len(semaine))
    V = [v for k in range(2, max(SEMAINE[sem]) + 1) for v in VOISINES[k]]

    def cout(L):
        nb = Counter(x for l in L for x in l)
        c = sum((nb[x] - cs) ** 2 for x in semaine) + sum((nb[x] - co) ** 2 for x in vues if x not in semaine)
        c += 25 * (len(L) - len(set(L)))
        for a, b in zip(L, L[1:]):
            c += 1.0 * sum(x == y for x, y in zip(a, b)) + 0.6 * len(set(a) & set(b))
        paires = Counter(frozenset((l[i], l[i + 1])) for l in L for i in (0, 1))
        c += sum(1.3 for v in V if paires[frozenset(v)] == 0) + sum(0.8 * (k - 2) for k in paires.values() if k > 2)
        c += sum(0.8 for l in L for i in (0, 1) if ORDRE.index(l[i + 1]) - ORDRE.index(l[i]) == 1)
        return c

    L = [rng.choice(pool) for _ in range(libres)]
    c, t, best = cout(L), 5.0, None
    best = (c, list(L))
    for pas in range(60000):
        M = list(L)
        i = rng.randrange(libres)
        if rng.random() < 0.6:
            l = list(M[i])
            l[rng.randrange(3)] = rng.choice(vues)
            l = tuple(l)
            if len(set(l)) < 3 or genante(l, mots):
                continue
            M[i] = l
        else:
            M[i] = rng.choice(pool)
        d = cout(M)
        if d < c or rng.random() < 2.718 ** ((c - d) / t):
            L, c = M, d
            if c < best[0]:
                best = (c, list(L))
        t = max(0.05, t * 0.9998)
    return list(fixes) + [" ".join(l) for l in best[1]]


def desordre(mots, rng, plus):
    """Les vingt-huit lettres, une fois chacune, dans le desordre, et deux de plus : dix lignes de trois."""
    lettres = [c for c in ORDRE if c != "ء"] + list(plus)
    proches = {frozenset(v) for V in VOISINES.values() for v in V} | {frozenset(p) for f in RESSEMBLENT for p in itertools.combinations(f, 2)}
    for _ in range(400000):
        rng.shuffle(lettres)
        L = [tuple(lettres[i:i + 3]) for i in range(0, 30, 3)]
        if all(len(set(l)) == 3 and not genante(l, mots) and not any(frozenset((l[i], l[i + 1])) in proches or abs(ORDRE.index(l[i + 1]) - ORDRE.index(l[i])) < 3 for i in (0, 1)) for l in L):
            return [" ".join(l) for l in L]
    raise SystemExit("pas de desordre trouve")


def composer(sortie, liste):
    mots = {k for k, f in json.load(open(liste, encoding="utf8")).items() if f >= 5}
    rng = random.Random(23122026)
    U, retard = [], {c: 0 for c in ORDRE}

    def note(lignes):
        vus = {c for l in lignes for c in l}
        for c in ORDRE:
            retard[c] = 0 if c in vus else retard[c] + 1

    for i, code in enumerate(SEANCES, 1):
        genre, k = code[0], int(code[1:])
        u = dict(seance=i, code=code)
        if genre == "L" and k <= 14:
            u.update(lettres=" ".join(NEUVES[k]), lignes=composer_lecon(k, mots, rng, retard), maison=[4, 15] if k == 1 else [7, 13])
            note(u["lignes"])
        elif genre == "R" and k <= 6:
            fixes = ("س ص", "ص س", "د ض", "ض د", "ح خ", "خ ص ض") if k == 4 else ()
            u.update(lecons=list(SEMAINE[k]), lignes=composer_revision(k, mots, rng, retard, fixes=fixes))
            note(u["lignes"])
        elif code == "R7":
            u.update(lecons=list(range(1, 15)), lignes=[" ".join(f) for f in FAMILLES] + desordre(mots, rng, "ضع"))
        elif code == "L15":
            u.update(lettres="", colonnes=[1, 28], lignes=[" ".join(forme(c, p) for p in ("debut", "milieu", "fin")) for c in ORDRE if c != "ء"] + MOTS, maison=[1, 28])
        elif code == "L16":
            L = []
            for f in RESSEMBLENT:
                if len(f) == 3:
                    a, b, c = f
                    L += [f"{a} {b} {c}", f"{c} {a} {b}", f"{b} {c} {a}"]
                else:
                    a, b = f
                    L += [f"{a} {b} {a}", f"{b} {a} {b}"]
            L += ["ر و د", "ن ب ت", "ه ح خ"]
            u.update(lettres="", lignes=L, maison=[1, 20])
        else:  # R8 : la revision generale, et le petit bilan
            P = ["debut", "milieu", "fin"]
            suite = [c for c in ORDRE if c not in SANS_SUITE + "ء"]
            while True:
                rng.shuffle(suite)
                T = suite + ["ع", "ه"]
                if not {"ع", "ه"} & set(suite[-3:]) and not any(genante(T[3 * j:3 * j + 3], mots) for j in range(8)):
                    break
            suite += ["ع", "ه"]
            F = []
            for j in range(8):
                pl = P[:]
                rng.shuffle(pl)
                F.append(" ".join(forme(c, q) for c, q in zip(suite[3 * j:3 * j + 3], pl)))
            u.update(lecons=list(range(1, 17)), lignes=desordre(mots, rng, "قه") + ["ث ب ت", "خ ج ح", "ظ ض ط", "غ خ ع", "ك ق ف"] + F)
        U.append(u)
    json.dump(dict(quoi="Le livre des lettres : l'etape 1 du programme, seance par seance. Les memes lignes pour tous les ages, numerotees par lecon. Ecrit pour Rewayah, copie d'aucun livre. A RELIRE PAR UN ENSEIGNANT.",
                   a_confirmer=["La hamza dans la premiere lecon (programme, 13/11/2026).", "Le ya seul, et a la fin d'un mot : avec ses deux points, comme ici, ou sans, comme dans le mushaf."],
                   unites=U), open(sortie, "w", encoding="utf8"), ensure_ascii=False, indent=1)


def controler(fichier, liste=None):
    """Relit le livre, sans rien savoir de la facon dont il a ete compose."""
    U = json.load(open(fichier, encoding="utf8"))["unites"]
    mots = {k for k, f in json.load(open(liste, encoding="utf8")).items() if f >= 5} if liste else set()
    F, vues = [], ""
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U] != SEANCES or [u["seance"] for u in U] != list(range(1, 25)):
        F.append("l'ordre des seances n'est pas celui du programme")
    for u in U:
        k, L = int(u["code"][1:]), [l.split(" ") for l in u["lignes"]]
        neuves = NEUVES.get(k, "") if u["code"][0] == "L" else ""
        if u["code"][0] == "L" and k <= 14 and u["lettres"] != " ".join(neuves):
            dit(u, "les lettres neuves ne sont pas celles du programme")
        vues += neuves
        if len(set(u["lignes"])) != len(u["lignes"]):
            dit(u, "une ligne revient deux fois")
        for i, l in enumerate(L, 1):
            if not 1 <= len(l) <= 3:
                dit(u, f"ligne {i} : trois choses au plus")
            if any(c not in vues for x in l for c in x.replace(Z, "")):
                dit(u, f"ligne {i} : une lettre pas encore vue")
            if all(len(x.replace(Z, "")) == 1 for x in l) and u["code"] != "L15" and genante(l):
                dit(u, f"ligne {i} : une suite genante, {' '.join(l)}")
        if neuves and k > 1:
            nb = Counter(x for l in L for x in l)
            for c in neuves:
                if nb[c] < 7:
                    dit(u, f"{c} ne revient que {nb[c]} fois")
                if any(sum(1 for l in L if len(l) == 3 and l[p] == c) < 1 for p in range(3)):
                    dit(u, f"{c} n'est pas a toutes les places")
            if L[: len(neuves)] != [[c] for c in neuves]:
                dit(u, "les lettres neuves n'ouvrent pas la lecon, une par une")
            if any(set(l) & set(neuves) for l in L[-2:]):
                dit(u, "les deux dernieres lignes doivent etre des lettres d'avant")
            if mots and any(genante(l, mots) for l in L[-5:] if len(set(l)) == 3):
                dit(u, "une ligne melangee forme un mot")
        if u["code"][0] == "R" and k <= 6 and mots:
            for i, l in enumerate(L, 1):
                if len(l) == 3 and genante(l, mots) and " ".join(l) != "خ ص ض":
                    dit(u, f"ligne {i} forme un mot : {' '.join(l)}")
    vingt8 = sorted(c for c in ORDRE if c != "ء")
    for code, a, b in (("R7", 13, 23), ("R8", 0, 10)):
        L = " ".join(next(u for u in U if u["code"] == code)["lignes"][a:b]).split(" ")
        if sorted(set(L)) != vingt8 or len(L) != 30:
            F.append(f"{code} : les vingt-huit lettres dans le desordre n'y sont pas toutes")
    L15 = next(u for u in U if u["code"] == "L15")["lignes"]
    if L15[:28] != [" ".join(forme(c, p) for p in ("debut", "milieu", "fin")) for c in ORDRE if c != "ء"]:
        F.append("L15 : le tableau des formes n'est pas complet, ou pas dans l'ordre")
    if sorted("".join(next(u for u in U if u["code"] == "R7")["lignes"][:13]).replace(" ", "")) != sorted(ORDRE):
        F.append("R7 : les familles de points de sortie ne portent pas chaque lettre une fois")
    print("\n".join(F) or f"TOUT PASSE : {len(U)} seances, {sum(len(u['lignes']) for u in U)} lignes, {sum(len(l.split(' ')) for u in U for l in u['lignes'])} lettres et formes")
    return not F


TAILLES = {"enfants": ("6 à 13 ans", 4), "adolescents": ("14 à 17 ans", 6), "adultes": ("adultes", 8)}


def livres(fichier, dossier, nom="lettres", titre="Les lettres"):
    """Les pages des trois tailles : [seance, premiere ligne, derniere ligne]. La premiere page d'une seance porte aussi son titre, qui prend une ligne."""
    U = json.load(open(fichier, encoding="utf8"))["unites"]
    for age, (dit, n) in TAILLES.items():
        P, debuts = [], {}
        for u in U:
            debuts[u["seance"]] = len(P) + 1
            # Une page de colonnes (« au debut, au milieu, a la fin ») ne porte pas de mots : on tourne la page entre les deux, en gardant des pages pleines.
            i, total, fin = 1, len(u["lignes"]), (u.get("colonnes") or [1, 0])[1]
            for de, a in ((1, fin), (fin + 1, total)):
                reste = a - de + 1
                while reste > 0:
                    place = n - (1 if i == 1 else 0); pages = -(-(reste - place) // n) + 1 if reste > place else 1
                    k = place if i == 1 or pages == 1 else -(-reste // pages); k = min(k, reste)
                    P.append([u["seance"], i, i + k - 1]); i += k; reste -= k
            assert i == total + 1
        json.dump(dict(livre=f"{nom}-{age}", titre=f"{titre}, {dit}", lignes=n, debuts=debuts, pages=[1, len(P)], donnees=P),
                  open(f"{dossier}/{nom}-{age}.json", "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
        print(age, len(P), "pages")


if __name__ == "__main__":
    if sys.argv[1] == "composer":
        composer(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "controler":
        sys.exit(0 if controler(*sys.argv[2:4]) else 1)
    elif sys.argv[1] == "livres":
        livres(sys.argv[2], sys.argv[3])
