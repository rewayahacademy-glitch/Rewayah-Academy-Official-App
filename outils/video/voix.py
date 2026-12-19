"""Voix off claire. python voix.py "Texte" sortie.wav [directeur|chemin.wav|defaut] [vitesse] [fr|ar]
'directeur' (défaut) : voix clonée du directeur (accord du 19/12/2026), lue dans le dépôt privé
Hugging Face rewayah/voix-rewayah ; la clé est ajoutée par le proxy de la session.
Débit (directeur, 19/12/2026) : débit naturel de la voix (vitesse 1, pas de ralenti : il abîme les mots),
un morceau par membre de phrase (4 mots au moins), pause après chaque virgule et chaque point.
Contrôle : chaque morceau est réécouté (Whisper) et refait, jusqu'à 4 fois, s'il ne dit pas le texte."""
import difflib, os, re, subprocess, sys, tempfile, unicodedata
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import numpy as np, torch, torchaudio as ta
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
from faster_whisper import WhisperModel
texte, sortie = sys.argv[1], sys.argv[2]
ref = sys.argv[3] if len(sys.argv) > 3 else "directeur"
vitesse = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
langue = sys.argv[5] if len(sys.argv) > 5 else "fr"
dit = texte
for a, b in ((("Rewayah", "Riwaya"), ("Coran", "Corane")) if langue == "fr" else ()):  # prononciation vérifiée le 19/12/2026
    dit = dit.replace(a, b)
if ref == "directeur":
    from huggingface_hub import hf_hub_download
    ref = hf_hub_download("rewayah/voix-rewayah", "directeur/reference.wav", repo_type="dataset")
m = ChatterboxMultilingualTTS.from_pretrained(device="cpu")
wm = WhisperModel("small", device="cpu", compute_type="int8")
kw = {} if ref == "defaut" else {"audio_prompt_path": ref}
bruts = [x.strip() for x in re.findall(r"[^,;:.!?\u060c\u061b\u061f]+[,;:.!?\u060c\u061b\u061f]?", dit) if x.strip(" ,;:.!?\u060c\u061b\u061f")]
morceaux = []
for x in bruts:
    if morceaux and (len(morceaux[-1].split()) < 4 and morceaux[-1][-1] not in ".!?\u061f"):
        morceaux[-1] += " " + x
    else:
        morceaux.append(x)
def norme(s):
    s = unicodedata.normalize("NFD", s.lower().replace("corane", "coran").replace("riwaya", "rewaya"))
    return " ".join(re.sub(r"[^\w ]", " ", "".join(c for c in s if not unicodedata.combining(c))).split())
def rogne(w, seuil=0.02):
    i = (w[0].abs() > seuil).nonzero()
    return w if len(i) == 0 else w[:, max(0, i[0].item() - 480): i[-1].item() + 1200]
def ecoute(w):
    a = ta.functional.resample(w, m.sr, 16000)[0].numpy().astype(np.float32)
    return " ".join(s.text for s in wm.transcribe(a, language=langue)[0])
sons = []
for x in morceaux:
    meilleur, note = None, -1.0
    for essai in range(4):
        w = rogne(m.generate(x, language_id=langue, cfg_weight=0.5, exaggeration=0.5, **kw))
        n = difflib.SequenceMatcher(None, norme(x), norme(ecoute(w))).ratio()
        if n > note:
            meilleur, note = w, n
        if n >= 0.9:
            break
    print(f"{note:.2f} {x}", file=sys.stderr)
    sons += [meilleur, torch.zeros(1, int(m.sr * (0.55 if x[-1] in ".!?\u061f" else 0.25)))]
if vitesse == 1.0:
    ta.save(sortie, torch.cat(sons, dim=1), m.sr)
else:
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        ta.save(t.name, torch.cat(sons, dim=1), m.sr)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", t.name, "-af", f"atempo={vitesse}", sortie], check=True)
print(sortie)
