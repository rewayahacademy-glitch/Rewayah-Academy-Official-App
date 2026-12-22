"""Découpe des prises entières d'un dialogue en répliques et mesure chacune.

Usage : python decouper.py <texte.json> <dossier des prises> <dossier de sortie> [p01,p02…]   (une à la fois : ~20 s)
        python decouper.py <texte.json> <dossier des prises> <dossier de sortie> tableau      (compare toutes les prises)
        python decouper.py --serie <prises> <répliques> v12:p01 v12:p02 v13:p01 …             (plusieurs vidéos, un seul chargement)
Lit   : <prises>/pNN.wav (dialogue.py)
Écrit : <sortie>/<réplique>.<prise>.wav et <sortie>/bilan.<prise>.json (mots justes, mélodie, durée, qui parle vraiment)

La machine réécoute chaque prise, retrouve les mots, coupe chaque réplique au silence, puis mesure : les mots entendus, la
mélodie (écart en demi-tons ; sous 2, une voix paraît monotone), et la ressemblance avec la bonne voix (dans un dialogue
d'un seul souffle, il arrive qu'une réplique commence avec une voix et finisse avec l'autre : elle est alors écartée).
"""
import difflib, glob, json, os, re, sys, unicodedata, warnings
warnings.filterwarnings("ignore")
if len(sys.argv) > 4 and sys.argv[4] == "tableau":
    for l in json.load(open(sys.argv[1], encoding="utf-8"))["lignes"]:
        print(f"\n{l['id']} {l['qui']} « {l['texte']} »")
        for f in sorted(glob.glob(f"{sys.argv[3]}/bilan.*.json")):
            e = json.load(open(f)).get(l["id"])
            if e: print(f"   {e['prise']} {e['b'] - e['a']:5.2f} s  justes {e['justes']:.2f}  mélodie {e['melodie']:4.2f}  étendue {e['etendue']:4.1f}  {e['hauteur']:3d} Hz  {'INTRUS ' + str(e['intrus']) + ' ms' if e['intrus'] > 60 else 'ok':14s} {e['entendu'] if e['justes'] < 1 else ''}")
    sys.exit()
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import numpy as np, librosa, soundfile as sf, torch
from faster_whisper import WhisperModel
from huggingface_hub import hf_hub_download
from chatterbox.models.voice_encoder import VoiceEncoder

FILS = int(os.environ.get("FILS", "4")); torch.set_num_threads(FILS)
CHIFFRES = {"100": "cent", "3": "trois", "1": "un", "2": "deux"}


def mots(s):
    s = s.lower().replace("ﷺ", "paix et salut sur lui").replace("œ", "oe").replace("rewayah", "riwaya").replace(".com", " point com")
    s = "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))
    return [CHIFFRES.get(m, m) for m in re.sub(r"[^\w ]", " ", s).split()]


def silence(e, seuil, t0, t1, bord):
    """Le plus long silence entre t0 et t1 (s) ; rend, en centièmes, l'instant où il finit (« fin ») ou commence (« debut »)."""
    k0, k1 = max(0, int(t0 * 100)), min(len(e) - 1, int(t1 * 100)); mieux, deb = (0, k1 if bord == "fin" else k0), None
    for k in range(k0, k1 + 2):
        muet = k <= k1 and e[k] <= seuil
        if muet and deb is None: deb = k
        if not muet and deb is not None:
            if k - deb > mieux[0]: mieux = (k - deb, k if bord == "fin" else deb)
            deb = None
    return mieux[1]


w = WhisperModel(os.environ.get("ECOUTE", "small"), device="cpu", compute_type="int8", cpu_threads=FILS)
ve = VoiceEncoder(); ve.load_state_dict(torch.load(hf_hub_download("ResembleAI/chatterbox", "ve.pt"), map_location="cpu", weights_only=True)); ve.eval()
emb = lambda y: ve.embeds_from_wavs([y], sample_rate=16000).mean(0)
cos = lambda a, b: float(np.dot(a, b) / np.linalg.norm(a) / np.linalg.norm(b))
R = {}


