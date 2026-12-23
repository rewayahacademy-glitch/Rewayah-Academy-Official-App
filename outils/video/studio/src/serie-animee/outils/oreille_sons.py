"""Mini-série animée : écoute SON PAR SON, sur cette machine (rien ne sort). `oreille.py` écoute les mots et corrige de lui-même une faute de prononciation ; ici, deux
machines écrivent les sons qu'elles entendent, et on les compare à ceux d'un francophone (eSpeak NG). À passer sur les prises AVANT de choisir.
DEUX JUGES, et un défaut n'en est un que si LES DEUX l'entendent. Un seul se trompe : le 23/12, le premier entendait « ponne com » pour « point com », le second non.
Usage : python oreille_sons.py "La phrase, telle qu'on la donne à la voix." prise1.wav [prise2.wav …]      (avec /opt/outils-video/.venv)
        python oreille_sons.py --entre "ʁ i d" "ʁ j ɛ̃ d" prise.wav 1.5 2.3                                 (laquelle de ces façons de dire entend-on entre ces deux instants ?)
Affiche, de la prise la plus nette à la moins nette : l'écart de chaque juge (0 : parfait ; il sert à comparer des prises de la même phrase, pas à condamner une phrase), ce que chacun entend,
puis les seuls défauts que les deux confirment. Le « e » muet qui tombe, le « l » de « il » devant une consonne, « on n'dit pas » : c'est du français parlé, pas une faute.
Ce n'est pas une oreille humaine. Modèles libres, téléchargés une seule fois : facebook/wav2vec2-lv-60-espeak-cv-ft (Apache 2.0, 1,2 Go) et Cnam-LMSSC/wav2vec2-french-phonemizer (MIT, 380 Mo,
entraîné sur de vraies voix françaises). Une fois aussi : apt-get install espeak-ng."""
import json, os, re, subprocess, sys, unicodedata, warnings

warnings.filterwarnings("ignore"); os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
os.environ.update(TRANSFORMERS_VERBOSITY="error", HF_HUB_DISABLE_PROGRESS_BARS="1", DISABLE_SAFETENSORS_CONVERSION="1")
import librosa, numpy as np, soundfile as sf, torch
from huggingface_hub import hf_hub_download
from transformers import Wav2Vec2ForCTC
from transformers.utils import logging as bavard

bavard.disable_progress_bar(); torch.set_num_threads(int(os.environ.get("FILS", "4")))
PAS, TILDE, VOYELLES = 0.02, "\u0303", tuple("aɑeɛiɪoɔuʊyøœəɐ")
DIRE = (("Rewayah", "rioiya"), ("Riwaya", "rioiya"), ("academy", "académie"), ("point com.", "point comme."))  # l'adresse, écrite pour qu'eSpeak la lise en français


class Juge:
    def __init__(self, nom, vide):
        self.sons = json.load(open(hf_hub_download(nom, "vocab.json"))); self.nom = {v: k for k, v in self.sons.items()}; self.vide = self.sons[vide]
        self.lettres = TILDE in self.sons; self.oreille = Wav2Vec2ForCTC.from_pretrained(nom).eval()

    def ecoute(self, f):
        """La table des sons, un rang toutes les 20 millisecondes ; l'espace entre deux mots compte comme un silence."""
        x, sr = sf.read(f); x = x.mean(1) if x.ndim > 1 else x; y = librosa.resample(x.astype(np.float32), orig_sr=sr, target_sr=16000); y = (y - y.mean()) / (y.std() + 1e-7)
        with torch.no_grad(): T = torch.log_softmax(self.oreille(torch.tensor(y)[None]).logits[0], -1)
        if "|" in self.sons: e = self.sons["|"]; T[:, self.vide] = torch.logaddexp(T[:, self.vide], T[:, e]); T[:, e] = -50.0
        return T

    def lit(self, T):
        """Les sons entendus : (son, instant, certitude)."""
        dit, avant = [], None
        for i, k in enumerate(T.argmax(-1).tolist()):
            if k != avant and k != self.vide and self.nom[k][0] not in "<[":
                if self.nom[k] == TILDE and dit and dit[-1][0] in VOYELLES: dit[-1] = (dit[-1][0] + TILDE, *dit[-1][1:])
                else: dit.append(("◌" + TILDE if self.nom[k] == TILDE else self.nom[k], i * PAS, float(T[i, k].exp())))   # ◌̃ : une voyelle par le nez, sans savoir laquelle
            avant = k
        return dit

    def ecart(self, T, sons):
        """Combien il est coûteux d'entendre exactement ces sons, dans cet ordre."""
        s = unicodedata.normalize("NFD", "".join(sons)) if self.lettres else sons; c = [self.sons[p] for p in s if p in self.sons]
        return float(torch.nn.functional.ctc_loss(T[:, None], torch.tensor([c]), torch.tensor([T.shape[0]]), torch.tensor([len(c)]), blank=self.vide, reduction="sum"))


