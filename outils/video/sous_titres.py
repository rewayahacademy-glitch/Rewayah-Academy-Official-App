"""Sous-titres .srt d'une voix off avec faster-whisper (gratuit, local).
Usage : python -I sous_titres.py voix.wav sortie.srt   (wav mono 16 kHz : ffmpeg -i x -ac 1 -ar 16000 voix.wav)"""
import sys, wave
import numpy as np
from faster_whisper import WhisperModel

w = wave.open(sys.argv[1])
a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
segs, _ = WhisperModel("small", device="cpu", compute_type="int8").transcribe(a, language="fr", word_timestamps=True)

def t(s):
    h, r = divmod(s, 3600); m, s = divmod(r, 60)
    return f"{int(h):02}:{int(m):02}:{s:06.3f}".replace(".", ",")

with open(sys.argv[2], "w", encoding="utf-8") as f:
    for i, s in enumerate(segs, 1):
        f.write(f"{i}\n{t(s.start)} --> {t(s.end)}\n{s.text.strip()}\n\n")
