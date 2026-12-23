"""Mini-série animée : écoute SON PAR SON, sur cette machine (rien ne sort). `oreille.py` écoute les mots et corrige de lui-même une faute de prononciation ; ici, la
machine écrit les sons qu'elle entend, et on les compare à ceux d'un francophone (eSpeak NG). À passer sur toutes les prises AVANT de choisir, surtout l'adresse et la dernière phrase.
Usage : python oreille_sons.py "La phrase, telle qu'on la donne à la voix." prise1.wav [prise2.wav …]      (avec /opt/outils-video/.venv)
        python oreille_sons.py --entre "p w ɛ̃ k ɔ m" "p ɔ n k ɔ m" prise.wav 2.2 2.9                       (laquelle de ces façons de dire entend-on entre ces deux instants ?)
Affiche, de la prise la plus nette à la moins nette : un écart (0 : parfait ; sous 0,6 : net ; au-dessus de 1 : à écouter), les sons entendus, puis ceux qui manquent ou changent, avec leur instant.
Ce qui n'est pas une faute, c'est le français parlé : le « e » muet qui tombe, le « l » de « il » devant une consonne, un « r » final soufflé, « on n'dit pas ». La voix de Bilal dit « comme » presque « camme ».
Ce n'est pas une oreille humaine. Modèle libre : facebook/wav2vec2-lv-60-espeak-cv-ft (Apache 2.0, 1,2 Go, téléchargé une seule fois). Une fois aussi : apt-get install espeak-ng."""
import json, os, re, subprocess, sys, warnings

warnings.filterwarnings("ignore"); os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000"); os.environ["TRANSFORMERS_VERBOSITY"] = "error"; os.environ["HF_HUB_DISABLE_PROGRESS_BARS"] = "1"; os.environ["DISABLE_SAFETENSORS_CONVERSION"] = "1"
import librosa, numpy as np, soundfile as sf, torch
from huggingface_hub import hf_hub_download
from transformers import Wav2Vec2ForCTC
from transformers.utils import logging as bavard

bavard.disable_progress_bar(); torch.set_num_threads(int(os.environ.get("FILS", "4")))
N, PAS = "facebook/wav2vec2-lv-60-espeak-cv-ft", 0.02
DIRE = (("Rewayah", "rioiya"), ("Riwaya", "rioiya"), ("academy", "académie"), ("point com.", "point comme."))  # l'adresse, écrite pour qu'eSpeak la lise en français
SONS = json.load(open(hf_hub_download(N, "vocab.json"))); NOM = {v: k for k, v in SONS.items()}; VIDE = SONS["<pad>"]
oreille = Wav2Vec2ForCTC.from_pretrained(N, use_safetensors=False).eval()


def ecoute(f):
    """Les sons entendus (son, instant, certitude) et la table complète, un rang toutes les 20 millisecondes."""
    x, sr = sf.read(f); x = x.mean(1) if x.ndim > 1 else x; y = librosa.resample(x.astype(np.float32), orig_sr=sr, target_sr=16000); y = (y - y.mean()) / (y.std() + 1e-7)
    with torch.inference_mode(): T = torch.log_softmax(oreille(torch.tensor(y)[None]).logits[0], -1)
    dit, avant = [], None
    for i, k in enumerate(T.argmax(-1).tolist()):
        if k != avant and not NOM[k].startswith("<"): dit.append((NOM[k], i * PAS, float(T[i, k].exp())))
        avant = k
    return dit, T


def attendu(phrase):
    for a, b in DIRE: phrase = phrase.replace(a, b)
    s = subprocess.run(["espeak-ng", "-v", "fr", "-q", "--ipa=1", "--sep= ", phrase], capture_output=True, text=True, check=True).stdout
    return [p for p in re.sub(r"\([a-z-]+\)|[ˈˌ\-]", "", s).split() if p in SONS]


def ecart(T, sons):
    """Combien il est coûteux d'entendre exactement ces sons, dans cet ordre."""
    c = [SONS[p] for p in sons]
    return float(torch.nn.functional.ctc_loss(T[:, None], torch.tensor([c]), torch.tensor([T.shape[0]]), torch.tensor([len(c)]), blank=VIDE, reduction="sum"))


def meme(a, b):
    n = lambda p: p.replace("ː", "").replace("ɹ", "ʁ").replace("r", "ʁ").replace("ɔ", "o").replace("ɛ̃", "œ̃").replace("ɑ̃", "ã").replace("ɛ", "e").replace("ø", "œ")
    return n(a) == n(b)


def differences(A, B):
    D = np.zeros((len(A) + 1, len(B) + 1)); D[:, 0] = range(len(A) + 1); D[0] = range(len(B) + 1)
    for i in range(1, len(A) + 1):
        for j in range(1, len(B) + 1): D[i, j] = min(D[i - 1, j] + 1, D[i, j - 1] + 1, D[i - 1, j - 1] + (not meme(A[i - 1], B[j - 1][0])))
    i, j, o = len(A), len(B), []
    while i or j:
        if i and j and D[i, j] == D[i - 1, j - 1] + (not meme(A[i - 1], B[j - 1][0])):
            i -= 1; j -= 1
            if not meme(A[i], B[j][0]): o.append(f"{A[i]} dit {B[j][0]} à {B[j][1]:.2f} s ({B[j][2]:.0%})")
        elif i and D[i, j] == D[i - 1, j] + 1: i -= 1; o.append(f"{A[i]} manque")
        else: j -= 1; o.append(f"{B[j][0]} en trop à {B[j][1]:.2f} s ({B[j][2]:.0%})")
    return o[::-1]


if __name__ == "__main__":
    if sys.argv[1] == "--entre":
        A, B, f, a, b = sys.argv[2], sys.argv[3], sys.argv[4], float(sys.argv[5]), float(sys.argv[6]); T = ecoute(f)[1][int(a / PAS):int(b / PAS)]; e = ecart(T, B.split()) - ecart(T, A.split())
        print(f"on entend plutôt « {A if e > 0 else B} » ({abs(e):.1f} ; sous 2, on ne peut pas trancher)"); sys.exit()
    A = attendu(sys.argv[1]); print("attendu :", " ".join(A)); R = []
    for f in sys.argv[2:]: dit, T = ecoute(f); R.append((ecart(T, A) / len(A), f, dit))
    for e, f, dit in sorted(R): print(f"\n{e:5.2f}  {'/'.join(f.split('/')[-2:])}\n       entendu : {' '.join(s for s, _, _ in dit)}\n       écarts  : {' ; '.join(differences(A, dit)) or 'aucun'}")
