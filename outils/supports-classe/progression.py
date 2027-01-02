#!/usr/bin/env python3
"""La regle de fer d'« Apprendre a lire » (directeur, 24/12/2026 : « Apres juste les lettres qui n'ont aucun accent, aucune voyelle, tu introduis a la page suivante des mots qui ont tous les accents »).

    python3 progression.py                 relit lettres.json, voyelles.json et lecture.json, et s'arrete si une page montre un signe avant sa lecon
    python3 progression.py table           ecrit, lecon par lecon, ce qu'elle apprend et ce que ses lignes demandent

Aucune page ne montre un signe que l'eleve n'a pas encore appris : ni une lecon, ni une revision, ni un petit texte, ni la page qui annonce un chapitre, ni un titre. Chaque chose a apprendre a sa lecon (`LECON`) ;
`signes` dit ce qu'un mot demande ; la page a le niveau de sa lecon, ou de la derniere lecon d'avant (une revision, un texte, une fin de chapitre), ou de la premiere lecon du chapitre qu'elle annonce.
L'ordre des lecons est celui de la methode de reference (docs/current/SUPPORTS-BIBLIOTHEQUE/STRUCTURE-METHODE-LECTURE-2026-12-24.md). L'application refait la meme verification sur les pages telles qu'elles sont
dessinees (test/core/livres_classe/progression_apprendre_test.dart), sans rien reprendre d'ici.

Le nom arabe d'une regle est un titre, a cote du titre francais (`regle`, dans noms-des-regles.json) : il suit la regle de fer comme tout ce qu'une page ecrit. Un seul nom fait exception, et il est nomme ici : `TITRE_SEUL`.

Trois ecritures : `=mot`, un mot copie du Mushaf ; `~mot`, l'ecriture de tous les jours (`_` : une espace dans la meme case ; une ligne faite d'un seul `~a_b` est une phrase ecrite par nous) ; le reste, nos lettres et nos syllabes.
"""
import json, os, sys, unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
LIVRES = ("lettres", "voyelles", "lecture")
A, I, U, S, C = "\u064e", "\u0650", "\u064f", "\u06e1", "\u0651"  # fatha, kasra, damma, soukoun du Mushaf, chadda
AN, IN, UN = "\u064b", "\u064d", "\u064c"
ESCALIER = {"\u08f0": AN, "\u08f2": IN, "\u08f1": UN}  # le tanwin en escalier
MADDA, PETIT_ALIF, PETIT_WAW, PETIT_YA, ROND, LIAISON = "\u0653", "\u0670", "\u06e5", "\u06e6", "\u0652", "\u0671"
PETITS_MIM, ARRETS, Z = {"\u06e2", "\u06ed"}, set("\u06d6\u06d7\u06d8\u06d9\u06da\u06db"), "\u200d"
FONDU, SOLEIL, SANS_SUITE = set("يرملون"), set("تثدذرزسشصضطظلن"), set("اأإآٱدذرزوؤءةى")
PONCTUATION = set("،.:؟!")

# Chaque chose a apprendre, et la lecon qui l'apprend.
LECON = {
    "la lettre seule": 1, "la lettre attachee": 2, "le ta rond": 2, "la fatha": 4, "un mot entier": 5, "la kasra": 7, "la damma": 10,
    "l'alif qui allonge": 12, "l'alif en forme de ya": 14, "l'alif avec sa madda, tous les jours": 14, "le petit alif": 15, "le ya qui allonge": 16, "le petit ya": 19, "le waw qui allonge": 20, "le petit waw": 23,
    "le soukoun": 24, "la hamza de liaison": 26, "le soukoun de tous les jours": 28, "l'alif de liaison, tous les jours": 28,
    "le tanwin an": 29, "le tanwin in": 30, "le tanwin oun": 31,
    "la chadda et la fatha": 32, "le lam qu'on n'entend pas": 33, "la chadda et la kasra": 34, "la chadda et la damma": 35, "la chadda et le tanwin": 36,
    "la madda": 38, "la fin du verset": 38, "le tanwin en escalier": 39, "le noun sans signe, fondu": 39, "une lettre fondue dans le mot d'avant": 39,
    "le petit mim": 40, "le noun sans signe, cache": 40, "le tanwin en escalier, cache": 40, "le mim sans signe": 41, "deux lettres pareilles ou proches": 42, "le nom d'Allah": 43,
    "un signe d'arret": 44, "la prosternation": 44, "une lettre ecrite qu'on ne dit pas": 45, "le waw qui porte un petit alif": 45, "la hamza sur le waw ou le ya": 46,
    "les lettres qui ouvrent une sourate": 48,
}
# Les quatorze ecritures qui ouvrent vingt-neuf sourates : on y dit le nom des lettres. Leurs lettres seules, sans leurs signes.
OUVRENT = {"الم", "الر", "المص", "المر", "كهيعص", "طه", "طسم", "طس", "يس", "ص", "حم", "عسق", "ق", "ن"}

