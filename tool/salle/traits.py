"""Cherche les traits fugaces dans les images d'eclairs.mjs ou noir_qualite.mjs.

Un trait : une suite droite de pixels (une ligne ou une colonne, 1 a 8 de large)
qui differe de l'image d'avant ET de l'image revenue moins de 350 ms apres,
quelle que soit sa couleur. Usage : python3 traits.py <dossier>
"""
import json, sys
import numpy as np
from PIL import Image
d = sys.argv[1]
j = json.load(open(f'{d}/images.json')); im, gestes = j['images'], j.get('gestes', [])
LONG, EPAIS = 60, 8
lire = lambda k: np.asarray(Image.open(f"{d}/{im[k]['f']}").convert('RGB')).astype(np.int16)
def course(m):
    """Plus longue suite de vrais par ligne."""
    c = np.zeros(m.shape[0], int); best = c.copy()
    for x in range(m.shape[1]): c = np.where(m[:, x], c + 1, 0); best = np.maximum(best, c)
    return best
cache, n, fin = {}, 0, 0
def g(k):
    if k not in cache:
        cache[k] = lire(k)
        for o in [q for q in cache if q < k - 12]: del cache[o]
    return cache[k]
for i in range(1, len(im) - 1):
    a, b = g(i - 1), g(i)
    if a.shape != b.shape or im[i]['t'] < fin: continue
    diff = np.abs(b - a).max(axis=2) > 40
    if diff.sum() < LONG: continue
    for k in range(i + 1, min(i + 9, len(im))):
        dt = (im[k]['t'] - im[i]['t']) * 1000
        c = g(k)
        if dt > 350 or c.shape != b.shape: break
        m = diff & (np.abs(c - b).max(axis=2) > 40) & (np.abs(c - a).max(axis=2) < 14)
        if m.sum() < LONG: continue
        vu = None
        for sens, mm in (('horizontal', m), ('vertical', m.T)):
            l = np.where(course(mm) >= LONG)[0]
            if not len(l): continue
            for bloc in np.split(l, np.where(np.diff(l) > 1)[0] + 1):
                if len(bloc) <= EPAIS:
                    p = np.where(mm[bloc[0]])[0]; px = (b if sens == 'horizontal' else b.transpose(1, 0, 2))[bloc[0], p].mean(axis=0).astype(int)
                    vu = (sens, int(bloc[0]), len(bloc), int(p.min()), int(p.max()), tuple(int(q) for q in px)); break
            if vu: break
        if vu:
            n += 1; fin = im[k]['t']; q = [z for z in gestes if z['t'] <= im[i]['t']]
            print(f"trait {n}: {vu[0]} pos {vu[1]} epais {vu[2]} de {vu[3]} a {vu[4]} rgb {vu[5]} {dt:.0f} ms, images {i-1},{i},{k}, apres {q[-1]['nom'] if q else '-'}")
            break
print(n, 'trait(s) sur', len(im), 'images')
