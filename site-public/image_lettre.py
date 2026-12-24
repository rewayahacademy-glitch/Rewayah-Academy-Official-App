"""L'image en tete des lettres aux organisations (mosquees, ecoles, associations) : une par langue, assets/courriel-organisations-<langue>.png.

Elle dit a qui pense la lettre (« vos eleves qui ne peuvent pas venir »), le hadith qui la fonde, et ou iraient ces eleves : la
vraie salle de classe de l'application, sur un ordinateur, sous l'arche de la marque (cadres.py). Aucun personnage dessine
(directeur, 24/12/2026). La carte du courriel l'affiche a 502 points de large au plus, et a 308 sur un telephone : la phrase du
hadith y fait encore 19 puis 12 points. Les contacts, illisibles a cette taille, n'y sont pas : la lettre les porte.

La construction du site n'appelle pas ce fichier : elle publie les images deja faites. A relancer si un texte change :

    python3 site-public/image_lettre.py             (demande Chromium et Pillow)
    python3 site-public/image_lettre.py /un/dossier (pour essayer sans remplacer les images du site)

Rien ne part d'ici : une lettre ne montre cette image que si la direction l'y met (docs/prospection/LISEZ-MOI.md)."""
from __future__ import annotations

import html
import re
import sys
import tempfile
from pathlib import Path

from cadres import BLANC, LAVANDE, VIOLET, Cadre, relire
from partage import ROOT, donnees, navigateur, photographier

LARGEUR, HAUTEUR = 1200, 630
POLICES = ROOT.parent / "assets" / "fonts"
# At-Tirmidhi, n° 2670 : texte et numero verifies sur dorar.net pour la premiere lettre (docs/prospection/v3/LISEZ-MOI.md).
HADITH = "الدَّالُّ عَلَى الخَيْرِ كَفَاعِلِهِ"
TEXTES = {
    "fr": {"titre": "Pour vos élèves qui ne peuvent pas venir", "sens": "« Celui qui indique le bien est comme celui qui le fait. »",
           "source": "Hadith rapporté par at-Tirmidhî, n° 2670"},
    "en": {"titre": "For the students who cannot come", "sens": "“The one who guides to good is like the one who does it.”",
           "source": "Hadith narrated by at-Tirmidhi, no. 2670"},
    "ar": {"titre": "لطلابكم الذين لا يستطيعون الحضور", "sens": "", "source": "رواه الترمذي (2670)"},
}
# Ce que lit une personne qui ne voit pas l'image (200 caracteres au plus : outils.ts, imageLibre).
ALT = {
    "fr": "Pour vos élèves qui ne peuvent pas venir. « Celui qui indique le bien est comme celui qui le fait. » (at-Tirmidhî, n° 2670). La salle de classe de Rewayah Academy, sur un ordinateur.",
    "en": "For the students who cannot come. “The one who guides to good is like the one who does it.” (at-Tirmidhi, no. 2670). The Rewayah Academy classroom, on a computer.",
    "ar": "لطلابكم الذين لا يستطيعون الحضور. «الدال على الخير كفاعله»، رواه الترمذي (2670). قاعة الدرس في أكاديمية الرواية على شاشة حاسوب.",
}


def nom(langue: str) -> str:
    return f"courriel-organisations-{langue}.png"


def cadre(langue: str) -> Cadre:
    """La salle de classe a l'ecran d'un ordinateur, sous l'arche ; du cote ou finit la lecture."""
    d = Cadre(LARGEUR, HAUTEUR, langue=langue, miroir=langue == "ar")
    d.fenetre(LAVANDE, 632, 34, 528, 596)
    d.portable(896, 600, 496, "salle")
    if d.miroir:
        for c in d.captures:
            c["x"] = d.largeur - c["x"] - c["l"]
    return d


