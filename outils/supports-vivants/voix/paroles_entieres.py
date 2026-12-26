"""Les paroles lues là où elles sont publiées (archive.org, domaine public) : l'application prend le petit fichier entier et n'en joue que la parole. Rien
n'est copié ni coupé (moteur/passage.ts, moteur/sons.ts).

Usage : python voix/paroles_entieres.py <dossier des fichiers, tels que publiés>      (Hisn al-Muslim, Hamad ad-Durayhim : 12.mp3, 13.mp3…)
Lit    : moteur/paroles.ts (le texte), EXTRAITS ci-dessous      Écrit : lecons/paroles-entieres.json, des nombres seulement
1. Le fichier a un débit constant : l'octet dit l'instant.  2. Chaque mot est calé sur la voix (le même programme que pour le Coran), et comparé, quand il
existe, au calage déjà fait sur la version nettoyée.  3. Une force pour chaque parole : elles s'entendent toutes au même niveau. Un enseignant écoute."""
import json, os, re, subprocess, sys, importlib.util
import numpy as np, torch
from transformers import Wav2Vec2ForCTC
from huggingface_hub import snapshot_download
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI); import caler_coran as K
SRC = sys.argv[1]; OU = "https://archive.org/download/mp3-smart-muzakir/"
# Où la parole commence et finit dans son fichier, en secondes (avant : l'annonce du titre ; après : rien).
EXTRAITS = {"bismillah": ("12.mp3", 5.5, 6.75), "attestation": ("13.mp3", 7.32, 16.98), "tawwabin": ("14.mp3", 1.15, 6.78),
            "takbir": ("206.mp3", 30.98, 32.2), "ruku": ("33.mp3", 5.34, 7.72), "leve": ("38.mp3", 5.44, 7.65), "louange": ("39.mp3", 0.3, 2.5), "sujud": ("41.mp3", 4.9, 7.25), "pardon": ("48.mp3", 7.06, 8.45)}

# Une voix publiée trop sourde : de combien de décibels l'application relève ses aigus, au moment de la jouer (le fichier ne change pas).
AIGUS = {"takbir": 9}
def images(f):
    """L'octet de la première image, le débit, les échantillons ; et la preuve que rien ne change d'une image à l'autre."""
    b = open(f, "rb").read(); i = 10 + ((b[6] & 127) << 21 | (b[7] & 127) << 14 | (b[8] & 127) << 7 | (b[9] & 127)) if b[:3] == b"ID3" else 0
    while not (b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0): i += 1
    if any(x in b[i:i + 200] for x in (b"Xing", b"Info", b"VBRI")): e0 = None
    h, vus = i, set()
    while i + 4 < len(b) and b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0:
        v = (b[i + 1] >> 3) & 3; d = ([0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320] if v == 3 else [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160])[b[i + 2] >> 4] * 1000; e = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}[v][(b[i + 2] >> 2) & 3]; m = 1152 if v == 3 else 576
        vus.add((d, e, m)); i += m // 8 * d // e + ((b[i + 2] >> 1) & 1)
    if len(vus) != 1 or len(b) - i > 200: sys.exit(f"ARRÊT : {f} n'a pas un débit constant, {vus}, reste {len(b) - i}")
    d, e, m = vus.pop(); return {"o": len(b), "h": h, "d": d, "e": e, "n": m}, any(x in b[h:h + 200] for x in (b"Xing", b"Info", b"VBRI"))
def lis(f, a, b, sr): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32)[int(a * sr):int(b * sr)].copy()
def force(x):
    h = int(.03 * 44100); e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); return float(np.sqrt((e[e > e.max() * .16] ** 2).mean()))

R = snapshot_download("facebook/wav2vec2-lv-60-espeak-cv-ft", local_files_only=bool(os.environ.get("HORS_LIGNE"))); K.V = json.load(open(R + "/vocab.json")); m = Wav2Vec2ForCTC.from_pretrained(R).eval()
P = dict(re.findall(r'^  (\w+): \{ ar: "([^"]+)"', open(f"{ICI}/../moteur/paroles.ts", encoding="utf-8").read(), re.M)); avant = json.load(open(f"{ICI}/../lecons/lecteur-mesures.json"))["paroles"].get("mots", {}); S = {}
for n, (f, a, b) in EXTRAITS.items():
    F, entete = images(f"{SRC}/{f}"); x = lis(f"{SRC}/{f}", a, b, 16000); y = np.concatenate([np.zeros(4800, np.float32), x, np.zeros(4800, np.float32)]); y = (y - y.mean()) / (y.std() + 1e-7)
    with torch.no_grad(): E = K.entend(torch.log_softmax(m(torch.tensor(y)[None]).logits[0], -1).numpy())
    M = [w.replace("،", "") for w in P[n].split()]; W, note = K.caler(E, [M])[0]; h = 160; e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); v = np.flatnonzero(e > e.max() * .06); d = b - a
    W = [[max(0, p * .02 - .3), min(d, q * .02 - .3)] for p, q in W]; W[0][0] = min(W[0][0], v[0] * .01); W[-1][1] = max(W[-1][1], (v[-1] + 1) * .01); z = lis(f"{SRC}/{f}", a, b, 44100); g = min(.13 / force(z), .95 / float(np.abs(z).max()))
    # Le premier calage, fait sur la version nettoyée, est plus sûr au bord d'un silence : on le garde quand les deux sont d'accord.
    V = avant.get(f"p-{n}", []); neuf = [p for p, _ in W]
    if len(V) == len(W) and max(abs(p[0] - q[0]) for p, q in zip(W, V)) < .25: W = V
    S[f"p-{n}"] = {"u": f, "f": F, "a": a, "b": b, "g": round(g, 2), **({"h": AIGUS[n]} if n in AIGUS else {}), "mots": [[round(float(p), 2), round(float(q), 2)] for p, q in W]}
    ecart = [round(p - q[0], 2) for p, q in zip(neuf, V)]; print(n.ljust(12), F, "entête" if entete else "", "note", round(note, 2), "force", round(g, 2), "\n   ", " ".join(f"{w}@{p:.2f}" for w, (p, _) in zip(M, W)), "| fin", round(W[-1][1], 2), "sur", round(d, 2), "| écart avec le premier calage", ecart)
json.dump({"ou": OU, "source": "hisn", "paroles": S}, open(f"{ICI}/../lecons/paroles-entieres.json", "w"), ensure_ascii=False, separators=(",", ":"))
