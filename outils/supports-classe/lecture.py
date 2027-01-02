#!/usr/bin/env python3
"""Les chapitres 7 et 8 d'« Apprendre a lire » : les regles de la recitation, l'ecriture du Mushaf et celle de tous les jours (douze lecons, cinq revisions) ; et ou un long verset va a la ligne, dans tous les livres.

Les lignes sont dans `lecture.json`, qui fait foi ; on les corrige la, a la main. Une fois le livre en service, une ligne ne change plus jamais de numero.

    python3 lecture.py controler lecture.json points.json           relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit

Les pages des trois tailles, et ou un long verset va a la ligne, se composent dans le navigateur (outils/supports-vivants/page/composer.mjs), avec ce que coute chaque place (couts.py, `COUPES`).

« =mot » : un mot copie du Mushaf de l'application, au signe pres. « ۝12 » : le signe de fin de verset, avec son numero. « ۩ » : le signe de prosternation. « ~mot » : l'ecriture de tous les jours. Le reste : nos syllabes.
Ce qu'une page a le droit de montrer (rien avant sa lecon) : `progression.py`, pour tout le livre. Les regles d'ici :
 1. le plan : `PLAN`, dans l'ordre de docs/current/SUPPORTS-BIBLIOTHEQUE/STRUCTURE-METHODE-LECTURE-2026-12-24.md ;
 2. ce qui se suit dans le Mushaf est un verset entier (pilote, 25/12/2026 : deux lignes finissaient un long verset, sous « Des versets entiers ») ; jamais un groupe de mots pris dans un verset (versets.py) ;
 3. jamais deux fois le meme verset, sauf dans une revision faite de passages. Un passage a trois versets au moins, dans l'ordre, et commence sa page ; ailleurs, un verset d'une autre sourate ne porte jamais le
    numero juste apres celui d'avant : on croirait une suite ;
 4. chaque lecon de regle montre sa regle, et la bonne : « clair » et « fondu » a la lecon 39, « change » et « cache » a la lecon 40 (regles.py) ; « le mot, puis sa fin quand on s'arrete » : la syllabe ecrite est bien
    celle qu'on lit en s'arretant (`a_l_arret`) ; le lam du nom d'Allah est epais puis fin parce que la voyelle d'avant le veut ; un mot du Mushaf et son ecriture de tous les jours sont le meme mot ;
 5. la plus longue ligne tient en cinq rangees sur la page d'un enfant. Une rangee ne finit ni ne commence jamais n'importe ou (`mal_coupe`, et `COUPES`, choisies a la main).
Ce qu'aucun programme ne voit : le sens. Chaque verset se relit donc a la main, avec celui d'avant et celui d'apres.
"""
import json, os, sys, unicodedata
from collections import Counter

import regles
from versets import ARRETS, Versets, coupes, nu, os_de, rang
from voyelles import A, AN, C, I, IN, S, U, UN, DEBUT, FIN

OUVERTS = {"\u08f0": AN, "\u08f2": IN, "\u08f1": UN}  # le tanwin en escalier : devant une lettre qui le change. A la fin d'un verset, on s'arrete : il se lit comme l'autre
PETIT_ALIF, MADDA, ROND, PETIT_WAW, PETIT_YA, LIAISON = "\u0670", "\u0653", "\u0652", "\u06e5", "\u06e6", "ٱ"
SIGNES = {A, I, U, S, C, AN, IN, UN, *OUVERTS, PETIT_ALIF, MADDA, ROND, PETIT_WAW, PETIT_YA, "\u0654", "\u0655"}
SOLEIL = set("تثدذرزسشصضطظلن")  # devant elles, le lam de l'article se tait
PLAN = "C7 L37 L38 L39 L40 L41 R7 L42 L43 R8 F7 C8 L44 L45 L46 L47 L48 R9 R10 R11 F8".split()
AGES = ("enfants", "adolescents", "adultes")
VERBES = {"ٱصۡبِرۡ", "ٱهۡدِنَا"}  # commencer par un verbe : l'etape ne l'enseigne pas ; ces deux-la seulement, dits par l'enseignant (« isbir », « ihdina »). Al-'Alaq, lue juste apres le livre, commence par « iqra' »
MOTS, FINS, SUFFIXES = set(), A + I + U + AN + IN + UN + "\u08f0\u08f1\u08f2", {"ه", "ها", "هم", "هما", "هن", "ك", "كم", "كن", "نا"}  # tous les mots du Mushaf, sans leur derniere voyelle (`renfort`)


