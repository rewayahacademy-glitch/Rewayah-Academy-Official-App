#!/usr/bin/env python3
"""Les sourates courtes : la quatrieme partie d'« Apprendre a lire », l'etape 4 du programme (quatorze lecons, sept revisions). L'eleve sait lire ; il apprend par coeur les treize sourates d'Al-Masad a Az-Zalzalah.

    python3 sourates.py ecrire                              ecrit sourates.json, depuis le Mushaf de l'application : aucun mot n'est retape
    python3 sourates.py marques livres/marques.json         ecrit ou s'entendent les deux dernieres regles : ce que la page surligne
    python3 sourates.py controler points.json               relit les regles ci-dessous, sans rien savoir de la facon dont le livre a ete ecrit

L'ordre est celui de PROGRAMME-SEANCE-PAR-SEANCE.md ; ce que la partie contient, celui de CONTENUS-ATTENDUS.md : « une lecon par sourate (ou par portion pour les plus longues), avec le texte du Mushaf et, marques,
les endroits des regles 8 et 9 ». Les regles :
 1. **La page d'une sourate est celle de « Juz 'Amma en grands mots », ligne pour ligne.** On apprend par coeur avec ses yeux aussi : un verset doit etre a la meme place dans les deux livres. Al-'Adiyat s'apprend en deux
    lecons : son verset 7 ouvre une page, dans les deux livres (`OUVRE`, moteur/composer.ts).
 2. Un fond derriere les lettres montre ou s'entendent la regle 8 (le noun sans voyelle et le tanwin) et la regle 9 (les allongements longs), chacune sa couleur, dite au bas de la page. Les 42 et 18 endroits de
    EVALUATIONS.md, 4.1 bis, ni plus ni moins. Rien d'autre n'est en couleur.
 3. Chaque regle recoit son nom le jour dit par le programme : la page de la regle 9 suit Al-Kafirun, celle de la regle 8 suit Al-Fil.
 4. Une revision par semaine : des versets entiers, les sourates melangees ; on lit le verset, puis on recite la suite. Le verset est compris seul, il n'est pas le dernier de sa sourate, il ne se lit qu'a un endroit des
    dix-sept sourates, et **la suite n'est ecrite nulle part sur la page**. Seulement des sourates deja apprises. La premiere revision et la derniere ont une ligne par sourate : des six premieres, puis des dix-sept.
 5. Un verset ne porte jamais le numero juste apres celui de la ligne d'avant, et deux lignes voisines ne sont jamais de la meme sourate : on croirait une suite. Deux versets d'une meme sourate gardent l'ordre du
    Mushaf, et deux lignes voisines ne se repondent pas mal (versets.py, regles 6 et 7).
"""
import json, os, re, sys

import lecture, regles
from lecture import AGES, mal_coupe
from versets import ARRETS, Versets, nu, os_de

ICI = os.path.dirname(os.path.abspath(__file__))
FICHIER = os.path.join(ICI, "sourates.json")
NOMS = {111: "Al-Masad", 110: "An-Nasr", 109: "Al-Kâfirûn", 108: "Al-Kawthar", 107: "Al-Mâ'ûn", 106: "Quraysh", 105: "Al-Fîl", 104: "Al-Humaza", 103: "Al-'Asr", 102: "At-Takâthur", 101: "Al-Qâri'a", 100: "Al-'Âdiyât", 99: "Az-Zalzalah"}
AVANT = (1, 114, 113, 112)  # deja apprises, en matiere secondaire
# Les lecons, dans l'ordre : (code, sourate, du verset, au verset). Leurs numeros continuent ceux des sept premiers chapitres (47 lecons, 11 revisions ; pilote, 25/12/2026) : dans un livre, « lecon 3 » n'est qu'a un endroit.
D_AVANT = {"L": 47, "R": 11}
LECONS = [("L48", 111, 1, 5), ("L49", 110, 1, 3), ("L50", 109, 1, 6), ("L51", 108, 1, 3), ("L52", 107, 1, 7), ("L53", 106, 1, 4), ("L54", 105, 1, 5), ("L55", 104, 1, 9), ("L56", 103, 1, 3), ("L57", 102, 1, 8), ("L58", 101, 1, 11),
          ("L59", 100, 1, 6), ("L60", 100, 7, 11), ("L61", 99, 1, 8)]
