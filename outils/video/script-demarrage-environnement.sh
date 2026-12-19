#!/bin/bash
# Outils vidéo Rewayah (19/12/2026) : voix (Chatterbox), sous-titres (faster-whisper), animation (Remotion).
# Installés dans /opt/outils-video. Un échec n'empêche jamais la session de démarrer.
installer_video() {
  set -e
  D=/opt/outils-video
  mkdir -p "$D"
  [ -x "$D/.venv/bin/python" ] || python3 -m venv "$D/.venv"
  "$D/.venv/bin/pip" install -q --upgrade pip
  "$D/.venv/bin/pip" install -q torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu
  "$D/.venv/bin/pip" install -q chatterbox-tts==0.1.7 faster-whisper==1.2.1
  "$D/.venv/bin/python" -I -c "from chatterbox.mtl_tts import ChatterboxMultilingualTTS as C; C.from_pretrained(device='cpu')"
  "$D/.venv/bin/python" -I -c "from faster_whisper import WhisperModel as W; W('small', device='cpu', compute_type='int8')"
  if [ ! -d "$D/studio/node_modules" ]; then
    (cd "$D" && rm -rf studio && npx -y create-video@4.0.550 --yes --blank studio && cd studio && npm install --no-audit --no-fund)
  fi
  cat > "$D/voix.py" <<'PY'
"""Voix off pro. python voix.py "Texte" sortie.wav [directeur|chemin.wav|defaut] [fr|ar]
'directeur' : voix clonée du directeur (accord du 19/12/2026), dépôt privé Hugging Face rewayah/voix-rewayah.
Directeur, 19/12/2026 : débit et pauses naturels (rien d'ajouté), texte dit d'un seul tenant (coupé aux fins
de phrase au-delà de 250 signes), chaque morceau réécouté et refait (4 fois au plus) s'il ne dit pas le texte,
puis studio : bruit, égalisation, « s », compression, -16 LUFS, 48 kHz."""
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
DIT = {"fr": (("Rewayah", "Riwaya"), ("Coran", "Corane")),  # prononciation vérifiée le 19/12/2026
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
        w = rogne(m.generate(x, language_id=langue, cfg_weight=0.5, exaggeration=0.5, **kw))
        e = ta.functional.resample(w, m.sr, 16000)[0].numpy().astype(np.float32)
        n = difflib.SequenceMatcher(None, norme(x), norme(" ".join(s.text for s in wm.transcribe(e, language=langue)[0]))).ratio()
        meilleur, note = (w, n) if n > note else (meilleur, note)
        if n >= 0.9:
            break
    print(f"{note:.2f} {x}", file=sys.stderr)
    sons.append(meilleur)
STUDIO = ("highpass=f=75,afftdn=nf=-28:tn=1,equalizer=f=250:t=q:w=1.2:g=-2.5,equalizer=f=3500:t=q:w=1.5:g=2,"
          "equalizer=f=11000:t=h:w=0.7:g=1.5,deesser=i=0.35,acompressor=threshold=-20dB:ratio=3:attack=4:release=80:makeup=2,"
          "loudnorm=I=-16:TP=-1.5:LRA=7,aresample=48000")
with tempfile.NamedTemporaryFile(suffix=".wav") as t:
    ta.save(t.name, torch.cat(sons, dim=1), m.sr)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", t.name, "-af", STUDIO, "-ar", "48000", sortie], check=True)
print(sortie)
PY
  cat > "$D/sous_titres.py" <<'PY'
"""Sous-titres .srt. python sous_titres.py voix.wav sortie.srt (tout format lu par ffmpeg)."""
import subprocess, sys
import numpy as np
from faster_whisper import WhisperModel
pcm = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", sys.argv[1], "-ac", "1", "-ar", "16000", "-f", "s16le", "-"],
                     capture_output=True, check=True).stdout
a = np.frombuffer(pcm, np.int16).astype(np.float32) / 32768
segs, _ = WhisperModel("small", device="cpu", compute_type="int8").transcribe(a, language="fr")
def t(s):
    h, r = divmod(s, 3600); m, s = divmod(r, 60)
    return f"{int(h):02}:{int(m):02}:{s:06.3f}".replace(".", ",")
with open(sys.argv[2], "w", encoding="utf-8") as f:
    for i, s in enumerate(segs, 1):
        f.write(f"{i}\n{t(s.start)} --> {t(s.end)}\n{s.text.strip()}\n\n")
PY
  chmod -R a+rwX "$D"
  echo "Outils vidéo prêts dans $D"
}
( installer_video ) || echo "Outils vidéo : installation incomplète (la session démarre quand même)"
exit 0