# « Makharij al-hurouf », le point de sortie des lettres : le petit titre de la ligne 16, a la lecon 4 (pilote, 24/12/2026). C'est la premiere regle des bases, et son nom porte trois signes que l'eleve n'a pas encore appris.
# C'est un titre pour l'enseignant, pas une lecture : jamais une ligne numerotee, une revision ni un petit texte (noms_regles.py). Le directeur l'a sur sa liste. Aucun autre nom n'a ce droit.
TITRE_SEUL = ("lettres", "L4", 16)
SES_SIGNES = {"la kasra", "la damma", "le soukoun"}  # le nombre que dit la liste du directeur ; il porte aussi deux allongements


class Inconnu(Exception):
    """Un signe que le livre n'apprend nulle part, ou une lettre sans voyelle dans l'ecriture de tous les jours."""


def couper(m):
    """[[la lettre, ses signes]]. Une petite lettre (le petit waw, le petit ya) compte pour une lettre."""
    L = []
    for c in m:
        if c == Z:
            continue
        if unicodedata.category(c) == "Mn":
            if not L:
                raise Inconnu(f"un signe sans lettre, {c!r}, dans « {m} »")
            L[-1][1] += c
        else:
            L.append([c, ""])
    return L


def os_de(m):
    """Les lettres seules ; toutes les formes de l'alif sont une."""
    return "".join("ا" if c in "أإٱآ" else c for c in m if unicodedata.category(c) == "Lo")


