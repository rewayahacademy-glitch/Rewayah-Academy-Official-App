#!/usr/bin/env python3
"""Lire dans le Coran : la fin du livre de lecture, l'etape 3 du programme, seances 1 a 15 (dix lecons, cinq revisions). Ensuite, la classe lit dans le Coran aux grands mots. A la fin du livre, deux regles que l'etape 4
nomme : les allongements longs (le jour d'Al-Kafirun), le noun sans voyelle et le tanwin (le jour d'Al-Fil).

Les lignes sont dans `lecture.json`, qui fait foi ; on les corrige la, a la main. Une fois le livre en service, une ligne ne change plus jamais de numero.

    <python avec Pillow> lecture.py livres lecture.json livres      ecrit les pages des trois tailles, et ou un long verset va a la ligne ; puis relancer points.py
    python3 lecture.py controler lecture.json points.json           relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit

« =mot » : un mot copie du Mushaf de l'application, au signe pres. « ۝12 » : le signe de fin de verset, avec son numero. Le reste : nos syllabes. L'ordre est celui de PROGRAMME-SEANCE-PAR-SEANCE.md. Les regles :
 1. rien avant sa lecon (`niveau`) ; un signe que l'etape n'enseigne pas, fusion ou signe d'arret, n'y est jamais ; avant la lecon 5, aucun verset ne finit par un tanwin : l'eleve ne sait pas encore s'y arreter ;
 2. presque tout est un verset entier, ou une phrase entiere du Coran, jusqu'a la fin de son verset ; jamais un groupe de mots pris dans un verset (versets.py) ;
 3. chaque lecon montre ce qu'elle enseigne, dans neuf lignes au moins ; sa derniere ligne est une ligne d'avant ;
 4. jamais deux fois le meme verset ; sauf a la lecon 10 et en revision 5, faites de passages : des versets deja lus seuls y reviennent, a leur place, avec leurs voisins. Un passage commence toujours sa page ;
    ailleurs, un verset d'une autre sourate ne porte jamais le numero juste apres : on croirait une suite ;
 5. « le mot, a l'arret » : la syllabe ecrite est bien la fin du mot, telle qu'on la lit en s'arretant (`a_l_arret`) ; « seul, dans la suite » : le meme mot ; « epais, fin » : la voyelle d'avant le veut ;
 6. quinze lignes par seance ; la plus longue tient en quatre rangees sur la page d'un enfant. Une rangee ne finit ni ne commence jamais n'importe ou (`mal_coupe`, et `COUPES`, choisies a la main).
 7. les deux regles de l'etape 4 (N9, N8) : l'eleve lit deja le Mushaf, tous ses signes sont permis. Chaque ligne montre le cas de son groupe, reconnu par ses lettres et par ses signes (regles.py) ; la page le
    surligne, et une rangee ne se coupe jamais la. Des versets entiers, des 17 sourates quand il y en a ; des mots seuls ; jamais un groupe de mots.
Ce qu'aucun programme ne voit : le sens. Chaque verset se relit donc a la main, avec celui d'avant et celui d'apres.
"""
import json, os, sys, unicodedata
from collections import Counter

import grands_mots
import regles
from versets import ARRETS, Versets, coupes, nu, os_de, rang
from voyelles import A, AN, C, I, IN, S, U, UN, DEBUT, FIN, niveau_syllabe as syllabe_d_avant