def lettres_de(m):
    """[[lettre, ses signes]] d'un mot du Mushaf ; la hamza et ce qui la porte font une lettre."""
    L = []
    for c in unicodedata.normalize("NFD", m):
        if c in SIGNES and L:
            L[-1][1].add(c)
        else:
            L.append([c, set()])
    for x in L:
        for s, D in (("\u0654", {"ا": "أ", "و": "ؤ", "ي": "ئ", "ى": "ئ"}), ("\u0655", {"ا": "إ"})):
            if s in x[1] and x[0] in D:
                x[0], x[1] = D[x[0]], x[1] - {s}
    return L


def niveau(m, premier=True, dernier=False):
    """La premiere lecon ou ce mot du Mushaf se lit ; None s'il porte un signe que l'etape n'enseigne pas. `premier` : on commence par lui ; `dernier` : on s'arrete sur lui."""
    L, k = lettres_de(m), 0
    if premier and C in L[0][1]:
        return None  # fondu dans le mot d'avant
    for i, (c, s) in enumerate(L):
        av, ap, s = (L[i - 1] if i else ["", set()]), (L[i + 1] if i + 1 < len(L) else ["", set()]), set(s)
        fin = i == len(L) - 1 or i == len(L) - 2 and ap[0] in "اى" and not ap[1]
        if c == LIAISON:
            if i or not premier:
                k = max(k, 2)
            elif rang(m) in VERBES:
                k = max(k, 2)
            elif ap[0] == "ل" and ap[1] == {S} and L[2][0] not in SOLEIL:
                k = max(k, 1)  # le lam de l'article se lit
            elif ap[0] == "ل" and not ap[1] and L[2][0] in SOLEIL and C in L[2][1]:
                k = max(k, 1)  # il se tait
            elif ap[0] == "ل" and ap[1] == {A, C} and L[2][0] in "ذتي":
                k = max(k, 2)  # « celui qui », « ceux qui », « la nuit » : un seul lam, double
            else:
                return None  # un verbe : quelle voyelle au debut ? L'etape ne l'enseigne pas
            continue
        if c == "ل" and not s:
            if ap[0] not in SOLEIL or C not in ap[1] or not (av[0] == LIAISON or av == ["ل", {I}]):
                return None
            k = max(k, 1 if av[0] == LIAISON else 2)  # « lil- » : devant « li », l'alif de l'article n'est plus ecrit
            continue
        if c == "ا" and s <= {MADDA, ROND} and len(s) == 1:
            k = max(k, 4)  # tenu plus longtemps ; ou pas lu
            continue
        if c == "ا" and not s and av[1] & {A, AN, "\u08f0"}:
            continue
        if c == "ى":
            if not s and not av[1] & {A, AN, "\u08f0"} or not s <= {PETIT_ALIF, MADDA}:
                return None
            k = max(k, 4 if MADDA in s else 3)
            continue
        if c in "وي" and s == {ROND}:
            k = max(k, 4)
            continue
        if c == "\u0640":  # le trait qui porte une petite lettre, ou une hamza
            if not s & {PETIT_ALIF, "\u0654"}:
                return None
            k = max(k, 4 if s & {MADDA, "\u0654"} else 3)
            s -= {PETIT_ALIF, MADDA, "\u0654"}
            if not s:
                continue
        elif c not in set(DEBUT + FIN) | set("أإؤئة"):
            return None
        k = max(k, 4 if c in "ؤئ" else 5 if c == "ة" else 0, 4 if MADDA in s else 3 if s & {PETIT_ALIF, PETIT_WAW, PETIT_YA} else 0)
        if c in "وي" and s <= {PETIT_ALIF, MADDA} and (s or av[1] & {U if c == "و" else I}):
            continue  # une lettre d'allongement ; ou, avec le petit alif, « as-salat »
        v = s - {C, PETIT_ALIF, MADDA, PETIT_WAW, PETIT_YA}
        if len(v) != 1 or not v <= {A, I, U, S, AN, IN, UN, *OUVERTS}:
            return None  # une lettre sans signe : une fusion
        if v & set(OUVERTS):
            if not (dernier and fin):
                return None
            k = max(k, 5)
    return 7 if os_de(m).lstrip("وفتب") in ("الله", "لله", "اللهم") else k


