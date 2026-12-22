"""Mini-série animée : de nouvelles phrases dans la voix INVENTÉE d'un personnage (jamais la voix d'une personne). C'est ce qui garde le même timbre d'un épisode à l'autre.
Usage : /opt/outils-video/.venv-decrite/bin/python meme_voix.py <demandes.json> <dossier> [prises] [première graine]
demandes.json : [{"id", "texte", "ref": "prise.wav", "ref_texte": "ce que dit la prise"}] ; la prise de référence donne le timbre ET le ton : prendre un extrait qui a déjà l'émotion voulue.
Modèle : Qwen3-TTS 1.7B Base (licence Apache 2.0), sans carte graphique."""
import json, os, re, sys, time

os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

demandes, sortie = json.load(open(sys.argv[1], encoding="utf-8")), sys.argv[2]; prises = int(sys.argv[3]) if len(sys.argv) > 3 else 1; g0 = int(sys.argv[4]) if len(sys.argv) > 4 else 1
os.makedirs(sortie, exist_ok=True); torch.set_num_threads(int(os.environ.get("FILS", "4")))
m = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-Base", device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa"); vues = {}
for d in demandes:
    k = (d["ref"], d["ref_texte"])
    if k not in vues: vues[k] = m.create_voice_clone_prompt(ref_audio=d["ref"], ref_text=d["ref_texte"], x_vector_only_mode=False)
    borne = 1.5 + len(re.findall(r"\w+", d["texte"])) * 0.62 + d["texte"].count("…") * 1.35
    for n in range(g0, g0 + prises):
        torch.manual_seed(100 * n + 7); t = time.time(); son, hz = m.generate_voice_clone(text=d["texte"], language="French", voice_clone_prompt=vues[k], max_new_tokens=int(borne * 12.5)); s = len(son[0]) / hz
        sf.write(f"{sortie}/{d['id']}.p{n:02d}.wav", son[0], hz); print(d["id"], f"p{n:02d}", f"{s:.1f} s de voix en {time.time() - t:.0f} s", "PERDUE" if s > borne - 0.3 else "", flush=True)
print("MEME_VOIX_OK")