OUVERTS = {"\u08f0": AN, "\u08f2": IN, "\u08f1": UN}  # le tanwin en escalier : devant une lettre qui le change. A la fin d'un verset, on s'arrete : il se lit comme l'autre
PETIT_ALIF, MADDA, ROND, PETIT_WAW, PETIT_YA, LIAISON = "\u0670", "\u0653", "\u0652", "\u06e5", "\u06e6", "ٱ"
SIGNES = {A, I, U, S, C, AN, IN, UN, *OUVERTS, PETIT_ALIF, MADDA, ROND, PETIT_WAW, PETIT_YA, "\u0654", "\u0655"}
SOLEIL = set("تثدذرزسشصضطظلن")  # devant elles, le lam de l'article se tait
SEANCES = "L1 L2 R1 L3 L4 R2 L5 L6 R3 L7 L8 R4 L9 L10 R5".split()
TAILLES = {"enfants": ("6 à 13 ans", 5), "adolescents": ("14 à 17 ans", 6), "adultes": ("adultes", 8)}  # rangees par page ; la largeur est celle du Coran aux grands mots
PASSAGES = {"L10", "R5"}
REGLES = {"N9": (9, ["meme mot", "mot suivant", "doublee"]), "N8": (8, ["clair", "fondu", "mim", "cache"])}  # apres la seance 15, pour l'etape 4 : la regle, et ses cas, dans l'ordre de la page
HAUTEURS = {"titre": 1.7, "legende": 0.5, "mots": 2, "rangee": 1.82, "verset": 0.18}  # ce que prend chaque chose, en cadratins (moteur/classe.ts) ; une page en a deux par rangee
VERBES = {"ٱصۡبِرۡ", "ٱهۡدِنَا"}  # commencer par un verbe : l'etape ne l'enseigne pas ; ces deux-la seulement, dits par l'enseignant (« isbir », « ihdina »). Al-'Alaq, lue juste apres le livre, commence par « iqra' »
MOTS, FINS, SUFFIXES = set(), A + I + U + AN + IN + UN + "\u08f0\u08f1\u08f2", {"ه", "ها", "هم", "هما", "هن", "ك", "كم", "كن", "نا"}  # tous les mots du Mushaf, sans leur derniere voyelle (`renfort`)
BLANC, ROSACE = grands_mots.ECART, grands_mots.ROSACE
PETIT = 0.875  # jusqu'a un huitieme plus petit, si le verset prend ainsi une rangee de moins : un verset lu d'un trait vaut mieux qu'un mot un peu plus grand
TRES_PETIT = 0.76  # une page de regle, seulement si rien d'autre ne va : « je n'adore pas / ce que vous adorez » (109:2), ou deux mots que la page montre ensemble. Pour un enfant, ces mots restent plus grands que ceux d'un adolescent


def place(age):
    """La largeur d'une rangee, dans le fond d'une phrase, en cadratins : la meme que dans la page (moteur/classe.ts)."""
    large = grands_mots.TAILLES[age]["largeur"]
    return large - max(0.35, large / 19) - 0.36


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


def niveau_syllabe(x):
    """La premiere lecon ou ce morceau, ecrit par nous, se lit ; 0 : l'etape 2."""
    s = set(x)
    if s & {PETIT_ALIF, PETIT_WAW, PETIT_YA} or x[-1] == "ى":
        return 3
    if MADDA in s:
        return 4
    L = lettres_de(x)
    if len(L) == 3 and L[1][0] in "اوي" and not L[1][1] and L[2][1] == {S}:
        return 5  # une longue, puis l'arret
    n = syllabe_d_avant(x)
    return None if n is None else 0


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


def mesureur():
    """La largeur d'un mot, comme l'application la mesure (la meme police, dessinee par Pillow : d'accord au millieme avec largeurs.json)."""
    from PIL import ImageFont
    f = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/fonts/UthmanicHafs-v-3.0.ttf"), 500, layout_engine=ImageFont.Layout.RAQM)
    vus = {}
    return lambda m: vus.setdefault(m, f.getlength(m, direction="rtl", language="ar") / 500)