def signes(m, suivant=None, jours=False, avant=None):
    """Ce qu'un mot demande de savoir. `suivant`, `avant` : ses voisins, dans un verset ; `jours` : l'ecriture de tous les jours."""
    L, D = couper(m), set()
    if m[0] == "\u06dd":
        return {"la fin du verset"}
    if not jours and not any(set(s) & {A, I, U, S, C, AN, IN, UN} for _, s in L) and os_de(m) in OUVRENT and (MADDA in m or len(L) > 1):
        return {"les lettres qui ouvrent une sourate"}
    if len(L) == 1 and not L[0][1]:  # une lettre sans signe : seule, ou telle qu'elle s'ecrit au debut, au milieu, a la fin d'un mot
        return {"la prosternation"} if m == "\u06e9" else {"la lettre attachee", *(["le ta rond"] if "ة" in m else [])} if Z in m else {"la lettre seule"}
    if m.lstrip("و\u064eف") == "أَنَا":  # « ana », moi : son alif ne se dit pas ; le Mushaf y met un petit rond
        return {"un mot entier", "la lettre attachee", "la fatha", "une lettre ecrite qu'on ne dit pas"}
    if len(L) > 1 or Z in m:
        D.add("la lettre attachee")
    if sum(bool(set(s) & {A, I, U, AN, IN, UN, *ESCALIER}) for _, s in L) > 1:
        D.add("un mot entier")
    if os_de(m).lstrip("وفتب") in ("الله", "لله", "اللهم"):
        D.add("le nom d'Allah")
    for i, (c, s) in enumerate(L):
        av, ap, s = (L[i - 1] if i else ["", ""]), (L[i + 1] if i + 1 < len(L) else ["", ""]), set(s)
        dernier = i == len(L) - 1
        if s & ARRETS:
            D.add("un signe d'arret"); s -= ARRETS
        if s & PETITS_MIM:
            D.add("le petit mim"); s -= PETITS_MIM
        if MADDA in s:
            D.add("la madda"); s -= {MADDA}
        if "\u06e7" in s:
            D.add("le petit ya"); s -= {"\u06e7"}
        if s & {"\u0654", "\u0655"}:
            D.add("la hamza sur le waw ou le ya"); s -= {"\u0654", "\u0655"}
        if "\u06e0" in s:
            D.add("une lettre ecrite qu'on ne dit pas"); continue
        if ROND in s:
            if not jours:
                D.add("une lettre ecrite qu'on ne dit pas"); continue
            D |= {"le soukoun", "le soukoun de tous les jours"}; s -= {ROND}
            if s:
                raise Inconnu(f"deux signes sur {c}, dans « {m} »")
            continue
        if c == "\u06e9":
            D.add("la prosternation"); continue
        if c == LIAISON:
            if s or jours:
                raise Inconnu(f"l'alif de liaison de « {m} »")
            D.add("la hamza de liaison"); continue
        if c in (PETIT_WAW, PETIT_YA):
            D.add("le petit waw" if c == PETIT_WAW else "le petit ya"); continue
        if c == "\u0640" and not s - {PETIT_ALIF}:
            if s:
                D.add("le petit alif")
            continue
        if c == "آ":
            if not jours or s:
                raise Inconnu(f"« {m} »")
            D |= {"l'alif avec sa madda, tous les jours", "l'alif qui allonge"}; continue
        if c in "ؤئ":
            D.add("la hamza sur le waw ou le ya")
        if c == "ة":
            D.add("le ta rond")
        if c not in "ءأإؤئةىابتثجحخدذرزسشصضطظعغفقكلمنهوي\u0640":
            raise Inconnu(f"{c!r}, dans « {m} »")
        double, petit, v = C in s, PETIT_ALIF in s, s - {C, PETIT_ALIF}
        if petit:
            D.add("le petit alif")
        if len(v) > 1:
            raise Inconnu(f"deux signes sur {c}, dans « {m} »")
        if not v:
            if double:
                raise Inconnu(f"une chadda sans voyelle, dans « {m} »")
            if c == "أ" and MADDA in L[i][1]:  # « al-akhira » : la hamza et l'alif long, en une seule lettre
                D |= {"la fatha", "l'alif qui allonge"}
                continue
            if c == "ا" and jours and (not i or i == 1 and av[0] in "وفبكل") and (ap[0] == "ل" and not ap[1] or ROND in ap[1]):
                D.add("l'alif de liaison, tous les jours")
            elif c == "ا" and A in av[1]:
                D.add("l'alif qui allonge")
            elif c in "اى" and set(av[1]) & {AN, "\u08f0"} and dernier:
                pass  # l'alif, ou le ya sans points, qui porte le tanwin « an » : il s'apprend avec lui
            elif c == "ى" and A in av[1]:
                D.add("le petit alif" if petit else "l'alif en forme de ya")
            elif c == "و" and petit:
                D.add("le waw qui porte un petit alif")
            elif c == "ي" and I in av[1] and not petit:
                D.add("le ya qui allonge")
            elif c == "و" and U in av[1] and not petit:
                D.add("le waw qui allonge")
            elif c == "ل" and ap[0] in SOLEIL and C in ap[1] and (av[0] in (LIAISON, "ا") or av == ["ل", I]):
                D.add("le lam qu'on n'entend pas")
            elif jours and c == "ا" and av[0] == "و" and dernier:
                D.add("une lettre ecrite qu'on ne dit pas")
            elif jours:
                raise Inconnu(f"une lettre sans voyelle, {c}, dans « {m} »")
            elif c in "نم" or ap[0] and C in ap[1] or dernier and suivant and C in couper(suivant)[0][1]:
                x = ap if ap[0] else couper(suivant)[0] if suivant else ["", ""]
                D.add("le mim sans signe" if c == "م" else "deux lettres pareilles ou proches" if c != "ن" else "le noun sans signe, fondu" if x[0] in FONDU and C in x[1] or dernier and x[0] in "يو" else "le noun sans signe, cache")
            elif c == "ا" and av[0] in "وا":
                D.add("une lettre ecrite qu'on ne dit pas")
            else:
                raise Inconnu(f"une lettre sans signe, {c}, dans « {m} »")
            continue
        v = v.pop()
        nom = {A: "la fatha", I: "la kasra", U: "la damma", S: "le soukoun", AN: "le tanwin an", IN: "le tanwin in", UN: "le tanwin oun"}.get(ESCALIER.get(v, v))
        if nom is None:
            raise Inconnu(f"{unicodedata.name(v, hex(ord(v)))}, dans « {m} »")
        D.add(nom)
        if v in ESCALIER:
            x = couper(suivant)[0] if suivant else None  # au mot suivant, une chadda, un waw ou un ya : le tanwin s'y fond ; sinon il se cache, ou devient un mim (son petit mim le dit)
            D.add("le tanwin en escalier" if x is None or C in x[1] or x[0] in "يو" else "le tanwin en escalier, cache")
        if double:
            if not i and len(L) > 1:
                if avant is None:
                    raise Inconnu(f"« {m} » commence par une lettre doublee, sans le mot d'avant")
                f = couper(avant)[-1]
                D.add("le mim sans signe" if f == ["م", ""] else "deux lettres pareilles ou proches" if f[1] == "" and f[0] not in "اىون" else "une lettre fondue dans le mot d'avant")
            D.add({"la fatha": "la chadda et la fatha", "la kasra": "la chadda et la kasra", "la damma": "la chadda et la damma"}.get(nom, "la chadda et le tanwin"))
    return D


