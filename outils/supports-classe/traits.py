#!/usr/bin/env python3
"""Par ou passe le calame dans chacune des 28 lettres, pour la tracer du doigt (jeu « L'alphabet, lettre par lettre », directeur, 02/01/2027).

On dessine la lettre, on garde le milieu de son trait, et on le suit dans l'ordre ou elle s'ecrit : les points de passage ci-dessous, donnes a la main. La
police n'est ni ouverte ni modifiee. Un trait : des points en cadratins, depuis le milieu de la lettre et sa ligne.

    python3 traits.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf ../../lib/core/livres_classe/traits_des_lettres.g.dart [planche.png]
"""
import heapq, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from skimage.morphology import skeletonize

import points as P

# Chaque corps, les lettres qui l'ont, et par ou l'on passe : un trait par liste.
CORPS = {
    "ا": ("ا", [[(-.02, -.61), (.02, -.02)]]),
    "ب": ("بتث", [[(.26, -.34), (-.30, -.28)]]),
    "ج": ("جحخ", [[(-.27, -.24), (-.04, -.27), (.17, -.31), (-.04, -.27), (.32, .36)]]),
    "د": ("دذ", [[(-.03, -.35), (-.13, -.08)]]),
    "ر": ("رز", [[(.05, -.19), (-.24, .23)]]),
    "س": ("سش", [[(.38, -.23), (.22, -.12), (.24, -.21), (.22, -.12), (.05, -.07), (-.01, -.17), (.05, -.07), (-.34, -.08)]]),
    "ص": ("صض", [[(.05, -.08), (.31, -.29), (.43, -.22), (.21, -.07), (0, -.08), (-.05, -.18), (0, -.08), (-.40, -.09)]]),
    "ط": ("طظ", [[(-.02, -.17), (.17, -.25), (.265, -.19), (.085, -.075), (-.09, -.04), (-.29, -.07)], [(-.06, -.65), (-.02, -.17), (-.09, -.04)]]),
    "ع": ("عغ", [[(.01, -.45), (-.11, -.21), (.12, -.34), (-.11, -.21), (.30, .37)]]),
    "ف": ("ف", [[(.32, -.28), (.25, -.37), (.185, -.285), (.24, -.25), (.32, -.28), (-.33, -.32)]]),
    "ق": ("ق", [[(.18, -.18), (.123, -.27), (.057, -.20), (.1, -.15), (.18, -.18), (-.18, -.20)]]),
    "ك": ("ك", [[(.16, -.67), (-.24, -.11)], [(.03, -.43), (-.10, -.21)]]),
    "ل": ("ل", [[(.11, -.65), (-.15, -.21)]]),
    "م": ("م", [[(-.07, -.20), (-.09, .42)]]),
    "ن": ("ن", [[(.14, -.33), (-.17, -.21)]]),
    "ه": ("ه", [[(-.02, -.21), (.10, -.10), (-.015, .01), (-.09, -.085), (-.02, -.21)]]),
    "و": ("و", [[(.11, -.10), (.06, -.20), (-.005, -.118), (.045, -.08), (.11, -.10), (-.25, .23)]]),
    "ي": ("ي", [[(.27, -.20), (-.24, -.23)]]),
}
PAS = 0.03


def milieu(police, c):
    """Le milieu du trait de la lettre, sans ses points."""
    a, x0, y0 = P.dessiner(police, c)
    a &= ~P.losanges(a, x0, y0)[1]
    a = nd.binary_opening(a, iterations=2)
    return a, skeletonize(nd.gaussian_filter(a.astype(float), 4) > 0.5), x0, y0


def chemin(s, a, b):
    """Le plus court chemin de `a` a `b`, sur le milieu du trait."""
    D, V, F = {a: 0}, {}, [(0, a)]
    while F:
        d, p = heapq.heappop(F)
        if p == b:
            break
        if d > D[p]:
            continue
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                q = (p[0] + i, p[1] + j)
                if (i or j) and s[q] and d + (i * i + j * j) ** 0.5 < D.get(q, 1e9):
                    D[q], V[q] = d + (i * i + j * j) ** 0.5, p
                    heapq.heappush(F, (D[q], q))
    L = [b]
    while L[-1] != a:
        L.append(V[L[-1]])
    return L[::-1]