# Ou un long verset peut aller a la ligne : entre deux groupes de sens, choisis a la main (« 2:43 » : apres le 2e mot, le 4e ou le 5e). Une fin de rangee n'est pas un arret, mais un enfant y reprend
# souvent son souffle : jamais la ou ce qu'on vient de lire, ou ce qu'on va lire, dirait autre chose que le Coran ; et jamais la ou `mal_coupe` le refuse. « 2:43@enfants » : pour cet age seulement ;
# « ! » : exactement ces rangees-la, meme si le verset tenait en moins.
CHOIX = dict(x.split("=") for x in """16:16=1 55:10=1,2 55:6=2 26:79=3 20:25=4 56:74=1,3 26:9=3 21:20=1,3 87:15=3 26:220=2 23:1=2 85:1=1 106:3=1 55:7=2 37:109=1 37:110=1,2 91:3=1
91:4=1 53:43=2 37:181=1 2:138=2 14:40=1,2 20:8=1,2 2:5=1 37:100=3 15:49=2,4 1:6=2 69:22=2 78:8=1 78:10=1,2 78:11=1,2 55:5=2 1:5=2 26:182=1,2 78:6=2,3 78:9=2 98:8=1,3 12:76=4 68:4=3 19:12=2 98:5=1
74:56=3 89:4=1 26:90=2 79:3=1 51:3=1 93:11=3 17:65=2 54:49=4 44:51=2 89:27=2 73:8=3,5 1:1=2,3 1:2=2 2:153=2 3:134=1,2 4:79=2 3:123=2 37:159=2 7:54=2 3:132=2,3 3:122=2,3 2:214=4 64:18=2,3 3:2=5
9:108=1,2 37:182=2 71:19=3 42:5=3,4 3:159=2,3 3:144=2 22:41=1 2:210=2 51:58=2,4 4:122=2 30:17=2,4 2:242=3,4,5 37:180=2,4 2:256=1,2 16:31=3 5:76=2 49:13=2 42:53=3 2:105=1,3 4:125=2 45:36=2,4,6 9:120=2,4 2:189=2
47:30=2 27:9=1,4 16:98=3,5,7 13:28=3 3:9=4 22:78=2 2:285=2 94:6=3 15:9=4 15:9@enfants=4,5! 19:96=3,5,7 19:96@adolescents=3,5,8! 67:14=4,6 2:222=4 2:222@enfants=2,4,5! 33:56=3,5 14:41=3,5,7 2:43=2,4 2:43@enfants=2,4,5! 10:62=4,7 10:63=2 6:162=3,4,5,6,7 23:2=2,4 23:3=2,4 23:4=2,3
55:8=2 55:9=2,3,5 23:8=3 110:1=4 109:1=2 109:1@enfants=1! 108:1=2 95:4=3 38:30=2 105:3=2 108:2=2 105:4=1 105:5=1 111:5=2 112:4=4 101:7=1 11:90=2 22:75=2 97:1=2 98:3=1 23:9=2,4 23:10=1 23:11=3 23:11@enfants=2,3,5! 26:78=2 26:80=2 26:81=2 75:16=4 75:17=2,3 75:18=2 75:19=3""".split())
COUPES, EXACT = {k: set(map(int, v.rstrip("!").split(","))) for k, v in CHOIX.items()}, {k for k, v in CHOIX.items() if v[-1] == "!"}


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


def rangees(W, ref, age, rosace, large, colles=None):
    """Ou un verset va a la ligne sur la page de cet age : les rangs des mots qui commencent une nouvelle rangee. `colles`, sur une page de regle : ou deux mots se lisent ensemble, parce que la page le montre."""
    P, bon = place(age), COUPES.get(f"{ref}@{age}", COUPES.get(ref, ()))
    colle = {}
    for i, m in enumerate(W[:-1]):
        mal = "la regle s'entend la" if i + 1 in (colles or ()) else mal_coupe(W, i + 1)
        assert not (mal and i + 1 in bon), f"{ref}, apres le mot {i + 1} : {mal}"
        colle[i] = 0 if i + 1 in bon else 40 if mal else 6
    if f"{ref}@{age}" in EXACT:
        return sorted(bon)
    M = grands_mots.Mesure({m: large(m) for m in W})
    mots = [(m, rosace and i == len(W) - 1, False) for i, m in enumerate(W)]
    (c1, L1), (c2, L2), (c3, L3) = (grands_mots.couper(mots, M, p, phrase=0, colle=colle) for p in (P, P / PETIT, P / TRES_PETIT))
    assert c2 < 1e8, f"{ref} : un mot est plus large que la page ({age})"
    L = [i for i, _ in (L3 if colles is not None and min(c1, c2) >= 40 > c3 else L2 if c2 + 0.8 < c1 else L1)[1:]]
    assert not L or ref in COUPES or len(W) == 2, f"{ref} : choisir a la main ou il va a la ligne (COUPES)"
    return L


