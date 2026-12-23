#!/usr/bin/env python3
"""Le Coran aux grands mots, en pages normales : Al-Fatiha, puis d'An-Naba' a An-Nas, en trois tailles de caracteres.

Le texte n'est jamais retape : il vient de web/livres/madina15-* (KFGQPC, UthmanicHafs), le livre que l'application sert deja. Ce programme
choisit seulement ou une ligne et une page finissent, puis relit tout pour prouver qu'aucun mot n'a change. Il ecrit un livre au meme format
que « madina15 » : le lecteur de l'application le dessine avec le meme cadre, les memes cartouches et les memes rosaces.

    python3 grands_mots.py ../.. largeurs.json livres      (largeurs.json : mesure par l'application elle-meme, voir LISEZ-MOI.md)

Quatre regles : toute la classe a la meme page, quel que soit l'ecran ; chaque sourate commence en haut d'une page ; une page finit avec un verset, ou
a un signe de pause du mushaf, jamais ailleurs ; si un verset n'a pas de signe et ne tient pas, la page porte une, deux ou trois lignes de plus. Pour les
enfants et les adolescents, chaque verset commence aussi sa ligne.
"""
import functools, glob, json, os, sys

ECART, ROSACE = 0.22, 0.9  # les cotes de page_madina_15.dart, en corps
TAILLES = {  # largeur de la ligne en corps, lignes par page, un verset commence-t-il sa ligne ?
    "enfants": dict(ages="6 à 13 ans", largeur=6.0, lignes=4, verset_a_la_ligne=True),
    "adolescents": dict(ages="14 à 17 ans", largeur=8.0, lignes=6, verset_a_la_ligne=True),
    "adultes": dict(ages="adultes", largeur=10.4, lignes=8, verset_a_la_ligne=False),
}
PAUSES = "ۖۗۚۛۘ"  # les signes de pause du mushaf (sauf « la », ou l'on ne s'arrete pas)
# Ou une page peut finir au milieu d'un verset, et ce que cela coute : « qala », « jim », « sala » (continuer est mieux). Le signe est celui du mushaf, jamais un choix d'ici.
FIN_DE_PAGE = {"ۗ": 3, "ۚ": 4, "ۖ": 9}
EN_PLUS = 3  # les lignes de plus qu'une page peut porter plutot que de couper la ou l'on ne s'arrete pas
# Une page ne finit jamais sur « malheur a ceux qui prient » (107:4) sans la suite ; et, quand c'est possible, pas juste avant un verset qui commence par
# « sauf », « ceux qui » ou « celui qui » : la suite est sous les yeux.
JAMAIS = {(107, 4)}
SUITE = ("إلا", "الذين", "الذي", "التي")
# Des retours a la ligne choisis par le sens, pour quatre versets d'enfant qui restent entiers (rang du premier mot de la ligne suivante). Une fin de ligne
# n'est pas un arret ; une fin de page, si.
LIGNES = {(85, 10): (3, 4, 5, 9, 12), (89, 15): (2, 6, 8, 10), (98, 5): (3, 5, 8, 9, 11, 13, 15), (105, 1): (3, 5)}


def lire(depot):
    """Les versets du mushaf : {sourate: [[mots], ...]}, et le quart de hizb de chacun."""
    V, repere = {}, {}
    for f in sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json"))):
        d = json.load(open(f, encoding="utf8"))
        for page in d["donnees"]:
            L = page.split("\n")
            tete = L[0]
            for l in L[1:]:
                if not l.startswith("T;"):
                    continue
                for s in l.split(";", 2)[2].split("¦"):
                    a, b, _, texte = s.split(":", 3)
                    a, b = int(a), int(b)
                    if a == 1 or a >= 78:
                        V.setdefault(a, {}).setdefault(b, []).extend(texte.split(" "))
                        repere.setdefault((a, b), tete.split(";")[:3])
    return {a: [v[b] for b in sorted(v)] for a, v in V.items()}, repere


