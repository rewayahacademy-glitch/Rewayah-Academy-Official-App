#!/usr/bin/env python3
"""Le verset rappele en haut de la page qui suit une coupe (passages.json, `deux_pages`) : en dessin, pas en texte.

    python3 rappels.py ecrire ../.. livres       livres/rappels.json : le trace de chaque verset rappele
    python3 rappels.py controler ../.. livres    refait le trace, et s'arrete s'il a change

Pourquoi un dessin : ce verset est deja a sa place, une page plus tot. Ecrit en texte, un lecteur d'ecran le lirait comme un verset de la page. En dessin, l'oeil le voit et la voix ne le dit pas (pilote, 24/12/2026).
Rien n'est retape : les mots viennent du Mushaf de l'application (grands_mots.py, `lire`), et leurs contours de sa police. Unites : 1000 pour un cadratin, l'origine au bout gauche de la ligne d'ecriture.
Demande `pip install fonttools uharfbuzz` : HarfBuzz lie les lettres comme le navigateur ; essais/classe.js compare les deux, point par point.
"""
import json, os, sys

import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

from grands_mots import RAPPELS, lire

CADRATIN = 1000


def trace(police, texte):
    """Le contour d'une ligne arabe, et sa largeur."""
    lettres = hb.Buffer()
    lettres.add_str(texte)
    lettres.guess_segment_properties()
    assert (lettres.direction, lettres.script) == ("rtl", "Arab"), (lettres.direction, lettres.script)
    hb.shape(police, lettres)
    k, x, stylo = CADRATIN / police.face.upem, 0, SVGPathPen(None, ntos=lambda v: str(round(v)))
    for signe, place in zip(lettres.glyph_infos, lettres.glyph_positions):
        assert signe.codepoint, f"un signe manque a la police : {texte}"
        police.draw_glyph_with_pen(signe.codepoint, TransformPen(stylo, (k, 0, 0, -k, (x + place.x_offset) * k, -place.y_offset * k)))
        x += place.x_advance
    return {"large": round(x * k), "trace": stylo.getCommands()}


def rappels(depot):
    versets, _ = lire(depot)
    with open(os.path.join(depot, "assets/fonts/UthmanicHafs-v-3.0.ttf"), "rb") as f:
        police = hb.Font(hb.Face(f.read()))
    return {str(s): {"verset": f"{s}:{a}", "mots": len(versets[s][a - 1]), **trace(police, " ".join(versets[s][a - 1]))} for s, (a, _, _) in RAPPELS.items()}


if __name__ == "__main__":
    quoi, depot, dossier = sys.argv[1:4]
    R, ou = rappels(depot), os.path.join(dossier, "rappels.json")
    if quoi == "ecrire":
        with open(ou, "w", encoding="utf8") as f:
            f.write(json.dumps(R, ensure_ascii=False, indent=1) + "\n")
    with open(ou, encoding="utf8") as f:
        assert json.load(f) == R, "le trace d'un verset rappele n'est plus celui du Mushaf : python3 rappels.py ecrire ../.. livres"
    print("rappels, en dessin :", ", ".join(f"{x['verset']} ({x['mots']} mots)" for x in R.values()))
