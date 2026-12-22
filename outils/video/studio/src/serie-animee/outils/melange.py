"""Mini-série animée : tout le son d'un épisode, d'un seul mélange (voix, vrais bruits, air de la pièce).
Usage : python melange.py <fiche.json> <dossier des voix coupées> <mesures.json> <sortie.wav>
La fiche est celle que l'image lit (`episode.ts`) : mêmes instants, même durée. Les volumes sont en dB."""
import json, os, sys
import numpy as np, soundfile as sf
from pathlib import Path
from scipy.signal import resample_poly, lfilter
from bruits import SR, S, bande, piece

IPS = 30
R = np.random.default_rng(7)
db = lambda x: 10 ** (x / 20)


def lufs(x):
    """Force ressentie d'un son mono (pondération K simplifiée, fenêtres de 0,4 s, silences écartés)."""
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x); y = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], y)
    n = S(0.4); p = np.array([np.mean(y[i:i + n] ** 2) for i in range(0, max(1, len(y) - n + 1), S(0.1))]) + 1e-12; l = -0.691 + 10 * np.log10(p); g = p[l > -60]
    if not len(g): return -70.0
    s = -0.691 + 10 * np.log10(g.mean()) - 10; g = g[-0.691 + 10 * np.log10(g) > s]; return -0.691 + 10 * np.log10(g.mean())


def _lpc(f, o):
    r = np.correlate(f, f, "full")[len(f) - 1:len(f) + o].copy(); r[0] = r[0] * 1.0005 + 1e-12; a = np.zeros(o + 1); a[0] = 1; e = r[0]
    for k in range(1, o + 1): c = -(r[k] + a[1:k] @ r[1:k][::-1]) / e; b = a.copy(); b[1:k] += c * a[1:k][::-1]; b[k] = c; a = b; e *= 1 - c * c
    return a


def chuchote(x, ordre=24):
    """Une voix devient un chuchotement : la forme de la bouche reste, les cordes vocales deviennent du souffle. Les consonnes ne sont pas touchées : c'est par elles qu'on comprend."""
    y = resample_poly(x, 1, 3); n, h = 400, 80; w = np.hanning(n + 1)[:n]; z = np.zeros(n); y = np.concatenate([z, y, z]); p = np.append(y[0], y[1:] - 0.95 * y[:-1]); Y, W, B = np.zeros(len(y)), np.zeros(len(y)) + 1e-6, R.standard_normal(len(y))
    for i in range(0, len(y) - n, h):
        f = p[i:i + n] * w; s = np.sqrt((f ** 2).sum()); W[i:i + n] += w
        if s < 1e-5: continue
        c = np.correlate(f, f, "full")[n - 1:]; v = np.clip((c[40:230].max() / (c[0] + 1e-9) - 0.32) / 0.22, 0, 1); g = lfilter([1], _lpc(f, ordre), B[i:i + n] * w)
        Y[i:i + n] += v * g * s / (np.sqrt((g ** 2).sum()) + 1e-9) + (1 - v) * f
    y = bande(resample_poly(lfilter([1], [1, -0.55], Y / W)[n:-n], 3, 1), 260, 7600, 2); y = y[: len(x)]
    # L'air au-dessus de 7,5 kHz, que la voix de départ n'avait pas : il suit les sifflantes.
    e = np.sqrt(np.convolve(bande(y, 4200, 7600, 2) ** 2, np.ones(S(0.012)) / S(0.012), "same")); air = bande(R.standard_normal(len(y)), 7600, 13500, 2); return y + 0.5 * e * air / (np.std(air) + 1e-9)


def pose(M, x, t, g, pan=0.0):
    i = S(t); n = min(len(x), M.shape[1] - i)
    if n <= 0 or i < 0: return
    a = (np.clip(pan, -1, 1) * 0.6 + 1) * np.pi / 4; M[0, i:i + n] += g * np.cos(a) * 1.414 * x[:n]; M[1, i:i + n] += g * np.sin(a) * 1.414 * x[:n]


def lire(p):
    x, sr = sf.read(p); x = x.mean(1) if x.ndim > 1 else x
    return x if sr == SR else resample_poly(x, SR, sr)