class Mesure:
    def __init__(self, mots):
        self.m = mots

    def ligne(self, mots):
        """La largeur naturelle d'une ligne : [(mot, fin de verset ?, souffle ?)], comme la calcule l'application."""
        n = sum(1 + x[1] for x in mots)
        return sum(self.m[x[0]] + (ROSACE if x[1] else 0) for x in mots) + (n - 1) * ECART


def liee(s, b, V):
    """Ce que coute une page qui finit apres le verset b, quand la suite en depend."""
    if (s, b) in JAMAIS:
        return 1e6
    if b >= len(V):
        return 0
    mot = "".join(c for c in V[b][0].replace("ٱ", "ا") if "\u0621" <= c <= "\u064a")
    return 5 if mot in SUITE else 0


def couper(mots, M, large, n=None, phrase=0.25):
    """Coupe des mots en lignes. `n` : exactement tant de lignes ; `phrase` : ce que coute une ligne qui finit au milieu d'une phrase."""
    N = len(mots)

    @functools.lru_cache(None)
    def suite(i, reste):
        if i == N:
            return (0.0, ()) if reste in (None, 0) else (1e9, ())
        if reste == 0:
            return 1e9, ()
        mieux = (1e9, ())
        for j in range(i + 1, N + 1):
            w = M.ligne(mots[i:j])
            if w > large + 1e-6:
                break
            vide = (large - w) / large
            cout = vide * vide * 10 + (0.35 if n is None else 0)
            m, fin, souffle = mots[j - 1]
            if j < N and not fin:
                cout += 0 if souffle or any(p in m for p in PAUSES) else phrase  # couper dans la phrase, un peu moins bien qu'a une pause
            cout += 16 * phrase * sum(x[2] for x in mots[i:j - 1])  # le cheikh reprend son souffle au milieu de la ligne
            if j - i == 1 and not fin and M.m[m] < 1.7:
                cout += 1.2  # un petit mot tout seul sur sa ligne
            c, L = suite(j, None if reste is None else reste - 1)
            if cout + c < mieux[0]:
                mieux = (cout + c, ((i, j),) + L)
        return mieux

    sys.setrecursionlimit(20000)
    return suite(0, n)


def pages_enfants(versets, M, large, lignes, tete, souffles, s, choisies):
    """Chaque verset commence sa ligne. Une page prend des versets entiers ; un verset plus long qu'une page se coupe a un signe de pause du mushaf, ou ne se coupe pas."""
    blocs = []
    for k, v in enumerate(versets):
        mots = [(m, i == len(v) - 1, i in souffles.get(k + 1, ())) for i, m in enumerate(v)]
        place = lignes - (tete if k == 0 else 0)
        C = couper(mots, M, large)[1]
        if (s, k + 1) in choisies:
            bornes = (0, *choisies[(s, k + 1)], len(mots))
            C = tuple(zip(bornes, bornes[1:]))
            assert all(M.ligne(mots[a:b]) <= large + 1e-6 for a, b in C), f"une ligne choisie est trop large : {s}:{k + 1}"
        elif len(C) > place:
            signes = [i + 1 for i, m in enumerate(v[:-1]) if any(p in m for p in FIN_DE_PAGE)]
            if signes:  # une page pourra finir la : le signe finit sa ligne
                bornes = [0] + signes + [len(mots)]
                C = [(a + i, a + j) for a, b in zip(bornes, bornes[1:]) for i, j in couper(mots[a:b], M, large)[1]]
            else:  # le verset restera entier : le moins de lignes possible
                n = next(n for n in range(1, len(C) + 1) if couper(mots, M, large, n=n)[0] < 1e8)
                C = couper(mots, M, large, n=n)[1]
        blocs.append([[(k + 1, *x) for x in mots[i:j]] for i, j in C])
    # Chaque ligne, et si elle ouvre un verset ; puis si le verset est plus long qu'une page (alors seulement, on peut le couper).
    L = [(l, k == 0, len(bl) > lignes) for bl in blocs for k, l in enumerate(bl)]
    n = len(L)

    @functools.lru_cache(None)
    def suite(i, premiere):
        if i == n:
            return 0.0, ()
        place, mieux = lignes - (tete if premiere else 0), (1e9, ())
        for j in range(i + 1, min(n, i + place + EN_PLUS) + 1):
            vide, plus = max(0, place - (j - i)), max(0, j - i - place)
            cout = vide * vide * (0.9 if j == n else 8.0 if premiere else 1.0) + vide * (n - i) * 1e-4  # a egalite, les pages du debut sont les plus pleines
            if plus and L[i][0][0][0] != L[j - 1][0][0][0]:
                break  # des lignes de plus seulement pour un verset qui ne tient pas, jamais pour remplir
            cout += 8 * plus * plus
            if j < n and not L[j][1]:  # la page finit au milieu d'un verset : seulement s'il ne tient pas, et a un signe du mushaf
                if not L[j][2]:
                    continue
                signe = [c for p, c in FIN_DE_PAGE.items() if p in L[j - 1][0][-1][1]]
                if not signe:
                    continue
                cout += min(signe)
            elif j < n:
                cout += liee(s, L[j - 1][0][0][0], versets)
            c, P = suite(j, False)
            if cout + c < mieux[0]:
                mieux = (cout + c, ((i, j),) + P)
        return mieux

    c, P = suite(0, True)
    assert c < 1e8, "un verset ne tient sur aucune page"
    return [[L[k][0] for k in range(i, j)] for i, j in P]


