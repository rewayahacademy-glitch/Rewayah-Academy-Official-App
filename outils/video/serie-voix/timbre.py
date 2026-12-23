"""Garde la parole d'un enregistrement (rythme, mélodie) et lui donne la voix de nos présentateurs.

Usage : python timbre.py <dossier de sortie> k:<wav>[,<wav>…] [b:<wav>,…]
Le modèle de conversion est celui de Chatterbox (licence MIT). La voix de Sayyida Khadija a deux modèles : `ref` (son timbre,
choisi par le directeur le 21/12) et `vive` (le même timbre, sur une parole animée) : sans le second, sa mélodie s'aplatit,
parce que l'enregistrement d'origine est lui-même presque plat.
"""
raise SystemExit("Voix abandonnées le 23/12/2026 (droits : outils/video/README.md). Employer : bash usine.sh voix 2 vNN")
import os, subprocess, sys, time, warnings
warnings.filterwarnings("ignore")
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import librosa, torch, torchaudio as ta
from chatterbox.models.s3gen import S3Gen, S3GEN_SR
from chatterbox.vc import ChatterboxVC
from huggingface_hub import hf_hub_download

ICI = os.path.dirname(os.path.abspath(__file__))
REF = {"b": f"{ICI}/refs/ref_b-sayyid-bilal.wav", "k": f"{ICI}/refs/jessica_ref24-sayyida-khadija.wav"}
VIVE = {"b": f"{ICI}/refs/bilal-vif.wav", "k": f"{ICI}/refs/khadija-vive.wav"}
torch.set_num_threads(int(os.environ.get("FILS", "4")))


def charger():
    s = S3Gen(); s.load_state_dict(torch.load(hf_hub_download("ResembleAI/chatterbox", "s3gen.pt"), map_location="cpu", weights_only=True), strict=False)
    return ChatterboxVC(s.eval(), "cpu")


def cible(m, q, vive=True):
    """Le timbre vient toujours de `ref` ; le modèle de parole (les dix secondes d'exemple) vient de `vive` s'il existe."""
    m.set_target_voice(REF[q])
    if vive and VIVE[q] and os.path.exists(VIVE[q]):
        timbre = m.ref_dict["embedding"]
        m.set_target_voice(VIVE[q]); m.ref_dict["embedding"] = timbre


if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); t = time.time(); m = charger()
    for lot in sys.argv[2:]:
        q, fs = lot.split(":", 1); cible(m, q, os.environ.get("VIVE", "1") == "1")
        for f in fs.split(","):
            torch.manual_seed(int(os.environ.get("GRAINE", "5"))); x = m.generate(f)
            ta.save(f"{out}/{os.path.basename(f)}", x, m.sr); print(os.path.basename(f), f"{x.shape[1] / m.sr:.2f} s, {time.time() - t:.0f} s", flush=True)
    print("TIMBRE_OK", flush=True)