SEANCES = "L48 L49 R12 L50 N9 L51 R13 L52 L53 R14 L54 N8 L55 R15 L56 L57 R16 L58 L59 R17 L60 L61 R18".split()
REGLES = {"N9": (9, ["meme mot", "mot suivant", "doublee"]), "N8": (8, ["clair", "fondu", "mim", "cache"])}  # la regle, et ses cas, dans l'ordre de la page
# Chaque revision : les versets qu'on lit, avant de reciter la suite. Leur ordre a ete choisi deux par deux (24/12/2026, apres la seconde relecture) : lues a la suite, deux lignes ne font pas une phrase
# fausse (« Allah, le Seul implore », puis « il sera jete dans la Houtama »), et la ligne d'apres ne ressemble pas a la vraie suite du verset. R14 et R17, remises le meme jour dans l'ordre du Mushaf
# (pilote, 07 h 06), ont ete relues de nouveau deux par deux. R12, R15 et R18 ont un autre ordre depuis le verdict sur #1098 : une menace n'y touche plus jamais une louange (versets.py, regle 7). R12 a perdu 111:3
# (« il entrera dans un feu ») : a cette semaine-la, aucune ligne connue ne pouvait le preceder sans qu'on lise mal son « il » ; elle a gagne 113:1, et 110:2 a la place de 110:1.
REVISIONS = {
    "R12": "113:1 112:1 114:1 1:5 110:2 111:1",
    "R13": "109:1 113:1 112:3 110:2 109:4 108:1",
    "R14": "107:2 109:2 1:6 106:1 112:1 106:3",
    "R15": "105:1 104:1 105:3 104:5 111:2 108:2",
    "R16": "102:1 107:1 102:5 104:3 102:7 103:1",
    "R17": "105:2 100:1 101:4 104:6 102:6 101:10",
    "R18": "1:2 112:2 113:1 108:1 106:3 114:1 99:6 107:1 105:4 100:8 104:4 103:1 109:4 102:6 101:5 111:1 110:1",
}
CONSIGNE = {"R18": "Une ligne par sourate. On lit le verset, puis on récite la suite."}
# Ou un verset d'une page de regle ou de revision peut aller a la ligne, choisi a la main, comme dans lecture.py. Un verset absent d'ici tient d'un trait : le couper lui ferait dire autre chose (« la a'budu », « je n'adore pas »).
COUPES = {k: set(map(int, v.split(","))) for k, v in (x.split("=") for x in """1:2=2 1:5=2 1:6=2 114:1=2 113:1=2 112:1=1 112:3=2 111:1=2 111:2=3 110:1=4 110:2=2,3 109:1=1,2 108:1=2 108:2=2 107:1=1 107:2=1 106:3=1
105:1=2,5 105:2=3 105:3=2 105:4=1 104:3=1 104:4=1,2 104:6=2 102:5=1,3 102:7=2 101:4=3 101:5=2 100:8=1 99:6=3 111:5=2 112:4=4 101:7=1 97:1=2 95:4=3 11:90=2 22:75=2 38:30=2 98:3=1""".split())}