def a_l_arret(m):
    """La derniere syllabe d'un mot du Mushaf, telle qu'on la lit en s'arretant : un soukoun ; « an » lu « a » long ; le ta marbouta lu « h ». Un petit alif s'ecrit en grand, et le waw qui le porte ne se lit pas."""
    L = []
    for c, s in lettres_de(m):
        L += [["ا", set()]] if c == "و" and s == {PETIT_ALIF} else [[c, s - {PETIT_ALIF}], ["ا", set()]] if PETIT_ALIF in s else [[c, s]]
    if len(L) > 1 and L[-1][0] in "اى" and not L[-1][1] and L[-2][1] & {AN, "\u08f0"}:
        L[-2][1], L[-1][0] = {A}, "ا"
    else:
        L[-1] = ["ه" if L[-1][0] == "ة" else L[-1][0], {S}]
    i = max(j for j, (_, s) in enumerate(L) if s & {A, I, U})
    return "".join(c + "".join(sorted(s - {C}, key=[A, I, U, S].index)) for c, s in L[i:])


def fine(m):
    """Vrai si le lam du nom d'Allah est fin : une kasra juste avant lui."""
    L = lettres_de(m)
    avant = [s for c, s in L[: next(i for i, (c, _) in enumerate(L) if c == "ل" and C in L[i][1])] if s & {A, I, U}]
    return bool(avant) and I in avant[-1]


# Ou un long verset peut aller a la ligne : entre deux groupes de sens, choisis a la main (« 2:43 » : apres le 2e mot ou le 4e). Une fin de rangee n'est pas un arret, mais un enfant y reprend
# souvent son souffle : jamais la ou ce qu'on vient de lire, ou ce qu'on va lire, dirait autre chose que le Coran ; et jamais la ou `mal_coupe` le refuse.
CHOIX = dict(x.split("=") for x in """1:1=2,3 1:2=2 2:2=2,5 2:43=2,4 3:163=4 10:65=3,7 14:41=3,5,7 15:9=4 19:96=3,5 20:25=4 20:29=2 23:1=2 23:2=2,4 23:3=2,4 23:4=2,3 23:8=3 23:9=2,4 23:10=1 23:11=3,5
26:78=2 26:79=3 26:80=2 26:81=2 33:41=5 36:57=3 36:73=2,3,4 37:180=2,4 37:181=1 37:182=2 44:51=2 50:34=2 52:22=2 53:43=2 54:15=3 54:49=4 55:5=2 55:6=2 55:7=2 55:8=2 55:9=2,3,5 55:19=2
68:4=3 75:16=4 75:17=2,3 75:18=2 75:19=3 77:41=2 78:6=2,3 78:8=1 78:9=2 78:10=1,2 78:11=1,2 85:1=1 88:17=2,4 88:18=2 88:19=2 88:20=2 90:8=3 94:1=3 94:5=3 94:6=3 95:4=3 97:1=2 97:5=2 99:7=2,4
108:1=2 113:1=2""".split())
COUPES = {k: set(map(int, v.split(","))) for k, v in CHOIX.items()}


