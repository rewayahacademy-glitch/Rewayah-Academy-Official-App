"""Mini-série animée : les bruits vrais de la maison, fabriqués par calcul (aucun enregistrement, ni musique, ni chant, ni cloche).
Usage : python bruits.py [nom …]     → studio/public/serie-animee/bruits/<nom>.wav (48 kHz, mono ; jamais versionné)
Chaque bruit sort à un niveau connu (pic à −3 dB) ; c'est le mélange (`melange.py`) qui décide de sa place."""
import os, sys, zlib
for _v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"): os.environ.setdefault(_v, "1")
from pathlib import Path
import numpy as np, soundfile as sf
from scipy import signal

SR = 48000
SORTIE = Path(__file__).resolve().parents[3] / "public" / "serie-animee" / "bruits"
S = lambda s: int(s * SR)
T = lambda s: np.arange(S(s)) / SR
rng_de = lambda nom: np.random.default_rng(zlib.crc32(nom.encode()))


def bande(x, a=None, b=None, o=2):
    t = "bandpass" if a and b else "highpass" if a else "lowpass"
    return signal.sosfilt(signal.butter(o, [a, b] if a and b else (a or b), t, fs=SR, output="sos"), x)


def souffle(n, r, centre, largeur):
    """Du bruit dont la bande bouge : centre (Hz) et largeur (octaves), nombres ou tableaux."""
    c = np.broadcast_to(np.asarray(centre, float), (n,)); l = np.broadcast_to(np.asarray(largeur, float), (n,))
    f, t, z = signal.stft(r.standard_normal(n + 2048), SR, nperseg=1024, noverlap=768)
    i = np.clip((t * SR).astype(int), 0, n - 1); o = np.log2(np.maximum(f, 20))[:, None] - np.log2(c[i])[None]
    return signal.istft(z * np.exp(-0.5 * (o / (l[i][None] / 2.355)) ** 2), SR, nperseg=1024, noverlap=768)[1][:n]


def modes(d, F, D, A, r=None, jeu=0.0):
    """Un objet qu'on frappe : des résonances très amorties (F en Hz, D en secondes, A en force)."""
    t = T(d); y = np.zeros(len(t))
    for f, dd, a in zip(F, D, A):
        if r is not None: f *= 1 + jeu * r.standard_normal(); a *= 1 + 0.3 * jeu * r.standard_normal()
        y += a * np.sin(2 * np.pi * f * t + (r.uniform(0, 6.28) if r is not None else 0)) * np.exp(-t / dd)
    return y


def attaque(d, r, a, b, chute):
    t = T(d); return bande(r.standard_normal(len(t)), a, b) * np.exp(-t / chute)


def pose(y, x, t, g=1.0):
    i = S(t); n = min(len(x), len(y) - i)
    if n > 0 and i >= 0: y[i:i + n] += g * x[:n]


def bords(x, a=0.004, b=0.03):
    x = x.copy(); n1, n2 = max(1, S(a)), max(1, S(b)); x[:n1] *= np.linspace(0, 1, n1); x[-n2:] *= np.linspace(1, 0, n2); return x


def piece(x, r, ampleur=0.16, taille=1.0):
    """Les premières réflexions d'une cuisine carrelée : courtes, sourdes ; jamais une église."""
    y = np.concatenate([x, np.zeros(S(0.22))]); h = np.zeros(S(0.2)); h[0] = 1
    for d, g in ((0.0071, 0.55), (0.0113, 0.42), (0.0171, 0.36), (0.0239, 0.27), (0.0331, 0.2), (0.0467, 0.14), (0.064, 0.09), (0.09, 0.05)):
        h[S(d * taille)] += g * ampleur / 0.55
    q = r.standard_normal(len(h)) * np.exp(-np.arange(len(h)) / SR / (0.045 * taille)) * ampleur * 0.035
    return signal.fftconvolve(y, bande(h + q, None, 6500, 1))[: len(y)]