def faire(texte_f, prises, sortie, seules):
    lignes = json.load(open(texte_f, encoding="utf-8"))["lignes"]
    os.makedirs(sortie, exist_ok=True)
    for f in sorted(glob.glob(f"{prises}/p*.wav")):
        p = os.path.basename(f)[:-4]
        if seules and p not in seules: continue
        bilan = {}
        y24, sr = sf.read(f); y = librosa.resample(y24.astype(np.float32), orig_sr=sr, target_sr=16000)
        voix = json.load(open(f[:-4] + ".json"))["voix"]
        if not R:
            R.update({q: emb(librosa.load(hf_hub_download("kyutai/tts-voices", v), sr=16000)[0]) for q, v in zip("kb", voix)})
        seg = list(w.transcribe(y, language="fr", beam_size=3, word_timestamps=True)[0])
        H = [(k, x.start, x.end) for s in seg for x in s.words for k in mots(x.word)]
        A = [(k, i) for i, l in enumerate(lignes) for k in mots(l.get("dit") or l["texte"])]
        pos = {}
        for a, b, n in difflib.SequenceMatcher(None, [k for k, _ in A], [h[0] for h in H], autojunk=False).get_matching_blocks():
            for j in range(n): pos.setdefault(A[a + j][1], []).append(b + j)
        e = librosa.feature.rms(y=y, frame_length=400, hop_length=160, center=True)[0]; seuil = max(0.004, np.percentile(e, 95) * 0.06)
        for i, l in enumerate(lignes):
            ps = pos.get(i)
            if not ps: print(p, l["id"], "introuvable"); continue
            # Entre deux répliques, on coupe dans le plus long silence : un mot que la machine n'a pas reconnu reste à sa place.
            a0, b0 = H[ps[0]][1], H[ps[-1]][2]
            prec, suiv = [k for j in range(i) for k in pos.get(j, [])], [k for j in range(i + 1, len(lignes)) for k in pos.get(j, [])]
            g0 = H[max(prec)][2] - 0.06 if prec else 0.0
            d0 = H[min(suiv)][1] + 0.06 if suiv else len(y) / 16000
            a = silence(e, seuil, g0, a0, "fin"); b = silence(e, seuil, b0, d0, "debut")
            # Rien de reconnu avant la première réplique, ou après la dernière : on part du bord du son.
            a, b = max(0, a / 100 - 0.05), min(len(y) / 16000, b / 100 + 0.1)
            z = y[int(a * 16000):int(b * 16000)]
            sf.write(f"{sortie}/{l['id']}.{p}.wav", y24[int(a * sr):int(b * sr)], sr, subtype="PCM_16")
            f0, vo, _ = librosa.pyin(z, fmin=60, fmax=500, sr=16000, frame_length=1024, hop_length=160, resolution=0.25); g = f0[vo & ~np.isnan(f0)]
            if len(g) < 6: continue
            st = 12 * np.log2(g / np.median(g)); st = st[np.abs(st) < 13]
            q, autre = l["qui"], "b" if l["qui"] == "k" else "k"
            # La seconde moitié est vérifiée à part : c'est là que la voix change parfois.
            m2 = z[len(z) // 2:] if len(z) > 24000 else z
            bon = min(cos(emb(z), R[q]) - cos(emb(z), R[autre]), cos(emb(m2), R[q]) - cos(emb(m2), R[autre]))
            # La plus longue suite de voix qui n'est pas la sienne (ms) : dans un dialogue d'un seul souffle, le modèle prête parfois
            # une question à l'autre (« Et vous ? »). Une voix de femme sous 165 Hz ou d'homme au-dessus de 265 Hz est un intrus.
            fz = librosa.feature.rms(y=z, frame_length=1024, hop_length=160)[0][:len(f0)]
            mal = vo & ~np.isnan(f0) & (fz > fz.max() * 0.06) & ((f0 < 165) if q == "k" else (f0 > 265))
            intrus = c = 0
            for v in mal: c = c + 1 if v else 0; intrus = max(intrus, c * 10)
            attendus = mots(l.get("dit") or l["texte"])
            bilan[l["id"]] = ({"prise": p, "a": round(a, 2), "b": round(b, 2), "justes": round(len(ps) / len(attendus), 2), "melodie": round(float(st.std()), 2), "etendue": round(float(np.percentile(st, 95) - np.percentile(st, 5)), 1), "hauteur": round(float(np.median(g))), "voix": round(bon, 2), "intrus": intrus, "entendu": " ".join(H[k][0] for k in range(ps[0], ps[-1] + 1))})
        json.dump(bilan, open(f"{sortie}/bilan.{p}.json", "w"), ensure_ascii=False, indent=1)
        print(os.path.basename(texte_f)[:-5], p, f"{len(y) / 16000:.1f} s", flush=True)


if sys.argv[1] == "--serie":
    TEXTES = os.path.dirname(os.path.abspath(__file__)) + "/../studio/src/pubs/serie2/textes/"
    for x in sys.argv[4:]:
        v, p = x.split(":"); faire(f"{TEXTES}{v}.json", f"{sys.argv[2]}/{v}", f"{sys.argv[3]}/{v}", [p])
else: faire(*sys.argv[1:4], sys.argv[4].split(",") if len(sys.argv) > 4 else None)
