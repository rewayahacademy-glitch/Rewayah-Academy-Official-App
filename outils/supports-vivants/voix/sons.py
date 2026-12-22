"""Vérifie les sons qu'une machine rate : dans une phrase française, « three » devient « tri », et l'élève apprendrait le mauvais son.

Usage : python sons.py <dossier des répliques> <repliques.json> e2 a1 …      (atelier.sh mesurer l'appelle, après la coupe)
Chaque réplique qui porte `son` (« θ », le début de three : le son de la lettre aux trois points) est réécoutée, prise par prise, par un
modèle qui rend des sons et non des mots. La prise où le son est le plus net est imposée (force.json, lu par choisir.py). Aucune prise à
0,80 : la réplique sort en « SON RATÉ » et se réenregistre, elle ne se publie pas.
"""
import glob, json, os, sys, warnings
warnings.filterwarnings("ignore"); os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000"); os.environ.setdefault("DISABLE_SAFETENSORS_CONVERSION", "1")
D, R, S = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8")), sys.argv[3:]
TEXTES = os.path.join(D, "../studio/src/pubs/serie2/textes/")
lignes = {v: [l for l in json.load(open(f"{TEXTES}{v}.json", encoding="utf-8"))["lignes"] if l.get("son")] for v in S}
if not any(lignes.values()): sys.exit()
import soundfile as sf, torch, torchaudio as ta
from huggingface_hub import hf_hub_download
from transformers import Wav2Vec2FeatureExtractor, Wav2Vec2ForCTC
M = "facebook/wav2vec2-lv-60-espeak-cv-ft"; voc = json.load(open(hf_hub_download(M, "vocab.json"))); inv = {v: k for k, v in voc.items()}
fe, m = Wav2Vec2FeatureExtractor.from_pretrained(M), Wav2Vec2ForCTC.from_pretrained(M).eval()

def ecoute(f, son):
    x, sr = sf.read(f, always_2d=True); x = ta.functional.resample(torch.tensor(x.mean(1), dtype=torch.float32), sr, 16000)
    with torch.inference_mode(): p = m(fe(x.numpy(), sampling_rate=16000, return_tensors="pt").input_values).logits[0].softmax(-1)
    ids, suite, a = p.argmax(-1).tolist(), [], None
    for i in ids:
        if i != a and i != voc["<pad>"]: suite.append(inv[i])
        a = i
    return float(p[:, voc[son]].max()), " ".join(suite)

for v, L in lignes.items():
    if not L: continue
    f = f"{D}/{v}/force.json"; F = json.load(open(f)) if os.path.exists(f) else {}
    for l in L:
        N = sorted(((*ecoute(x, l["son"]), os.path.basename(x).split(".")[1]) for x in glob.glob(f"{D}/{v}/{l['id']}.p*.wav")), reverse=True)
        n, s, p = N[0]; F[l["id"]] = p; print(f"{'SON JUSTE' if n >= 0.8 else 'SON RATÉ '} {v} {l['id']} prise {p} : {l['son']} {n:.2f} ; entendu {s}", flush=True)
    json.dump(F, open(f, "w"))
