"""Fabrique la bibliothèque de bruitages de la série (jamais de musique, de cloche ni de son chanté).

Tout est synthétisé, sans fichier source et toujours pareil d'une fois à l'autre : bruit filtré dont la bande bouge,
chocs de bois et de feutre (résonances très amorties), papier en grains, air, premières réflexions d'une petite pièce.

Usage (un seul fil, peu de mémoire) :
  python bruitages.py                       écrit studio/public/audio/bruits/*.wav et bruits.json
  python bruitages.py --controle <dossier> [autres.wav ...]
                                            mesures et planches (onde + spectrogramme) pour juger sans écouter
  python bruitages.py --essai <dossier> <voix.wav> [voix.wav ...]
                                            mélange d'essai : chaque bruitage posé SUR la parole, au gain « sous la voix »
                                            (ESSAI_GAIN=gain_db pour essayer le gain « entre deux phrases »), et masquage
"""
import os

for _v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(_v, "1")

import json, sys, zlib
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy import signal

SR = 48000
ICI = Path(__file__).resolve().parent
SORTIE = ICI.parent / "studio" / "public" / "audio" / "bruits"
VOIX_REF = -14.0   # la voix une fois finie (finir.py)
VOIX_BRUTE = -16.2  # les voix de voix_lot.py telles qu'elles sortent, jouées à volume 1 dans Remotion


# ---------------------------------------------------------------- outils de base

def alea(nom):
    """Un générateur par son : le même fichier à chaque fabrication."""
    return np.random.default_rng(zlib.crc32(nom.encode()))


def db(x):
    return 10 ** (x / 20)


def arc(n, sommet=0.5, montee=1.0, chute=1.0):
    """Enveloppe douce 0 → 1 → 0, pente nulle aux deux bouts et au sommet."""
    x = np.linspace(0, 1, n)
    a = 0.5 - 0.5 * np.cos(np.pi * np.clip(x / sommet, 0, 1) ** montee)
    b = 0.5 + 0.5 * np.cos(np.pi * np.clip((x - sommet) / (1 - sommet), 0, 1) ** chute)
    return np.where(x < sommet, a, b)


