"""Le son de studio des répliques d'un dialogue, sans aplatir le jeu.

Usage : python studio_voix.py <texte.json> <dossier des répliques converties> <choix.json> <sortie>
<choix.json> : {"d1": "d1.d2p02.wav", …}
Même traitement pour toute une voix (graves nettoyés, chaleur, présence, compression douce, une petite pièce commune), puis un volume : la voix entière
est à -16 LUFS et chaque réplique garde la moitié de son écart naturel (une phrase dite tout bas reste plus basse que les
autres, sans se perdre). Ancienne méthode : chaque phrase au même volume, ce qui rendait le dialogue mécanique.
"""
import json, os, subprocess, sys
import numpy as np, soundfile as sf

texte_f, conv, choix_f, sortie = sys.argv[1:5]
os.makedirs(sortie, exist_ok=True)
lignes = [l for l in json.load(open(texte_f, encoding="utf-8"))["lignes"] if not l.get("muet")]; choix = json.load(open(choix_f))
CHAINE = ("highpass=f=65,equalizer=f=180:t=q:w=1:g=1.5,equalizer=f=3200:t=q:w=1.4:g=1.2,equalizer=f=8500:t=q:w=1.2:g=1,"
          "acompressor=threshold=-20dB:ratio=1.8:attack=12:release=160:makeup=1,aresample=48000")


def piece(sr):
    """La même petite pièce pour les deux voix (0,22 s, très bas) : on les sent au même endroit, sans entendre d'écho."""
    n = int(0.24 * sr); r = np.random.default_rng(6).standard_normal(n) * np.exp(-6.9 * np.arange(n) / (0.22 * sr))
    f = np.fft.rfft(r); h = np.fft.rfftfreq(n, 1 / sr); f *= np.clip((h - 180) / 140, 0, 1) * 1 / (1 + (h / 4200) ** 4) ** 0.5
    r = np.fft.irfft(f, n); r[: int(0.006 * sr)] = 0
    return r / np.sqrt(np.sum(r ** 2))


def avec_piece(y, sr, db=-24.0):
    from scipy.signal import fftconvolve
    return y + fftconvolve(y, piece(sr))[: len(y)] * 10 ** (db / 20)


force = {}
for l in lignes:
    src = f"{conv}/{choix[l['id']]}"
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", src, "-af", CHAINE, "-ac", "1", f"{sortie}/{l['id']}.brut.wav"], check=True)
    y, sr = sf.read(f"{sortie}/{l['id']}.brut.wav")
    pas = sr // 50; e = np.array([np.mean(y[i:i + pas] ** 2) for i in range(0, len(y) - pas, pas)]) + 1e-12
    force[l["id"]] = 10 * np.log10(np.mean(e[e > e.max() * 0.02]))  # la parole seulement, pas les silences
for q in "kb":
    ids = [l["id"] for l in lignes if l["qui"] == q]
    if not ids: continue
    m = float(np.mean([force[i] for i in ids]))
    for i in ids:
        # -17 dB de parole = environ -16 LUFS avec les silences d'une réplique.
        g = (-17.0 - m) + 0.5 * float(np.clip(m - force[i], -6, 6))
        y, sr = sf.read(f"{sortie}/{i}.brut.wav"); y = avec_piece(y, sr) * 10 ** (g / 20)
        # Un écrêteur doux au-dessus de -3 dB : jamais de pic cassé.
        s = 0.708; y = np.where(np.abs(y) > s, np.sign(y) * (s + (1 - s) * np.tanh((np.abs(y) - s) / (1 - s))), y)
        sf.write(f"{sortie}/{i}.wav", y, sr, subtype="PCM_16"); os.remove(f"{sortie}/{i}.brut.wav")
        print(f"{i} {force[i]:6.1f} dB -> {g:+5.1f} dB, pic {20 * np.log10(np.abs(y).max()):5.1f}")
print("STUDIO_OK", sortie)