def page(langue: str) -> str:
    arabe, t, d = langue == "ar", TEXTES[langue], cadre(langue)
    c = d.captures[0]
    ecran = donnees(ROOT / "assets" / f"app-{c['nom']}-{langue}-1440.webp", "image/webp")
    logo = donnees(ROOT / "assets" / f"logo-horizontal-ink{'-rtl' if arabe else ''}.svg", "image/svg+xml")
    source = re.sub(r"\(\d+\)", r"<span>\g<0></span>", html.escape(t["source"])) if arabe else html.escape(t["source"])
    sens = f'<p class="sens">{html.escape(t["sens"])}</p>' if t["sens"] else ""
    return f"""<!doctype html><html lang="{langue}" dir="{'rtl' if arabe else 'ltr'}"><meta charset="utf-8"><style>
@font-face {{ font-family: Titre; src: url({donnees(POLICES / 'DMSans-Variable.ttf', 'font/ttf')}); font-weight: 100 1000; }}
@font-face {{ font-family: Texte; src: url({donnees(POLICES / 'PlusJakartaSans-Variable.ttf', 'font/ttf')}); font-weight: 200 800; }}
@font-face {{ font-family: Hadith; src: url({donnees(POLICES / 'UthmanTahaNaskh-Regular.otf', 'font/otf')}); }}
@font-face {{ font-family: Naskh; src: url({donnees(POLICES / 'UthmanTahaNaskh-Regular.otf', 'font/otf')});
  unicode-range: U+0600-06FF, U+0750-077F, U+08A0-08FF, U+FB50-FDFF, U+FE70-FEFF, U+200C-200F; }}
* {{ margin: 0; padding: 0; }}
body {{ position: relative; width: {LARGEUR}px; height: {HAUTEUR}px; overflow: hidden; background: {VIOLET}; font-synthesis: none; font-optical-sizing: auto; }}
svg {{ position: absolute; inset: 0; }}
.ecran {{ position: absolute; top: {c["y"]:.1f}px; left: {c["x"]:.1f}px; width: {c["l"]:.1f}px; height: {c["h"]:.1f}px; border-radius: {c["rayon"]:.1f}px; }}
.logo {{ position: absolute; top: 112px; left: {LARGEUR - 896 if arabe else 896}px; height: 74px; transform: translateX(-50%); }}
.texte {{ position: absolute; inset-block: 0; inset-inline-start: 56px; width: 544px; display: flex; flex-direction: column; justify-content: center; }}
p {{ color: {BLANC}; }}
.titre {{ font: 600 38px/1.24 Texte; text-wrap: balance; }}
.hadith {{ font: 400 72px/1.6 Hadith; direction: rtl; text-align: left; margin-top: 12px; }}
.sens {{ font: 700 46px/1.16 Titre; letter-spacing: -.015em; text-wrap: balance; margin-top: 6px; }}
.source {{ font: 500 27px/1.4 Texte; margin-top: 20px; }}
[lang=ar] .titre {{ font: 400 46px/1.5 Naskh, Texte; }}
[lang=ar] .hadith {{ font-size: 104px; line-height: 1.5; text-align: right; margin-top: 14px; }}
[lang=ar] .source {{ font: 400 42px/1.5 Naskh, Texte; margin-top: 18px; }}
[lang=ar] .source span {{ font-size: .74em; }}
</style><body>{d.svg()}<img class="logo" src="{logo}" alt=""><img class="ecran" src="{ecran}" alt=""><div class="texte"><p class="titre">{html.escape(t["titre"])}</p>
<p class="hadith" lang="ar">«{HADITH}»</p>{sens}<p class="source">{source}</p></div></body></html>"""


def fabriquer(dossier: Path, langues: tuple[str, ...] = tuple(TEXTES)) -> None:
    from PIL import Image, PngImagePlugin

    dossier.mkdir(parents=True, exist_ok=True)
    chrome = navigateur()
    with tempfile.TemporaryDirectory() as temporaire:
        for langue in langues:
            image = photographier(chrome, page(langue), Path(temporaire) / langue, LARGEUR, HAUTEUR)
            note = PngImagePlugin.PngInfo()
            note.add_itxt("Comment", ALT[langue])   # le texte de l'image, compare par un test
            image.quantize(256, dither=Image.Dither.NONE).save(dossier / nom(langue), "PNG", optimize=True, pnginfo=note)
            print(f"{nom(langue)} : {(dossier / nom(langue)).stat().st_size / 1024:.0f} Ko")


if __name__ == "__main__":
    fautes = [faute for l in TEXTES for faute in relire(cadre(l))]
    if fautes:
        raise SystemExit("L'image ne respecte pas la regle du site : " + " ; ".join(fautes))
    fabriquer(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets")