def filtre(x, bas=None, haut=None, ordre=2):
    if bas and haut:
        sos = signal.butter(ordre, [bas, haut], "bandpass", fs=SR, output="sos")
    elif bas:
        sos = signal.butter(ordre, bas, "highpass", fs=SR, output="sos")
    else:
        sos = signal.butter(ordre, haut, "lowpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def souffle(n, rng, centre, largeur):
    """Bruit dont la bande bouge : centre (Hz) et largeur (octaves) sont des nombres ou des tableaux de n valeurs."""
    centre = np.broadcast_to(np.asarray(centre, float), (n,))
    largeur = np.broadcast_to(np.asarray(largeur, float), (n,))
    x = rng.standard_normal(n + 2048)
    f, t, z = signal.stft(x, SR, nperseg=1024, noverlap=768)
    i = np.clip((t * SR).astype(int), 0, n - 1)
    oct_ = np.log2(np.maximum(f, 20.0))[:, None] - np.log2(centre[i])[None, :]
    masque = np.exp(-0.5 * (oct_ / (largeur[i][None, :] / 2.355)) ** 2)
    _, y = signal.istft(z * masque, SR, nperseg=1024, noverlap=768)
    y = y[:n]
    return y / (np.sqrt(np.mean(y**2)) + 1e-12)


def rugueux(n, rng, vitesse, creux):
    """Modulation irrégulière (1 = plein, 1 - creux = au plus bas) : rien n'est parfaitement lisse dans un vrai frottement."""
    m = filtre(rng.standard_normal(n + SR // 4), haut=vitesse)[SR // 4:]
    m = m / (np.abs(m).max() + 1e-12)
    return 1 - creux * (0.5 + 0.5 * m)


def choc(rng, ms, coupe):
    """L'excitation d'un choc : une bouffée de bruit de quelques millisecondes, plus ou moins étouffée."""
    n = max(8, int(SR * ms / 1000))
    return filtre(np.concatenate([rng.standard_normal(n) * np.hanning(n), np.zeros(64)]), haut=coupe)


def modes(n, exc, liste):
    """Corps qui résonne : chaque mode est un filtre très amorti (pas une note tenue)."""
    e = np.zeros(n)
    e[: min(n, len(exc))] = exc[:n]
    y = np.zeros(n)
    for f, q, g in liste:
        b, a = signal.iirpeak(f, q, fs=SR)
        y += g * signal.lfilter(b, a, e)
    return y / (np.abs(y).max() + 1e-12)


def pose_a(dest, src, t, gain=1.0):
    """Ajoute src dans dest à t secondes (coupé au bout)."""
    i = int(t * SR)
    k = min(len(src), len(dest) - i)
    if k > 0:
        dest[i:i + k] += gain * src[:k]


def grains(n, rng, densite, ms=(1.5, 6.0), bande=(1500, 7000)):
    """Papier : beaucoup de petits craquements, chacun avec sa couleur. densite = grains par seconde (tableau de n)."""
    y = np.zeros(n)
    nb = rng.poisson(densite.sum() / SR)
    cumul = np.cumsum(densite) / densite.sum()
    for u in rng.random(nb):
        i = int(np.searchsorted(cumul, u))
        k = int(SR * rng.uniform(*ms) / 1000)
        f = np.exp(rng.uniform(np.log(bande[0]), np.log(bande[1])))
        g = rng.standard_normal(k + 32) * np.exp(-np.arange(k + 32) / (k / 3.0))
        g = filtre(g, f * 0.75, min(f * 1.4, 20000), 1)
        pose_a(y, g, i / SR, rng.lognormal(0, 0.6))
    return y / (np.abs(y).max() + 1e-12)


def place(mono, pos):
    """Mono → stéréo, puissance constante ; pos de -1 (gauche) à 1 (droite), nombre ou tableau."""
    a = (np.asarray(pos, float) + 1) * np.pi / 4
    return np.stack([mono * np.cos(a), mono * np.sin(a)], axis=1)


def _reponse(graine, t60, premieres, queue, coupe):
    """Réponse d'une pièce chaude : quelques réflexions proches, puis une queue courte et sourde. Sans le son direct."""
    rng = np.random.default_rng(graine)
    n = int(SR * t60 * 1.2)
    ri = np.zeros((n, 2))
    for d in np.sort(rng.uniform(0.004, 0.032, 9)):
        g = db(premieres - 260 * d) * rng.choice([-1, 1])
        ecart = rng.uniform(-0.35, 0.35)
        for c in (0, 1):
            ri[int((d + rng.uniform(0, 0.0006)) * SR), c] += g * (1 + ecart * (1 if c else -1))
    t = np.arange(n) / SR
    q = rng.standard_normal((n, 2)) * np.exp(-6.9 * t / t60)[:, None] * np.clip(t / 0.012, 0, 1)[:, None]
    q = filtre(q, 180, coupe, 1)
    ri = filtre(ri, haut=coupe * 1.5, ordre=1) + q / np.sqrt((q**2).sum(0).mean()) * db(queue)
    return ri


PIECE = {
    "seche": _reponse(11, 0.09, -14, -22, 3800),
    "petite": _reponse(12, 0.16, -11, -17, 4200),
    "grande": _reponse(13, 0.32, -10, -13, 3600),
}


def piece(x, nom="petite"):
    """Met un son (stéréo) dans la pièce : le direct, plus ses réflexions."""
    ri = PIECE[nom]
    m = x.mean(axis=1)
    y = x.copy()
    for c in (0, 1):
        y[:, c] += signal.fftconvolve(m, ri[:, c])[: len(x)]
    return y


def sature(x, force=1.5):
    """Saturation douce : arrondit les crêtes, épaissit un peu."""
    return np.tanh(x * force) / np.tanh(force)


def fini(x, pic=-3.0, entree_ms=1.5, sortie_ms=20.0, bas=45):
    """Coupe le très grave, fondu d'entrée et de sortie (aucun clic), pic réglé."""
    x = filtre(x, bas=bas)
    a, b = int(SR * entree_ms / 1000), int(SR * sortie_ms / 1000)
    x[:a] *= (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a))[:, None]
    x[-b:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(b) / b))[:, None]
    x[0] = 0
    x[-1] = 0
    return x / np.abs(x).max() * db(pic)


def vide(sec):
    return np.zeros((int(sec * SR), 2))


# ---------------------------------------------------------------- les sons

def souffle_court(nom, sec, f0, f1, sens):
    """Un mot ou une carte arrive : un coup d'air léger."""
    rng = alea(nom)
    n = int(sec * SR * 0.8)
    x = np.linspace(0, 1, n)
    c = f0 * (f1 / f0) ** (x**0.8)
    e = arc(n, 0.45, 1.3, 1.0)
    corps = souffle(n, rng, c, 1.0) * e * rugueux(n, rng, 40, 0.3)
    lit = souffle(n, rng, np.sqrt(f0 * f1), 2.6) * e * db(-11)
    chaud = souffle(n, rng, c * 0.45, 1.2) * e * db(-8)
    y = place(corps + lit + chaud, sens * np.linspace(-0.28, 0.28, n))
    air = np.stack([souffle(n, rng, c * 3.0, 1.8), souffle(n, rng, c * 3.0, 1.8)], 1) * arc(n, 0.5, 1.6, 1.2)[:, None]
    out = vide(sec)
    out[:n] = y + air * db(-13)
    return fini(piece(sature(out * 0.5, 1.2), "petite"), -4, 3, 30)


def souffle_arche(nom, sec, ouvre):
    """La transition de la série : l'arche monte (ou s'ouvre), découvre le plan suivant, et se pose."""
    rng = alea(nom)
    n = int(sec * SR * 0.86)
    x = np.linspace(0, 1, n)
    s = 0.42
    bosse = arc(n, s, 1.0, 1.0)
    bas = souffle(n, rng, 270 + 200 * bosse, 1.3) * arc(n, s, 1.6, 1.2)
    if ouvre:
        cm = 1700 * (480 / 1700) ** x
    else:
        cm = 430 + 1150 * arc(n, 0.48, 1.2, 1.4)
    mid = souffle(n, rng, cm, 1.3) * arc(n, s + 0.03, 1.5, 1.2) * rugueux(n, rng, 30, 0.25)
    y = place(bas + mid * db(-4), 0.0)
    cote = np.stack([souffle(n, rng, cm * 1.3, 2.0), souffle(n, rng, cm * 1.3, 2.0)], 1)
    largeur = (0.15 + 0.6 * x) if ouvre else np.full(n, 0.35)
    y += cote * (arc(n, s + 0.05, 1.5, 1.2) * largeur)[:, None] * db(-6)
    air = np.stack([souffle(n, rng, 2600 + 2800 * x, 2.0), souffle(n, rng, 2600 + 2800 * x, 2.0)], 1)
    y += air * arc(n, 0.55, 2.5, 1.3)[:, None] * db(-15)
    out = vide(sec)
    out[:n] = y * 0.42
    # l'atterrissage : un poids de feutre qui se pose, sans attaque dure
    m = int(0.22 * SR)
    pos = modes(m, choc(rng, 7 if ouvre else 6, 800), [(150, 4, 1), (245, 4, 0.8), (395, 3, 0.5), (640, 2.5, 0.2)])
    pose_a(out, place(pos, 0.0), sec * 0.86 * 0.72, db(-3 if ouvre else -1))
    return fini(piece(sature(out, 1.4), "grande"), -4, 5, 60)


def bulle(nom, f):
    """Une bulle de dialogue apparaît : un bouchon dans du feutre, sans note."""
    rng = alea(nom)
    out = vide(0.17)
    k = int(0.03 * SR)
    asp = souffle(k, rng, np.linspace(380, 820, k), 1.5) * np.linspace(0, 1, k) ** 2
    asp[-48:] *= np.linspace(1, 0, 48)
    pose_a(out, place(asp, 0.0), 0.0, db(-25))
    m = int(0.1 * SR)
    k = int(0.0016 * SR)
    coup = np.concatenate([np.sin(np.pi * np.arange(k) / k) ** 2, np.zeros(64)]) + 0.25 * choc(rng, 3, 2500)[: k + 64]
    pop = modes(m, coup, [(f, 2.5, 1), (f * 1.9, 2.0, 0.35), (f * 0.5, 2.0, 0.3)])
    clic = modes(m, choc(rng, 2, 6000), [(2600, 1.5, 1)])
    pose_a(out, place(pop + clic * db(-17), 0.0), 0.03, 1.0)
    return fini(piece(filtre(sature(out * 0.9, 1.5), haut=4200), "petite"), -3, 1.5, 25)


def pose(nom, f, rebond):
    """Un objet se pose doucement sur du bois."""
    rng = alea(nom)
    out = vide(0.33)
    m = int(0.2 * SR)

    def coup(ff, force):
        corps = modes(m, choc(rng, 3.5, 1800), [(ff, 6, 0.75), (ff * 1.63, 7, 0.9), (ff * 2.47, 7, 0.6), (ff * 3.9, 6, 0.34), (ff * 6.1, 5, 0.18)])
        contact = modes(m, choc(rng, 5, 8000), [(2600, 1.2, 1)])
        return place(corps + contact * db(-16), 0.05) * force

    pose_a(out, coup(f, 1.0), 0.004)
    if rebond:
        pose_a(out, coup(f * 1.05, db(-12)), 0.004 + rebond)
    return fini(piece(sature(out * 0.9, 1.3), "petite"), -3, 1.0, 40)


def _tic(rng, fc):
    """Le tic sec d'un compteur : une demi-milliseconde de bruit dans un tout petit corps."""
    m = int(0.045 * SR)
    return modes(m, choc(rng, 0.8, 12000), [(fc, 3, 1), (fc * 0.42, 5, 0.55), (fc * 1.9, 2.5, 0.3)])


def tic(nom, fc):
    rng = alea(nom)
    out = vide(0.07)
    pose_a(out, place(_tic(rng, fc), 0.0), 0.002)
    return fini(piece(out * 0.9, "seche"), -3, 0.5, 15)


def compteur(nom):
    """Un compteur qui monte : les tics se resserrent, puis s'arrêtent net sur un dernier plus plein."""
    rng = alea(nom)
    out = vide(1.5)
    t, pas, instants = 0.02, 0.105, []
    while t < 1.27:
        instants.append(t)
        t += pas * rng.uniform(0.9, 1.1)  # jamais régulier : pas de bourdon, pas de rythme
        pas = max(0.024, pas * 0.925)
    for k, ti in enumerate(instants):
        g = db(-7 + 4 * k / len(instants) + rng.uniform(-1.5, 1.5))
        pose_a(out, place(_tic(rng, rng.uniform(2300, 3500)), rng.uniform(-0.12, 0.12)), ti, g)
    m = int(0.15 * SR)
    dernier = _tic(rng, 2500)
    bois = modes(m, choc(rng, 2.5, 2500), [(420, 6, 1), (690, 7, 0.7), (1120, 6, 0.4)])
    pose_a(out, place(dernier, 0.0), instants[-1] + 0.03, db(0))
    pose_a(out, place(bois, 0.0), instants[-1] + 0.03, db(-3))
    return fini(piece(sature(out * 0.8, 1.2), "seche"), -3, 0.5, 30)


def page(nom, sec, sens):
    """Une page tourne : elle se décolle, glisse, retombe."""
    rng = alea(nom)
    n = int(sec * SR)
    x = np.linspace(0, 1, n)
    e = arc(n, 0.42, 1.2, 1.3)
    # le papier ne glisse jamais d'un trait : une suite de froissements de force inégale
    bosses = np.zeros(n)
    t = 0.015
    while t < sec * 0.86:
        k = int(SR * rng.uniform(0.012, 0.05))
        pose_a(bosses, np.hanning(k), t, rng.lognormal(0, 0.7))
        t += rng.uniform(0.006, 0.04)
    bosses /= bosses.max()
    glisse = souffle(n, rng, 1400 + 1500 * arc(n, 0.5), 2.6) * e * (0.12 + 0.88 * bosses)
    dens = (60 + 520 * e) * (0.15 + 0.85 * bosses) + 500 * np.exp(-0.5 * ((x - 0.07) / 0.03) ** 2) + 700 * np.exp(-0.5 * ((x - 0.8) / 0.035) ** 2)
    craque = grains(n, rng, dens, bande=(900, 8000)) * (0.25 + 0.75 * np.maximum(e, np.exp(-0.5 * ((x - 0.8) / 0.05) ** 2)))
    plis = np.zeros(n)  # quelques plis nets, larges en fréquences
    for u in rng.uniform(0.05, 0.85, 6):
        pose_a(plis, filtre(choc(rng, 1.2, 9000), bas=350), u * sec, rng.uniform(0.3, 1.0) * (0.3 + 0.7 * e[int(u * n)]))
    y = place(glisse * 0.3 + craque * 0.9 + plis * 0.5, sens * np.linspace(0.35, -0.3, n))
    m = int(0.12 * SR)
    retombe = modes(m, choc(rng, 6, 1500), [(340, 2.5, 1), (570, 2.5, 0.6), (900, 2, 0.3)])
    pose_a(y, place(retombe, -0.25 * sens), sec * 0.8, db(-9))
    return fini(piece(sature(y * 0.7, 1.2), "petite"), -3, 4, 50)


def lumiere(nom):
    """La lumière se répand : de l'air qui s'ouvre et s'élargit. Aucune note."""
    rng = alea(nom)
    n = int(1.06 * SR)
    x = np.linspace(0, 1, n)
    c = 700 * (3200 / 700) ** x
    l = 1.2 + 2.0 * x
    e = arc(n, 0.62, 1.8, 1.3)
    centre = souffle(n, rng, c, l) * e
    chaud = souffle(n, rng, 340 + 170 * x, 1.2) * arc(n, 0.5, 1.5, 1.2) * db(-6)
    y = place(centre * 0.8 + chaud, 0.0)
    cote = np.stack([souffle(n, rng, c, l), souffle(n, rng, c, l)], 1)
    y += cote * (e * (0.1 + 0.9 * x))[:, None] * 0.7
    for canal in (0, 1):  # le scintillement : des bouffées d'aigu irrégulières, différentes à gauche et à droite
        s = souffle(n, rng, 6000 + 3000 * x, 1.2) * arc(n, 0.7, 2.2, 1.2) * rugueux(n, rng, 22, 0.85) ** 2
        y[:, canal] += s * db(-12)
    out = vide(1.2)
    out[:n] = y * 0.4
    return fini(piece(out, "grande"), -4, 8, 120)


def envoi(nom):
    """Un avion de papier part : le coup de poignet, puis il file et s'éloigne."""
    rng = alea(nom)
    n = int(0.6 * SR)
    x = np.linspace(0, 1, n)
    c = 800 * (3200 / 800) ** (x**0.7)
    vol = souffle(n, rng, c, 1.5) * arc(n, 0.22, 1.5, 1.6) * rugueux(n, rng, 45, 0.3)
    vol += souffle(n, rng, c * 0.5, 1.2) * arc(n, 0.2, 1.4, 1.2) * db(-9)
    y = place(vol * 0.5, 0.65 * x**0.8)
    k = int(0.05 * SR)
    froisse = grains(k, rng, np.full(k, 900.0), bande=(1800, 6500)) * np.exp(-np.arange(k) / (0.012 * SR))
    pose_a(y, place(froisse, 0.0), 0.012, db(-7))
    return fini(piece(sature(y, 1.2), "petite"), -4, 2, 60)


def _appui(rng, f):
    """Le bout du doigt sur le verre : un coup mat, à peine un contact."""
    m = int(0.07 * SR)
    mat = modes(m, choc(rng, 4, 1200), [(f, 3, 1), (f * 1.7, 3, 0.55), (f * 2.9, 2.5, 0.25)])
    verre = modes(m, choc(rng, 0.6, 9000), [(2300, 4, 1), (3900, 3, 0.5)])
    return mat + verre * db(-15)


def appui(nom, f):
    rng = alea(nom)
    out = vide(0.1)
    pose_a(out, place(_appui(rng, f), 0.0), 0.002)
    return fini(piece(sature(out * 0.9, 1.3), "seche"), -3, 0.8, 20)


def frappe(nom):
    """Quelqu'un écrit sur son téléphone : des appuis doux, jamais réguliers."""
    rng = alea(nom)
    out = vide(1.2)
    t = 0.03
    while t < 1.08:
        pose_a(out, place(_appui(rng, rng.uniform(270, 380)), rng.uniform(-0.15, 0.15)), t, db(rng.uniform(-5, 0)))
        t += rng.uniform(0.085, 0.17) + (0.12 if rng.random() < 0.15 else 0)  # parfois une hésitation
    return fini(piece(sature(out * 0.9, 1.3), "seche"), -3, 0.8, 30)


def saut(nom, f):
    """Le petit personnage de bois s'élance : un appui léger, puis l'air."""
    rng = alea(nom)
    out = vide(0.26)
    m = int(0.1 * SR)
    appel = modes(m, choc(rng, 2.5, 2500), [(f, 6, 1), (f * 1.62, 7, 0.7), (f * 2.6, 6, 0.4), (f * 4.3, 4, 0.15)])
    pose_a(out, place(appel, -0.05), 0.004, db(-5))
    k = int(0.2 * SR)
    x = np.linspace(0, 1, k)
    air = souffle(k, rng, 520 * (2400 / 520) ** x, 1.4) * arc(k, 0.35, 1.3, 1.2)
    pose_a(out, place(air, np.linspace(-0.1, 0.15, k)), 0.02, 0.33)
    return fini(piece(sature(out * 0.9, 1.2), "petite"), -3, 1.0, 40)


def atterrit(nom, f, ecart, second):
    """Il retombe : deux pieds de bois, presque ensemble."""
    rng = alea(nom)
    out = vide(0.3)
    m = int(0.18 * SR)

    def pied(ff):
        bois = modes(m, choc(rng, 2.0, 3000), [(ff, 7, 1), (ff * 1.65, 8, 0.8), (ff * 2.76, 8, 0.5), (ff * 4.5, 6, 0.3), (ff * 7.9, 4, 0.14)])
        sol = modes(m, choc(rng, 5, 700), [(175, 3, 1), (270, 3, 0.6)])
        return bois + sol * db(-6)

    pose_a(out, place(pied(f), -0.12), 0.004)
    pose_a(out, place(pied(f * 1.09), 0.12), 0.004 + ecart, db(second))
    return fini(piece(sature(out * 0.9, 1.3), "petite"), -3, 1.0, 40)


def porte(nom):
    """Une lourde porte de bois s'entrouvre : elle se décolle, roule sur ses gonds, s'arrête. Chaude, sans grincement."""
    rng = alea(nom)
    out = vide(1.2)
    m = int(0.3 * SR)
    lache = modes(m, choc(rng, 4, 1400), [(150, 5, 0.9), (235, 6, 0.9), (370, 6, 0.65), (590, 5, 0.38), (940, 4, 0.2)])
    pose_a(out, place(lache, -0.1), 0.03, db(-3))
    k = int(0.86 * SR)
    x = np.linspace(0, 1, k)
    e = arc(k, 0.42, 1.2, 1.4)
    roule = souffle(k, rng, 240 + 110 * arc(k, 0.45), 1.6) * e * rugueux(k, rng, 18, 0.4)
    air = souffle(k, rng, 520 + 600 * x, 2.0) * arc(k, 0.5, 1.5, 1.3) * db(-13)
    # le grain du bois : de petits à-coups sourds, au hasard (un grincement serait régulier, donc une note)
    fibres = np.zeros(k)
    dens = 12 + 55 * e
    cumul = np.cumsum(dens) / dens.sum()
    for u in rng.random(rng.poisson(dens.sum() / SR)):
        f = np.exp(rng.uniform(np.log(260), np.log(760)))
        g = modes(int(0.05 * SR), choc(rng, 3, 1100), [(f, 4, 1), (f * 1.8, 3, 0.4)])
        pose_a(fibres, g, np.searchsorted(cumul, u) / SR, rng.lognormal(-0.3, 0.5))
    fibres *= 0.35 + 0.65 * e
    mouv = place(roule * 0.35 + air * 0.35, np.linspace(-0.1, 0.2, k)) + place(fibres * 0.28, np.linspace(-0.15, 0.1, k))
    pose_a(out, mouv, 0.1)
    arret = modes(m, choc(rng, 6, 900), [(135, 4, 1), (215, 4, 0.75), (345, 3, 0.5), (560, 3, 0.2)])
    pose_a(out, place(arret, 0.15), 0.96, db(-7))
    return fini(piece(sature(out * 0.8, 1.4), "grande"), -3, 3, 100)


# ---------------------------------------------------------------- boucles (tout est circulaire : aucun raccord)

def _bruit_boucle(n, rng, gabarit):
    """Bruit fabriqué dans le spectre : il se referme sur lui-même, la boucle n'a pas de couture."""
    f = np.fft.rfftfreq(n, 1 / SR)
    z = gabarit(np.maximum(f, 1.0)) * np.exp(2j * np.pi * rng.random(len(f)))
    z[0] = 0
    y = np.fft.irfft(z, n)
    return y / np.sqrt(np.mean(y**2))


def _lent(n, rng, tours, creux):
    """Respiration lente, en nombre entier de tours sur la boucle."""
    t = np.arange(n) / n
    m = sum(np.sin(2 * np.pi * (k * t + rng.random())) / np.sqrt(k) for k in tours)
    return 1 + creux * m / np.abs(m).max()


def _convolue_boucle(x, ri):
    n = len(x)
    r = np.zeros(n)
    r[: len(ri)] = ri[:n]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(r), n)