def attendu(phrase):
    for a, b in DIRE: phrase = phrase.replace(a, b)
    s = subprocess.run(["espeak-ng", "-v", "fr", "-q", "--ipa=1", "--sep= ", phrase], capture_output=True, text=True, check=True).stdout
    return [p for p in re.sub(r"\([a-z-]+\)|[ˈˌ\-]", "", s).split() if p]


SOURDS = ("bp", "dt", "ɡk", "vf", "zs", "ʒʃ")


def meme(a, b):
    if b[0] == "◌": return TILDE in unicodedata.normalize("NFD", a)
    def n(p):
        p = unicodedata.normalize("NFD", p).replace("ː", "")
        for x, y in (("ɹ", "ʁ"), ("r", "ʁ"), ("χ", "ʁ"), ("x", "ʁ"), ("ɔ", "o"), ("ɛ", "e"), ("ø", "œ"), ("ə", "œ"), ("ɑ", "a")): p = p.replace(x, y)
        for x, y in SOURDS: p = p.replace(x, y)
        return p.replace("œ" + TILDE, "e" + TILDE)
    return n(a) == n(b)


def parle(A, i):
    """Un son qui peut se taire en français parlé : le « e » muet, le « l » de « il » devant une consonne."""
    return A[i] == "ə" or A[i] == "l" and i and A[i - 1] == "i" and i + 1 < len(A) and A[i + 1][0] not in VOYELLES


def differences(A, B):
    """{rang du son attendu : ce qu'on entend à la place ('' : rien)}"""
    D = np.zeros((len(A) + 1, len(B) + 1)); D[:, 0] = range(len(A) + 1); D[0] = range(len(B) + 1)
    for i in range(1, len(A) + 1):
        for j in range(1, len(B) + 1): D[i, j] = min(D[i - 1, j] + 1, D[i, j - 1] + 1, D[i - 1, j - 1] + (not meme(A[i - 1], B[j - 1][0])))
    i, j, o = len(A), len(B), {}
    while i or j:
        if i and j and D[i, j] == D[i - 1, j - 1] + (not meme(A[i - 1], B[j - 1][0])):
            i -= 1; j -= 1
            if not meme(A[i], B[j][0]): o[i] = f"{B[j][0]} à {B[j][1]:.2f} s"
        elif i and D[i, j] == D[i - 1, j] + 1: i -= 1; o[i] = ""
        else: j -= 1
    return o


if __name__ == "__main__":
    JUGES = [Juge("facebook/wav2vec2-lv-60-espeak-cv-ft", "<pad>"), Juge("Cnam-LMSSC/wav2vec2-french-phonemizer", "[PAD]")]
    if sys.argv[1] == "--entre":
        A, B, f, a, b = sys.argv[2].split(), sys.argv[3].split(), sys.argv[4], float(sys.argv[5]), float(sys.argv[6]); E = []
        for J in JUGES: T = J.ecoute(f)[int(a / PAS):int(b / PAS)]; E.append(J.ecart(T, B) - J.ecart(T, A))
        dit = lambda e: f"« {' '.join(A if e > 0 else B)} » ({abs(e):.1f})" if abs(e) >= 2 else "ne tranche pas"
        print(f"premier juge : {dit(E[0])} ; second : {dit(E[1])} →", "ils sont d'accord" if min(abs(e) for e in E) >= 2 and E[0] * E[1] > 0 else "RIEN DE PROUVÉ, ne rien refaire pour cela"); sys.exit()
    A = attendu(sys.argv[1]); print("attendu :", " ".join(A)); R = []
    for f in sys.argv[2:]:
        T = [J.ecoute(f) for J in JUGES]; L = [J.lit(t) for J, t in zip(JUGES, T)]; E = [J.ecart(t, A) / len(A) for J, t in zip(JUGES, T)]; D = [differences(A, l) for l in L]
        R.append((sum(E), f, E, L, [f"{A[i]} (son {i + 1}) : {D[0][i] or 'rien'} | {D[1][i] or 'rien'}" for i in sorted(D[0].keys() & D[1].keys()) if not parle(A, i)]))
    for _, f, E, L, D in sorted(R, key=lambda r: r[0]):
        print(f"\n{E[0]:5.2f} {E[1]:5.2f}  {'/'.join(f.split('/')[-2:])}"); [print("      entendu :", " ".join(x[0] for x in l)) for l in L]; print("      confirmé par les deux :", " ; ".join(D) or "aucun défaut")