# ---------- Des choses ----------
def tole(r, d=0.5, grave=1.0, dur=1.0):
    """Une boîte en fer : beaucoup de résonances voisines, mates, sans note reconnaissable."""
    F = np.array([311, 437, 566, 733, 902, 1187, 1423, 1816, 2210, 2760, 3390, 4180, 5230]) * grave
    return modes(d, F, 0.055 * dur * (900 / F) ** 0.35, 1 / (1 + (F / 1500) ** 1.1), r, 0.05) + 0.9 * attaque(d, r, 900, 7000, 0.006)


def bois(r, d=0.25, grave=1.0, dur=1.0):
    F = np.array([176, 312, 487, 690, 1040, 1570]) * grave
    return modes(d, F, [0.045 * dur, 0.034 * dur, 0.024 * dur, 0.016, 0.01, 0.007], [1, 0.8, 0.55, 0.4, 0.22, 0.14], r, 0.05) + 0.45 * attaque(d, r, 400, 5000, 0.004)


def mou(r, d=0.25, f=95, chute=0.045):
    t = T(d); return np.sin(2 * np.pi * (f + 60 * np.exp(-t / 0.018)) * t) * np.exp(-t / chute) + 0.35 * attaque(d, r, 180, 1400, 0.018)


def pantoufle_ralenti(r):
    d = 2.6; t = T(d); u = t / d
    y = souffle(len(t), r, 130 + 210 * np.sin(np.pi * u) ** 2, 1.5) * (0.55 + 0.45 * np.sin(2 * np.pi * (2.1 * t + 0.5 * t ** 2)))
    y = y + 0.5 * np.sin(2 * np.pi * (52 - 9 * u) * t) * (0.5 + 0.5 * np.sin(2 * np.pi * (2.1 * t + 0.5 * t ** 2)))
    return bords(y * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.7, 0.2, 0.25)


def pantoufle_vol(r):
    d = 0.42; t = T(d); u = t / d
    return bords(souffle(len(t), r, 420 + 1500 * np.sin(np.pi * u ** 0.8) ** 2, 1.1) * np.sin(np.pi * u) ** 1.4 * (0.72 + 0.28 * np.sin(2 * np.pi * 17 * t)), 0.02, 0.06)


def pantoufle_choc(r): return piece(1.0 * mou(r, 0.3, 120, 0.05) + 0.9 * attaque(0.3, r, 500, 4200, 0.016) + 0.35 * bois(r, 0.3, 0.8), r)


def boite_vacille(r):
    y = np.zeros(S(1.75)); t, dt, g = 0.0, 0.27, 1.0
    while t < 1.55:
        pose(y, tole(r, 0.16, 1.15 + 0.1 * r.standard_normal() * 0.4, 0.42) * 0.55 + bois(r, 0.16, 0.9, 0.7) * 0.8, t, g * (0.75 + 0.25 * r.random()))
        t += dt; dt = max(0.075, dt * 0.9); g = min(1.25, g * 1.045)
    return piece(y, r, 0.12)


def boite_tombe(r):
    y = np.zeros(S(1.9))
    for t, g, k in ((0.0, 1.0, 0.86), (0.19, 0.62, 1.03), (0.31, 0.4, 1.16), (0.39, 0.3, 1.24), (0.45, 0.22, 1.3), (0.5, 0.18, 1.34), (0.54, 0.14, 1.36)): pose(y, tole(r, 0.5, k, 1.35), t, g)
    pose(y, mou(r, 0.3, 80, 0.06), 0, 0.9)
    for _ in range(46): pose(y, bois(r, 0.07, r.uniform(1.8, 4.2), 0.35) * r.uniform(0.05, 0.22), 0.015 + r.exponential(0.24), 1)
    return piece(y, r, 0.2)


def bobines_roulent(r):
    d = 1.7; t = T(d); y = np.zeros(len(t)); v = np.exp(-t / 0.75)
    y += souffle(len(t), r, 260 + 340 * v, 1.2) * v * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(9 * v + 1.2) / SR)) * 0.9
    for _ in range(26): pose(y, bois(r, 0.06, r.uniform(1.6, 3), 0.4) * r.uniform(0.08, 0.3), r.exponential(0.45), 1)
    return piece(bords(y, 0.01, 0.25), r, 0.14)