def pages_de_regle(u, H, verset, n):
    """Les pages d'une regle : elles se comptent en hauteur, a cause des petits titres de chaque cas ; un cas qui continue reprend son titre en haut de la page suivante.
    Les lignes de signes, au debut, restent ensemble, sous le titre de leurs colonnes."""
    G, N = [g["de"] for g in u["groupes"]], len(H)

    def haut(i, j):
        L = range(i + 1, j + 1)
        titres = sum(l in G for l in L) + (i + 1 > G[0] and i + 1 not in G)
        return (HAUTEURS["titre"] + 2 * HAUTEURS["legende"]) * (i == 0) + HAUTEURS["legende"] * titres + sum(HAUTEURS["verset"] + HAUTEURS["rangee"] * H[l - 1] if verset[l - 1] else HAUTEURS["mots"] for l in L)

    mieux = {N: (0, 0, ())}
    for i in range(N - 1, -1, -1):
        T = [(mieux[j][0] + 1, mieux[j][1] + (2 * n - haut(i, j)) ** 2, ((i, j),) + mieux[j][2]) for j in range(i + 1, N + 1) if haut(i, j) <= 2 * n + 1e-6 and j in mieux and not 0 < j < G[0] - 1]
        if T:
            mieux[i] = min(T)
    return mieux[0][2]