def trait(s, x0, y0, passages):
    pix = np.argwhere(s)
    colle = [tuple(pix[np.argmin((pix[:, 1] - x0 - x * P.E) ** 2 + (pix[:, 0] - y0 - y * P.E) ** 2)]) for x, y in passages]
    L, coins = [colle[0]], []
    for a, b in zip(colle, colle[1:]):
        C = chemin(s, a, b)
        # Ou l'on revient sur ses pas, le coin reste.
        if len(C) > 9 and len(L) > 9 and np.dot(np.subtract(C[9], a), np.subtract(L[-1], L[-10])) < 0:
            coins.append(len(L) - 1)
        L += C[1:]
    L, bornes, sortie = np.array(L, float), [0, *coins, len(L) - 1], []
    for i, j in zip(bornes, bornes[1:]):
        M = L[i : j + 1]
        M = np.stack([nd.gaussian_filter1d(M[:, k], 6, mode="nearest") for k in (0, 1)], 1)
        M[0], M[-1] = L[i], L[j]
        d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(M, axis=0).T))]) / P.E
        t = np.linspace(0, d[-1], max(2, round(d[-1] / PAS) + 1))
        R = [(round((np.interp(u, d, M[:, 1]) - x0) / P.E, 3), round((np.interp(u, d, M[:, 0]) - y0) / P.E, 3)) for u in t]
        sortie += R[1:] if sortie else R
    return sortie


def main(chemin_police, dart, planche=None):
    f = ImageFont.truetype(chemin_police, P.E, layout_engine=ImageFont.Layout.RAQM)
    T, images = {}, []
    for c, (lettres, traits) in CORPS.items():
        a, s, x0, y0 = milieu(f, c)
        L = [trait(s, x0, y0, t) for t in traits]
        T |= {l: L for l in lettres}
        images.append((a, x0, y0, L))
    n = lambda v: "0" if v == 0 else f"{v:g}"
    open(dart, "w", encoding="utf8").write(
        "// GENERE par outils/supports-classe/traits.py : ne pas modifier a la main.\n//\n"
        "// Par ou passe le doigt quand on trace une lettre, dans l'ordre ou elle\n// s'ecrit : des points en cadratins, depuis son milieu et sa ligne.\n\n"
        "/// Les traits de chaque lettre, sans ses points.\nconst Map<String, List<List<(double, double)>>> traitsDesLettres =\n<String, List<List<(double, double)>>>{\n"
        + "".join(f"  '{l}': {'_' + str(list(CORPS).index(next(c for c in CORPS if l in CORPS[c][0])))},\n" for l in sorted(T, key=P.SEULES.index))
        + "};\n\n"
        + "\n".join(f"const List<List<(double, double)>> _{i} = <List<(double, double)>>[\n" + "".join("  <(double, double)>[" + ", ".join(f"({n(x)}, {n(y)})" for x, y in t) + "],\n" for t in T[c]) + "];" for i, c in enumerate(CORPS))
        + "\n")
    if planche:
        W = Image.new("RGB", (6 * 330, 3 * 330), "white")
        for i, (a, x0, y0, L) in enumerate(images):
            ys, xs = np.nonzero(a); k = 270 / max(np.ptp(xs), np.ptp(ys)); cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
            im = Image.fromarray((~a * 45 + 210).astype("uint8")).crop((int(cx - 165 / k), int(cy - 165 / k), int(cx + 165 / k), int(cy + 165 / k))).resize((330, 330)).convert("RGB")
            d = ImageDraw.Draw(im)
            for t, c in zip(L, ("red", "blue")):
                Q = [((x * P.E + x0 - cx) * k + 165, (y * P.E + y0 - cy) * k + 165) for x, y in t]
                for j, (x, y) in enumerate(Q):
                    r = 9 if j == 0 else 2 + 4 * j / len(Q); d.ellipse((x - r, y - r, x + r, y + r), fill="green" if j == 0 else c)
                    if j % 6 == 3: d.text((x + 6, y - 6), str(j), fill="black")
            W.paste(im, (i % 6 * 330, i // 6 * 330))
        W.save(planche)


if __name__ == "__main__":
    main(*sys.argv[1:])