def bouton_roule(r):
    """Un bouton qui tourne sur la tranche et se couche : les chocs se rapprochent, puis plus rien."""
    y = np.zeros(S(1.5)); t, dt = 0.0, 0.135
    while dt > 0.011 and t < 1.35: pose(y, modes(0.05, [2150, 3320, 4710], [0.007, 0.005, 0.003], [1, 0.7, 0.4], r, 0.04) + 0.5 * attaque(0.05, r, 1500, 7000, 0.002), t, 0.35 + 0.65 * dt / 0.135); t += dt; dt *= 0.915
    return piece(y, r, 0.12)


def craie_roule(r):
    d = 1.25; t = T(d); v = np.clip(1 - t / 1.15, 0, 1) ** 0.8; tour = np.cumsum(6.5 * v + 0.4) / SR
    y = souffle(len(t), r, 900 + 600 * v, 1.3) * v * 0.35
    for k in range(1, int(tour[-1] * 3)): pose(y, bois(r, 0.04, 3.4 + 0.3 * r.standard_normal(), 0.3), np.searchsorted(tour * 3, k) / SR, 0.5 * v[np.searchsorted(tour * 3, k) - 1] + 0.1)
    return piece(bords(y, 0.01, 0.1), r, 0.1)


def ronfle_un(r, force=1.0, d1=1.35, d2=1.0):
    """Un ronflement derrière une porte : l'inspiration râpe, l'expiration s'échappe. Assourdi par le bois."""
    n = S(d1); t = T(d1); u = t / d1
    f0 = 27 + 7 * np.sin(np.pi * u) + 1.4 * np.cumsum(r.standard_normal(n)) / np.sqrt(np.arange(1, n + 1)) * 0.4
    ph = 2 * np.pi * np.cumsum(f0) / SR; rape = np.clip(np.sin(ph), 0, 1) ** 2.2
    corps = sum(a * bande(r.standard_normal(n), f * 0.82, f * 1.2) * g for f, a, g in ((190, 1.0, 5), (430, 0.8, 4), (780, 0.4, 3.2)))
    grave = 0.6 * np.sin(ph) + 0.35 * np.sin(2 * ph + 0.4) + 0.2 * np.sin(4 * ph)
    y1 = (corps * rape + grave * 0.5) * np.sin(np.pi * u) ** 0.8 * force
    m = S(d2); w = T(d2) / d2
    y2 = souffle(m, r, 620 - 240 * w, 1.6) * np.sin(np.pi * w ** 0.6) ** 1.5 * 0.42
    return np.concatenate([bords(y1, 0.06, 0.08), np.zeros(S(0.16)), bords(y2, 0.05, 0.1), np.zeros(S(0.5))])


def ronfle(r): return bande(piece(np.concatenate([ronfle_un(r, 1.0), ronfle_un(r, 0.86, 1.25), ronfle_un(r, 1.08, 1.45)]), r, 0.25), 55, 1300)


def ronfle_coupe(r):
    """Le ronflement se bloque net : tout le monde s'arrête de respirer."""
    y = ronfle_un(r, 1.0)[: S(1.02)]; y[-S(0.05):] *= np.linspace(1, 0, S(0.05)); k = ronfle_un(r, 0.7, 0.24)[: S(0.24)]
    return bande(piece(np.concatenate([y, np.zeros(S(0.09)), bords(k, 0.01, 0.08), np.zeros(S(0.3))]), r, 0.25), 55, 1500)


def pas_doux(i):
    def f(r): return piece(mou(r, 0.18, 88 + 9 * i, 0.03) * 0.9 + 0.22 * attaque(0.18, r, 900, 4200, 0.02), r, 0.1)
    return f


def pas_claque(r):
    y = np.zeros(S(0.3)); pose(y, mou(r, 0.2, 105, 0.03), 0, 0.7); pose(y, attaque(0.12, r, 700, 5200, 0.011) + 0.4 * bois(r, 0.12, 1.4, 0.5), 0.055, 0.9); return piece(y, r, 0.12)