def main(fiche, voix, mesures, sortie):
    F, me = json.load(open(fiche)), json.load(open(mesures)); bruits = Path(__file__).resolve().parents[3] / "public" / "serie-animee" / "bruits"
    deb, c = {}, 0.0
    for p in F["plans"]: deb[p["id"]] = c; c += round(p["d"] * IPS) / IPS
    N = S(c); V, B, A = np.zeros((2, N)), np.zeros((2, N)), np.zeros((2, N)); fin = lambda pid: deb[pid] + round(next(p["d"] for p in F["plans"] if p["id"] == pid) * IPS) / IPS
    for l in F["lignes"]:
        f = f"{voix}/{l['id']}.wav"
        if not os.path.exists(f): print("ABSENT", l["id"]); continue
        x = lire(f); ef = l.get("effet"); cible = -17.5
        if ef == "chuchote": x = chuchote(x); cible = -19.5
        x = bande(x, 85, None, 2); x = x * db(np.clip(cible - lufs(x), -24, 24)); x = np.tanh(x * 1.15) / 1.15
        if ef == "porte": x = bande(x, 90, 900, 2) * 1.3
        if ef == "telephone": x = bande(x, 340, 3200, 2) * 1.2
        pose(V, piece(x, np.random.default_rng(3), 0.085), deb[l["plan"]] + l["a"], db(l.get("g", 0)), l.get("pan", 0))
        t1 = deb[l["plan"]] + l["a"] + len(x) / SR
        if t1 > c: print(f"ATTENTION {l['id']} finit {t1 - c:.2f} s après la fin")
    for s in F["sons"]:
        if s.get("cadence"):  # des pas, des coups qui se répètent : `n` variantes, `cadence` par seconde, jusqu'à `fin` ; `pan` peut aller de l'un à l'autre
            t, k, h = s["a"], 0, s.get("pan", 0)
            while t < s["fin"]:
                u = (t - s["a"]) / max(1e-6, s["fin"] - s["a"]); pose(B, lire(bruits / f"{s['nom']}-{k % s.get('n', 1) + 1}.wav"), deb[s["plan"]] + t, db(s.get("g", -16) + R.uniform(-1.5, 1)), h[0] + (h[1] - h[0]) * u if isinstance(h, list) else h); k += 1; t += 1 / s["cadence"]
            continue
        x = lire(bruits / f"{s['nom']}.wav")
        if s.get("v", 1) != 1: x = np.interp(np.arange(0, len(x), s["v"]), np.arange(len(x)), x)
        if s.get("d"): n = min(len(x), S(s["d"])); x = x[:n].copy(); k = min(n, S(0.08)); x[-k:] *= np.linspace(1, 0, k)
        pose(B, x, deb[s["plan"]] + s["a"], db(s.get("g", -10)), s.get("pan", 0))
    # L'air de la pièce s'efface un peu sous les voix.
    env = np.sqrt(np.convolve((V ** 2).sum(0), np.ones(S(0.12)) / S(0.12), "same")); k = 1 - 0.45 * np.clip(env / 0.05, 0, 1); k = np.convolve(k, np.ones(S(0.2)) / S(0.2), "same")
    for f in F.get("fonds", []):
        x = lire(bruits / f"{f['nom']}.wav"); a, b = S(deb[f["de"]]), S(fin(f["a"])); r = S(0.35); y = np.zeros(b - a); i = 0
        while i < len(y): n = min(len(x), len(y) - i); z = x[:n].copy(); q = min(r, n); z[:q] *= np.linspace(0, 1, q); z[-q:] *= np.linspace(1, 0, q); y[i:i + n] += z; i += max(1, len(x) - r)
        q = min(S(0.25), len(y) // 2); y[:q] *= np.linspace(0, 1, q); y[-q:] *= np.linspace(1, 0, q); A[0, a:b] += db(f["g"]) * y; A[1, a:b] += db(f["g"]) * np.roll(y, 311)
    M = V + B + A * k; pic = np.abs(M).max(); M = np.tanh(M / max(1.0, pic / 0.98) * 1.02)
    sf.write(sortie, M.T, SR, subtype="PCM_24"); print(f"MELANGE_OK {c:.2f} s, pic {20 * np.log10(np.abs(M).max()):.1f} dB, voix {lufs(V.mean(0)):.1f}, bruits {lufs(B.mean(0)):.1f} LUFS")


if __name__ == "__main__": main(*sys.argv[1:5])
