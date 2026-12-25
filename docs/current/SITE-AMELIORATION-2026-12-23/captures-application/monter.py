"""Des prises aux films : python3 monter.py <dossier des prises> <langue> [films...]
Même découpe que les images fixes (decouper.py), un doigt là où l'on touche, un fondu pour la boucle. Écrit
site-public/assets/film-<nom>-<langue>.mp4 et .webm, et dit l'écart entre la première image et l'image fixe : rien ne doit sauter.
Demande ffmpeg (libx264, libvpx-vp9), Pillow et numpy."""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from decouper import ASSETS, ECRANS

TENUE, FINESSE = 24, (28, 50)                  # l'image fixe se lit d'abord ; la finesse du MP4 et du WebM (plus petit : plus fin, plus lourd)
ENTREES = {"salle": 9, "salle-telephone": 9}   # un film qui commence par autre chose que son image fixe : un fondu les relie
TENUES = {"salle": 18, "salle-telephone": 18}
FINESSES = {"bibliotheque": (36, 60), "compte-rendu-page": (31, 50)}   # des couvertures très ornées, une page qui défile
COUPES = {"place": 55}   # un film plus court que sa prise : jusqu'à cette image


def doux(t):
    return t * t * (3 - 2 * t)


def doigt(im, x, y, k, alpha, ech):
    """Le bout d'un doigt : un rond clair cerné de violet profond, lisible sur le blanc comme sur le violet."""
    n, r = 4, 23 * k * ech
    c = Image.new("RGBA", (int(r * 2 + 12) * n,) * 2, (0, 0, 0, 0))
    d, m, R = ImageDraw.Draw(c), c.width / 2, r * n
    d.ellipse((m - R, m - R, m + R, m + R), fill=(78, 41, 131, int(92 * alpha)), outline=(255, 255, 255, int(235 * alpha)), width=int(2.4 * k * n))
    c = c.resize((c.width // n,) * 2, Image.LANCZOS)
    if x + c.width / 2 < 0 or y + c.height / 2 < 0 or x - c.width / 2 > im.width or y - c.height / 2 > im.height:
        return im   # il touche hors de la découpe
    calque = Image.new("RGBA", im.size, (0, 0, 0, 0))
    calque.paste(c, (int(x - c.width / 2), int(y - c.height / 2)))
    im = im.convert("RGBA")
    im.alpha_composite(calque)
    return im.convert("RGB")


def monter(prises, nom, l):
    prise, dens, cadre, largeurs = ECRANS[nom]
    entree = ENTREES.get(nom, 0)
    d, larg = prises / prise.format(l=l), largeurs[-1]
    fichiers = sorted(d.glob("*.png"))[:COUPES.get(nom)]
    with Image.open(fichiers[0]) as une:
        x0, y0, x1, y1 = cadre[l] if cadre else (0, 0, une.width / dens, une.height / dens)
    k = larg / (x1 - x0)
    haut = round((y1 - y0) * k)
    haut += haut % 2   # un film a des côtés pairs
    lignes = [v.split() for v in (d / "repere.txt").read_text().splitlines() if v]
    suivis = [(int(v[2]), float(v[3]), v[0]) for v in lignes if v[0] in ("suivre", "sauter", "fondre") and v[1] == nom]
    fondus = {int(v[1]) for v in lignes if v[0] == "fondu"}
    doigts = {int(v[1]): (float(v[2]), float(v[3])) for v in lignes if v[0] == "doigt" and int(v[1]) < len(fichiers)}

    def decalage(i):   # « suivre » : la découpe de ce film suit une carte qui change de place ; « sauter » : elle change avec l'écran, d'un coup
        avant = 0.0
        for n, dy, genre in suivis:
            avant += (dy - avant) * (doux(min(1, max(0, (i - n - 1) / 7))) if genre == "suivre" else i >= n)
        return avant

    def lire(i):
        # « fondre » : une carte en remplace une autre, pas à la même place ; elles se fondent sans glisser, chacune bien cadrée
        for n, _, genre in suivis:
            if genre == "fondre" and n <= i < n + 7:
                return Image.blend(lire(n - 1), lire(n + 7), doux((i - n + 1) / 8))
        dy = decalage(i)
        im = Image.open(fichiers[i]).convert("RGB").crop(tuple(round(v * dens) for v in (x0, y0 + dy, x1, y1 + dy)))
        return im.resize((larg, haut), Image.LANCZOS)

    fixe = lire(0)
    images = [fixe] * TENUES.get(nom, TENUE)
    place = {}   # la prise n° i est l'image place[i] du film
    for i in range(1, len(fichiers)):
        vue = lire(i)
        for f in range(entree if i == 1 else 8 if i in fondus else 0):
            images.append(Image.blend(avant if i > 1 else fixe, vue, doux((f + 1) / ((entree if i == 1 else 8) + 1))))
        place[i] = len(images)
        images.append(vue)
        avant = vue
    images += [images[-1]] * 4

    def poser(p, i, dx=0, dy=0, alpha=1, ech=.9):
        x, y = doigts[i]
        if 0 <= p < len(images):
            images[p] = doigt(images[p], (x - x0) * k + dx * k, (y - y0 - decalage(i)) * k + dy * k, k, alpha, ech)

    for i in sorted(doigts):
        poser(place[i], i)
        if i - 1 not in doigts:   # il arrive
            for j in range(1, 10):
                a = doux((10 - j) / 10)
                poser(place[i] - j, i, (1 - a) * 16, (1 - a) * 26, a, 1.1)
        if i + 1 not in doigts:   # il repart
            for j in range(1, 5):
                a = 1 - j / 5
                poser(place[i] + j, i, 0, 0, a, .9 + .35 * (1 - a))
    fin = images[-1]
    images += [Image.blend(fin, fixe, doux((i + 1) / 11)) for i in range(10)]
    en_ligne = Image.open(ASSETS / f"app-{nom}-{l}-{larg}.webp").convert("RGB")
    e = np.abs(np.asarray(en_ligne.resize(fixe.size), int) - np.asarray(fixe, int))
    base = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{larg}x{haut}", "-r", "30", "-i", "-", "-an",
            "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-color_primaries", "bt709", "-color_trc", "iec61966-2-1", "-colorspace", "bt709", "-g", "300"]
    brut = b"".join(i.tobytes() for i in images)
    mp4, webm = (str(f) for f in FINESSES.get(nom, FINESSE))
    # Niveau 4.0 : un ancien iPhone le lit avec son propre décodeur, sans vider sa batterie.
    h264 = ["-c:v", "libx264", "-preset", "veryslow", "-tune", "animation", "-crf", mp4, "-profile:v", "high", "-level", "4.0", "-movflags", "+faststart"]
    # Le WebM en deux passes : la même netteté qu'en une seule, pour moitié moins à télécharger.
    vp9 = ["-c:v", "libvpx-vp9", "-crf", webm, "-b:v", "0", "-deadline", "good", "-cpu-used", "1", "-row-mt", "1", "-tune-content", "screen", "-auto-alt-ref", "6", "-lag-in-frames", "25"]
    sorties = {ext: ASSETS / f"film-{nom}-{l}.{ext}" for ext in ("mp4", "webm")}
    with tempfile.TemporaryDirectory() as notes:
        passe = ["-passlogfile", f"{notes}/vp9", "-pass"]
        for reglages in (h264 + [str(sorties["mp4"])], vp9 + passe + ["1", "-f", "null", "-"], vp9 + passe + ["2", str(sorties["webm"])]):
            subprocess.run(base + reglages, input=brut, check=True)
    poids = {ext: round(sortie.stat().st_size / 1024) for ext, sortie in sorties.items()}
    print(f"{nom} {l} : {len(images) / 30:.1f} s, {larg} x {haut}, {poids} Ko ; écart avec l'image en ligne : {e.mean():.2f} en moyenne, "
          f"plus de 24/255 sur {(e.max(2) > 24).mean() * 100:.2f} %", flush=True)


if __name__ == "__main__":
    for nom in sys.argv[3:] or ECRANS:
        monter(Path(sys.argv[1]), nom, sys.argv[2])
