import sys, torchaudio
from faster_whisper import WhisperModel
m = WhisperModel("medium", device="cpu", compute_type="int8")
for f in sys.argv[1:]:
    w, sr = torchaudio.load(f); dur=w.shape[1]/sr; w = torchaudio.functional.resample(w.mean(0), sr, 16000).numpy()
    segs, _ = m.transcribe(w, language="fr", beam_size=5, word_timestamps=True)
    ws=[x for s in segs for x in s.words]
    print(f, round(dur,2), [(x.word.strip(), round(x.start,2), round(x.end,2)) for x in ws], flush=True)