def niveau(m, **o):
    """(la lecon, la chose apprise le plus tard) : la premiere lecon ou ce mot peut se lire."""
    return max(((LECON[d], d) for d in signes(m, **o)), default=(0, ""))


def demandes(ligne, verset=False):
    """Ce que demande une ligne du livre : {chose apprise: le premier mot qui la demande}. `verset` : la ligne est un verset entier, ou une phrase entiere : ses mots se suivent."""
    X, D = ligne.split(" "), {}
    for i, x in enumerate(X):
        if x[0] == "۝":
            D.setdefault("la fin du verset", x)
            continue
        jours, T = x[0] == "~", x.lstrip("=~").split("_")
        for k, m in enumerate(T):
            m = "".join(c for c in m if c not in PONCTUATION)
            if not m:
                continue
            suivant = X[i + 1][1:] if verset and i + 1 < len(X) else None
            avant = X[i - 1][1:] if verset and i else None
            for d in signes(m, suivant=suivant, avant=avant, jours=jours):
                D.setdefault(d, m)
    return D


def inchangee(m):
    """Vrai si la fin de ce mot se lit pareil quand on s'arrete sur lui : une longue ou un soukoun, pas une voyelle breve ni un tanwin."""
    c, s = couper(m)[-1]
    return s == S or not s and c in "اىوي" and not set(couper(m)[-2][1]) & {AN, "\u08f0"} or c == "ى" and s == PETIT_ALIF


def arabes(texte):
    """Les morceaux en arabe d'un texte en francais (un titre, une consigne)."""
    m, L = "", []
    for c in texte + " ":
        if "\u0600" <= c <= "\u06ff" or c == Z:
            m += c
        elif m:
            L.append(m); m = ""
    return L


def textes(x):
    """Tout ce qu'une page ecrit en dehors de ses lignes : ses titres, ses consignes, ses colonnes, le contenu d'une page seule. Les noms arabes des regles sont a part (`noms_regles.poses`)."""
    if isinstance(x, str):
        yield x
    elif isinstance(x, (list, tuple)):
        for y in x:
            yield from textes(y)
    elif isinstance(x, dict):
        for k, y in x.items():
            if k not in ("code", "lettres", "lignes", "regle"):
                yield from textes(y)


def niveaux(unites, avant=0):
    """[(l'unite, la derniere lecon apprise quand on la lit)]. Une annonce a le niveau de la premiere lecon de son chapitre ; la page de tout l'alphabet, celui de la lecon qu'elle ouvre."""
    R, k = [], avant
    for j, u in enumerate(unites):
        if u["code"][0] == "L":
            k = int(u["code"][1:])
            R.append((u, k))
        elif u["code"][0] in "OCA":
            suite = next((int(x["code"][1:]) for x in unites[j:] if x["code"][0] == "L"), k)
            R.append((u, suite))
        else:
            R.append((u, k))
    return R