def mal_coupe(W, k):
    """Pourquoi un verset ne peut pas aller a la ligne apres son mot `k` (compte depuis 1) ; None s'il le peut. Le reste, le sens, se relit a la main, rangee par rangee."""
    b, (cout, pourquoi) = W[k], coupes(W)[k - 1]
    if cout:
        return pourquoi
    if os_de(b) in ("ما", "وما"):
        return f"la ligne commence par « {b} » : « ce que », ou « ne… pas » ?"
    if os_de(b) in ("الله", "اللهم"):
        return "la ligne commence par le nom d'Allah : son lam fin y deviendrait epais"
    if C in lettres_de(b)[0][1]:
        return f"la ligne commence par « {b} », dont la premiere lettre est doublee par le mot d'avant"
    if renfort(b):
        return f"la ligne commence par « {b} » : un eleve qui hesite allonge son « la », et dit « pas »"
    if niveau(b) is None and niveau(b, False) is not None:
        return f"la ligne commence par « {b} » : l'eleve ne sait pas encore commencer par ce mot"
    return None


def renfort(m):
    """« La-huwa », « la-fi », « la-wahid » : le « la » qui affirme, colle a un mot qui existe sans lui. Allonge, il dirait le contraire. « A lui », « a eux » n'en sont pas."""
    if not MOTS:
        MOTS.update(nu(x).rstrip(FINS) for X in Versets().V.values() for x in X)
    r = nu(m)
    return r[:2] == "ل" + A and r[2:3] not in ("", C) and os_de(r)[1:] not in SUFFIXES and r[2:].rstrip(FINS) in MOTS


def couts(fichier, coupes_=COUPES, cas_de=lambda u, i: None):
    """Ou une rangee peut finir : 0, a une place choisie a la main ; -1, nulle part ailleurs, ni la ou la regle que la page montre (`cas_de`) s'entend entre les deux mots."""
    M, R = Versets(), {}
    for u in json.load(open(fichier, encoding="utf8"))["unites"]:
        for i, (l, lieu) in enumerate(zip(u["lignes"], M.lieux(u["lignes"])), 1):
            X = l.split(" ")
            if not all(x[0] == "=" for x in X) or not M.phrase(X):
                continue
            W, cas, bon = [x[1:] for x in X], cas_de(u, i), coupes_.get("%d:%d" % lieu[1], ())
            entre = {p[0] + 1 for p in regles.marques(W, *cas) if p[2] == "entre"} if cas else ()
            R[f"{u['seance']}:{i}"] = [0 if k in bon and not mal_coupe(W, k) and k not in entre and not (k == 1 and os_de(W[0]) == "والله") else -1 for k in range(1, len(W))] + [0]
    return R


def os_simple(m):
    """Les consonnes d'un mot, sans hamza, sans alif, sans le waw ou le ya qui portent une petite lettre : ce qui reste le meme dans le Mushaf et dans l'ecriture de tous les jours."""
    L = [c for c, s in lettres_de(m) if not (c in "وىي\u0640" and s & {PETIT_ALIF}) and not (c in "وي" and s & {"\u0654"}) and c not in "اأإآٱءؤئى\u0640"]
    return "".join(c for c in L if "\u0621" <= c <= "\u064a").replace("ة", "ه").replace("لل", "ل")  # « al-layl » : le Mushaf n'ecrit qu'un lam


