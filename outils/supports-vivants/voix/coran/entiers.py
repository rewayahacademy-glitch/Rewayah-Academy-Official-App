"""Les repères de la récitation dans les fichiers ENTIERS de mp3quran.net : l'application lit un passage chez eux, sans copier ni couper (moteur/passage.ts).

Usage : python voix/coran/entiers.py <page>/lecteur <dossier des lectures entières> [sourates]
Lit    : <page>/lecteur/coran.json et ses morceaux (voix/lecteur.py), où chaque mot est déjà calé ; <lectures>/SSS.mp3, pris une fois chez mp3quran.net
Écrit  : lecons/coran-entier.json, des nombres seulement
1. Chaque morceau est cherché dans le fichier entier, en trois endroits : même voix, même instant.  2. Chaque phrase, celle du cheikh et celle des enfants, est
relue une à une ; plus de douze millièmes d'écart, elle est recalée ; une ressemblance trop faible arrête tout.  3. Le débit est vérifié image par image :
constant, l'octet dit l'instant (passage.ts). Les lectures ne vont jamais dans ce dépôt, qui est public."""
import json, os, subprocess, sys
import numpy as np
from scipy.signal import fftconvolve
ICI = os.path.dirname(os.path.abspath(__file__)); LECT, SRC = sys.argv[1:3]; SR = 8000; F = json.load(open(f"{LECT}/coran.json")); S = sys.argv[3:] or sorted(F, key=int); sommet = lambda s: f"{SRC}/{int(s):03d}.mp3"; r3 = lambda t: round(float(t), 3)

def lis(f):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-map", "0:a:0", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()
    y = np.zeros_like(x); y[1:] = x[1:] - .95 * x[:-1]; return y  # les attaques des consonnes comptent plus que le grave de la pièce
def cherche(grand, petit, autour=None, marge=1.0):
    """Où se trouve `petit` dans `grand` : l'instant, et la ressemblance (1 : le même son)."""
    a = 0
    if autour is not None: a = max(0, int((autour - marge) * SR)); grand = grand[a:int((autour + marge) * SR) + len(petit)]
    c = fftconvolve(grand, petit[::-1], mode="valid"); s = np.concatenate([[0], np.cumsum(grand.astype(np.float64) ** 2)]); e = np.sqrt(np.maximum(1e-9, s[len(petit):] - s[:-len(petit)])); q = c / (e * np.sqrt((petit ** 2).sum()) + 1e-9); k = int(np.argmax(q)); return (a + k) / SR, float(q[k])
def images(f):
    """L'octet de la première image, le débit, les échantillons ; et la preuve que rien ne change d'une image à l'autre."""
    b = open(f, "rb").read(); i = 10 + ((b[6] & 127) << 21 | (b[7] & 127) << 14 | (b[8] & 127) << 7 | (b[9] & 127)) if b[:3] == b"ID3" else 0
    while not (b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0): i += 1
    h, n, vus = i, 0, set()
    while i + 4 < len(b) and b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0:
        v = (b[i + 1] >> 3) & 3; d = ([0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320] if v == 3 else [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160])[b[i + 2] >> 4] * 1000; e = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}[v][(b[i + 2] >> 2) & 3]; m = 1152 if v == 3 else 576
        vus.add((d, e, m)); i += m // 8 * d // e + ((b[i + 2] >> 1) & 1); n += 1
    if len(vus) != 1 or len(b) - i > 200 or any(x in b[h:h + 200] for x in (b"Xing", b"Info", b"VBRI")): sys.exit(f"ARRÊT : {f} n'a pas un débit constant, {vus}, reste {len(b) - i}")
    d, e, m = vus.pop(); return {"o": len(b), "h": h, "d": d, "e": e, "n": m}

sortie, relues, recalees = {}, 0, []
for s in S:
    G = lis(sommet(s)); M = [lis(f"{LECT}/{os.path.basename(f)}") for f, _ in F[s]["f"]]; dec = []
    for k, x in enumerate(M):
        d = len(x) / SR; R = []
        for p in (0.8, max(0.8, d / 2 - 3), max(0.8, d - 6.8)): seg = x[int(p * SR):int((p + min(6, d - p - .2)) * SR)]; t, q = cherche(G, seg); R.append((t - p, q))
        if min(q for _, q in R) < .6: sys.exit(f"ARRÊT : sourate {s}, morceau {k + 1} : ce n'est pas la même voix {R}")
        dec.append(float(np.median([t for t, _ in R])))
    V = {}
    for v, X in F[s]["v"].items():
        V[v] = []
        for y in X["p"]:
            z = {"i": y["i"]}
            for a, b, champs in ((y["m"][0][0], y["m"][-1][1], ("m",)), (y["e"][0], y["e"][1], ("e", "k", "z"))):
                o = dec[X["f"]]; a, b = max(.45, a - .05), b + .05
                if b - a > .3:
                    t, q = cherche(G, M[X["f"]][int(a * SR):int(b * SR)], a + o); relues += 1
                    if q < .6: sys.exit(f"ARRÊT : sourate {s}, verset {v} : phrase introuvable ({q:.2f})")
                    if abs(t - a - o) > .012: recalees.append((s, v, r3(t - a - o))); o = t - a
                for c in champs:
                    if c in y: z[c] = r3(y[c] + o) if c == "z" else [r3(y[c][0] + o), r3(y[c][1] + o)] if c == "e" else [[r3(p + o), r3(w + o)] for p, w in y[c]]
            if y.get("j"): z["j"] = 1
            V[v].append(z)
    sortie[s] = {"f": images(sommet(s)), "v": V}; print("sourate", s, ": décalages", [r3(d) for d in dec], flush=True)
if len(S) == len(F): json.dump(sortie, open(f"{ICI}/../../lecons/coran-entier.json", "w"), separators=(",", ":"))
print(relues, "phrases relues ;", len(recalees), "recalées :", recalees)
