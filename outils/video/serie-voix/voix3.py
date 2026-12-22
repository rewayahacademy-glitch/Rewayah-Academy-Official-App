"""Voix off pro. python voix.py "Texte" sortie.wav [directeur|chemin.wav|defaut] [fr|ar]
'directeur' : voix clonée du directeur (accord du 19/12/2026), dépôt privé Hugging Face rewayah/voix-rewayah.
Directeur, 19/12/2026 : débit et pauses naturels (rien d'ajouté), texte dit d'un seul tenant (coupé aux fins
de phrase au-delà de 250 signes), chaque morceau réécouté et refait (4 fois au plus) s'il ne dit pas le texte,
puis studio : bruit, égalisation, « s », compression, -16 LUFS, 48 kHz."""
import os
import difflib, os, re, subprocess, sys, tempfile, unicodedata
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import numpy as np, torch, torchaudio as ta
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
from faster_whisper import WhisperModel
a = sys.argv + ["directeur", "fr"][len(sys.argv) - 3:] if len(sys.argv) < 5 else sys.argv
texte, sortie, ref, langue = a[1], a[2], a[3], a[4]
NOM = "\u0623\u0643\u0627\u062f\u064a\u0645\u064a\u0629 \u0627\u0644\u0631\u0648\u0627\u064a\u0629"  # nom arabe (M-27)
DIT_AR = ("\u0623\u064e\u0643\u064e\u0627\u062f\u0650\u064a\u0645\u0650\u064a\u0651\u064e\u0629\u064f "
          "\u0627\u0644\u0631\u0651\u0650\u0648\u064e\u0627\u064a\u064e\u0629")  # akademiyyatou Rriwaayah
DIT = {"fr": (("Rewayah", "Riwaya"),),  # « Coran » s'écrit dans le texte tel qu'il doit être dit (21/12/2026)
       "ar": ((NOM, DIT_AR), (NOM.replace("\u0627\u0644\u0631", "\u0631"), DIT_AR))}
if langue == "ar" and sum("\u064b" <= c <= "\u0652" for c in texte) < 0.5 * sum("\u0621" <= c <= "\u064a" for c in texte):
    print("ATTENTION : texte arabe sans harakats complètes (directeur, 19/12/2026 : tout vocaliser).", file=sys.stderr)
for x, y in DIT.get(langue, ()):
    texte = texte.replace(x, y)
if ref == "directeur":
    from huggingface_hub import hf_hub_download
    ref = hf_hub_download("rewayah/voix-rewayah", "directeur/reference.wav", repo_type="dataset")
m = ChatterboxMultilingualTTS.from_pretrained(device="cpu")
wm = WhisperModel("small", device="cpu", compute_type="int8")
kw = {} if ref == "defaut" else {"audio_prompt_path": ref}
morceaux = []
for p in re.findall(r"[^.!?\u061f]+[.!?\u061f]*", texte):
    if morceaux and len(morceaux[-1]) + len(p) <= 250:
        morceaux[-1] += p
    elif p.strip():
        morceaux.append(p)
def norme(s):
    s = unicodedata.normalize("NFD", s.lower().replace("corane", "coran").replace("riwaya", "rewaya"))
    return " ".join(re.sub(r"[^\w ]", " ", "".join(c for c in s if not unicodedata.combining(c))).split())
def rogne(w):
    i = (w[0].abs() > 0.015).nonzero()
    return w if len(i) == 0 else w[:, max(0, i[0].item() - 1200): i[-1].item() + 4800]
sons = []
for x in (s.strip() for s in morceaux if s.strip()):
    meilleur, note = None, -1.0
    for essai in range(4):
        w = rogne(m.generate(x, language_id=langue, cfg_weight=float(os.environ.get("CFG","0.5")), exaggeration=float(os.environ.get("EXAG","0.5")), temperature=float(os.environ.get("TEMPERA","0.8")), **kw))
        e = ta.functional.resample(w, m.sr, 16000)[0].numpy().astype(np.float32)
        n = difflib.SequenceMatcher(None, norme(x), norme(" ".join(s.text for s in wm.transcribe(e, language=langue)[0]))).ratio()
        meilleur, note = (w, n) if n > note else (meilleur, note)
        if n >= 0.9:
            break
    print(f"{note:.2f} {x}", file=sys.stderr)
    sons.append(meilleur)
STUDIO_LOURD = ("highpass=f=75,afftdn=nf=-28:tn=1,equalizer=f=250:t=q:w=1.2:g=-2.5,equalizer=f=3500:t=q:w=1.5:g=2,"
          "equalizer=f=11000:t=h:w=0.7:g=1.5,deesser=i=0.35,acompressor=threshold=-20dB:ratio=3:attack=4:release=80:makeup=2,"
          "loudnorm=I=-16:TP=-1.5:LRA=7,aresample=48000")
STUDIO = STUDIO_LOURD if os.environ.get("LEGER")!="1" else ("highpass=f=60,equalizer=f=200:t=q:w=1:g=1.5,equalizer=f=3000:t=q:w=1.5:g=1,"
          "acompressor=threshold=-18dB:ratio=2:attack=10:release=150:makeup=1,loudnorm=I=-16:TP=-1.5:LRA=9,aresample=48000")
with tempfile.NamedTemporaryFile(suffix=".wav") as t:
    ta.save(t.name, torch.cat(sons, dim=1), m.sr)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", t.name, "-af", STUDIO, "-ar", "48000", sortie], check=True)
print(sortie)
