"""La piste d'une vidéo courte, d'après ce que notre moteur a noté image par image (quel fichier, où il en est, à quel volume).
Usage : python sons_courtes.py <sons.json> <dossier public> <sortie.wav>      (lancé par courte.mjs)"""
import json, subprocess, sys
import numpy as np, soundfile as sf

SR = 48000
d = json.load(open(sys.argv[1], encoding="utf-8")); public, sortie = sys.argv[2:4]; ips, N = d["ips"], d["images"]
M, lus, S = np.zeros((round(N / ips * SR), 2)), {}, {}


def lire(f):
    if f not in lus: lus[f] = np.frombuffer(subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", f, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout, dtype="<f4").reshape(-1, 2).astype(float)
    return lus[f]


# Un même son : le même fichier, parti à la même image (deux fois le même au même instant : deux sons).
for f, sons in sorted(d["entendu"], key=lambda q: q[0]):
    vus = {}
    for s in sons: c = (s["src"], f - s["f"], s["boucle"]); vus[c] = vus.get(c, -1) + 1; S.setdefault((*c, vus[c]), []).append((f, s))
for (src, _, boucle, _), L in S.items():
    x, a, s0 = lire(public + src.removeprefix("/public")), L[0][0], L[0][1]; n = round((L[-1][0] + 1) / ips * SR) - round(a / ips * SR); v = [s["v"] for _, s in L]
    if boucle: tour = max(1, int(len(x) / SR * ips)); v = [v[k % tour] if s0["f"] == 0 else v[k] for k in range(len(v))]  # le volume repart avec le son
    t = (np.arange(n) * s0["vitesse"] + round((s0["f"] * s0["vitesse"] + s0["depart"]) / ips * SR)).astype(int); t = t % len(x) if boucle else t; bon = t < len(x)
    vol = np.interp(np.arange(n) / SR * ips, np.arange(len(v)), v); b = round(a / ips * SR); M[b:b + n][bon] += x[t[bon]] * vol[bon, None]
sf.write(sortie, M, SR, subtype="PCM_24"); print(f"SONS_OK {len(S)} sons, pic {20 * np.log10(np.abs(M).max() + 1e-9):.1f} dB")
