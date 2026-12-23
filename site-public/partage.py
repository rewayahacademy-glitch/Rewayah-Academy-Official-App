"""Les images de partage : ce que WhatsApp, Facebook et les messageries montrent quand quelqu'un envoie un lien du site.

Une image par langue (assets/partage-<langue>.jpg, 1200 x 630, moins de 300 Ko : WhatsApp en annonce 600, mais des sites voient
leur image disparaitre des 300), la meme pour toutes les pages de la langue (directeur, 06/11/2026). Elle dit le titre de l'accueil, dans la langue de la page, sur l'aplat violet du
haut de l'accueil, avec une petite classe dessinee par les memes pieces que les images du site (silhouettes.py) : ni photo, ni
image fabriquee par une machine. Tout est centre, parce que certaines messageries n'en gardent que le carre du milieu.

La construction du site n'appelle pas ce fichier : elle publie les images deja faites. A relancer quand le titre de l'accueil
change (le titre est ecrit dans chaque image, un test le compare a celui de la page) :

    python3 site-public/partage.py             (demande Chromium et Pillow)
    python3 site-public/partage.py /un/dossier (pour essayer sans remplacer les images du site)
"""
from __future__ import annotations

import base64
import html
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import silhouettes
from silhouettes import VIOLET, Dessin

ROOT = Path(__file__).resolve().parent
LARGEUR, HAUTEUR = 1200, 630
SOL = 592
# Le titre tient sur deux lignes, coupe a sa virgule ; sa taille suit la ligne la plus longue de chaque langue.
TAILLES = {"fr": 74, "ar": 86, "en": 72, "es": 68, "pt": 74}
NAVIGATEURS = ("chromium", "chromium-browser", "google-chrome", "/opt/pw-browsers/chromium")


def titre(langue: str) -> str:
    """Le titre de l'accueil, tel que la page le montre."""
    fichier = "pages.json" if langue == "fr" else f"pages.{langue}.json"
    contenu = json.loads((ROOT / "content" / fichier).read_text(encoding="utf-8"))
    return contenu.get("pages", contenu)["/fr/"]["h1"]


def nom(langue: str) -> str:
    return f"partage-{langue}.jpg"


def dessin(miroir: bool = False) -> Dessin:
    """Une petite classe : l'enseignant au milieu, un eleve de chaque cote de lui et Bab, chacun devant son Coran."""
    d = Dessin(LARGEUR, HAUTEUR, miroir=miroir)
    d.aplat(VIOLET)
    d.arche(160, SOL, 76, 152, rot=3)
    d.pupitre(256, SOL, .52)
    d.arche(362, SOL, 84, 186, rot=3)
    d.pupitre(458, SOL, .56)
    d.arche(606, SOL, 118, 256, rot=-3, bras=("M-52 -156 Q-98 -166 -114 -210",))
    d.pupitre(742, SOL, .56, rot=6)
    d.bab(838, SOL, 64, "bras-leve", sens=-1)
    d.pupitre(950, SOL, .54, rot=6)
    d.arche(1052, SOL, 82, 172, rot=-3)
    return d


def _donnees(fichier: Path, genre: str) -> str:
    return f"data:{genre};base64," + base64.b64encode(fichier.read_bytes()).decode("ascii")


def page(langue: str) -> str:
    arabe = langue == "ar"
    police = ROOT.parent / "assets" / "fonts" / "UthmanTahaNaskh-Regular.otf" if arabe else ROOT / "assets" / "dm-sans-latin.woff2"
    logo = ROOT / "assets" / ("logo-horizontal-white-rtl.svg" if arabe else "logo-horizontal-white.svg")
    virgule = "، " if arabe else ", "
    lignes = [l + (virgule.strip() if i == 0 else "") for i, l in enumerate(titre(langue).split(virgule, 1))]
    taille = TAILLES[langue]
    return f"""<!doctype html><html lang="{langue}" dir="{'rtl' if arabe else 'ltr'}"><meta charset="utf-8"><style>
@font-face {{ font-family: Titre; src: url({_donnees(police, 'font/otf' if arabe else 'font/woff2')}); font-weight: 400 700; }}
* {{ margin: 0; padding: 0; }}
body {{ position: relative; width: {LARGEUR}px; height: {HAUTEUR}px; overflow: hidden; background: {VIOLET}; }}
svg {{ position: absolute; inset: 0; }}
img {{ position: absolute; top: {30 if arabe else 38}px; left: 50%; height: {58 if arabe else 60}px; transform: translateX(-50%); }}
h1 {{ position: absolute; top: {108 if arabe else 134}px; left: 0; right: 0; text-align: center; color: #FFFFFF; font: {'400' if arabe else '600'} {taille}px/{1.15 if arabe else 1.02} Titre;
  letter-spacing: {'0' if arabe else '-.02em'}; font-synthesis: none; font-optical-sizing: auto; }}
h1 span {{ display: block; white-space: nowrap; }}
</style><body>{dessin(arabe).svg()}<img src="{_donnees(logo, 'image/svg+xml')}" alt=""><h1>{''.join(f'<span>{html.escape(l)}</span>' for l in lignes)}</h1></body></html>"""


def navigateur() -> str:
    for candidat in (os.environ.get("CHROMIUM", ""), *NAVIGATEURS):
        trouve = shutil.which(candidat) if candidat else None
        if trouve:
            return trouve
    raise SystemExit("Aucun Chromium trouve : indiquer son chemin dans la variable CHROMIUM.")


def fabriquer(dossier: Path, langues: tuple[str, ...] = tuple(TAILLES)) -> None:
    from PIL import Image   # seulement ici : la construction du site n'a besoin d'aucune bibliotheque

    dossier.mkdir(parents=True, exist_ok=True)
    chrome = navigateur()
    with tempfile.TemporaryDirectory() as temporaire:
        for langue in langues:
            source, rendu = Path(temporaire) / f"{langue}.html", Path(temporaire) / f"{langue}.png"
            source.write_text(page(langue), encoding="utf-8")
            subprocess.run([chrome, "--headless", "--no-sandbox", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                            f"--window-size={LARGEUR},{HAUTEUR + 200}", f"--screenshot={rendu}", source.as_uri()],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
            image = Image.open(rendu).convert("RGB").crop((0, 0, LARGEUR, HAUTEUR))
            # Couleurs non reduites (subsampling=0) : sinon les bords du blanc sur le violet bavent.
            image.save(dossier / nom(langue), "JPEG", quality=90, subsampling=0, optimize=True, progressive=True,
                       comment=titre(langue).encode("utf-8"))
            print(f"{nom(langue)} : {(dossier / nom(langue)).stat().st_size / 1024:.0f} Ko, « {titre(langue)} »")


if __name__ == "__main__":
    fautes = silhouettes.relire(dessin())
    if fautes:
        raise SystemExit("Le dessin ne respecte pas le style : " + " ; ".join(fautes))
    fabriquer(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets")
