#!/usr/bin/env python3
"""Les deux dernieres regles des bases, que l'etape 4 nomme : le noun sans voyelle et le tanwin (a Al-Fil), les allongements longs (a Al-Kafirun). Les reconnaitre dans un verset, et dire ou elles s'entendent.

    python3 regles.py            releve les deux regles dans les 17 sourates des bases

Le programme les reconnait deux fois : par les lettres (« devant ba, il se change en mim »), puis par les signes du Mushaf, qui disent la meme chose : un noun qui porte son soukoun s'entend ; sans signe, il change,
et une chadda sur la lettre suivante dit qu'il s'y fond ; un petit mim dit « mim » ; un tanwin en escalier change, lui aussi ; le signe d'allongement dit « plus long que deux temps ». Si les deux ne sont pas
d'accord, il s'arrete. Les signes : le comite du Mushaf de Medine, cite dans « al-Muharrar fi 'ulum al-Qur'an », p. 294 a 301.
"""
import sys, unicodedata
from collections import Counter

from versets import Versets, nu

A, I, U, S, C, AN, IN, UN = "\u064e", "\u0650", "\u064f", "\u06e1", "\u0651", "\u064b", "\u064d", "\u064c"
TANWIN, ESCALIER, PETIT_MIM, MADDA, PETIT_ALIF = {AN, IN, UN}, {"\u08f0", "\u08f1", "\u08f2"}, {"\u06e2", "\u06ed"}, "\u0653", "\u0670"
HAMZA = set("ءأإؤئ")
GORGE, NASAL, SANS = set("هعحغخ") | HAMZA, set("ينمو"), set("لر")
MUET = {"\u0652", "\u06e0", "\u06df"}  # un petit rond, ou un petit trait : la lettre ne se lit pas
CAS = {"clair": "clair", "nasal": "fondu", "sans": "fondu", "mim": "mim", "cache": "cache"}  # fondu, avec ou sans le son du nez
LES_17 = [1] + list(range(114, 98, -1))


def lettres(m):
    """[[lettre, ses signes]] ; une hamza et ce qui la porte font une lettre."""
    L = []
    for c in unicodedata.normalize("NFD", m):
        if L and (unicodedata.category(c) == "Mn" or c in "\u06e5\u06e6"):
            L[-1][1].add(c)
        else:
            L.append([c, set()])
    for x in L:
        for s, D in (("\u0654", {"ا": "أ", "و": "ؤ", "ي": "ئ", "ى": "ئ", "ـ": "ء"}), ("\u0655", {"ا": "إ"})):
            if s in x[1] and x[0] in D:
                x[0], x[1] = D[x[0]], x[1] - {s}
    return L


def noun(l, s, suivante, dans, ou):
    """Le cas d'un noun sans voyelle, ou d'un tanwin, devant la lettre `suivante` : par la lettre, puis par les signes."""
    c, t = suivante
    cas = "clair" if c in GORGE or dans and c in "يو" else "nasal" if c in NASAL else "sans" if c in SANS else "mim" if c == "ب" else "cache"
    if s & (TANWIN | {S}):
        signe = "clair"
    elif s & PETIT_MIM:
        signe = "mim"
    elif C in t:
        signe = "nasal" if c in "نم" else "sans" if c in SANS else "?"
    else:
        signe = "nasal" if c in "يو" else "cache"
    assert cas == signe, f"{ou} : la lettre dit « {cas} », le signe dit « {signe} »"
    return cas


