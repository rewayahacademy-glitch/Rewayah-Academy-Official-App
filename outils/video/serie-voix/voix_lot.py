"""Voix d'une vidéo entière, en un seul chargement du modèle.

Usage : python voix_lot.py <texte.json> <dossier de sortie> [prises=4] [ids séparés par des virgules]
Le fichier de texte (studio/src/pubs/serie2/textes/<video>.json) est la source unique : ce que la voix dit (`dit`, sinon
`texte`), qui parle (`qui` : b = Sayyid Bilal, k = Sayyida Khadija), le jeu (`exag`, `cfg`).
Chaque phrase est dite plusieurs fois ; la machine réécoute chaque prise, écarte celles qui ne disent pas le texte ou qui
traînent, puis garde la plus vivante (hauteur et force qui varient) parmi les bonnes. Toutes les prises restent dans
<sortie>/prises/ pour pouvoir en choisir une autre à la main (`choix.json` : {"d1": 3}).
"""
raise SystemExit("Voix abandonnées le 23/12/2026 (droits : outils/video/README.md). Employer : bash usine.sh voix 2 vNN")
import difflib, json, os, re, subprocess, sys, time, unicodedata
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import numpy as np, torch, torchaudio as ta
import librosa
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
from faster_whisper import WhisperModel

ICI = os.path.dirname(os.path.abspath(__file__))
REFS = {"b": f"{ICI}/refs/ref_b-sayyid-bilal.wav", "k": f"{ICI}/refs/jessica_ref24-sayyida-khadija.wav"}
texte_f, sortie = sys.argv[1], sys.argv[2]
prises = int(sys.argv[3]) if len(sys.argv) > 3 else 4
seuls = set(sys.argv[4].split(",")) if len(sys.argv) > 4 else None
torch.set_num_threads(int(os.environ.get("FILS", "4")))
os.makedirs(f"{sortie}/prises", exist_ok=True)

# Ce que la voix doit lire pour bien dire (mêmes règles que la série du 21/12).
DIRE = (("Rewayah", "Riwaya"), ("Sayyid ", "Sayyide "), ("point com", "point comme"), ("ﷺ", "paix et salut sur lui"))
CHIFFRES = {"5": "cinq", "6": "six", "17": "dix sept", "30": "trente", "38": "trente huit", "100": "cent", "3": "trois", "2": "deux", "1": "un", "4": "quatre", "900": "neuf cents", "600": "six cents", "6000": "six mille"}


def norme(s):
    s = unicodedata.normalize("NFD", s.lower().replace("riwaya", "rewaya").replace("point comme", "point com").replace(".com", " point com").replace("sayyide", "sayyid"))
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"(\d) (\d{3})", r"\1\2", s)
    s = re.sub(r"[^\w ]", " ", s)
    return " ".join(CHIFFRES.get(m, m) for m in s.split())


def rogne(w):
    i = (w[0].abs() > 0.012).nonzero()
    return w if len(i) == 0 else w[:, max(0, i[0].item() - 1500): i[-1].item() + 5000]


STUDIO = ("highpass=f=60,equalizer=f=200:t=q:w=1:g=1.5,equalizer=f=3000:t=q:w=1.5:g=1,"
          "acompressor=threshold=-18dB:ratio=2:attack=10:release=150:makeup=1,loudnorm=I=-16:TP=-1.5:LRA=9,aresample=48000")

lignes = [l for l in json.load(open(texte_f, encoding="utf-8"))["lignes"] if not l.get("muet")]
t0 = time.time()
m = ChatterboxMultilingualTTS.from_pretrained(device="cpu")
wm = WhisperModel(os.environ.get("ECOUTE", "small"), device="cpu", compute_type="int8", cpu_threads=int(os.environ.get("FILS", "4")))
print(f"modèles chargés en {time.time() - t0:.0f} s", flush=True)

