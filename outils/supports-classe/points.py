#!/usr/bin/env python3
"""Ou sont les points de chaque lettre, dans la police du Coran, pour dessiner des ronds a leur place (directeur, 22/12/2026 : « des points ronds »).

La police n'est ni ouverte ni modifiee (sa licence l'interdit) : on dessine la lettre, on regarde l'image, on note ou sont les losanges. La page dessine
ensuite la lettre sans ses losanges, et pose des ronds. Jamais sur un texte du Coran.

    python3 points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf lettres.json points.json

Une forme s'ecrit avec un liant invisible (U+200D) la ou elle s'attache : « b- » au debut, « -b- » au milieu, « -b » a la fin.
"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

E = 500  # la taille du dessin, en pixels pour un cadratin
Z = "\u200d"
SEULES = "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"  # les 28 lettres
SANS_SUITE = set("ادذرزو")  # elles ne s'attachent jamais a la suivante
NOMBRE = dict(zip("بتثجخذزشضظغفقني", (1, 2, 3, 1, 1, 1, 1, 3, 1, 1, 1, 1, 2, 1, 2)))


def formes(c):
    return [c, Z + c] if c in SANS_SUITE else [c, c + Z, Z + c + Z, Z + c]


def dessiner(police, t):
    """L'image de `t`, son milieu a mi-largeur (comme dans la page), sa ligne a mi-hauteur."""
    L = max(4, int(police.getlength(t, direction="rtl", language="ar") / E) + 3) * E
    im = Image.new("L", (L, 4 * E), 0)
    ImageDraw.Draw(im).text((L // 2, 2 * E), t, font=police, fill=255, anchor="ms", direction="rtl", language="ar")
    return np.asarray(im) > 127, L // 2, 2 * E


def losanges(a, x0, y0):
    """Les points de l'image : [x, y, combien cote a cote], en cadratins. Un losange seul fait un dixieme de cadratin ; deux se touchent."""
    lab, _ = nd.label(a)
    P, M = [], np.zeros_like(a)
    for i, s in enumerate(nd.find_objects(lab), 1):
        m = lab[s] == i
        h, l = (s[0].stop - s[0].start) / E, (s[1].stop - s[1].start) / E
        plein = m.sum() / (h * l * E * E)
        k = 1 if 0.09 < l < 0.13 and 0.09 < h < 0.13 and plein < 0.7 else 2 if 0.185 < l < 0.24 and 0.1 < h < 0.14 and plein < 0.7 else 0
        if k:
            P.append([round(((s[1].start + s[1].stop) / 2 - x0) / E, 3), round(((s[0].start + s[0].stop) / 2 - y0) / E, 3), k])
            M[s] |= m
    return P, M


def main(police, lettres, sortie):
    f = ImageFont.truetype(police, E, layout_engine=ImageFont.Layout.RAQM)
    mots = sorted({m for u in json.load(open(lettres, encoding="utf8"))["unites"] for l in u["lignes"] for m in l.split(" ")}) if lettres != "-" else []
    T = ["ء"] + [x for c in SEULES for x in formes(c)] + [m for m in mots if len(m.replace(Z, "")) > 1]
    R, B, ecarts = {}, {}, []
    for t in dict.fromkeys(T):
        a, x0, y0 = dessiner(f, t)
        P, M = losanges(a, x0, y0)
        n = sum(k for _, _, k in P)
        nu = t.replace(Z, "")
        attendu = sum(NOMBRE.get(c, 0) for c in nu) - (2 if t.endswith("ي") else 0)
        if n != attendu:
            ecarts.append((t, n, attendu))
        # Ce que la page effacera autour de chaque losange ne doit rien prendre au corps de la lettre.
        yy, xx = np.indices(a.shape)
        corps = a & ~M
        for x, y, k in P:
            trou = np.abs(xx - x0 - x * E) / ((0.062 if k == 1 else 0.115) * E) + np.abs(yy - y0 - y * E) / (0.066 * E) if k == 1 else np.maximum(np.abs(xx - x0 - x * E) / (0.115 * E), np.abs(yy - y0 - y * E) / (0.072 * E))
            pris = int((corps & (trou < 1.25 if k == 1 else trou < 1)).sum())
            if pris:
                ecarts.append((t, "le trou touche le corps", pris))
        if t.endswith("ي") and len(nu) == 1:
            # Le ya seul, et a la fin, n'a pas de points dans cette police, comme dans le mushaf. Les notres se posent sous son creux (a confirmer par le directeur).
            bas = np.where(a.any(axis=1))[0].max()
            creux = np.where(a[bas - int(0.05 * E):bas + 1].any(axis=0))[0]
            P = [[round((creux.min() + creux.max()) / 2 / E - x0 / E, 3), round((bas - y0) / E + 0.1, 3), 2]]
        if P:
            R[t] = sorted(P, key=lambda p: (-p[0], -p[1]))
        ys, xs = np.where(a)
        haut, bas_, g, d = (ys.min() - y0) / E, (ys.max() - y0) / E, (xs.min() - x0) / E, (xs.max() - x0) / E
        for x, y, k in P:  # les ronds depassent un peu les losanges
            haut, bas_ = min(haut, y - 0.055), max(bas_, y + 0.055)
        B[t] = [round(float(v), 2) for v in (g, haut, d, bas_)]
    json.dump({"quoi": "Les points de chaque forme : [x, y, combien cote a cote], en cadratins, depuis le milieu de la lettre et sa ligne ; et la boite de chaque forme : [gauche, haut, droite, bas]. Mesure par points.py sur une image ; la police n'est pas touchee.", "points": R, "boites": B},
              open(sortie, "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
    print(len(T), "formes,", len(R), "avec des points ;", "ECARTS :" if ecarts else "aucun écart", ecarts or "")


if __name__ == "__main__":
    main(*sys.argv[1:4])