def _cloche_log(f, centre, oct_):
    return np.exp(-0.5 * (np.log2(f / centre) / oct_) ** 2)


def fond(nom):
    """Le fond d'une pièce calme : juste assez pour qu'un silence ne soit pas un zéro numérique."""
    rng = alea(nom)
    n = 10 * SR
    gab = lambda f: np.minimum(f / 170, 1.0) * np.maximum(f / 170, 1.0) ** -0.9 * (1 + (f / 2600) ** 2) ** -0.5
    centre = _bruit_boucle(n, rng, gab)
    y = np.stack([centre + 0.6 * _bruit_boucle(n, rng, gab), centre + 0.6 * _bruit_boucle(n, rng, gab)], 1)
    y *= _lent(n, rng, (2, 3, 7), 0.1)[:, None]
    return y / np.abs(y).max()


def nuit(nom):
    """L'air de la nuit, très calme ; deux insectes au loin, pas plus."""
    rng = alea(nom)
    n = 6 * SR
    t = np.arange(n) / SR
    gab = lambda f: _cloche_log(f, 520, 1.5) + 0.05 * _cloche_log(f, 3000, 1.2)
    centre = _bruit_boucle(n, rng, gab)
    y = np.stack([centre + 0.8 * _bruit_boucle(n, rng, gab), centre + 0.8 * _bruit_boucle(n, rng, gab)], 1)
    y *= _lent(n, rng, (1, 2, 5), 0.22)[:, None]
    queue = PIECE["grande"][:, 0]

    def insecte(f, debut, fin, periode, coups, ecart, long_ms, pan, niveau):
        porteuse = _bruit_boucle(n, rng, lambda ff: np.exp(-0.5 * ((ff - f) / 55.0) ** 2))  # bande étroite, pas une sinusoïde
        env = np.zeros(n)
        k = int(SR * long_ms / 1000)
        for chant in np.arange(debut, fin, periode):
            force = np.sin(np.pi * (chant - debut) / (fin - debut)) ** 0.7 * rng.uniform(0.75, 1.0)
            for c in range(coups):
                i = int((chant + c * ecart + rng.uniform(-0.002, 0.002)) * SR)
                env[i:i + k] += force * np.hanning(k)
        s = porteuse * env
        s = 0.6 * s + 0.4 * _convolue_boucle(s, queue / np.abs(queue).max()) * 0.5  # il est loin
        return place(s / np.abs(s).max(), pan) * db(niveau)

    y = y / np.abs(y).max()
    y += insecte(4350, 0.7, 2.7, 0.52, 3, 0.031, 20, -0.45, -9)
    y += insecte(5150, 3.5, 5.3, 0.36, 2, 0.045, 26, 0.5, -13)
    return y / np.abs(y).max()