def ciseaux(i):
    def f(r):
        d = 0.34; t = T(d); y = souffle(len(t), r, 4200 + 1800 * t / d, 0.9) * np.sin(np.pi * np.clip(t / 0.19, 0, 1)) ** 1.2 * 0.5
        pose(y, modes(0.1, [2870 + 60 * i, 4350, 6120, 7900], [0.013, 0.009, 0.006, 0.004], [1, 0.8, 0.5, 0.3], r, 0.02) + attaque(0.1, r, 2500, 11000, 0.0035), 0.185, 1.0); pose(y, attaque(0.08, r, 500, 2600, 0.012), 0.192, 0.4)
        return piece(y, r, 0.08)
    return f


def papier(r, d=1.5, n=170, force=1.0):
    y = np.zeros(S(d)); e = lambda t: np.interp(t / d, [0, 0.08, 0.3, 0.42, 0.62, 0.8, 1], [0.1, 1, 0.45, 0.95, 0.5, 0.75, 0])
    for _ in range(n): t = r.uniform(0, d * 0.96); pose(y, attaque(0.03, r, r.uniform(1200, 3200), r.uniform(5000, 12000), r.uniform(0.0012, 0.007)), t, e(t) * r.exponential(0.5))
    tt = T(d); return bords(y * force + souffle(len(tt), r, 3600, 1.4) * np.array([e(q) for q in tt[::480]]).repeat(480)[: len(tt)] * 0.12, 0.01, 0.1)


def cuillere(i):
    def f(r): return piece(bois(r, 0.22, 1.25 + 0.06 * i, 0.8), r, 0.14)
    return f


def chaise(r):
    d = 0.6; t = T(d); u = t / d; f = 92 + 26 * u + 5 * np.sin(2 * np.pi * 5 * t); ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.clip(np.sin(ph), 0, 1) ** 3 * (bande(r.standard_normal(len(t)), 300, 2600) + 0.3 * np.sin(6 * ph)) * np.sin(np.pi * u) ** 0.7
    return piece(bords(y, 0.03, 0.08), r, 0.12)


def couteau(i):
    def f(r): return piece(bois(r, 0.16, 0.95 + 0.07 * i, 0.7) + 0.5 * attaque(0.16, r, 1400, 6000, 0.009), r, 0.1)
    return f


def horloge(r):
    y = np.zeros(S(4.0))
    for k in range(4): pose(y, modes(0.05, [1720 if k % 2 else 1480, 2960, 4400], [0.006, 0.004, 0.002], [1, 0.5, 0.3], r, 0.01) + 0.3 * attaque(0.05, r, 1200, 6000, 0.002), k + 0.01, 1)
    return piece(y, r, 0.16)[: S(4.0)]


def ambiance(r):
    """La cuisine quand personne ne parle : le frigo, l'air, et rien d'autre. Se répète sans couture."""
    n = S(16); x = r.standard_normal(n + S(1)); y = 0.8 * bande(x, 45, 210, 2) + 0.16 * bande(x, 300, 1500, 1); t = np.arange(len(y)) / SR
    y += 0.16 * np.sin(2 * np.pi * 50 * t) + 0.09 * np.sin(2 * np.pi * 100 * t + 1) + 0.03 * np.sin(2 * np.pi * 150 * t); f = np.linspace(0, 1, S(1)); z = y[:n].copy(); z[: S(1)] = z[: S(1)] * np.sqrt(f) + y[n:] * np.sqrt(1 - f); return z


def marmite(r):
    n = S(8); y = np.zeros(n)
    for _ in range(330): t = r.uniform(0, 7.8); f = r.uniform(170, 620); d = r.uniform(0.02, 0.06); tt = T(d * 3); pose(y, np.sin(2 * np.pi * (f + 900 * tt) * tt) * np.exp(-tt / d) * np.minimum(1, tt / 0.004), t, r.exponential(0.3))
    return bande(y, 120, 2200)


