"""Mini-série animée : écoute à la machine, sur cette machine (rien ne sort). Whisper large-v3 turbo, licence MIT. Le petit modèle se trompe sur les mots courts ; celui-ci non.
Usage : python oreille.py <son.wav> [autre.wav …]      (avec /opt/outils-video/.venv)
Une prise courte : ce qu'elle dit, sa durée, sa hauteur (Hz, et l'étendue). Un film entier (plus de 12 s) : chaque phrase avec ses instants. Ce n'est pas une oreille humaine : le ton, l'émotion et la beauté d'une voix ne sont jamais jugés ici."""
import os, sys, warnings

warnings.filterwarnings("ignore"); os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import librosa, numpy as np, soundfile as sf
from faster_whisper import WhisperModel

m = WhisperModel("turbo", device="cpu", compute_type="int8", cpu_threads=int(os.environ.get("FILS", "4")))
for f in sys.argv[1:]:
    x, sr = sf.read(f); x = x.mean(1) if x.ndim > 1 else x; y = librosa.resample(x.astype(np.float32), orig_sr=sr, target_sr=16000); long = len(y) > 12 * 16000
    z = y if long else np.concatenate([np.zeros(4800, np.float32), y / max(1e-4, abs(y).max()) * 0.7, np.zeros(12800, np.float32)])
    seg = list(m.transcribe(z, language="fr", vad_filter=False, condition_on_previous_text=False, beam_size=5)[0])
    if long:
        print(f); [print(f"{s.start:6.1f} {s.end:6.1f} {s.text}", flush=True) for s in seg]; continue
    e = librosa.feature.rms(y=y, frame_length=640, hop_length=160)[0]; h = librosa.yin(y, fmin=70, fmax=420, sr=16000, frame_length=1024, hop_length=160); n = min(len(e), len(h)); v = h[:n][(e[:n] > e.max() * 0.2) & (h[:n] > 75) & (h[:n] < 410)]; v = v if len(v) else np.array([0.0])
    print(f"{'/'.join(f.split('/')[-2:]):20s} {len(y) / 16000:4.1f} s  {np.median(v):4.0f} Hz ({np.percentile(v, 10):3.0f} à {np.percentile(v, 90):3.0f})  {' '.join(s.text.strip() for s in seg)}", flush=True)