# ---------------------------------------------------------------- la bibliothèque

# nom → (fabrique, niveau visé du moment le plus fort, en LUFS, pour une voix à -14 LUFS, quand l'utiliser)
BIBLIO = {
    "souffle-court-1": (lambda k: souffle_court(k, 0.26, 520, 3200, 1), -25, "Un mot ou une carte arrive (monte, de gauche à droite)."),
    "souffle-court-2": (lambda k: souffle_court(k, 0.30, 3400, 600, -1), -25, "Un mot ou une carte arrive ou s'en va (descend, de droite à gauche)."),
    "souffle-court-3": (lambda k: souffle_court(k, 0.22, 900, 2600, 1), -26, "Le plus léger : un petit élément, une liste qui se déroule."),
    "souffle-arche-1": (lambda k: souffle_arche(k, 0.75, False), -20, "Transition de la série : l'arche monte et découvre le plan suivant ; l'atterrissage tombe à 0,46 s."),
    "souffle-arche-2": (lambda k: souffle_arche(k, 0.68, True), -20, "Transition de la série, variante : l'arche s'ouvre ; l'atterrissage tombe à 0,42 s."),
    "bulle-1": (lambda k: bulle(k, 560), -29, "Une bulle de dialogue apparaît (le pop est à 0,03 s : poser le son 1 image avant la bulle)."),
    "bulle-2": (lambda k: bulle(k, 650), -29, "Bulle de la seconde personne, un peu plus claire."),
    "bulle-3": (lambda k: bulle(k, 480), -29, "Bulle plus grosse ou plus grave."),
    "pose-1": (lambda k: pose(k, 225, 0), -28, "Un objet se pose sur du bois (livre, pupitre, carte lourde)."),
    "pose-2": (lambda k: pose(k, 245, 0.045), -28, "Un objet se pose avec un petit rebond."),
    "pose-3": (lambda k: pose(k, 200, 0), -28, "Un objet plus lourd se pose."),
    "tic-1": (lambda k: tic(k, 2600), -36, "Un chiffre change, une case se coche."),
    "tic-2": (lambda k: tic(k, 3100), -36, "Variante (alterner pour ne jamais répéter le même tic deux fois de suite)."),
    "tic-3": (lambda k: tic(k, 2300), -36, "Variante plus sourde."),
    "tic-4": (lambda k: tic(k, 3500), -36, "Variante plus fine."),
    "compteur": (compteur, -27, "Un compteur monte : tics qui se resserrent, arrêt net à 1,30 s (caler l'arrivée du nombre dessus)."),
    "page-1": (lambda k: page(k, 0.75, 1), -22, "Une page tourne (de droite à gauche) ; elle retombe à 0,60 s."),
    "page-2": (lambda k: page(k, 0.58, -1), -22, "Une page tourne, plus vive (de gauche à droite) ; elle retombe à 0,46 s."),
    "nuit": (nuit, -37, "Ambiance de nuit, en boucle sans couture (6 s) ; fondu de 0,5 s à l'entrée et à la sortie."),
    "lumiere": (lumiere, -21, "La lumière se répand (la porte s'éclaire, la fin) ; le plus fort est à 0,66 s."),
    "envoi": (envoi, -23, "Un message ou un avion de papier part vers la droite."),
    "appui-1": (lambda k: appui(k, 300), -31, "Un doigt touche l'écran du téléphone."),
    "appui-2": (lambda k: appui(k, 345), -31, "Variante de l'appui."),
    "frappe": (frappe, -29, "Quelqu'un écrit sur son téléphone (1,2 s ; couper avec `duree` si plus court)."),
    "saut-1": (lambda k: saut(k, 430), -25, "Bab s'élance (poser au départ du saut)."),
    "saut-2": (lambda k: saut(k, 480), -25, "Second saut, un peu plus clair."),
    "atterrit-1": (lambda k: atterrit(k, 330, 0.014, -2), -27, "Bab retombe sur ses deux pieds."),
    "atterrit-2": (lambda k: atterrit(k, 295, 0.022, -5), -27, "Second atterrissage, plus posé."),
    "porte": (porte, -19, "La lourde porte de bois s'entrouvre (elle se décolle à 0,03 s, s'arrête à 0,96 s)."),
    "fond": (fond, -47, "Fond de pièce en boucle sans couture (10 s), sous toute la vidéo."),
}
# les sons tenus (de l'air, du papier) couvrent une syllabe faible s'ils tombent en pleine phrase : 5 dB de moins sous la voix
TENUS = ("souffle", "page", "lumiere", "envoi", "saut", "porte")
BOUCLES = {"nuit": -30.0, "fond": -36.0}  # niveau du fichier (LUFS) : assez haut pour 16 bits, baissé par le gain