ref_courante = None
bilan = json.load(open(f"{sortie}/bilan.json")) if os.path.exists(f"{sortie}/bilan.json") else {}
# Une voix à la fois : la référence n'est préparée que deux fois.
for qui in ("b", "k"):
    for l in lignes:
        if l["qui"] != qui or (seuls and l["id"] not in seuls):
            continue
        if not seuls and os.path.exists(f"{sortie}/{l['id']}.wav"):
            continue
        dit = l.get("dit") or l["texte"]
        for x, y in DIRE:
            dit = dit.replace(x, y)
        exag, cfg = float(l.get("exag", 0.65)), float(l.get("cfg", 0.35))
        if ref_courante != qui:
            m.prepare_conditionals(REFS[qui], exaggeration=exag); ref_courante = qui
        essais = []
        deja = len([f for f in os.listdir(f"{sortie}/prises") if f.startswith(l["id"] + ".") and f.endswith(".wav")]) if seuls else 0
        for n in range(deja, deja + prises):
            torch.manual_seed(1000 * (n + 1) + sum(map(ord, l["id"])))
            t1 = time.time()
            w = rogne(m.generate(dit, language_id="fr", cfg_weight=cfg, exaggeration=exag, temperature=float(l.get("temp", 0.8))))
            brut = f"{sortie}/prises/{l['id']}.{n + 1}.brut.wav"
            ta.save(brut, w, m.sr)
            fin = f"{sortie}/prises/{l['id']}.{n + 1}.wav"
            subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", brut, "-af", STUDIO, "-ar", "48000", fin], check=True)
            os.remove(brut)
            e = ta.functional.resample(w, m.sr, 16000)[0].numpy().astype(np.float32)
            segs = list(wm.transcribe(e, language="fr", beam_size=2)[0])
            entendu = " ".join(s.text.strip() for s in segs)
            note = difflib.SequenceMatcher(None, norme(dit), norme(entendu)).ratio()
            duree = w.shape[1] / m.sr
            f0 = librosa.yin(e, fmin=70, fmax=420, sr=16000, frame_length=1024, hop_length=256)
            fort = librosa.feature.rms(y=e, frame_length=1024, hop_length=256)[0][: len(f0)]
            f0 = f0[: len(fort)][fort > 0.25 * fort.max()]
            vie = float(np.std(12 * np.log2(f0 / np.median(f0)))) if len(f0) > 5 else 0.0
            essais.append({"n": n + 1, "note": round(note, 3), "duree": round(duree, 2), "vie": round(vie, 2), "debit": round(len(norme(dit).split()) / duree, 2), "entendu": entendu})
            print(f"{l['id']}.{n + 1} note={note:.2f} {duree:.2f}s vie={vie:.1f} ({time.time() - t1:.0f}s) :: {entendu}", flush=True)
        tous = bilan.get(l["id"], {}).get("essais", []) + essais if seuls else essais
        bons = [e for e in tous if e["note"] >= 0.97] or [e for e in tous if e["note"] >= max(x["note"] for x in tous) - 0.02]
        med = float(np.median([e["duree"] for e in bons]))
        droits = [e for e in bons if e["duree"] <= med * 1.25] or bons
        court = min(e["duree"] for e in droits)
        choix = max(droits, key=lambda e: e["note"] * 2 + min(e["vie"], 5) * 0.08 - 1.2 * (e["duree"] / court - 1))
        bilan[l["id"]] = {"choix": choix["n"], "essais": tous}
        subprocess.run(["cp", f"{sortie}/prises/{l['id']}.{choix['n']}.wav", f"{sortie}/{l['id']}.wav"], check=True)
        json.dump(bilan, open(f"{sortie}/bilan.json", "w"), ensure_ascii=False, indent=1)
        print(f"== {l['id']} garde la prise {choix['n']} (note {choix['note']}, {choix['duree']} s)", flush=True)
print("VOIX_OK", f"{time.time() - t0:.0f} s", flush=True)
