"""Cale chaque mot des paroles (ablutions, prière) sur la voix du lecteur : quand il dit le mot, le mot s'allume.

Usage : python voix/caler_paroles.py <dossier de la page>      (après voix/lecteur.py)
Lit   : moteur/paroles.ts (le texte), <page>/lecteur/paroles.mp4      Écrit : lecons/lecteur-mesures.json, « mots » : [début, fin] de chaque mot
C'est un repère de temps, rien ici ne juge une récitation."""
import json, os, re, subprocess, sys, numpy as np, torch
from transformers import Wav2Vec2ForCTC
from huggingface_hub import snapshot_download
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI); import caler_coran as K
R = snapshot_download("facebook/wav2vec2-lv-60-espeak-cv-ft", local_files_only=bool(os.environ.get("HORS_LIGNE"))); K.V = json.load(open(R + "/vocab.json")); m = Wav2Vec2ForCTC.from_pretrained(R).eval()
P = dict(re.findall(r'^  (\w+): \{ ar: "([^"]+)"', open(f"{ICI}/../moteur/paroles.ts", encoding="utf-8").read(), re.M)); f = f"{ICI}/../lecons/lecteur-mesures.json"; J = json.load(open(f)); S = J["paroles"]["sons"]; J["paroles"]["mots"] = {}
for n, ar in P.items():
    if f"p-{n}" not in S: continue
    t, d = S[f"p-{n}"][:2]; x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-ss", str(t), "-t", str(d), "-i", f"{sys.argv[1]}/{J['paroles']['fichier']}", "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()
    y = np.concatenate([np.zeros(4800, np.float32), x, np.zeros(4800, np.float32)]); y = (y - y.mean()) / (y.std() + 1e-7)
    with torch.no_grad(): E = K.entend(torch.log_softmax(m(torch.tensor(y)[None]).logits[0], -1).numpy())
    # Les signes de cette écriture ordinaire se lisent comme ceux du Mushaf ; la virgule marque une pause, elle ne se dit pas.
    M = [w.replace("،", "") for w in ar.split()]; W, note = K.caler(E, [M])[0]; h = 160; e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); v = np.flatnonzero(e > e.max() * .06)
    W = [[max(0, a * .02 - .3), min(d, b * .02 - .3)] for a, b in W]; W[0][0] = min(W[0][0], v[0] * .01); W[-1][1] = max(W[-1][1], (v[-1] + 1) * .01)
    J["paroles"]["mots"][f"p-{n}"] = [[round(float(a), 2), round(float(b), 2)] for a, b in W]; print(n.ljust(12), "note", round(note, 2), " ".join(f"{a:.2f}" for a, _ in W), "| fin", round(W[-1][1], 2), "sur", d, flush=True)
json.dump(J, open(f, "w"), separators=(",", ":"))