def ecrire():
    """Le livre : chaque verset copie du Mushaf. L'annonce du chapitre et les deux pages de regle, ecrites a la main, restent comme elles sont."""
    ancien = json.load(open(FICHIER, encoding="utf8"))
    M, G = Versets(), {u["code"]: u for u in ancien["unites"] if u["code"] in REGLES}
    ligne, U, lecons = lambda s, v: " ".join("=" + m for m in M.V[(s, v)]), [], {l[0]: l[1:] for l in LECONS}
    for n, c in enumerate(SEANCES, 1):
        if c in lecons:
            s, a, b = lecons[c]
            U.append({"seance": n, "code": c, "titre": NOMS[s] + (", la suite" if a > 1 else ""), "sourate": s, "versets": [a, b], "maison": [1, b - a + 1], "lignes": [ligne(s, v) for v in range(a, b + 1)]})
        elif c in REGLES:
            U.append({**G[c], "seance": n})
        else:
            k = 2 * int(c[1:]) + 24  # la premiere des deux lecons qu'elle revoit : la revision 12 suit les lecons 48 et 49
            U.append({"seance": n, "code": c, "titre": f"Leçons {k} et {k + 1}" if c != "R18" else "Les dix-sept sourates", "lecons": [k, k + 1], "consigne": CONSIGNE.get(c, "On lit le verset, puis on récite la suite."),
                      "lignes": [ligne(*map(int, x.split(":"))) for x in REVISIONS[c].split()]})
    json.dump({"quoi": "Les sourates courtes : l'étape 4 du programme (quatorze leçons, sept révisions), avec la page des deux dernières règles, le jour où elles reçoivent leur nom (N9, N8). Une ligne d'une leçon, c'est un verset. « = » : un mot copié du Mushaf, au signe près. Écrit par sourates.py ; « annonce », la page qui ouvre le chapitre, et les pages N9 et N8 se corrigent ici, à la main. À RELIRE PAR UN ENSEIGNANT.", "annonce": ancien["annonce"], "unites": U},
              open(FICHIER, "w", encoding="utf8"), ensure_ascii=False, indent=1)
    print(len(U), "seances ou pages de regle,", sum(len(u["lignes"]) for u in U), "lignes")


def cas_de(u, i):
    """(la regle, le cas) que montre la ligne `i` d'une page de regle ; None ailleurs."""
    g = [g for g in u.get("groupes", ()) if g["de"] <= i]
    return (REGLES[u["code"]][0], g[-1]["cas"]) if g else None


def couts():
    """Ou une rangee peut finir, dans les pages de regle et de revision (lecture.py, `couts`)."""
    return lecture.couts(FICHIER, COUPES, cas_de)