def livres(fichier, dossier):
    """Les pages des trois tailles : [seance, premiere ligne, derniere ligne], et ou les longs versets vont a la ligne. Le titre d'une seance prend une rangee de sa premiere page. Un passage commence sa page :
    sinon, « 4 » d'une sourate serait suivi de « 5 » d'une autre."""
    U_, M, large, pinceau = json.load(open(fichier, encoding="utf8"))["unites"], Versets(), mesureur(), regles.pinceau()
    for age, (dit, n) in TAILLES.items():
        P, debuts, R, S_ = [], {}, {}, {}
        for u in U_:
            H, verset = [], []
            for i, (l, lieu) in enumerate(zip(u["lignes"], M.lieux(u["lignes"])), 1):
                X = l.split(" ")
                c, W, cas = [], [x.lstrip("=") for x in X], cas_de(u, i)
                verset.append(bool(M.phrase(X)))
                if verset[-1]:
                    c = rangees(W, "%d:%d" % lieu[1], age, u["seance"] >= 5, large, {p[0] + 1 for p in regles.marques(W, *cas) if p[2] == "entre"} if cas else None)
                if c:
                    R[f"{u['seance']}:{i}"] = c
                if cas:  # ce que la page surligne : dans un verset, rangee par rangee ; sinon, mot par mot
                    S_[f"{u['seance']}:{i}"] = regles.surligne(W, *cas, c, pinceau) if verset[-1] else [[k, *z[1:]] for k, w in enumerate(W) for z in regles.surligne([w], *cas, [], pinceau)]
                H.append(len(c) + 1)
            debuts[u["seance"]] = len(P) + 1
            if u["code"] in REGLES:
                P += [[u["seance"], i + 1, j] for i, j in pages_de_regle(u, H, verset, n)]
                continue
            # Le moins de pages possible ; a egalite, des pages aussi pleines les unes que les autres.
            N = len(H)
            mieux = {N: (0, 0, ())}
            for i in range(N - 1, -1, -1):
                T = []
                for j in range(i + 1, N + 1):
                    vide = n - (i == 0) - sum(H[i:j])
                    if vide < 0 or any(i + 1 < p <= j for p in u.get("passages", ())):
                        break
                    T.append((mieux[j][0] + 1, mieux[j][1] + vide * vide, ((i, j),) + mieux[j][2]))
                mieux[i] = min(T)
            P += [[u["seance"], i + 1, j] for i, j in mieux[0][2]]
        json.dump(dict(livre=f"lecture-{age}", titre=f"Lire dans le Coran, {dit}", lignes=n, debuts=debuts, pages=[1, len(P)], rangees=R, surligne=S_, donnees=P),
                  open(f"{dossier}/lecture-{age}.json", "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
        print(age, len(P), "pages,", len(R), "versets sur plusieurs rangees, au plus", max(map(len, R.values())) + 1)


def cas_de(u, i):
    """(la regle, le cas) que montre la ligne `i` d'une page de regle ; None ailleurs."""
    g = [g for g in u.get("groupes", ()) if g["de"] <= i]
    return (REGLES[u["code"]][0], g[-1]["cas"]) if g else None


def controler_regle(u, M, boites, mots, dit):
    """Une page de regle : ses colonnes disent les signes, chaque ligne montre son cas, et rien d'autre qu'un verset, une phrase entiere ou des mots seuls."""
    r, attendus = REGLES[u["code"]]
    if [g["cas"] for g in u["groupes"]] != attendus or [g["de"] for g in u["groupes"]] != sorted({g["de"] for g in u["groupes"]}) or u["groupes"][0]["de"] != u["colonnes"][1] + 1:
        dit(u, "les cas ne sont pas tous la, dans l'ordre")
    for i, (l, lieu) in enumerate(zip(u["lignes"], M.lieux(u["lignes"])), 1):
        X = l.split(" ")
        W, cas = [x.lstrip("=") for x in X], cas_de(u, i)
        for x in X:
            if x not in boites:
                dit(u, f"ligne {i} : {x} n'est pas encore mesure ; relancer points.py")
            if x[0] == "=" and x[1:] not in mots:
                dit(u, f"ligne {i} : {x[1:]} n'est pas dans le Mushaf")
        if not cas:
            L = [regles.lettres(x) for x in W]
            juste = len(W) == 2 and L[0][-1][1] | {MADDA} == L[1][-1][1] and [c for c, _ in L[0]] == [c for c, _ in L[1]] if r == 9 else len(W) == 3 and len({x[0] for x in W}) == 1 and [s for (_, s), in L] in ([{S}, set(), {"\u06e2"}], [{UN}, {"\u08f1"}, {U, "\u06e2"}])
            if not juste:
                dit(u, f"ligne {i} : {' '.join(W)} ne montre pas les signes, dans l'ordre")
        elif all(x[0] == "=" for x in X) and M.phrase(X):
            (s, v), a = lieu[1], lieu[3]
            if a != len(M.V[(s, v)]) or set("".join(W)) & ARRETS:
                dit(u, f"ligne {i} : cette phrase ne finit pas avec son verset ({s}:{v}), ou porte un signe d'arret")
            for f in M.fautes(W, lieu):
                dit(u, f"ligne {i}, « {' '.join(W)} » ({s}:{v}) : {f}")
            if not regles.marques(W, *cas):
                dit(u, f"ligne {i} : {s}:{v} ne montre pas ce cas ({cas[1]})")
        else:
            if lieu or any(x[0] != "=" for x in X):
                dit(u, f"ligne {i} : « {' '.join(W)} » n'est ni un verset, ni des mots seuls")
            for w in W:
                if not regles.marques([w], *cas):
                    dit(u, f"ligne {i} : {w} ne montre pas ce cas ({cas[1]})")
    return {"verset": sum(bool(M.phrase(l.split(" "))) for l in u["lignes"])}


def controler(fichier, points):
    U_ = json.load(open(fichier, encoding="utf8"))["unites"]
    boites, M, F, vus, sortes = json.load(open(points, encoding="utf8"))["boites"], Versets(), [], {}, Counter()
    mots = {m for X in M.V.values() for m in X}
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U_] != SEANCES + list(REGLES) or [u["seance"] for u in U_] != list(range(1, len(U_) + 1)):
        F.append("l'ordre des seances n'est pas celui du programme")
    for u in U_:
        if u["code"] in REGLES:
            sortes["regles"] += len(u["lignes"])
            controler_regle(u, M, boites, mots, dit)
            continue
        lecon, n = u["code"][0] == "L", int(u["code"][1:])
        jusque, L, N, avant = n if lecon else 2 * n, [l.split(" ") for l in u["lignes"]], [], None
        if len(L) != 15:
            dit(u, f"{len(L)} lignes au lieu de quinze")
        if len(set(u["lignes"])) != len(L):
            dit(u, "une ligne revient deux fois")
        suite, debuts, lieux = 1, [], M.lieux(u["lignes"])
        for i, l in enumerate(L, 1):
            W = [x[1:] for x in l]
            mushaf = all(x[0] == "=" for x in l)
            lieu = lieux[i - 1]
            verset = bool(M.phrase(l))
            K = [0 if x[0] == "۝" and jusque >= 4 else niveau(x[1:], not verset or j == 0, not verset or j == len(l) - 1) if x[0] == "=" else niveau_syllabe(x) if x[0] != "۝" else None for j, x in enumerate(l)]
            N.append(max(k if k is not None else 99 for k in K))
            for x, k in zip(l, K):
                if x[0] == "=" and x[1:] not in mots:
                    dit(u, f"ligne {i} : {x[1:]} n'est pas dans le Mushaf")
                if k is None or k > jusque:
                    dit(u, f"ligne {i} : {x.lstrip('=')} arrive trop tot, ou porte un signe que l'etape n'enseigne pas ({k})")
                if x[0] != "۝" and x not in boites:
                    dit(u, f"ligne {i} : {x} n'est pas encore mesure ; relancer points.py")
            if set("".join(W)) & ARRETS:
                dit(u, f"ligne {i} : un signe d'arret")
            if verset:
                sortes[lieu[0]] += 1
                (s, v), de, a = lieu[1], lieu[2], lieu[3]
                if a != len(M.V[(s, v)]):
                    dit(u, f"ligne {i} : cette phrase ne finit pas avec son verset ({s}:{v})")
                if jusque < 5 and set(nu(W[-1])) & {AN, IN, UN, *OUVERTS}:
                    dit(u, f"ligne {i} : le verset finit par un tanwin avant la lecon 5")
                for x, y in zip(W, W[1:]):
                    if set(x[-2:]) & {AN, IN, UN} and y[0] == LIAISON:
                        dit(u, f"ligne {i} : un tanwin devant la hamza de liaison, {x} {y}")
                for f in M.fautes(W, lieu, avant):
                    dit(u, f"ligne {i}, « {' '.join(W)} » ({s}:{v}) : {f}")
                if u["code"] not in PASSAGES:
                    if (s, v) in vus:
                        dit(u, f"ligne {i} : {s}:{v} est deja a la {vus[(s, v)]}")
                    vus[(s, v)] = f"{u['code']}, ligne {i}"
                suite = suite + 1 if avant == (s, v - 1) and de == 1 else 1
                if suite == 1:
                    debuts.append(i)
                    if avant and v == avant[1] + 1 and u["seance"] >= 5 and i not in u.get("passages", ()):
                        dit(u, f"ligne {i} : le numero {v} vient juste apres le {avant[1]} d'une autre sourate")
                if u["code"] in PASSAGES and suite == 1 and i > 1 and passage < 3:
                    dit(u, f"ligne {i} : le passage d'avant n'a que {passage} versets")
                passage, avant = suite, (s, v)
            else:
                avant = None
                sortes["mots seuls"] += 1
                if lieu:
                    dit(u, f"ligne {i} : « {' '.join(W)} » se suit dans le Mushaf ({lieu[1][0]}:{lieu[1][1]}) sans etre un verset ni une phrase entiere")
                elif mushaf:
                    for f in M.fautes_liste(W):
                        dit(u, f"ligne {i}, « {' '.join(W)} » : {f}")
                if u["code"] in PASSAGES:
                    dit(u, f"ligne {i} : un passage est fait de versets entiers")
        if u["code"] in PASSAGES and passage < 3:
            dit(u, f"le dernier passage n'a que {passage} versets")
        if u.get("passages", []) != (debuts if u["code"] in PASSAGES else []):
            dit(u, f"les passages commencent aux lignes {debuts}")
        if lecon and n < 9:
            neuf = 5 if n == 6 else 7 if n == 8 else n
            montre = sum(k == neuf or neuf == 5 and M.phrase(l) is not None and nu(l[-1][1:])[-1] not in "اىوي" for k, l in zip(N, L))
            if montre < 9:
                dit(u, f"ce qu'elle enseigne n'est que dans {montre} lignes")
            if N[-1] >= neuf:
                dit(u, "la derniere ligne doit etre une ligne d'avant")
        if "colonnes" in u:
            de, a = u["colonnes"]
            for i in range(de, a + 1):
                x, y = L[i - 1] if len(L[i - 1]) == 2 else ("", "")
                juste = {"à l'arrêt": lambda: a_l_arret(x[1:]) == y, "dans la suite": lambda: y[2:] == x[1:] or y[3:] == x[1:], "fin": lambda: fine(y[1:]) and not fine(x[1:])}[u["entete"][1]]
                if not x or not juste():
                    dit(u, f"ligne {i} : {x.lstrip('=')} et {y.lstrip('=')} ne vont pas ensemble ({u['entete'][1]})")
    for age, (_, n) in TAILLES.items():
        P = json.load(open(os.path.join(os.path.dirname(os.path.abspath(fichier)), f"livres/lecture-{age}.json"), encoding="utf8"))
        suivies = [(s, i) for s, a, b in P["donnees"] for i in range(a, b + 1)]
        if suivies != [(u["seance"], i) for u in U_ for i in range(1, len(u["lignes"]) + 1)]:
            F.append(f"{age} : une ligne manque, ou n'est pas a sa place ; relancer « lecture.py livres »")
        for s, a, b in P["donnees"]:
            if any(a < p <= b for p in U_[s - 1].get("passages", ())):
                F.append(f"{age} : la page de la seance {s}, lignes {a} a {b}, melange deux passages")
            r = sum(len(P["rangees"].get(f"{s}:{i}", [])) + 1 for i in range(a, b + 1)) + (a == 1)
            if r > n and U_[s - 1]["code"] not in REGLES:
                F.append(f"{age} : la page de la seance {s}, lignes {a} a {b}, a {r} rangees")
        for cle, c in P["rangees"].items():
            s, i = map(int, cle.split(":"))
            X = [x[1:] for x in U_[s - 1]["lignes"][i - 1].split(" ")] if s <= len(U_) and i <= len(U_[s - 1]["lignes"]) else []
            if len(c) > 3 or sorted(set(c)) != c or not X or c[0] < 1 or c[-1] >= len(X):
                F.append(f"{age} : la seance {s}, ligne {i}, ne se coupe pas ainsi {c}")
                continue
            cas = cas_de(U_[s - 1], i)
            for k in c:
                if mal_coupe(X, k):
                    F.append(f"{age} : la seance {s}, ligne {i} : {mal_coupe(X, k)}")
                if cas and any(p[0] + 1 == k and p[2] == "entre" for p in regles.marques(X, *cas)):
                    F.append(f"{age} : la seance {s}, ligne {i} : la ligne se coupe la ou la regle s'entend")
            for a, b in zip([0] + c, c + [len(X)]):
                if b - a == 1 and os_de(X[a]) == "والله":
                    F.append(f"{age} : la seance {s}, ligne {i} : une rangee faite du seul « {X[a]} » : arretee la, elle dit le serment")
                t = "=" + " ".join(X[a:b])
                if t not in boites:
                    F.append(f"{age} : « {t[1:]} » n'est pas encore mesure ; relancer points.py")
                elif boites[t][2] - boites[t][0] + (b == len(X) and s >= 5) * (BLANC + ROSACE) > place(age) / (TRES_PETIT if U_[s - 1]["code"] in REGLES else PETIT) + 0.02:
                    F.append(f"{age} : « {t[1:]} » est trop large")
        for u in U_:
            for i, l in enumerate(u["lignes"], 1):
                cas, cle, W = cas_de(u, i), f"{u['seance']}:{i}", [x.lstrip("=") for x in l.split(" ")]
                # Ou l'on attend du surligne : la rangee de chaque endroit, dans un verset ; le mot, dans des mots seuls.
                ou = sorted({sum(k <= p[0] for k in P["rangees"].get(cle, [])) for p in regles.marques(W, *cas)} if M.phrase(l.split(" ")) else set(range(len(W)))) if cas else None
                if ou != (sorted({z[0] for z in P["surligne"][cle]}) if cle in P.get("surligne", {}) else None):
                    F.append(f"{age} : la seance {u['seance']}, ligne {i} : ce qui est surligne n'est pas a jour ; relancer « lecture.py livres »")
    lus = {"%d:%d" % l[1] for u in U_ for l in M.lieux(u["lignes"]) if l}
    F += [f"COUPES : {k} n'est plus dans le livre" for k in COUPES if k.split("@")[0] not in lus]
    print("\n".join(F) or f"TOUT PASSE : {len(SEANCES)} seances, {sum(len(u['lignes']) for u in U_) - sortes['regles']} lignes ; {sortes['verset']} versets entiers, {sortes['phrase']} phrases entieres, {sortes['mots seuls']} lignes de mots ou de syllabes ; puis {len(REGLES)} regles, {sortes['regles']} lignes")
    return not F


if __name__ == "__main__":
    if sys.argv[1] == "controler":
        sys.exit(0 if controler(*sys.argv[2:4]) else 1)
    livres(sys.argv[2], sys.argv[3])
