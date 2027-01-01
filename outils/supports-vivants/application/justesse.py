"""Retrouve dans la lecture entière chaque passage décodé par le navigateur (justesse.js) : l'écart doit rester sous trois centièmes de seconde."""
import json, os, subprocess, sys
import numpy as np
from scipy.signal import fftconvolve
D, *SRC = sys.argv[1:]; L = json.load(open(f"{D}/liste.json")); G = {}; E = []
for x in L:
    s = x["u"]
    if s not in G: G = {s: np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", next(f"{d}/{s}" for d in SRC if os.path.exists(f"{d}/{s}")), "-map", "0:a:0", "-ac", "1", "-ar", "8000", "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32)}
    y = np.frombuffer(open(f"{D}/{x['n'].replace(':', '-')}.raw", "rb").read(), np.int16).astype(np.float32); y = y[2400:2400 + 24000]; a = int(max(0, x["t0"] * 8000 - 4000)); g = G[s][a:a + len(y) + 12000]; f = lambda v: np.diff(v); q = fftconvolve(f(g), f(y)[::-1], mode="valid"); E.append((x["n"], (a + int(np.argmax(q)) - 2400) / 8000 - x["t0"]))
m = max(E, key=lambda e: abs(e[1])); print(len(E), "passages ; écart moyen", round(float(np.mean([e[1] for e in E])) * 1000, 1), "ms ; le plus grand", m[0], round(m[1] * 1000, 1), "ms"); sys.exit(abs(m[1]) > .03)