def controler(fichier, points):
    U = json.load(open(fichier, encoding="utf8"))["unites"]
    boites, M, F, vus, sortes = json.load(open(points, encoding="utf8"))["boites"], Versets(), [], {}, Counter()
    mots, par = {m for X in M.V.values() for m in X}, {u["code"]: u for u in U}
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U] != PLAN or [u["seance"] for u in U] != list(range(1, len(PLAN) + 1)):
        F.append("le plan des chapitres n'est plus le meme, ou une place a bouge")
    for u in U:
        L, lieux, avant, debuts, suite, passage = [l.split(" ") for l in u["lignes"]], M.lieux(u["lignes"]), None, [], 1, 0
        if len(set(u["lignes"])) != len(L):
            dit(u, "une ligne revient deux fois")
        for i, l in enumerate(L, 1):
            W, lieu, verset = [x.lstrip("=~") for x in l], lieux[i - 1], bool(M.phrase(l))
            for x in l:
                if x[0] == "=" and x[1:] not in mots:
                    dit(u, f"ligne {i} : {x[1:]} n'est pas dans le Mushaf")
                if x[0] not in "~۝۩" and x not in boites:
                    dit(u, f"ligne {i} : {x} n'est pas encore mesure ; relancer points.py")
            if set("".join(W)) & ARRETS and not (verset and u["code"] in ("L44", "R9", "R10")) and u["code"] != "L48":
                dit(u, f"ligne {i} : un signe d'arret")
            if verset:
                sortes[lieu[0]] += 1
                (s, v), de = lieu[1], lieu[2]
                if lieu[0] != "verset":
                    dit(u, f"ligne {i}, « {' '.join(W)} » : ce n'est pas le verset {s}:{v} entier")
                for f in M.fautes(W, lieu, avant):
                    dit(u, f"ligne {i}, « {' '.join(W)} » ({s}:{v}) : {f}")
                suite = suite + 1 if avant == (s, v - 1) and de == 1 else 1
                if suite == 1:
                    if "passages" in u and debuts and passage < 3:
                        dit(u, f"ligne {i} : le passage d'avant n'a que {passage} versets")
                    debuts.append(i)
                    if avant and v == avant[1] + 1 and i not in u.get("passages", ()):
                        dit(u, f"ligne {i} : le numero {v} vient juste apres le {avant[1]} d'une autre sourate")
                if (s, v) in vus and "passages" not in u and "passages" not in par[vus[(s, v)][0]]:
                    dit(u, f"ligne {i} : {s}:{v} est deja a la {vus[(s, v)][0]}, ligne {vus[(s, v)][1]}")
                vus.setdefault((s, v), (u["code"], i))
                passage, avant = suite, (s, v)
            else:
                avant = None
                sortes["mots"] += 1
                if lieu:
                    dit(u, f"ligne {i} : « {' '.join(W)} » se suit dans le Mushaf ({lieu[1][0]}:{lieu[1][1]}) sans etre un verset ni une phrase entiere")
                elif all(x[0] == "=" for x in l):
                    for f in M.fautes_liste(W):
                        dit(u, f"ligne {i}, « {' '.join(W)} » : {f}")
                if "passages" in u:
                    dit(u, f"ligne {i} : un passage est fait de versets entiers")
        if "passages" in u and (u["passages"] != debuts or passage < 3):
            dit(u, f"les passages commencent aux lignes {debuts}, et le dernier a {passage} versets")
    # 4. Chaque lecon montre sa regle, et la bonne.
    lignes = lambda c, a, b: [(i, [x[1:] if x[0] in "=~" else x for x in par[c]["lignes"][i - 1].split(" ")]) for i in range(a, b + 1)]
    for c, a, b, veut, jamais in (("L39", 3, 4, {"clair"}, {"mim", "cache", "nasal", "sans"}), ("L39", 5, 8, {"nasal", "sans"}, {"mim", "cache"}), ("L40", 2, 4, {"mim"}, set()), ("L40", 5, 8, {"cache"}, {"mim"})):
        lieux = M.lieux(par[c]["lignes"])
        for i, W in lignes(c, a, b):
            verset = bool(M.phrase(["=" + w for w in W]))
            cas = {p[4] for X in ([W] if verset else [[w] for w in W]) for p in regles.places(X) if p[3] == 8}
            suivi = verset and i < b and lieux[i] and lieux[i][1] == (lieux[i - 1][1][0], lieux[i - 1][1][1] + 1)  # le verset d'avant, dont celui qui montre la regle a besoin
            if cas & jamais or not cas & veut and not suivi:
                dit(par[c], f"ligne {i} : on y entend {sorted(cas)}, il faudrait {sorted(veut)}")
    for i, (mot, fin) in lignes("L38", 6, 9):
        if a_l_arret(mot) != fin:
            dit(par["L38"], f"ligne {i} : en s'arretant sur {mot}, on lit {a_l_arret(mot)}")
    for i, (gros, fin) in lignes("L43", 8, 10):
        if fine(gros) or not fine(fin):
            dit(par["L43"], f"ligne {i} : {gros}, puis {fin} : le lam n'est pas epais, puis fin")
    for c in ("L45", "L46", "L47"):
        for i, (mushaf, jour) in lignes(c, 1, len(par[c]["lignes"])):
            if os_simple(mushaf) != os_simple(jour):
                dit(par[c], f"ligne {i} : {mushaf} et {jour} ne sont pas le meme mot")
    livres = os.path.join(os.path.dirname(os.path.abspath(fichier)), "livres")
    for age in AGES:
        P = json.load(open(os.path.join(livres, f"lecture-{age}.json"), encoding="utf8"))
        if [(s, i) for s, a, b in P["donnees"] for i in range(a, b + 1)] != [(u["seance"], i) for u in U for i in range(1, max(1, len(u["lignes"])) + 1)]:  # une page d'annonce n'a pas de ligne
            F.append(f"{age} : une ligne manque, ou n'est pas a sa place ; relancer page/composer.mjs")
        for s, a, b in P["donnees"]:
            if any(a < p <= b for p in U[s - 1].get("passages", ())):
                F.append(f"{age} : la page de la seance {s}, lignes {a} a {b}, melange deux passages")
        for cle, c in P["rangees"].items():
            s, i = map(int, cle.split(":"))
            if U[s - 1]["lignes"][i - 1][0] == "~":
                continue  # une phrase a nous
            X = [x[1:] for x in U[s - 1]["lignes"][i - 1].split(" ")] if s <= len(U) and i <= len(U[s - 1]["lignes"]) else []
            if len(c) > 4 or sorted(set(c)) != c or not X or c[0] < 1 or c[-1] >= len(X):
                F.append(f"{age} : la seance {s}, ligne {i}, ne se coupe pas ainsi {c}")
                continue
            _, (a, v), *_ = M.lieux(U[s - 1]["lignes"])[i - 1]
            for k in c:
                if mal_coupe(X, k):
                    F.append(f"{age} : la seance {s}, ligne {i} : {mal_coupe(X, k)}")
                elif k not in COUPES.get(f"{a}:{v}", ()):
                    F.append(f"{age} : {a}:{v} va a la ligne apres le mot {k}, une place que personne n'a choisie : {' '.join(X[:k])} / {' '.join(X[k:])}")
            for a, b in zip([0] + c, c + [len(X)]):
                if b - a == 1 and os_de(X[a]) == "والله":
                    F.append(f"{age} : la seance {s}, ligne {i} : une rangee faite du seul « {X[a]} » : arretee la, elle dit le serment")
    lus = {"%d:%d" % l[1] for u in U for l in M.lieux(u["lignes"]) if l}
    F += [f"COUPES : {k} n'est plus dans le livre" for k in COUPES if k not in lus]
    print("\n".join(F) or f"TOUT PASSE : {len(U)} unites, {sum(len(u['lignes']) for u in U)} lignes ; {sortes['verset']} versets entiers, {sortes['phrase']} phrases entieres, {sortes['mots']} lignes de mots, de syllabes ou de nos phrases")
    return not F


if __name__ == "__main__":
    sys.exit(0 if controler(*sys.argv[2:4]) else 1)
