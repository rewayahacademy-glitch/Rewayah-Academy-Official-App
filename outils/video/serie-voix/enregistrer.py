"""Enregistre plusieurs vidéos à la fois : chaque texte d'un seul souffle, plusieurs textes dans le même lot.

Usage : python enregistrer.py <dossier des prises> <prises par vidéo> v01 v02 …      (avec .venv-dialogue)
        « v25:4 » : quatre prises pour celle-là seulement, dans le même lot que les autres.
Écrit : <dossier>/<video>/pNN.wav et pNN.json, comme `dialogue.py` ; ce qui existe déjà n'est pas refait.
Réglages : LOT (9 textes ensemble), GRAINE, et ceux de `dialogue.py` (CHALEUR, CFG, NQ, PAD, FILS, VOIX_K, VOIX_B).
"""
import os, sys, time, json
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import torch, numpy as np, soundfile as sf
E = os.environ.get
torch.set_num_threads(int(E("FILS", "4")))
from moshi.models.loaders import CheckpointInfo
from moshi.models.tts import TTSModel
ICI = os.path.dirname(os.path.abspath(__file__)); TEXTES = ICI + "/../studio/src/pubs/serie2/textes/"
out, N, videos = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
VOIX = [E("VOIX_K", "unmute-prod-website/developpeuse-3.wav"), E("VOIX_B", "unmute-prod-website/fabieng-enhanced-v2.wav")]
DIRE = (("Rewayah", "Riwaya"), ("ﷺ", "paix et salut sur lui"), ("…", "..."))


def tours(v):
    lignes = [l for l in json.load(open(TEXTES + v + ".json", encoding="utf-8"))["lignes"] if not l.get("muet")]   # une parole d'Allah ne part jamais dans la voix de synthèse
    S, dernier = ([] if lignes[0]["qui"] == "k" else [""]), None
    for l in lignes:
        dit = l.get("dit") or l["texte"]
        for x, y in DIRE: dit = dit.replace(x, y)
        if l["qui"] == dernier: S[-1] += " " + dit
        else: S.append(dit)
        dernier = l["qui"]
    return S


a_faire = []
for v in videos:
    v, _, n = v.partition(":"); n = int(n or N)
    d = f"{out}/{v}"; os.makedirs(d, exist_ok=True)
    deja = len([f for f in os.listdir(d) if f.startswith("p") and f.endswith(".wav")])
    a_faire += [(v, i + 1, tours(v)) for i in range(deja, n)]
# Les textes de même longueur ensemble : un lot dure autant que son texte le plus long.
a_faire.sort(key=lambda x: (x[1], -sum(map(len, x[2]))))
if not a_faire: print("RIEN A FAIRE"); sys.exit()
t0 = time.time()
m = TTSModel.from_checkpoint_info(CheckpointInfo.from_hf_repo("kyutai/tts-1.6b-en_fr"), n_q=int(E("NQ", "32")), temp=float(E("CHALEUR", "0.6")), device="cpu", dtype=torch.bfloat16)
att = m.make_condition_attributes([m.get_voice_path(x) for x in VOIX], cfg_coef=float(E("CFG", "2.0")))
L, g = int(E("LOT", "9")), int(E("GRAINE", str(int(t0) % 100000)))
for k in range(0, len(a_faire), L):
    lot = a_faire[k:k + L]; t = time.time(); torch.manual_seed(g + k); n = [0]

    def vu(_):
        n[0] += 1
        if n[0] % 125 == 0: print(f"  {n[0] * 0.08:.0f} s de voix, {time.time() - t:.0f} s", flush=True)
    r = m.generate([m.prepare_script(S, padding_between=int(E("PAD", "0"))) for _, _, S in lot], [att] * len(lot), on_frame=vu)
    with m.mimi.streaming(len(lot)), torch.no_grad():
        pcm = np.concatenate([m.mimi.decode(f[:, 1:, :]).float().numpy()[:, 0] for f in r.frames[m.delay_steps:]], axis=1)
    for i, (v, p, S) in enumerate(lot):
        y = np.clip(pcm[i], -1, 1); fin = r.end_steps[i]
        if fin is not None: y = y[:int((fin + m.final_padding) * m.mimi.frame_size)]
        nom = f"{out}/{v}/p{p:02d}"
        json.dump({"voix": VOIX, "graine": g + k, "mots": [[w, round(s / m.mimi.frame_rate, 2)] for w, s in r.all_transcripts[i]], "tours": S}, open(nom + ".json", "w"), ensure_ascii=False)
        sf.write(nom + ".wav", y, m.mimi.sample_rate)
        print(v, f"p{p:02d}", round(len(y) / m.mimi.sample_rate, 1), "s", "" if fin is not None else "PAS FINI", flush=True)
    print(f"LOT {k // L + 1} : {len(lot)} textes, {time.time() - t:.0f} s de calcul, {(time.time() - t) / max(1, n[0]):.2f} s par image", flush=True)
print("VOIX_OK", round(time.time() - t0), "s", flush=True)
