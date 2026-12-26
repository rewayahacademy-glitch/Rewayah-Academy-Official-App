#!/usr/bin/env python3
"""Ou sont les points de chaque lettre, dans la police du Coran, pour dessiner des ronds a leur place (directeur, 22/12/2026 : « des points ronds »).

La police n'est ni ouverte ni modifiee (sa licence l'interdit) : on dessine la lettre, on regarde l'image, on note ou sont les losanges. La page dessine
ensuite la lettre sans ses losanges, et pose des ronds. Jamais sur un mot du Mushaf (ecrit « =mot » dans les livres) : de lui, on ne mesure que la largeur. Un verset entier, ou une phrase entiere
(versets.py), s'ecrit d'un trait : il se mesure d'un trait, sous le nom « =mot mot mot » ; et, s'il va a la ligne (lecture.py), rangee par rangee.

    python3 points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json

Une forme s'ecrit avec un liant invisible (U+200D) la ou elle s'attache : « b- » au debut, « -b- » au milieu, « -b » a la fin.
"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

from versets import Versets

E = 500  # la taille du dessin, en pixels pour un cadratin
Z = "\u200d"
SEULES = "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"  # les 28 lettres
SANS_SUITE = set("ادذرزو")  # elles ne s'attachent jamais a la suivante
NOMBRE = dict(zip("بتثجخذزشضظغفقنية", (1, 2, 3, 1, 1, 1, 1, 3, 1, 1, 1, 1, 2, 1, 2, 2)))
SIGNES = {chr(c) for c in range(0x64B, 0x654)} | {"\u06e1", "\u06e2", "\u0670", "\u06e5", "\u06e6", "\u08f0", "\u08f1", "\u08f2"}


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
        haut = m.sum(axis=0)
        taille = haut[len(haut) // 2] < 0.6 * haut.max()  # deux losanges se touchent par la pointe ; une kasra a la meme largeur, mais pas de taille
        k = 1 if 0.09 < l < 0.13 and 0.09 < h < 0.13 and plein < 0.7 else 2 if 0.185 < l < 0.24 and 0.1 < h < 0.14 and plein < 0.7 and taille else 0
        if k:
            P.append([round(((s[1].start + s[1].stop) / 2 - x0) / E, 3), round(((s[0].start + s[0].stop) / 2 - y0) / E, 3), k])
            M[s] |= m
    return P, M


def main(police, sortie, *livres):
    f = ImageFont.truetype(police, E, layout_engine=ImageFont.Layout.RAQM)
    M, lignes = Versets(), [x.split(" ") for l in livres for u in json.load(open(l, encoding="utf8"))["unites"] for x in u["lignes"]]
    lignes += [u["page"]["signe"].split(" ") for l in livres for u in json.load(open(l, encoding="utf8"))["unites"] if u.get("page", {}).get("signe")]  # le signe d'un chapitre, sur sa page d'annonce
    tous = [m for x in lignes for m in x if m[0] not in "۝~"] + ["=" + p for p in map(M.phrase, lignes) if p]  # « ~mot » : l'ecriture de tous les jours a sa police, avec ses points a elle
    for l in livres:  # les longs versets de l'etape 3 : chaque rangee, dans chaque taille
        U = {u["seance"]: u["lignes"] for u in json.load(open(l, encoding="utf8"))["unites"]}
        for f_ in glob.glob(os.path.join(os.path.dirname(os.path.abspath(l)), "livres", os.path.basename(l).replace(".json", "-*.json"))):
            for cle, c in json.load(open(f_, encoding="utf8")).get("rangees", {}).items():
                s, i = map(int, cle.split(":"))
                if not i or U[s][i - 1][0] == "~":
                    continue  # une phrase ou un texte a nous
                X = [x[1:] for x in U[s][i - 1].split(" ")]
                tous += ["=" + " ".join(X[a:b]) for a, b in zip([0] + c, c + [len(X)])]
    notres = ["ء", "أ", "إ", "ة", Z + "ة"] + [x for c in SEULES for x in formes(c)] + sorted({m for m in tous if m[0] != "=" and len(m.replace(Z, "")) > 1})
    R, B, D, ecarts = {}, {}, {}, []
    for t in dict.fromkeys(notres + sorted({m for m in tous if m[0] == "="})):
        mot, t = t[0] == "=", t.lstrip("=")
        a, x0, y0 = dessiner(f, t)
        ys, xs = np.where(a)
        haut, bas_, g, d = (ys.min() - y0) / E, (ys.max() - y0) / E, (xs.min() - x0) / E, (xs.max() - x0) / E
        if mot:
            B["=" + t] = [round(float(v), 2) for v in (g, haut, d, bas_)]
            continue
        P, M = losanges(a, x0, y0)
        nu = "".join(c for c in t if c != Z and c not in SIGNES)
        n, attendu = sum(k for _, _, k in P), sum(NOMBRE.get(c, 0) for c in nu) - (2 if nu.endswith("ي") and not t.endswith(Z) else 0)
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
        if nu.endswith("ي") and not t.endswith(Z):
            # A la fin d'un mot, le ya n'a pas de points dans cette police, comme dans le Mushaf. Hors du Coran, il en porte deux (pilote, 24/12/2026) : ils se posent sous son creux.
            lab, _ = nd.label(a)
            S = [(s[1].start, i) for i, s in enumerate(nd.find_objects(lab), 1) if (lab[s] == i).sum() > 0.02 * E * E]
            c = lab == min(S)[1]  # la derniere lettre est la plus a gauche ; ses signes sont plus petits
            g_ = min(S)[0]
            creuse = c[:, g_:g_ + int(0.62 * E)]
            bas = np.where(creuse.any(axis=1))[0].max()
            creux = g_ + np.where(creuse[bas - int(0.05 * E):bas + 1].any(axis=0))[0]
            x, y = (creux.min() + creux.max()) / 2 / E - x0 / E, (bas - y0) / E + 0.1
            # La voyelle de la lettre d'avant, ou son point (« بِي »), est parfois juste a droite : les deux points glissent vers la gauche, pour la laisser entiere, et pour qu'on les compte sans se tromper.
            while nu != "ي" and ((a & ~c)[int((y - 0.09) * E) + y0:int((y + 0.09) * E) + y0, int((x - 0.15) * E) + x0:int((x + 0.15) * E) + x0].any() or any(abs(u - x) < 0.3 and abs(v - y) < 0.1 for u, v, _ in P)):
                x -= 0.01
            P = P + [[round(x, 3), round(y, 3), 2]]
            if nu == "ي" and "\u0650" in t:
                # Sa kasra est la ou vont ses points : elle descend d'autant, comme la police le fait elle-meme sous un ba. [ou couper, de combien descendre]
                D[t] = [round((bas - y0) / E + 0.03, 3), 0.13]
                bas_ += 0.13
        if P:
            R[t] = sorted(P, key=lambda p: (-p[0], -p[1]))
        for x, y, k in P:  # les ronds depassent un peu les losanges
            haut, bas_ = min(haut, y - 0.055), max(bas_, y + 0.055)
        B[t] = [round(float(v), 2) for v in (g, haut, d, bas_)]
    json.dump({"quoi": "Les points de chaque forme : [x, y, combien cote a cote], en cadratins, depuis le milieu de la lettre et sa ligne ; la boite de chaque forme et de chaque mot : [gauche, haut, droite, bas] ; et ce qui descend : [sous quelle hauteur, de combien]. Mesure par points.py sur une image ; la police n'est pas touchee.", "points": R, "descend": D, "boites": B},
              open(sortie, "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
    print(len(B), "formes et mots,", len(R), "avec des points ;", "ECARTS :" if ecarts else "aucun écart", ecarts or "")


if __name__ == "__main__":
    main(*sys.argv[1:])
