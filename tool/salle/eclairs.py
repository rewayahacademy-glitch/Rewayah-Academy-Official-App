"""Cherche les eclairs dans les images d'eclairs.mjs.

Un eclair : une zone de l'ecran change, puis revient a ce qu'elle etait en moins
de 350 ms. Usage : python3 eclairs.py <dossier> ; ecrit eclair-<n>.png (avant,
pendant, apres).
"""
import json, sys
import numpy as np
from PIL import Image

d = sys.argv[1]
j = json.load(open(f'{d}/images.json'))
im, gestes = j['images'], j['gestes']
P = 10
def lire(f):
    a = np.asarray(Image.open(f'{d}/{f}').convert('RGB')).astype(np.int16)
    h, l = a.shape[0] // P * P, a.shape[1] // P * P
    return a[:h, :l].reshape(h // P, P, l // P, P, 3).mean(axis=(1, 3))
v = [lire(x['f']) for x in im]
t = [x['t'] for x in im]
ecarts = sorted((b - a) * 1000 for a, b in zip(t, t[1:]))
print(f"{len(im)} images ; ecart median {ecarts[len(ecarts)//2]:.0f} ms, 9 sur 10 sous {ecarts[int(len(ecarts)*.9)]:.0f} ms")
n, dernier = 0, 0
for i in range(1, len(v) - 1):
    if v[i].shape != v[i - 1].shape or t[i] < dernier: continue
    change = np.abs(v[i] - v[i - 1]).max(axis=2) > 14
    if change.sum() < 6: continue
    for k in range(i + 1, len(v)):
        duree = (t[k] - t[i]) * 1000
        if duree > 350: break
        if v[k].shape != v[i].shape: break
        revenu = change & (np.abs(v[k] - v[i - 1]).max(axis=2) < 5)
        if revenu.sum() >= 6 and revenu.sum() > 0.25 * change.sum():
            y, x = np.where(revenu)
            g = [q for q in gestes if q['t'] <= t[i]]
            n += 1; dernier = t[k]
            print(f"eclair {n} : {duree:.0f} ms, zone x {x.min()*P}-{x.max()*P+P} y {y.min()*P}-{y.max()*P+P}, {revenu.sum()} cases, "
                  f"{t[i]-g[-1]['t']:.1f} s apres « {g[-1]['nom']} » (images {i-1},{i},{k})")
            trois = [Image.open(f"{d}/{im[q]['f']}").convert('RGB') for q in (i - 1, i, k)]
            w, h = trois[0].size
            pl = Image.new('RGB', (w * 3 + 20, h), 'red')
            for q, z in enumerate(trois): pl.paste(z, (q * (w + 10), 0))
            pl.save(f'{d}/eclair-{n}.png'); break
print(f'{n} eclair(s)')

# Le noir : une zone qui avait une image devient noire.
vid = json.load(open(f'{d}/videos.json')) if __import__('os').path.exists(f'{d}/videos.json') else []
noir = False
for i in range(1, len(v)):
    if v[i].shape != v[i - 1].shape: continue
    z = (v[i].max(axis=2) < 6)
    if z.sum() > 60 and not noir:
        noir = True; g = [q for q in gestes if q['t'] <= t[i]]
        print(f"NOIR a {t[i]-gestes[0]['t']:.2f} s, {z.sum()} cases, {t[i]-g[-1]['t']:.1f} s apres « {g[-1]['nom']} »")
        for e in vid:
            if -1.2 < e['t'] - t[i] < 0.3: print(f"     {(e['t']-t[i])*1000:+.0f} ms video {e['v']} : {e['quoi']}")
    elif z.sum() <= 60 and noir:
        noir = False; print(f"   fin du noir a {t[i]-gestes[0]['t']:.2f} s")