# ---------------------------------------------------------------- mesures

def pondere_k(x, sr=SR):
    """Pondération K (BS.1770), coefficients à 48 kHz."""
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    y = signal.lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x, axis=0)
    return signal.lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], y, axis=0)


def force_max(x, sr=SR):
    """Le moment le plus fort, en LUFS, sur une fenêtre de 0,4 s (ce que l'oreille retient d'un son bref)."""
    k = pondere_k(np.atleast_2d(x.T).T, sr)
    p = np.concatenate([np.zeros(int(0.4 * SR)), (k**2).sum(axis=1), np.zeros(int(0.4 * SR))])
    c = np.cumsum(p)
    w = int(0.4 * SR)
    return -0.691 + 10 * np.log10((c[w:] - c[:-w]).max() / w + 1e-20)


def force_integree(x, sr=SR):
    import pyloudnorm
    return float(pyloudnorm.Meter(sr).integrated_loudness(x))


def pic_vrai(x):
    return 20 * np.log10(np.abs(signal.resample_poly(x, 4, 1, axis=0)).max() + 1e-12)


def note_tenue(x, sr=SR):
    """Plus longue durée (ms) pendant laquelle une raie étroite reste au même endroit du spectre : une note."""
    from scipy.ndimage import median_filter
    m = x.mean(axis=1) if x.ndim > 1 else x
    f, t, z = signal.stft(m, sr, nperseg=2048, noverlap=2048 - 256)
    s = 20 * np.log10(np.abs(z) + 1e-9)
    raie = (s > median_filter(s, size=(41, 1)) + 15) & (s > s.max() - 40) & (f[:, None] > 150)
    raie = raie | np.roll(raie, 1, 0) | np.roll(raie, -1, 0)
    plus, cours = 0, np.zeros(len(f), int)
    for j in range(raie.shape[1]):
        cours = np.where(raie[:, j], cours + 1, 0)
        plus = max(plus, cours.max())
    return plus * 256 / sr * 1000


