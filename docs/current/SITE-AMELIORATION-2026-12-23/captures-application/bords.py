"""Un texte coupé au bord d'un film ne se voit pas toujours à l'œil : python3 bords.py [écrans...]
Lit chaque image des films de site-public/assets/ et nomme ceux où du texte touche un bord, avec le moment. Une page qui défile en touche
toujours un (accueil, bibliotheque, compte-rendu, compte-rendu-page, classe, travail) ; une question ou une carte, jamais.
Demande ffmpeg et numpy."""
import subprocess
import sys

import numpy as np

from decouper import ASSETS


def encre(bande, axe):
    """Combien de morceaux de texte foncé le long de ce bord, et sur combien de points."""
    noir = (bande < 120).any(axis=axe).astype(int)
    return int((np.diff(np.concatenate([[0], noir, [0]])) == 1).sum()), int(noir.sum())


def bords(film):
    taille = ["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height", "-of", "csv=p=0", str(film)]
    large, haut = map(int, subprocess.run(taille, capture_output=True, text=True, check=True).stdout.strip().split(","))
    brut = subprocess.run(["ffmpeg", "-v", "error", "-i", str(film), "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, check=True).stdout
    images = np.frombuffer(brut, np.uint8).reshape(-1, haut, large)
    vus = {}
    for i, image in enumerate(images):
        for nom, bande, axe, cote in (("haut", image[:3], 0, large), ("bas", image[-3:], 0, large), ("gauche", image[:, :3], 1, haut), ("droite", image[:, -3:], 1, haut)):
            morceaux, points = encre(bande, axe)
            if morceaux >= 3 and points < .6 * cote:   # une bordure ou un cadre touche partout, un texte par morceaux
                vus.setdefault(nom, []).append(i)
    return {nom: f"{len(v)} images, de {v[0] / 30:.1f} à {v[-1] / 30:.1f} s" for nom, v in vus.items()}


if __name__ == "__main__":
    for film in sorted(ASSETS.glob("film-*.mp4")):
        if not sys.argv[1:] or film.stem[5:-3] in sys.argv[1:]:
            print(film.stem, bords(film) or "rien ne touche")