def places(W):
    """[(le mot, la lettre, « dans » ou « entre » deux mots, la regle, le cas)] : ou les regles 8 et 9 s'entendent dans un verset lu d'un trait. La fin du verset est un arret : elle n'en porte pas."""
    M, P = [lettres(m) for m in W], []
    for i, X in enumerate(M):
        for j, (c, s) in enumerate(X):
            suite, apres = X[j + 1:], M[i + 1][0] if i + 1 < len(M) else None
            fini = all(x in "اىو" and not t - MUET for x, t in suite)  # plus rien a lire dans ce mot
            tanwin = bool(s & (TANWIN | ESCALIER)) or bool(s & PETIT_MIM and s & {A, I, U})
            if tanwin or c == "ن" and not s & {A, I, U}:
                if not fini and not tanwin:
                    P.append((i, j, "dans", 8, noun(c, s, suite[0], True, W[i])))
                elif apres and apres[0] != "ٱ":
                    P.append((i, j, "entre", 8, noun(c, s, apres, False, f"{W[i]} {W[i + 1]}")))
            if MADDA in s:
                if not fini:
                    n = suite[0]
                    # « Ya ayyuha », « ha antum » : deux mots, que le Mushaf ecrit attaches
                    P.append((i, j, "dans", 9, ("mot suivant" if j == 0 and PETIT_ALIF in s else "meme mot") if n[0] in HAMZA else "doublee"))
                    assert n[0] in HAMZA or C in n[1], f"{W[i]} : un allongement long devant quoi ?"
                else:
                    assert apres and apres[0] in HAMZA, f"{W[i]} : un allongement long, sans hamza apres lui"
                    P.append((i, j, "entre", 9, "mot suivant"))
    return P


def marques(W, regle, cas):
    """Les endroits a montrer dans un verset, ou dans des mots : ceux du cas que la page montre."""
    return [p for p in places(W) if p[3] == regle and CAS.get(p[4], p[4]) == cas]


def pinceau():
    """La largeur d'un texte, et jusqu'ou va un mot apres ses `n` premieres lettres, depuis sa droite ; en cadratins. La police n'est pas ouverte : on mesure le debut du mot, en gardant ses lettres attachees (un
    liant invisible)."""
    import os
    from PIL import ImageFont
    f = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/fonts/UthmanicHafs-v-3.0.ttf"), 500, layout_engine=ImageFont.Layout.RAQM)
    large = lambda t: f.getlength(t, direction="rtl", language="ar") / 500

    def jusque(m, n):
        T = unicodedata.normalize("NFD", m)
        k = ([i for i, c in enumerate(T) if not (i and (unicodedata.category(c) == "Mn" or c in "\u06e5\u06e6"))] + [len(T)])[n]
        return 0 if not k else large(m) if k == len(T) else large(unicodedata.normalize("NFC", T[:k]) + "\u200d")
    return large, jusque


BORD = 0.05  # ce que la couleur depasse de chaque cote


def surligne(W, regle, cas, rangees, P):
    """[(la rangee, a gauche, a droite)] pour un verset, en cadratins depuis le milieu de la rangee ; `rangees` : les rangs des mots qui en commencent une. `P` : ce que rend `pinceau`.
    On surligne ce qui se rencontre : le noun et la lettre suivante ; la longue, avec la lettre qui la porte, et la hamza. Un fond, jamais un trait ni un signe : rien ne doit se confondre avec l'ecriture du Mushaf."""
    large, jusque = P
    R, bornes = [], list(zip([0] + rangees, rangees + [len(W)]))
    for i, j, ou, *_ in marques(W, regle, cas):
        r, (a, b) = next((r, x) for r, x in enumerate(bornes) if x[0] <= i < x[1])
        droite = large(" ".join(W[a:b])) / 2 - (large(" ".join(W[a:i]) + " ") if i > a else 0)  # le bord droit du mot
        if ou == "entre":
            assert i + 1 < b, f"{' '.join(W)} : la ligne se coupe la ou la regle s'entend ({W[i]} / {W[i + 1]})"
            gauche = droite - large(W[i] + " ") - jusque(W[i + 1], 1)
        else:
            gauche = droite - jusque(W[i], j + 2)
        g, d = round(gauche - BORD, 2), round(droite - jusque(W[i], j - (regle == 9 and j > 0)) + BORD, 2)
        if R and R[-1][0] == r and R[-1][1] - d < 0.08:
            R[-1][1] = g  # deux endroits qui se touchent n'en font qu'un
        else:
            R.append([r, g, d])
    return R


if __name__ == "__main__":
    M, T = Versets(), Counter()
    for s in LES_17:
        for (a, v), X in sorted(M.V.items()):
            if a == s:
                W = [nu(m) for m in X]
                for i, _, ou, r, cas in places(W):
                    T[r, cas] += 1
                    print(f"{s}:{v}  regle {r}  {cas:12} {' '.join(W[i:i + (2 if ou == 'entre' else 1)])}")
    print(", ".join(f"regle {r}, {c} : {n}" for (r, c), n in sorted(T.items())))
    sys.exit(0)
