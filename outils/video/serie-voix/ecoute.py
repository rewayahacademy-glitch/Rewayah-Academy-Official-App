import sys, torchaudio
from faster_whisper import WhisperModel
m = WhisperModel("medium", device="cpu", compute_type="int8")
for f in sys.argv[1:]:
    w, sr = torchaudio.load(f); w = torchaudio.functional.resample(w.mean(0), sr, 16000).numpy()
    segs, _ = m.transcribe(w, language="fr", beam_size=5)
    print(f, "|", " ".join(s.text.strip() for s in segs), flush=True)
