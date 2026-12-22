"""Mini-série animée : enregistre des voix inventées (Qwen3-TTS VoiceDesign, licence Apache 2.0), sans qu'une prise puisse s'éterniser.
Usage : /opt/outils-video/.venv-decrite/bin/python enregistrer.py <essais.json> <dossier> [prises] [première graine]
Même fichier d'essais que `serie-voix/voix_decrite.py`, dont ce script est la copie : [{"id", "voix", "jeu", "texte"}]. La durée est bornée d'après le nombre de mots et de silences ;
une prise qui touche la borne est signalée (elle s'est perdue, on ne la garde pas)."""
import json, os, re, sys, time

os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

essais, sortie = json.load(open(sys.argv[1], encoding="utf-8")), sys.argv[2]; prises = int(sys.argv[3]) if len(sys.argv) > 3 else 1; g0 = int(sys.argv[4]) if len(sys.argv) > 4 else 1
os.makedirs(sortie, exist_ok=True); torch.set_num_threads(int(os.environ.get("FILS", "4")))
m = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa")
for e in essais:
    borne = 1.5 + len(re.findall(r"\w+", e["texte"])) * 0.62 + e["texte"].count("…") * 1.35
    for n in range(g0, g0 + prises):
        torch.manual_seed(100 * n + 7); t = time.time()
        son, hz = m.generate_voice_design(text=e["texte"], language="French", instruct=(e["voix"] + " " + e.get("jeu", "")).strip(), max_new_tokens=int(borne * 12.5)); d = len(son[0]) / hz
        sf.write(f"{sortie}/{e['id']}.p{n:02d}.wav", son[0], hz); print(e["id"], f"p{n:02d}", f"{d:.1f} s de voix en {time.time() - t:.0f} s", "PERDUE" if d > borne - 0.3 else "", flush=True)
print("VOIX_DECRITES_OK")