def marques(sortie):
    """Ou s'entendent les deux regles. `lignes` : dans les pages de regle, {« seance:ligne » : [[mot, tant de lettres, mot, tant de lettres]]}. `coran` : dans chaque sourate des bases, {« 111:1 » : [[regle, mot, …]]}."""
    M, R, V = Versets(), {}, {}
    for u in json.load(open(FICHIER, encoding="utf8"))["unites"]:
        for i, l in enumerate(u["lignes"], 1):
            X, cas = l.split(" "), cas_de(u, i)
            if cas:
                W = [x.lstrip("=") for x in X]
                R[f"{u['seance']}:{i}"] = [list(e) for e in regles.endroits(W, *cas)] if M.phrase(X) else [[k, a, k, b] for k, w in enumerate(W) for _, a, _, b in regles.endroits([w], *cas)]
    for s in regles.LES_17:
        for (a, v), X in sorted(M.V.items()):
            E = regles.tous([nu(m) for m in X]) if a == s else []
            if E:
                V[f"{s}:{v}"] = E
    json.dump({"quoi": "Ou une regle s'entend : [du mot, apres tant de lettres, au mot, apres tant de lettres]. « lignes » : les pages de regle ; « coran » : les 17 sourates des bases, avec le numero de la regle devant. Ecrit par sourates.py marques.", "lignes": R, "coran": V},
              open(sortie, "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
    return {"lignes": R, "coran": V}


def controler_regle(u, M, boites, mots, dit):
    """Une page de regle : ses colonnes disent les signes, chaque ligne montre son cas, et rien d'autre qu'un verset, une phrase entiere ou des mots seuls."""
    r, attendus = REGLES[u["code"]]
    if [g["cas"] for g in u["groupes"]] != attendus or [g["de"] for g in u["groupes"]] != sorted({g["de"] for g in u["groupes"]}) or u["groupes"][0]["de"] != u["colonnes"][1] + 1:
        dit(u, "les cas ne sont pas tous la, dans l'ordre")
    S, A, U, UN = "\u06e1", "\u064e", "\u064f", "\u064c"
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
            juste = len(W) == 2 and L[0][-1][1] | {"\u0653"} == L[1][-1][1] and [c for c, _ in L[0]] == [c for c, _ in L[1]] if r == 9 else len(W) == 3 and len({x[0] for x in W}) == 1 and [s for (_, s), in L] in ([{S}, set(), {"\u06e2"}], [{UN}, {"\u08f1"}, {U, "\u06e2"}])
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


def programme():
    """Ce que l'etape 4 des 6 a 9 ans fait apprendre, dans l'ordre : [(sourate, du verset, au verset)], et la lecon ou chaque regle recoit son nom."""
    T = open(os.path.join(ICI, "../../docs/current/pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md"), encoding="utf8").read().split("## 6-9 ans")[1].split("### Étape 4")[1].split("\n## ")[0]
    L = [[x.strip() for x in l.split("|")] for l in T.split("\n") if re.match(r"\| \d+ \| Leçon", l)]
    return [tuple(map(int, re.search(r"sourate (\d+), versets (\d+) à (\d+)", c[4]).groups())) for c in L], {int(n): f"L{int(c[2].split()[-1]) + D_AVANT['L']}" for c in L for x in c[7].split(";") if "nommée" in x for n in re.findall(r"\d", x)}


def controler(points):
    U = json.load(open(FICHIER, encoding="utf8"))["unites"]
    boites, M, F = json.load(open(points, encoding="utf8"))["boites"], Versets(), []
    mots, P, par = {m for X in M.V.values() for m in X}, dict(zip([u["code"] for u in U], U)), {u["seance"]: u for u in U}
    dit = lambda u, t: F.append(f"{u['code']} (seance {u['seance']}) : {t}")
    if [u["code"] for u in U] != SEANCES or [u["seance"] for u in U] != list(range(1, len(U) + 1)):
        F.append("l'ordre des seances a change")
    prevu, nommees = programme()
    if [(u["sourate"], *u["versets"]) for u in U if u["code"][0] == "L"] != prevu:
        F.append("les lecons ne sont pas celles du programme")
    for r, l in nommees.items():
        if SEANCES[SEANCES.index(l) + 1] != f"N{r}":
            F.append(f"la page de la regle {r} ne suit pas la lecon {l}, ou le programme la nomme")
    ici = {}  # chaque verset des dix-sept sourates, et ou il se lit
    for (s, v), X in M.V.items():
        if s in regles.LES_17:
            ici.setdefault(" ".join(map(nu, X)), []).append((s, v))
    apprises, vues = list(AVANT), []
    for u in U:
        if u["code"] in REGLES:
            controler_regle(u, M, boites, mots, dit)
            continue
        L = [[x[1:] for x in l.split(" ")] for l in u["lignes"]]
        if u["code"][0] == "L":
            s, (a, b) = u["sourate"], u["versets"]
            if L != [M.V[(s, v)] for v in range(a, b + 1)]:
                dit(u, "ce n'est pas le texte du Mushaf, verset par verset")
            if a > 1 and apprises[-1] != s or b < max(v for t, v in M.V if t == s) and f"{s}:{b + 1}" not in [f"{x['sourate']}:{x['versets'][0]}" for x in U if x["code"][0] == "L"]:
                dit(u, "la sourate n'est pas entiere, ou ses deux lecons ne se suivent pas")
            if s not in apprises:
                apprises.append(s)
            continue
        lieux, avant = M.lieux(u["lignes"]), None
        R = []
        for i, (W, lieu) in enumerate(zip(L, lieux), 1):
            t = ici.get(" ".join(map(nu, W)), [])
            if len(t) != 1:
                dit(u, f"ligne {i} : « {' '.join(W)} » n'est pas un verset des dix-sept sourates, ou s'y lit {len(t)} fois")
                continue
            (s, v), = t
            R.append((s, v))
            if W != M.V[(s, v)]:
                dit(u, f"ligne {i} : un signe a change ({s}:{v})")
            if s not in apprises:
                dit(u, f"ligne {i} : la sourate {s} n'est pas encore apprise")
            if (s, v + 1) not in M.V:
                dit(u, f"ligne {i} : {s}:{v} est le dernier verset, il n'y a pas de suite a reciter")
            for f in M.fautes(W, ("verset", (s, v), 1, len(W)), avant):
                dit(u, f"ligne {i}, {s}:{v} : {f}")
            if avant and v == avant[1] + 1:
                dit(u, f"ligne {i} : le numero {v} vient juste apres le {avant[1]}")
            if avant and s == avant[0]:
                dit(u, f"ligne {i} : {s}:{v} vient juste apres {s}:{avant[1]} ; on croirait une suite")
            avant = (s, v)
            for x in u["lignes"][i - 1].split(" "):
                if x not in boites:
                    dit(u, f"ligne {i} : {x} n'est pas encore mesure ; relancer points.py")
        for s, v in R:
            if (s, v + 1) in R:
                dit(u, f"la suite de {s}:{v} est ecrite sur la meme page")
        if len(set(R)) != len(R):
            dit(u, "un verset revient deux fois")
        semaine = {P[f"L{n}"]["sourate"] for n in u["lecons"]}
        if u["code"] == "R18" and sorted(s for s, _ in R) != sorted(regles.LES_17):
            dit(u, "il faut une ligne par sourate, des dix-sept")
        if u["code"] == "R12" and sorted(s for s, _ in R) != [1, 110, 111, 112, 113, 114]:
            dit(u, "il faut une ligne par sourate, des six deja apprises")
        if u["code"] not in ("R12", "R18") and (semaine - {s for s, _ in R} or sum(s in semaine for s, _ in R) < 3):
            dit(u, "les sourates de la semaine n'y sont pas assez")
        vues += [(u["code"], x) for x in R]
    # Les endroits des deux regles : ceux de EVALUATIONS.md, ni plus ni moins ; et le fichier que la page lit est a jour.
    E = json.load(open(os.path.join(ICI, "livres/marques.json"), encoding="utf8"))
    if {k: E[k] for k in ("lignes", "coran")} != marques(os.devnull):
        F.append("ce qui est surligne n'est pas a jour ; relancer « sourates.py marques »")
    treize = [x for k, X in E["coran"].items() if int(k.split(":")[0]) in NOMS for x in X]
    if [sum(x[0] == r for x in treize) for r in (8, 9)] != [42, 18]:
        F.append("il n'y a pas 42 endroits de la regle 8 et 18 de la regle 9 dans les treize sourates")
    F += liste_du_programme(E["coran"], M)
    for age in AGES:
        livre, G = (json.load(open(os.path.join(ICI, f"livres/{x}-{age}.json"), encoding="utf8")) for x in ("sourates", "grands-mots"))
        livre["donnees"] = [x for x in livre["donnees"] if x[0] > 0]  # l'annonce et la liste des dix-sept sourates ne sont pas des lecons
        if [(s, i) for s, a, b in livre["donnees"] for i in range(a, b + 1)] != [(u["seance"], i) for u in U for i in range(1, len(u["lignes"]) + 1)]:
            F.append(f"{age} : une ligne manque, ou n'est pas a sa place ; relancer page/composer.mjs")
        for s, a, b in livre["donnees"]:
            u = par[s]
            if "sourate" not in u:
                continue
            de = u["versets"][0] - 1
            meme = [(em, L) for q, em, L, *_ in G["donnees"] if q == u["sourate"] and L[0][0] == a + de and L[-1][-3] == b + de]
            if [list(x) for x in meme] != [livre["coran"][f"{s}:{a}"]]:
                F.append(f"{age} : la page de {u['titre']}, versets {a + de} a {b + de}, n'est pas celle du Juz 'Amma en grands mots")
        for cle, c in livre["rangees"].items():
            s, i = map(int, cle.split(":"))
            X, (_, (q, v), *_) = [x[1:] for x in par[s]["lignes"][i - 1].split(" ")], M.lieux(par[s]["lignes"])[i - 1]
            cas = cas_de(par[s], i)
            for k in c:
                if mal_coupe(X, k) or k not in COUPES.get(f"{q}:{v}", ()):
                    F.append(f"{age} : {q}:{v} va a la ligne apres le mot {k} : {mal_coupe(X, k) or 'une place que personne n a choisie'}")
                if cas and any(p[0] + 1 == k and p[2] == "entre" for p in regles.marques(X, *cas)):
                    F.append(f"{age} : {q}:{v} : la ligne se coupe la ou la regle s'entend")
    lus = {"%d:%d" % l[1] for u in U if "sourate" not in u for l in M.lieux(u["lignes"]) if l}
    F += [f"COUPES : {k} n'est plus dans le livre" for k in COUPES if k not in lus]
    F += feuille(P, vues)
    n = {c: sum(u["code"][0] == c for u in U) for c in "LRN"}
    print("\n".join(F) or f"TOUT PASSE : {n['L']} lecons, {sum(len(u['lignes']) for u in U if 'sourate' in u)} versets ; {n['R']} revisions, {len(vues)} versets a continuer ; {n['N']} regles, {sum(len(P[c]['lignes']) for c in REGLES)} lignes ; 42 et 18 endroits surlignes")
    return not F


def liste_du_programme(E, M):
    """La liste de EVALUATIONS.md, 4.1 bis, sourate par sourate : autant d'endroits, aux memes versets."""
    T, F = open(os.path.join(ICI, "../../docs/current/pedagogie/EVALUATIONS.md"), encoding="utf8").read().split("| Sourate | Règle 8")[1].split("**Totaux**")[0], []
    for l in T.split("\n"):
        m = re.match(r"\| [^|]+\((\d+)\) \|([^|]+)\|([^|]+)\|", l)
        if not m:
            continue
        for r, texte in ((8, m[2]), (9, m[3])):
            dit = {}
            v = None
            for bout in texte.split(";"):
                q = re.match(r"\s*(\d+) :", bout)
                v = int(q[1]) if q else v
                if q or r == 8 and "Aucun" not in bout:
                    dit[v] = dit.get(v, 0) + (1 if r == 8 else bout.count("آ") + bout.count("\u0653"))
            vu = {int(k.split(":")[1]): sum(x[0] == r for x in X) for k, X in E.items() if k.split(":")[0] == m[1]}
            if {k: n for k, n in dit.items() if n} != {k: n for k, n in vu.items() if n}:
                F.append(f"sourate {m[1]}, regle {r} : EVALUATIONS.md dit {dit}, la page surligne {vu}")
    return F


def feuille(P, vues):
    """La feuille « A dire » de l'enseignant donne la sourate de chaque ligne d'une revision : la bonne."""
    T, F = open(os.path.join(ICI, "../../docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md"), encoding="utf8").read(), []
    noms = {**NOMS, 1: "Al-Fatiha", 114: "An-Nâs", 113: "Al-Falaq", 112: "Al-Ikhlâs"}
    for c in REVISIONS:
        dit = " ; ".join(f"{i} : {noms[s]}" for i, (s, _) in enumerate([x for k, x in vues if k == c], 1))
        if f"**Révision {c[1:]}.**\n- Ligne {dit}." not in T:
            F.append(f"A-DIRE, revision {c[1:]} : il manque « - Ligne {dit}. »")
    return F


if __name__ == "__main__":
    if sys.argv[1] == "ecrire":
        ecrire()
    elif sys.argv[1] == "marques":
        E = marques(sys.argv[2])
        print(len(E["lignes"]), "lignes et", sum(map(len, E["coran"].values())), "endroits du Coran surlignes")
    else:
        sys.exit(0 if controler(sys.argv[2]) else 1)