def mesures(x, sr=SR):
    m = x.mean(axis=1) if x.ndim > 1 else x
    sp = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / sr)
    env = np.sqrt(signal.sosfiltfilt(signal.butter(2, 200, fs=sr, output="sos"), m**2).clip(0))
    i = int(env.argmax())
    sous = np.nonzero(env[i:] > env[i] * db(-30))[0]
    actif = m[np.abs(m) > np.abs(m).max() * db(-40)]
    x2 = np.atleast_2d(x.T).T
    hp = signal.sosfilt(signal.butter(4, 300, "highpass", fs=sr, output="sos"), x2, axis=0)
    return {
        "duree": round(len(m) / sr, 3),
        "pic_dbtp": round(float(pic_vrai(x2)), 1),
        "force_max_lufs": round(float(force_max(x2, sr)), 1),
        "crete_db": round(float(20 * np.log10(np.abs(m).max() / np.sqrt(np.mean(actif**2)))), 1),
        "centre_hz": int((f * sp).sum() / sp.sum()),
        "part_250_6000": round(float(sp[(f >= 250) & (f <= 6000)].sum() / sp.sum()), 2),
        "part_sous_200": round(float(sp[f < 200].sum() / sp.sum()), 2),
        "perte_telephone_db": round(float(force_max(hp, sr) - force_max(x2, sr)), 1),
        "chute_ms": int((sous[-1] if len(sous) else 0) / sr * 1000),
        "note_tenue_ms": int(note_tenue(x, sr)),
        "bords": round(float(max(np.abs(x2[:3]).max(), np.abs(x2[-3:]).max())), 5),
    }


# ---------------------------------------------------------------- fabrication