def controler(dit=print):
    from noms_regles import poses
    from versets import Versets
    M, F, k, N, vus, seul = Versets(), [], 0, [], {}, set()
    for livre in LIVRES:
        U_ = json.load(open(os.path.join(ICI, f"{livre}.json"), encoding="utf8"))["unites"]
        for u, jusque in niveaux(U_, k):
            pire = (0, "", "")
            for x in textes(u):
                for m in x[1:].split("_") if x[0] == "~" else [x] if x[0] == "=" else arabes(x):
                    for d in signes(m[1:]) if m[0] == "=" else signes("".join(c for c in m if c not in PONCTUATION), jours=True):
                        pire = max(pire, (LECON[d], d, m))
                        if LECON[d] > jusque:
                            F.append(f"{livre}, {u['code']}, « {x} » : {m} demande {d}, qui s'apprend a la lecon {LECON[d]}")
            for ligne, _, nom in poses(u):
                trop = {d: m for m in nom.split(" ") for d in signes(m, jours=True) if LECON[d] > jusque}
                if (livre, u["code"], ligne) == TITRE_SEUL:
                    seul = set(trop)
                else:
                    F += [f"{livre}, {u['code']}, le nom {nom} : {m} demande {d}, qui s'apprend a la lecon {LECON[d]}" for d, m in trop.items()]
            for n, l in enumerate(u["lignes"], 1):
                verset = bool(M.phrase(l.split(" ")))
                try:
                    D = demandes(l, verset)
                except Inconnu as e:
                    F.append(f"{livre}, {u['code']} ligne {n} : {e}")
                    continue
                if verset and jusque < LECON["la fin du verset"] and not inchangee(l.split(" ")[-1][1:]):
                    F.append(f"{livre}, {u['code']} ligne {n} : la fin de ce verset change quand on s'arrete, et l'arret s'apprend a la lecon {LECON['la fin du verset']}")
                for d, m in D.items():
                    pire = max(pire, (LECON[d], d, m))
                    vus.setdefault(d, u["code"])
                    if LECON[d] > jusque:
                        F.append(f"{livre}, {u['code']} ligne {n} : {m} demande {d}, qui s'apprend a la lecon {LECON[d]}")
            N.append((livre, u["code"], u.get("titre", ""), jusque, pire))
            if u["code"][0] == "L":
                k = jusque
    for d, l in LECON.items():
        if d in vus and vus[d] != f"L{l}":
            F.append(f"« {d} » s'apprend a la lecon {l}, mais on le voit d'abord en {vus[d]}")
        if d not in vus:
            F.append(f"« {d} » ne se voit nulle part dans le livre")
    allongements = {"l'alif qui allonge", "le waw qui allonge"}
    if seul != SES_SIGNES | allongements | {"un mot entier", "le soukoun de tous les jours", "l'alif de liaison, tous les jours"}:
        F.append(f"« makharij al-hurouf », {' '.join(map(str, TITRE_SEUL))} : ce que ce nom demande de plus que sa lecon a change ({', '.join(sorted(seul)) or 'plus rien'}) ; l'exception et la liste du directeur sont a revoir")
    genres = {g: sum(n[1][0] in c for n in N) for g, c in (("lecons", "L"), ("revisions", "R"), ("textes", "T"), ("pages d'ouverture, d'annonce et de fin", "OCFA"))}
    dit("\n".join(F) or f"TOUT PASSE : {', '.join(f'{n} {g}' for g, n in genres.items())} ; {len(LECON)} choses a apprendre, chacune vue d'abord dans sa lecon\nUNE EXCEPTION, NOMMEE : « makharij al-hurouf », petit titre de la lecon 4, porte {len(SES_SIGNES)} signes pas encore appris ({', '.join(sorted(SES_SIGNES))}) ; un titre pour l'enseignant, pas une lecture")
    return F, N


if __name__ == "__main__":
    F, N = controler()
    if sys.argv[1:] == ["table"]:
        for livre, code, titre, jusque, (l, d, m) in N:
            print(f"{livre:9} {code:4} apres la lecon {jusque:2} | le plus tardif : lecon {l:2}, {d} ({m}) | {titre}")
    sys.exit(1 if F else 0)
