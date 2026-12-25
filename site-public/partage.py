"""Les images de partage : ce que WhatsApp, Facebook et les messageries montrent quand quelqu'un envoie un lien du site.

Une image par langue (assets/partage-<langue>.jpg, 1200 x 630, moins de 300 Ko : WhatsApp en annonce 600, mais des sites voient
leur image disparaitre des 300), la meme pour toutes les pages de la langue (directeur, 06/11/2026). Elle dit le titre de l'accueil, dans la langue de la page, sur l'aplat violet du
haut de l'accueil et, dessous, la vraie salle de classe de l'application sur un ordinateur (cadres.py) : ni personnage dessine, ni
photo, ni image fabriquee par une machine. Tout est centre, parce que certaines messageries n'en gardent que le carre du milieu.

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

from cadres import VIOLET, Cadre, relire

ROOT = Path(__file__).resolve().parent
LARGEUR, HAUTEUR = 1200, 630
SOL = 612
LANGUES_APPLICATION = ("fr", "ar", "en")   # l'ecran anglais sert aussi aux pages espagnoles et portugaises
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


def cadre(langue: str) -> Cadre:
    """Une petite classe : la salle de l'application, l'enseignant et trois eleves, a l'ecran d'un ordinateur."""
    d = Cadre(LARGEUR, HAUTEUR, langue=langue if langue in LANGUES_APPLICATION else "en")
    return d.sur(VIOLET).portable(LARGEUR / 2, SOL, 460 if langue == "ar" else 480, "salle")


def donnees(fichier: Path, genre: str) -> str:
    return f"data:{genre};base64," + base64.b64encode(fichier.read_bytes()).decode("ascii")


def page(langue: str) -> str:
    arabe = langue == "ar"
    police = ROOT.parent / "assets" / "fonts" / "UthmanTahaNaskh-Regular.otf" if arabe else ROOT / "assets" / "dm-sans-latin.woff2"
    logo = ROOT / "assets" / ("logo-horizontal-white-rtl.svg" if arabe else "logo-horizontal-white.svg")
    virgule = "، " if arabe else ", "
    lignes = [l + (virgule.strip() if i == 0 else "") for i, l in enumerate(titre(langue).split(virgule, 1))]
    taille = TAILLES[langue]
    d = cadre(langue)
    c = d.captures[0]
    ecran = donnees(ROOT / "assets" / f"app-{c['nom']}-{d.langue}-1440.webp", "image/webp")
    return f"""<!doctype html><html lang="{langue}" dir="{'rtl' if arabe else 'ltr'}"><meta charset="utf-8"><style>
@font-face {{ font-family: Titre; src: url({donnees(police, 'font/otf' if arabe else 'font/woff2')}); font-weight: 400 700; }}
* {{ margin: 0; padding: 0; }}
body {{ position: relative; width: {LARGEUR}px; height: {HAUTEUR}px; overflow: hidden; background: {VIOLET}; }}
svg {{ position: absolute; inset: 0; }}
img {{ position: absolute; top: {30 if arabe else 38}px; left: 50%; height: {58 if arabe else 60}px; transform: translateX(-50%); }}
.ecran {{ top: {c["y"]:.1f}px; left: {c["x"]:.1f}px; width: {c["l"]:.1f}px; height: {c["h"]:.1f}px; border-radius: {c["rayon"]:.1f}px; transform: none; }}
h1 {{ position: absolute; top: {108 if arabe else 134}px; left: 0; right: 0; text-align: center; color: #FFFFFF; font: {'400' if arabe else '600'} {taille}px/{1.15 if arabe else 1.02} Titre;
  letter-spacing: {'0' if arabe else '-.02em'}; font-synthesis: none; font-optical-sizing: auto; }}
h1 span {{ display: block; white-space: nowrap; }}
</style><body>{d.svg()}<img class="ecran" src="{ecran}" alt=""><img src="{donnees(logo, 'image/svg+xml')}" alt=""><h1>{''.join(f'<span>{html.escape(l)}</span>' for l in lignes)}</h1></body></html>"""


def navigateur() -> str:
    for candidat in (os.environ.get("CHROMIUM", ""), *NAVIGATEURS):
        trouve = shutil.which(candidat) if candidat else None
        if trouve:
            return trouve
    raise SystemExit("Aucun Chromium trouve : indiquer son chemin dans la variable CHROMIUM.")


def photographier(chrome: str, source_html: str, base: Path, largeur: int, hauteur: int):
    """La page dessinee par Chromium, a sa taille exacte (base : le chemin des deux fichiers de travail, sans extension)."""
    from PIL import Image   # seulement ici : la construction du site n'a besoin d'aucune bibliotheque

    source, rendu = base.with_suffix(".html"), base.with_suffix(".png")
    source.write_text(source_html, encoding="utf-8")
    subprocess.run([chrome, "--headless", "--no-sandbox", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                    f"--window-size={largeur},{hauteur + 200}", f"--screenshot={rendu}", source.as_uri()],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    return Image.open(rendu).convert("RGB").crop((0, 0, largeur, hauteur))


def fabriquer(dossier: Path, langues: tuple[str, ...] = tuple(TAILLES)) -> None:
    dossier.mkdir(parents=True, exist_ok=True)
    chrome = navigateur()
    with tempfile.TemporaryDirectory() as temporaire:
        for langue in langues:
            image = photographier(chrome, page(langue), Path(temporaire) / langue, LARGEUR, HAUTEUR)
            # Couleurs non reduites (subsampling=0) : sinon les bords du blanc sur le violet bavent.
            image.save(dossier / nom(langue), "JPEG", quality=90, subsampling=0, optimize=True, progressive=True,
                       comment=titre(langue).encode("utf-8"))
            print(f"{nom(langue)} : {(dossier / nom(langue)).stat().st_size / 1024:.0f} Ko, « {titre(langue)} »")


if __name__ == "__main__":
    fautes = [faute for l in TAILLES for faute in relire(cadre(l))]
    if fautes:
        raise SystemExit("L'image ne respecte pas la regle du site : " + " ; ".join(fautes))
    fabriquer(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets")