def fabrique():
    SORTIE.mkdir(parents=True, exist_ok=True)
    fiche = {
        "_lire": (
            "gain_db : gain conseillé quand la voix est à -14 LUFS (après finir.py), pour un bruitage posé entre deux phrases "
            "ou sur une respiration. gain_sous_voix_db : le même, quand le son tombe en pleine phrase. volume et "
            "volume_sous_voix : la valeur à donner à <Son volume=…> quand les voix de voix_lot.py (-16,2 LUFS) sont "
            "jouées à volume 1 puis la vidéo passée par finir.py. force_max_lufs : le moment le plus fort du fichier "
            "(fenêtre de 0,4 s). perte_telephone_db : ce que le son perd sur un haut-parleur de téléphone (rien sous 300 Hz)."
        ),
        "voix_lufs": VOIX_REF,
        "sons": {},
    }
    for nom, (fab, cible, usage) in BIBLIO.items():
        x = fab(nom)
        if nom in BOUCLES:
            x = x * db(BOUCLES[nom] - force_integree(x))
        # 16 bits, avec un tremblement infime : pas de grain numérique dans les queues
        r = alea("tremble-" + nom)
        x16 = x + (r.random(x.shape) - r.random(x.shape)) / 32768
        chemin = SORTIE / f"{nom}.wav"
        sf.write(chemin, x16, SR, subtype="PCM_16")
        y, _ = sf.read(chemin)
        m = mesures(y)
        if nom in BOUCLES:
            m["force_integree_lufs"] = round(force_integree(y), 1)
            gain = cible - m["force_integree_lufs"]
        else:
            gain = cible - m["force_max_lufs"]
        volume = db(gain + VOIX_BRUTE - VOIX_REF)
        assert volume <= 1.0, (nom, volume)  # Remotion : un volume reste entre 0 et 1
        sous = gain - (5 if nom.startswith(TENUS) else 0)
        fiche["sons"][nom] = {"fichier": f"bruits/{nom}.wav", **m, "gain_db": round(gain, 1), "volume": round(volume, 2),
                              "gain_sous_voix_db": round(sous, 1), "volume_sous_voix": round(db(sous + VOIX_BRUTE - VOIX_REF), 2), "usage": usage}
        print(f"{nom:16s} {m['duree']:5.2f} s  pic {m['pic_dbtp']:6.1f}  fort {m['force_max_lufs']:6.1f}  gain {gain:6.1f} dB  volume {volume:.2f}"
              f"  centre {m['centre_hz']:5d} Hz  250-6k {m['part_250_6000']:.2f}  tél {m['perte_telephone_db']:5.1f}  note {m['note_tenue_ms']:4d} ms")
    (SORTIE / "bruits.json").write_text(json.dumps(fiche, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


# ---------------------------------------------------------------- contrôle par l'image

def _image_son(x, sr, titre, larg=640, haut=330):
    """Onde en haut, spectrogramme à fréquences logarithmiques en bas (60 Hz à 20 kHz), repères à 200, 1 000 et 6 000 Hz."""
    from PIL import Image, ImageDraw
    m = x.mean(axis=1) if x.ndim > 1 else x
    im = Image.new("RGB", (larg, haut), (16, 14, 32))
    d = ImageDraw.Draw(im)
    h_onde, y0 = 80, 18
    cols = np.array_split(m, larg)
    for i, c in enumerate(cols):
        if len(c):
            a, b = c.min(), c.max()
            d.line([(i, y0 + h_onde / 2 - b * h_onde / 2), (i, y0 + h_onde / 2 - a * h_onde / 2)], fill=(220, 202, 253))
    nper = 2048 if len(m) > sr * 0.5 else 1024
    pas = max(1, min(nper // 4, len(m) // larg))
    f, t, z = signal.stft(np.concatenate([m, np.zeros(nper)]), sr, nperseg=nper, noverlap=nper - pas)
    s = 20 * np.log10(np.abs(z) + 1e-9)
    s = np.clip((s - s.max() + 60) / 60, 0, 1)
    hs = haut - y0 - h_onde - 6
    fy = np.geomspace(20000, 60, hs)
    lignes = np.stack([s[np.argmin(np.abs(f - v))] for v in fy])
    ix = np.clip((np.arange(larg) * len(m) / larg / pas).astype(int), 0, s.shape[1] - 1)
    g = lignes[:, ix]
    rvb = np.stack([np.clip(g * 2.2, 0, 1), np.clip(g * 1.6 - 0.45, 0, 1), np.clip(0.25 + g * 0.5 - g**3 * 0.6, 0, 1) * (g > 0.02)], -1)
    im.paste(Image.fromarray((rvb * 255).astype(np.uint8)), (0, y0 + h_onde + 6))
    for v in (200, 1000, 6000):
        yy = y0 + h_onde + 6 + int(np.argmin(np.abs(fy - v)))
        d.line([(0, yy), (larg, yy)], fill=(90, 90, 120))
        d.text((2, yy - 11), f"{v}", fill=(160, 160, 190))
    d.text((3, 3), titre, fill=(255, 255, 255))
    return im


def controle(dossier, autres):
    from PIL import Image
    dossier = Path(dossier)
    dossier.mkdir(parents=True, exist_ok=True)
    fichiers = [SORTIE / f"{n}.wav" for n in BIBLIO] + [Path(a) for a in autres]
    vues = []
    for ch in fichiers:
        x, sr = sf.read(ch)
        m = mesures(x, sr)
        print(f"{ch.stem:16s} {m}")
        titre = f"{ch.stem}  {m['duree']} s  centre {m['centre_hz']} Hz  crete {m['crete_db']} dB  note {m['note_tenue_ms']} ms  tel {m['perte_telephone_db']} dB"
        vues.append(_image_son(x, sr, titre))
        if ch.stem in BOUCLES:  # la couture de la boucle : fin + début collés
            k = int(0.4 * sr)
            vues.append(_image_son(np.concatenate([x[-k:], x[:k]]), sr, f"{ch.stem} : couture (fin puis debut)"))
    for p in range(0, len(vues), 6):
        planche = Image.new("RGB", (1280, 990), (0, 0, 0))
        for j, v in enumerate(vues[p:p + 6]):
            planche.paste(v, (640 * (j % 2), 330 * (j // 2)))
        planche.save(dossier / f"planche-{p // 6 + 1:02d}.png")
    print("planches :", dossier)


# ---------------------------------------------------------------- essai avec une vraie voix

def essai(dossier, voix):
    """Enchaîne les voix à -14 LUFS, pose chaque famille de bruitages SUR la parole (le pire cas) et mesure ce qui reste."""
    dossier = Path(dossier)
    dossier.mkdir(parents=True, exist_ok=True)
    fiche = json.loads((SORTIE / "bruits.json").read_text(encoding="utf-8"))["sons"]
    cle = os.environ.get("ESSAI_GAIN", "gain_sous_voix_db")
    morceaux = []
    for v in voix:
        x, sr = sf.read(v)
        x = x.mean(axis=1) if x.ndim > 1 else x
        if sr != SR:
            x = signal.resample_poly(x, SR, sr)
        morceaux += [x, np.zeros(int(0.45 * SR))]
    mono = np.concatenate([np.zeros(int(0.8 * SR))] + morceaux)
    parole = np.stack([mono, mono], 1)
    parole *= db(VOIX_REF - force_integree(parole))
    mono = parole[:, 0]
    n = len(mono)
    bruits = np.zeros((n, 2))
    actif = np.sqrt(signal.sosfiltfilt(signal.butter(2, 20, fs=SR, output="sos"), mono**2).clip(0)) > db(-32)
    debuts = np.nonzero(actif[1:] & ~actif[:-1])[0] / SR
    # chaque son tombe 0,25 s après un début de phrase ou au milieu : en pleine parole
    ordre = [k for k in BIBLIO if k not in BOUCLES]
    instants = np.linspace(1.2, n / SR - 1.8, len(ordre))
    plan = []
    for nom, t in zip(ordre, instants):
        x, _ = sf.read(SORTIE / f"{nom}.wav")
        pose_a(bruits, x, t, db(fiche[nom][cle]))
        plan.append((nom, t, len(x) / SR))
    for nom in BOUCLES:
        x, _ = sf.read(SORTIE / f"{nom}.wav")
        boucle = np.tile(x, (n // len(x) + 1, 1))[:n] * db(fiche[nom]["gain_db"])
        if nom == "nuit":  # la nuit sur la seconde moitié seulement, avec fondu
            e = np.clip((np.arange(n) / SR - n / SR / 2) / 0.5, 0, 1) * np.clip((n / SR - np.arange(n) / SR) / 0.5, 0, 1)
            boucle *= e[:, None]
        bruits += boucle
    sf.write(dossier / "essai-voix-seule.wav", parole, SR, subtype="PCM_16")
    sf.write(dossier / "essai-bruits-seuls.wav", bruits, SR, subtype="PCM_16")
    melange = parole + bruits
    sf.write(dossier / "essai-melange.wav", melange, SR, subtype="PCM_16")
    print(f"mélange : {n / SR:.1f} s, voix {force_integree(parole):.1f} LUFS, bruits seuls {force_integree(bruits):.1f} LUFS, "
          f"ensemble {force_integree(melange):.1f} LUFS, pic {pic_vrai(melange):.1f} dBTP")
    print("débuts de phrase :", np.round(debuts, 2))

    # masquage : dans la bande de la parole (300 à 4 000 Hz), par tranches de 50 ms, et par tiers d'octave
    def niveau(x, bas, haut):
        y = filtre(x.mean(axis=1), bas, haut, 4)
        k = int(0.05 * SR)
        return 10 * np.log10((y[: len(y) // k * k].reshape(-1, k) ** 2).mean(1) + 1e-14)

    tiers = [(c / 2 ** (1 / 6), c * 2 ** (1 / 6)) for c in (400, 500, 630, 800, 1000, 1250, 1600, 2000, 2500, 3150, 4000)]
    pv, pb = niveau(parole, 300, 4000), niveau(bruits, 300, 4000)
    tv = np.stack([niveau(parole, a, b) for a, b in tiers])
    tb = np.stack([niveau(bruits, a, b) for a, b in tiers])
    plein = pv > np.percentile(pv, 90) - 15  # là où quelqu'un parle vraiment (pas les creux entre deux syllabes)
    print(f"{'son':16s} {'à':>5s}   voix moins bruit, 300-4k, en pleine parole : 1 tranche sur 10 sous / médiane (dB)   cases tiers d'octave couvertes")
    bilan = {}
    for nom, t, d in plan:
        a, b = int(t / 0.05), int((t + d) / 0.05) + 1
        parle = plein[a:b]
        if parle.sum() < 2:
            print(f"{nom:16s} {t:5.1f}   (tombe dans un silence)")
            continue
        ecart = (pv[a:b] - pb[a:b])[parle]
        # un tiers d'octave ne compte que si la voix y est vraiment présente à cet instant
        la = tv[:, a:b][:, parle] > tv.max() - 25
        couvert = ((tv[:, a:b] - tb[:, a:b])[:, parle][la] < 0).mean() if la.any() else 0.0
        bilan[nom] = {"dixieme_db": round(float(np.percentile(ecart, 10)), 1), "mediane_db": round(float(np.median(ecart)), 1), "cases_couvertes": round(float(couvert), 3)}
        print(f"{nom:16s} {t:5.1f}   {np.percentile(ecart, 10):6.1f} / {np.median(ecart):6.1f}     {couvert * 100:5.1f} %     ({parle.mean() * 100:3.0f} % du son sur de la parole)")
    (dossier / "essai-masquage.json").write_text(json.dumps(bilan, ensure_ascii=False, indent=1), encoding="utf-8")
    from PIL import Image
    k = int(6 * SR)
    for j, a in enumerate(range(0, n, k)):
        im = Image.new("RGB", (1280, 660))
        im.paste(_image_son(parole[a:a + k], SR, f"voix seule, {a / SR:.0f} s", 1280), (0, 0))
        im.paste(_image_son(melange[a:a + k], SR, "voix + bruitages : " + ", ".join(f"{p[0]} {p[1] - a / SR:.1f}" for p in plan if a / SR <= p[1] < (a + k) / SR), 1280), (0, 330))
        im.save(dossier / f"essai-{j + 1:02d}.png")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--controle":
        controle(sys.argv[2], sys.argv[3:])
    elif len(sys.argv) > 3 and sys.argv[1] == "--essai":
        essai(sys.argv[2], sys.argv[3:])
    else:
        fabrique()
