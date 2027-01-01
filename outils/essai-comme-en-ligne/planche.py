# planche-parcours.py <dossier> <motif> <sortie.png> [hauteur] : les images d'un parcours, cote a cote, avec leur nom.
import sys, glob, os
from PIL import Image, ImageDraw, ImageFont
F = sorted(glob.glob(f'{sys.argv[1]}/{sys.argv[2]}.png')); H = int(sys.argv[4]) if len(sys.argv) > 4 else 420
ims = []
for f in F:
    i = Image.open(f).convert('RGB'); i = i.resize((round(i.width * H / i.height), H), Image.LANCZOS); ims.append((os.path.basename(f)[:-4], i))
L, l, w = [], [], 0
for n, i in ims:
    if w + i.width > 1900 and l: L.append(l); l, w = [], 0
    l.append((n, i)); w += i.width + 10
if l: L.append(l)
W = max(sum(i.width + 10 for _, i in l) for l in L); p = Image.new('RGB', (W, len(L) * (H + 26)), 'white'); d = ImageDraw.Draw(p); y = 0
for l in L:
    x = 0
    for n, i in l: d.text((x + 2, y + 4), n, fill='black'); p.paste(i, (x, y + 20)); x += i.width + 10
    y += H + 26
p.save(sys.argv[3]); print(p.size, len(F))
