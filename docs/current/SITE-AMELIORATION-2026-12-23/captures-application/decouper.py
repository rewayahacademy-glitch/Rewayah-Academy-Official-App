"""Les images fixes du site, prises dans l'application : python3 decouper.py <dossier des prises> [écrans...]
L'image fixe d'un écran est la première image de son film (monter.py) : rien ne saute quand il démarre.
Écrit site-public/assets/app-<nom>-<langue>-<largeur>.webp et reporte les tailles dans content/images.json (« captures »).
Un texte arabe est souvent plus court : chaque langue a son propre cadre, donc sa propre hauteur."""
import json
import sys
from pathlib import Path

from PIL import Image

SITE = Path(__file__).resolve().parents[4] / "site-public"
ASSETS, IMAGES = SITE / "assets", SITE / "content" / "images.json"
LANGUES = ("fr", "ar", "en")


def partout(*cadre):
    return {langue: cadre for langue in LANGUES}


# nom : (prise, pixels par point, cadre en points par langue ou None pour l'écran entier, largeurs publiées)
ECRANS = {
    "accueil": ("accueil_{l}", 3, None, (390, 780)),
    "rejoindre": ("rejoindre_{l}", 3, partout(10, 66, 380, 584), (370, 780)),
    "profils": ("famille_{l}", 3, {"fr": (4, 134, 236, 252), "en": (4, 134, 236, 252), "ar": (154, 134, 386, 252)}, (360, 696)),
    "travail": ("famille_{l}", 3, {"fr": (20, 471.3, 370, 661.3), "en": (20, 471.3, 370, 661.3), "ar": (20, 474.3, 370, 668.3)}, (380, 780)),   # dans le blanc de la carte
    "profils-maryam": ("chemin_{l}", 3, {"fr": (4, 134, 236, 252), "en": (4, 134, 236, 252), "ar": (154, 134, 386, 252)}, (360, 696)),
    "chemin": ("chemin_{l}", 3, {"fr": (33, 886, 357, 1017), "en": (33, 886, 357, 1017), "ar": (33, 875, 357, 1005)}, (380, 780)),   # dans le blanc de la carte ; celle d'Adam est plus courte, la découpe reste au milieu
    "bibliotheque": ("bibliotheque_{l}", 3, partout(0, 0, 390, 746), (390, 780)),
    "compte-rendu": ("compte_rendu_{l}", 3, {"fr": (4, 232, 386, 578), "en": (4, 232, 386, 578), "ar": (4, 244, 386, 577)}, (380, 760)),
    "compte-rendu-page": ("compte_rendu_{l}", 3, None, (390, 780)),
    "classe": ("annoncee_{l}", 3, {"fr": (6, 257, 384, 553), "en": (6, 257, 384, 553), "ar": (6, 258, 396, 540)}, (380, 740)),   # en arabe, un téléphone un peu plus large : l'heure tient sur une ligne
    "salle": ("classe_ordi_{l}", 2, None, (720, 1440)),
    "salle-parole": ("parole_ordi_{l}", 2, None, (720, 1440)),
    "salle-telephone": ("classe_tel_{l}", 3, partout(6, 231, 384, 609), (380, 740)),
    "recitation": ("recitation_{l}", 3, partout(6, 46, 384, 420), (380, 780)),
    "place": ("places_{l}", 3, {"fr": (6, 265, 384, 653), "en": (6, 265, 384, 605), "ar": (6, 231, 384, 556)}, (380, 740)),
    "places": ("places_{l}", 3, None, (390, 780)),
    "jours": ("jours_{l}", 3, {"fr": (6, 224, 384, 613.5), "en": (6, 224, 384, 612), "ar": (6, 220, 384, 587)}, (380, 780)),
    "demande": ("demande_{l}", 3, {"fr": (18, 216, 372, 552), "en": (18, 216, 372, 552), "ar": (18, 173, 372, 511)}, (360, 760)),
    "attente": ("attente_{l}", 3, {"fr": (6, 74, 384, 505), "en": (6, 74, 384, 505), "ar": (6, 74, 384, 460)}, (380, 780)),
    "pour-qui": ("pour_qui_{l}", 3, {"fr": (6, 282, 384, 620), "en": (6, 282, 384, 636), "ar": (6, 284, 384, 604)}, (380, 740)),
    "question-niveau": ("niveau_{l}", 3, {"fr": (6, 282, 384, 728), "en": (6, 306, 384, 751), "ar": (6, 284, 384, 696)}, (380, 740)),
    "apprendre-enseigner": ("garde_{l}", 3, {"fr": (6, 282, 384, 668), "en": (6, 282, 384, 632), "ar": (6, 280, 384, 595)}, (380, 740)),   # en arabe, les chadda du titre montent à 280
    "accueil-adulte": ("accueil_adulte_{l}", 3, None, (390, 780)),   # un grand téléphone, 440 points : le chemin de Karim se lit en entier
    "salle-adultes": ("salle_adultes_{l}", 3, None, (390, 780)),
    "question-niveau-moi": ("niveau_moi_{l}", 3, {"fr": (6, 282, 384, 725.5), "en": (6, 306, 384, 749), "ar": (6, 280, 384, 693.5)}, (380, 740)),
    "langue-poular": ("langue_poular_{l}", 3, {"fr": (6, 304, 406, 744.5), "en": (6, 306, 384, 785), "ar": (6, 280, 384, 703.5)}, (380, 740)),   # en français, un téléphone de 412 points : aucune rangée coupée
}

QUALITES = {"bibliotheque": 40}   # les couvertures sont très ornées : 45 Ko au lieu de 81, et la même netteté à l'œil


def decouper(prises: Path, noms: list[str]) -> None:
    contenu = json.loads(IMAGES.read_text(encoding="utf-8"))
    captures = contenu["captures"]
    for nom in noms or ECRANS:
        prise, densite, cadre, largeurs = ECRANS[nom]
        for ancien in ASSETS.glob(f"app-{nom}-??-*.webp"):
            ancien.unlink()
        tailles = {}
        for langue in LANGUES:
            image = Image.open(prises / prise.format(l=langue) / "0000.png").convert("RGB")
            if cadre:
                image = image.crop(tuple(round(v * densite) for v in cadre[langue]))
            for largeur in largeurs:
                hauteur = round(image.height * largeur / image.width)
                image.resize((largeur, hauteur), Image.LANCZOS).save(ASSETS / f"app-{nom}-{langue}-{largeur}.webp", "WEBP", quality=QUALITES.get(nom, 84), method=6)
            tailles[langue] = [largeurs[-1], round(image.height * largeurs[-1] / image.width)]
        captures[nom] = {"alt": captures.get(nom, {}).get("alt", ""), "largeurs": list(largeurs), "tailles": tailles}
    contenu["captures"] = {nom: captures[nom] for nom in ECRANS}
    IMAGES.write_text(json.dumps(contenu, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print({nom: captures[nom]["tailles"] for nom in noms or ECRANS})


if __name__ == "__main__":
    decouper(Path(sys.argv[1]), sys.argv[2:])