def pages_suivies(versets, M, large, lignes, tete, souffles, s, _):
    """Le texte se suit, comme dans le mushaf ; chaque page finit avec un verset et remplit ses lignes."""
    V = [[(k + 1, m, i == len(v) - 1, i in souffles.get(k + 1, ())) for i, m in enumerate(v)] for k, v in enumerate(versets)]
    n = len(V)

    @functools.lru_cache(None)
    def page(i, j, place):
        mots = [x for v in V[i:j] for x in v]
        mieux = (1e9, ())
        for k in range(1, place + 1):
            c, C = couper([x[1:] for x in mots], M, large, n=k, phrase=0.03)
            if c >= 1e8:
                continue
            c += (place - k) ** 2 * (0.2 if j == n else 0.8)
            if c < mieux[0]:
                mieux = (c, tuple(tuple(mots[a:b]) for a, b in C))
        return mieux

    @functools.lru_cache(None)
    def suite(i, premiere):
        if i == n:
            return 0.0, ()
        place, mieux = lignes - (tete if premiere else 0), (1e9, ())
        for j in range(i + 1, n + 1):
            if sum(M.m[x[1]] for v in V[i:j] for x in v) > large * place:
                break
            c, P = page(i, j, place)
            if c >= 1e8:
                continue
            if j < n:
                c += liee(s, j, versets) * 0.3
            suivant, R = suite(j, False)
            if c + suivant < mieux[0]:
                mieux = (c + suivant, (P,) + R)
        return mieux

    c, P = suite(0, True)
    if c < 1e8:
        return [list(map(list, p)) for p in P]
    # Un verset plus long qu'une page : on le coupe a sa meilleure pause, et on recommence.
    raise ValueError("verset trop long")


