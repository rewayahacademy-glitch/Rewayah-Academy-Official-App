"""Une voix inventée d'après une description, pour un personnage qui n'a pas encore la sienne (une grand-mère, un adolescent…).
Aucune personne n'est copiée. Modèle : Qwen3-TTS 1.7B VoiceDesign (licence Apache 2.0, dix langues dont le français), sans carte graphique.

Installer (une minute, à part) :
  uv venv -q --python 3.12 /opt/outils-video/.venv-decrite
  uv pip install -q --python /opt/outils-video/.venv-decrite/bin/python --index-strategy unsafe-best-match \
    --extra-index-url https://download.pytorch.org/whl/cpu "torch==2.6.0+cpu" "torchaudio==2.6.0+cpu" qwen-tts soundfile
Usage : /opt/outils-video/.venv-decrite/bin/python voix_decrite.py <essais.json> <dossier> [prises]
  essais.json : [{"id": "maman1", "voix": "description de la voix, en anglais", "texte": "la phrase, en français", "jeu": "l'intention, en anglais"}]

À savoir : la voix change un peu d'une phrase à l'autre, même avec la même description. Pour un personnage qu'on suit, choisir UNE prise, puis s'en servir
comme modèle de voix dans `dialogue.py` : le personnage garde alors le même timbre. Jamais une voix au timbre d'une vraie personne, jamais de changement de hauteur."""
import json, os, sys, time

os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import soundfile as sf
import torch
from qwen_tts import Qwen3TTSModel

essais, sortie = json.load(open(sys.argv[1])), sys.argv[2]
prises = int(sys.argv[3]) if len(sys.argv) > 3 else 1
os.makedirs(sortie, exist_ok=True)
torch.set_num_threads(int(os.environ.get("FILS", "4")))
t = time.time()
modele = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa")
print("modèle chargé en", round(time.time() - t), "s", flush=True)
for e in essais:
    for n in range(1, prises + 1):
        torch.manual_seed(100 * n + 7)
        t = time.time()
        son, hz = modele.generate_voice_design(text=e["texte"], language="French", instruct=(e["voix"] + " " + e.get("jeu", "")).strip())
        sf.write(f"{sortie}/{e['id']}.p{n:02d}.wav", son[0], hz)
        print(e["id"], f"p{n:02d}", round(len(son[0]) / hz, 1), "s de voix en", round(time.time() - t), "s", flush=True)
print("VOIX_DECRITES_OK")
