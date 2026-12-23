"""Mini-série animée : cherche les à-coups d'un film fini, les images qui changent d'un coup au milieu d'un plan. À regarder ensuite une par une : une bulle qui apparaît est normale, un bras qui saute ne l'est pas.
Usage : python sauts.py <film.mp4> <fiche.json>      (avec /opt/outils-video/.venv)"""
import json, subprocess, sys
import numpy as np

film, fiche = sys.argv[1:3]; L, H = 216, 384
brut = subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", film, "-vf", f"scale={L}:{H}", "-pix_fmt", "gray", "-f", "rawvideo", "-"], capture_output=True).stdout
d = np.abs(np.diff(np.frombuffer(brut, np.uint8).reshape(-1, H, L).astype(np.int16), axis=0)).mean((1, 2)); c, debuts = 0, []
for p in json.load(open(fiche, encoding="utf-8"))["plans"]: debuts.append((c, p["id"])); c += round(p["d"] * 30)
print(len(d) + 1, "images")
for i, v in enumerate(d):
    f = i + 1
    if any(f == x for x, _ in debuts) or v <= 2.2 or v <= 3.2 * max(np.median(d[max(0, i - 4):i + 5]), 0.35): continue
    a, nom = [x for x in debuts if x[0] <= f][-1]; print(f"image {f:4d}  {f / 30:6.2f} s  {nom:9s} +{(f - a) / 30:5.2f}  écart {v:.1f}")