def soulagement(r):
    """Toute la famille relâche son souffle en même temps."""
    d = 1.15; t = T(d); u = t / d; y = np.zeros(len(t))
    for k in range(3): y += souffle(len(t), r, (900 + 260 * k) * (1 - 0.45 * u), 1.7) * np.interp(u, [0, 0.12 + 0.05 * k, 0.5, 1], [0, 1, 0.4, 0]) * (0.9 - 0.2 * k)
    return bords(y, 0.03, 0.2)


def souffle_retenu(r):
    d = 0.42; t = T(d); u = t / d; return bords(souffle(len(t), r, 1300 + 900 * u, 1.5) * u ** 1.4, 0.03, 0.02)


def tissu(i):
    def f(r): d = 0.42; t = T(d); u = t / d; return bords(souffle(len(t), r, 1500 + 300 * i, 2.0) * np.sin(np.pi * u ** 0.7) ** 2 * (0.7 + 0.3 * r.standard_normal(len(t)).cumsum() / 90 % 1), 0.02, 0.08)
    return f


def rire_nez(r):
    """Le rire qu'on avale et qui sort par le nez : trois petits souffles, puis un gros."""
    y = np.zeros(S(1.5))
    for t, g, d in ((0.0, 0.45, 0.13), (0.2, 0.55, 0.13), (0.38, 0.65, 0.14), (0.62, 1.0, 0.5)): u = T(d) / d; pose(y, souffle(S(d), r, 1100 - 350 * u, 1.3) * np.sin(np.pi * u ** 0.55) ** 1.3 + 0.12 * np.sin(2 * np.pi * (210 - 40 * u) * T(d)) * np.sin(np.pi * u) ** 2 * np.clip(np.sin(2 * np.pi * 31 * T(d)), 0, 1), t, g)
    return bords(y, 0.01, 0.1)


def declic(r): return piece(modes(0.1, [980, 1730, 2900], [0.012, 0.008, 0.004], [1, 0.7, 0.4], r, 0.03) + 0.6 * attaque(0.1, r, 800, 6000, 0.004), r, 0.1)


def bip_frigo(r):
    """Le petit bip d'un frigo resté ouvert : un seul, sec, électronique."""
    t = T(0.2); y = np.sin(2 * np.pi * 2093 * t) + 0.22 * np.sin(2 * np.pi * 6279 * t); return piece(bords(y * (t < 0.15), 0.004, 0.05) * np.clip((0.155 - t) / 0.012, 0, 1), r, 0.07)


BRUITS = {"pantoufle-ralenti": pantoufle_ralenti, "pantoufle-vol": pantoufle_vol, "pantoufle-choc": pantoufle_choc, "boite-vacille": boite_vacille, "boite-tombe": boite_tombe, "bobines": bobines_roulent, "bouton": bouton_roule,
          "craie": craie_roule, "ronfle": ronfle, "ronfle-coupe": ronfle_coupe, "pas-claque": pas_claque, "papier": papier, "papier-court": lambda r: papier(r, 0.6, 70), "chaise": chaise, "horloge": horloge, "ambiance": ambiance,
          "marmite": marmite, "soulagement": soulagement, "souffle-retenu": souffle_retenu, "rire-nez": rire_nez, "declic": declic, "bip-frigo": bip_frigo}
for i in range(1, 5): BRUITS[f"pas-doux-{i}"] = pas_doux(i); BRUITS[f"cuillere-{i}"] = cuillere(i); BRUITS[f"couteau-{i}"] = couteau(i); BRUITS[f"tissu-{i}"] = tissu(i)
for i in range(1, 4): BRUITS[f"ciseaux-{i}"] = ciseaux(i)

if __name__ == "__main__":
    SORTIE.mkdir(parents=True, exist_ok=True)
    for nom in sys.argv[1:] or BRUITS:
        x = np.asarray(BRUITS[nom](rng_de(nom)), float); x = bande(x, 35, None, 1); x = x / (np.abs(x).max() + 1e-9) * 10 ** (-3 / 20)
        sf.write(SORTIE / f"{nom}.wav", x, SR, subtype="PCM_16"); print(f"{nom:20s} {len(x) / SR:5.2f} s")
