# gris.py <dossier> : cherche, dans les images d'un parcours, le voile gris de Flutter en ligne (une page ou un morceau qui n'a pas pu se dessiner :
# RenderErrorBox, 0xF0C0C0C0). Dit la part de l'image en gris neutre clair, d'un seul tenant (une bande de 40 px au moins).
import sys, glob, numpy as np
from PIL import Image
n = 0
for f in sorted(glob.glob(sys.argv[1] + '/*.png')):
    a = np.asarray(Image.open(f).convert('RGB')).astype(int); r, v, b = a[..., 0], a[..., 1], a[..., 2]
    g = (abs(r - v) < 3) & (abs(v - b) < 3) & (r > 180) & (r < 206)
    lignes = (g.mean(axis=1) > 0.5).sum()
    if g.mean() > 0.04 and lignes > 40: print(f'GRIS {100 * g.mean():.0f} % {lignes} lignes', f.split('/')[-1]); n += 1
print('images avec un voile gris :', n)
