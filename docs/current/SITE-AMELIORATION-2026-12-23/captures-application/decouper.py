"""Découpe et réduit les rendus de l'application pour le site : python3 decouper.py <dossier des rendus>
Écrit site-public/assets/app-<nom>-<langue>-<largeur>.webp et reporte les tailles dans content/images.json (« captures »).
Un texte arabe est souvent plus court : chaque langue a son propre cadre, donc sa propre hauteur."""
import json
import sys
from pathlib import Path

from PIL import Image

RENDUS = Path(sys.argv[1])
SITE = Path(__file__).resolve().parents[4] / "site-public"
ASSETS, IMAGES = SITE / "assets", SITE / "content" / "images.json"
LANGUES = ("fr", "ar", "en")


def partout(*cadre):
    return {langue: cadre for langue in LANGUES}


# nom : (fichier du rendu, pixels par point, cadre en points par langue ou None pour l'écran entier, largeurs publiées)
ECRANS = {
    "accueil": ("famille_accueil_{l}", 3, None, (390, 780)),
    "rejoindre": ("famille_rejoindre_{l}", 3, partout(10, 46, 380, 589), (370, 780)),
    "profils": ("famille_accueil_{l}", 3, {"fr": (4, 134, 236, 252), "en": (4, 134, 236, 252), "ar": (154, 134, 386, 252)}, (360, 696)),
    "travail": ("famille_accueil_long_{l}", 3, {"fr": (6, 827, 384, 1040), "en": (6, 827, 384, 1040), "ar": (6, 796, 384, 1009)}, (380, 780)),
    "revision": ("famille_accueil_long_{l}", 3, {"fr": (6, 719, 384, 1040), "en": (6, 719, 384, 1040), "ar": (6, 707, 384, 1009)}, (380, 780)),
    "compte-rendu": ("famille_compte_rendu_tel_{l}", 3, {"fr": (4, 232, 386, 578), "en": (4, 232, 386, 578), "ar": (4, 244, 386, 577)}, (380, 760)),
    "compte-rendu-page": ("famille_compte_rendu_tel_{l}", 3, None, (390, 780)),
    "classe": ("famille_classe_annoncee_{l}", 3, {"fr": (6, 257, 384, 770), "en": (6, 257, 384, 770), "ar": (6, 258, 384, 759)}, (380, 740)),
    "salle": ("classe_ordi_{l}_a", 2, None, (720, 1440)),
    "salle-parole": ("classe_ordi_{l}_b", 2, None, (720, 1440)),
    "salle-telephone": ("classe_tel_{l}_a", 3, partout(6, 231, 384, 609), (380, 740)),
    "recitation": ("classe_tel_{l}_b", 3, partout(6, 46, 384, 420), (380, 780)),
    "place": ("inscription_places_{l}", 3, {"fr": (6, 265, 384, 653), "en": (6, 265, 384, 605), "ar": (6, 231, 384, 556)}, (380, 740)),
    "places": ("inscription_places_{l}", 3, None, (390, 780)),
    "jours": ("inscription_jours_{l}", 3, {"fr": (6, 224, 384, 618), "en": (6, 224, 384, 612), "ar": (6, 220, 384, 587)}, (380, 780)),
    "demande": ("demande_enseignantAffecte_{l}", 3, {"fr": (18, 216, 372, 552), "en": (18, 216, 372, 552), "ar": (18, 173, 372, 511)}, (360, 760)),
    "attente": ("demande_attente_{l}", 3, {"fr": (18, 216, 372, 436), "en": (18, 216, 372, 436), "ar": (18, 214, 372, 387)}, (360, 760)),
    "pour-qui": ("inscription_pour_qui_{l}", 3, {"fr": (6, 282, 384, 620), "en": (6, 282, 384, 636), "ar": (6, 284, 384, 604)}, (380, 740)),
    "niveau": ("inscription_niveau_{l}", 3, {"fr": (6, 282, 384, 728), "en": (6, 306, 384, 715), "ar": (6, 284, 384, 696)}, (380, 740)),
    "apprendre-enseigner": ("inscription_garde_{l}", 3, {"fr": (6, 282, 384, 668), "en": (6, 282, 384, 632), "ar": (6, 284, 384, 599)}, (380, 740)),
}

contenu = json.loads(IMAGES.read_text(encoding="utf-8"))
captures = contenu["captures"]
for ancien in ASSETS.glob("app-*.webp"):
    ancien.unlink()
for nom, (fichier, densite, cadre, largeurs) in ECRANS.items():
    tailles = {}
    for langue in LANGUES:
        image = Image.open(RENDUS / (fichier.format(l=langue) + ".png")).convert("RGB")
        if cadre:
            image = image.crop(tuple(round(v * densite) for v in cadre[langue]))
        for largeur in largeurs:
            hauteur = round(image.height * largeur / image.width)
            image.resize((largeur, hauteur), Image.LANCZOS).save(ASSETS / f"app-{nom}-{langue}-{largeur}.webp", "WEBP", quality=84, method=6)
        tailles[langue] = [largeurs[-1], round(image.height * largeurs[-1] / image.width)]
    captures[nom] = {"alt": captures.get(nom, {}).get("alt", ""), "largeurs": list(largeurs), "tailles": tailles}
contenu["captures"] = {nom: captures[nom] for nom in ECRANS}
IMAGES.write_text(json.dumps(contenu, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print({nom: c["tailles"] for nom, c in contenu["captures"].items()})