def composer(depot, largeurs, sortie):
    V, repere = lire(depot)
    # Ou le cheikh al-Minshawi reprend son souffle dans un long verset : {sourate: {verset: [rang du dernier mot avant le souffle]}}.
    L = json.load(open(os.path.join(depot, "outils/supports-vivants/lecons/lecteur-mesures.json"), encoding="utf8"))["coran"]
    souffles = {int(a): {int(b): set(x) for b, x in d.get("p", {}).items()} for a, d in L.items()}
    M = Mesure(json.load(open(largeurs, encoding="utf8"))["mots"])
    assert sorted(V) == [1] + list(range(78, 115)), sorted(V)
    os.makedirs(sortie, exist_ok=True)
    bilan = {}
    for nom, T in TAILLES.items():
        P, debuts = [], {}
        for s in sorted(V):
            tete = 1 if s == 1 else 2  # le nom, puis la basmala (dans Al-Fatiha, elle est le premier verset)
            f = pages_enfants if T["verset_a_la_ligne"] else pages_suivies
            debuts[s] = len(P) + 1
            pages = f(V[s], M, T["largeur"], T["lignes"], tete, souffles.get(s, {}), s, LIGNES if nom == "enfants" else {})
            for k, lignes in enumerate(pages):
                v0 = lignes[0][0][0]
                L = [";".join(repere[(s, v0)]) + ";"]
                if k == 0:
                    L += [f"H;{s}"] + ([f"B;{s}"] if s != 1 else [])
                for i, l in enumerate(lignes):
                    derniere = k == len(pages) - 1 and i == len(lignes) - 1
                    seg, ordre = {}, []
                    for v, m, fin, _ in l:
                        if v not in seg:
                            seg[v] = [[], False]
                            ordre.append(v)
                        seg[v][0].append(m)
                        seg[v][1] = seg[v][1] or fin
                    # Un morceau : sourate, verset, 1 s'il ouvre le verset, 2 s'il le ferme.
                    X = []
                    for v in ordre:
                        ouvre = seg[v][0][0] is not None and _ouvre(lignes, i, v, pages, k)
                        X.append(f"{s}:{v}:{(1 if ouvre else 0) + (2 if seg[v][1] else 0)}:{' '.join(seg[v][0])}")
                    plein = M.ligne([x[1:] for x in l]) / T["largeur"]
                    L.append(f"T;{(1 if T['verset_a_la_ligne'] or plein < 0.86 else 0) + (2 if derniere else 0)};" + "¦".join(X))
                P.append("\n".join(L))
        verifier(P, V)
        d = dict(livre=f"grands-mots-{nom}", titre=f"Coran aux grands mots, {T['ages']}", attribution=attribution(depot), largeurLigne=T["largeur"],
                 lignes=T["lignes"], debuts=debuts, pages=[1, len(P)], donnees=P)
        with open(os.path.join(sortie, f"grands-mots-{nom}.json"), "w", encoding="utf8") as f_:
            json.dump(d, f_, ensure_ascii=False, separators=(",", ":"))
        bilan[nom] = dict(pages=len(P), sourate78=debuts[79] - debuts[78], fatiha=debuts[78] - 1, au_milieu_d_un_verset=sum(int(p.split("¦")[-1].split(";")[-1].split(":")[2]) < 2 for p in P),
                          plus_longues={n: sum(len(p.split("\n")) - 1 == n for p in P) for n in range(T["lignes"] + 1, T["lignes"] + EN_PLUS + 1)})
    return bilan


def attribution(depot):
    """Celle du livre d'ou vient le texte, et ce qu'on a fait ici."""
    d = json.load(open(sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json")))[0], encoding="utf8"))
    return d["attribution"][:2] + ["Rewayah Academy a choisi ou finissent les lignes et les pages (outils/supports-classe/grands_mots.py) ; le texte des mots n'est pas modifie."]


def _ouvre(lignes, i, v, pages, k):
    """Vrai si ce morceau contient le premier mot du verset : aucune ligne d'avant ne porte ce verset."""
    if any(x[0] == v for l in lignes[:i] for x in l):
        return False
    return not any(x[0] == v for p in pages[:k] for l in p for x in l)


def verifier(P, V):
    """Le texte relu, mot apres mot, contre le livre de l'application ; et aucune page ne finit la ou l'on ne s'arrete pas."""
    R = {}
    for p in P:
        fin = p.split("\n")[-1].split("¦")[-1]
        assert tuple(int(x) for x in fin.split(";")[-1].split(":")[:2]) not in JAMAIS or int(fin.split(":")[2]) < 2, "une page finit sur 107:4 : " + fin
        assert int(fin.split(":")[2]) >= 2 or any(x in fin.split(" ")[-1] for x in FIN_DE_PAGE), "une page finit la ou l'on ne s'arrete pas : " + fin
        for l in p.split("\n")[1:]:
            if l.startswith("T;"):
                for s in l.split(";", 2)[2].split("¦"):
                    a, b, _, t = s.split(":", 3)
                    R.setdefault(int(a), {}).setdefault(int(b), []).extend(t.split(" "))
    assert {a: [v[b] for b in sorted(v)] for a, v in R.items()} == V, "un mot a change"


if __name__ == "__main__":
    print(json.dumps(composer(*sys.argv[1:4]), ensure_ascii=False))
