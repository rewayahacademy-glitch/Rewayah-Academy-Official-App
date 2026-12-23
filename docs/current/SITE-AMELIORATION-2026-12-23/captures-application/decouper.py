"""Découpe et réduit les rendus de l'application pour le site : python3 decouper.py <dossier des rendus>
Écrit site-public/assets/app-<nom>-<langue>-<largeur>.webp et affiche les tailles à reporter dans content/images.json (« captures »)."""
import json
import sys
from pathlib import Path

from PIL import Image

RENDUS = Path(sys.argv[1])
ASSETS = Path(__file__).resolve().parents[4] / "site-public" / "assets"
LANGUES = ("fr", "ar", "en")
# nom : (fichier du rendu, pixels par point, cadre en points par langue ou None pour l'écran entier, largeurs publiées)
ECRANS = {
    "accueil": ("famille_accueil_{l}", 3, None, (390, 780)),
    "arrivee": ("inscription_arrivee_{l}", 3, None, (390, 780)),
    "places": ("inscription_places_{l}", 3, None, (390, 780)),
    "compte-rendu-page": ("famille_compte_rendu_tel_{l}", 3, None, (390, 780)),
    "salle": ("salle_ordi_{l}_a", 2, None, (720, 1440)),
    "profils": ("famille_accueil_{l}", 3, {"fr": (4, 134, 236, 252), "en": (4, 134, 236, 252), "ar": (154, 134, 386, 252)}, (360, 696)),
    "compte-rendu": ("famille_compte_rendu_tel_{l}", 3, {"fr": (4, 232, 386, 578), "en": (4, 232, 386, 578), "ar": (4, 242, 386, 588)}, (380, 760)),
    "classe": ("famille_classe_annoncee_{l}", 3, {l: (10, 259, 380, 763) for l in LANGUES}, (370, 740)),
}

releve = {}
for nom, (fichier, densite, cadre, largeurs) in ECRANS.items():
    for langue in LANGUES:
        image = Image.open(RENDUS / (fichier.format(l=langue) + ".png")).convert("RGB")
        if cadre:
            image = image.crop(tuple(round(v * densite) for v in cadre[langue]))
        for largeur in largeurs:
            hauteur = round(image.height * largeur / image.width)
            image.resize((largeur, hauteur), Image.LANCZOS).save(ASSETS / f"app-{nom}-{langue}-{largeur}.webp", "WEBP", quality=84, method=6)
        releve[nom] = {"largeur": largeurs[-1], "hauteur": round(image.height * largeurs[-1] / image.width), "largeurs": list(largeurs)}
print(json.dumps(releve, ensure_ascii=False, indent=2))
