"""Contrôle des vidéos finies, avant de les envoyer : format, son, images figées, et ce que la machine entend vraiment.

Usage : python controle.py <video.mp4> <texte.json> --vite        format, son et images figées
        python controle.py <video.mp4> <texte.json> [planche.png] et la réécoute (Whisper medium)
        python controle.py --entendre v12 v13 …                   réécoute de toute la bande finie, vidéo par vidéo (small, puis
                                                                  medium seulement si une phrase manque)
Compare la transcription au texte : chaque phrase est notée, celles sous 0,9 (0,8 en série) sont à réécouter.
Une machine n'entend pas comme une personne : ce contrôle écarte les fautes, il ne remplace pas une oreille.
"""
import difflib, json, os, re, subprocess, sys, tempfile, unicodedata
from pathlib import Path
from nombres import en_lettres

ff = lambda *a: subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", *a], capture_output=True, text=True).stderr


def nu(s):
    s = s.lower().replace("riwaya", "rewayah").replace("rewaya ", "rewayah ").replace("ﷺ", " paix et salut sur lui ").replace(".com", " point com")
    s = "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))
    return " ".join(re.sub(r"[^a-z0-9 ]", " ", en_lettres(s)).split())


def vite(video):
    info = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", video], capture_output=True, text=True).stdout)
    v = [s for s in info["streams"] if s["codec_type"] == "video"][0]; a = [s for s in info["streams"] if s["codec_type"] == "audio"][0]
    duree, poids = float(info["format"]["duration"]), int(info["format"]["size"]) / 1e6
    print(f"{Path(video).name} : {v['width']}x{v['height']} {v['avg_frame_rate']} {v['codec_name']} {v['pix_fmt']}, {duree:.1f} s, {poids:.1f} Mo, son {a['codec_name']} {a['sample_rate']} Hz {a['channels']} voies")
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS|Peak:\s+(-?[\d.]+) dBFS", ff("-i", video, "-af", "ebur128=peak=true", "-f", "null", "-")[-900:])
    print("force et pic :", [x[0] or x[1] for x in m])
    fige = re.findall(r"freeze_start: ([\d.]+)|freeze_duration: ([\d.]+)", ff("-i", video, "-vf", "scale=270:-1,freezedetect=n=0.0002:d=1", "-an", "-f", "null", "-"))
    print("images figées plus d'une seconde :", [x[0] or f"{float(x[1]):.1f} s" for x in fige] or "aucune")


def silences(video, texte, mesures):
    """Là où la voix doit se taire : le niveau du son pendant la lecture, face à celui des voix. Une voix oubliée s'entend au moins vingt décibels plus fort."""
    import numpy as np, soundfile as sf
    if not any(l.get("muet") for l in texte["lignes"]): return
    wav = tempfile.mktemp(suffix=".wav"); subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", video, "-ac", "1", "-ar", "16000", wav], check=True)
    y, sr = sf.read(wav); Path(wav).unlink(); t, parle, tait = 0.12, [], []
    db = lambda a, b: 10 * np.log10(np.mean(y[int(a * sr):int(b * sr)] ** 2) + 1e-12)
    for l in texte["lignes"]:
        t += l.get("avant", 0); d = mesures[l["id"]]["duree"]
        # La première seconde porte le bruit de la page qui s'ouvre.
        if l.get("muet"): tait.append((l["id"], t + 1.1, t + d - 0.4))
        else: parle.append(db(t, t + d))
        t += d + 0.12 + l.get("apres", 0)
    voix = float(np.median(parle))
    for i, a, b in tait: n = max(db(q, q + 0.25) for q in np.arange(a, b - 0.25, 0.25)); print(f"la voix se tait en {i}, de {a:.1f} à {b:.1f} s : {n - voix:.0f} dB sous les voix" + ("" if n < voix - 20 else "   NON : on entend quelque chose"))


def modele(nom):
    import torch
    torch.set_num_threads(int(os.environ.get("FILS", "3")))
    from faster_whisper import WhisperModel
    return WhisperModel(nom, device="cpu", compute_type="int8", cpu_threads=int(os.environ.get("FILS", "3")))


def entendre(video, texte, m, seuil=0.9):
    """Ce que la machine entend dans la vidéo finie, et les phrases du texte qu'elle n'y retrouve pas."""
    texte = {**texte, "lignes": [l for l in texte["lignes"] if not l.get("muet")]}   # là, personne ne parle : `silences` le vérifie
    import soundfile as sf
    wav = tempfile.mktemp(suffix=".wav")
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", video, "-ac", "1", "-ar", "16000", wav], check=True)
    son, _ = sf.read(wav, dtype="float32"); Path(wav).unlink()
    segs, _ = m.transcribe(son, language="fr", beam_size=3, word_timestamps=False)
    entendu = " ".join(s.text.strip() for s in segs)
    # Les mots du texte et les mots entendus, mis face à face d'un bout à l'autre ; chaque phrase prend ce qui est entendu entre ses voisines.
    e, attendu = nu(entendu).split(), [nu(l.get("dit") or l["texte"]).split() for l in texte["lignes"]]
    ou = [k for k, d in enumerate(attendu) for _ in d]; vus = [[] for _ in attendu]
    for x in difflib.SequenceMatcher(None, [m for d in attendu for m in d], e, autojunk=False).get_matching_blocks():
        for k in range(x.size): vus[ou[x.a + k]].append(x.b + k)
    bas = []
    for k, (l, d) in enumerate(zip(texte["lignes"], attendu)):
        a = max([v[-1] + 1 for v in vus[:k] if v], default=0); b = min([v[0] for v in vus[k + 1:] if v], default=len(e))
        note = difflib.SequenceMatcher(None, " ".join(d), " ".join(e[a:b])).ratio()
        if note < seuil: bas.append(f"  à réécouter {l['id']} ({note:.2f}) : « {l['texte']} » entendu « {' '.join(e[a:b])} »")
    return entendu, bas


if sys.argv[1] == "--entendre":
    S = Path(__file__).resolve().parent.parent / "studio"; petit, moyen = modele("small"), None
    for v in sys.argv[2:]:
        video, t = str(S / "out" / f"{v}-fini.mp4"), json.load(open(S / "src/pubs/serie2/textes" / f"{v}.json", encoding="utf-8"))
        dit, bas = entendre(video, t, petit, 0.8)
        if bas:
            moyen = moyen or modele("medium"); _, encore = entendre(video, t, moyen, 0.8)
            ids = {x.split()[2] for x in bas}; bas = [x for x in encore if x.split()[2] in ids]   # une phrase entendue par l'un des deux est bien dite
        print(f"{v} : " + ("tout est entendu" if not bas else f"{len(bas)} phrase(s) sur {len(t['lignes'])} à réécouter"), *bas, sep="\n", flush=True)
        nom = re.findall(r"\b(?:allah|dieu|seigneur)\b", nu(dit))   # une voix de synthèse ne dit jamais le nom d'Allah (directeur, 24/12/2026)
        if nom: print(f"  NON : on entend « {', '.join(sorted(set(nom)))} » dans {v}", flush=True)
    sys.exit()

video, texte = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8")); vite(video)
if any(l.get("muet") for l in texte["lignes"]): silences(video, texte, json.load(open(sys.argv[2].replace("/textes/", "/mesures/"), encoding="utf-8")))
if sys.argv[3:] == ["--vite"]: sys.exit()
if len(sys.argv) > 3: ff("-y", "-i", video, "-vf", "fps=1.25,scale=216:-1,tile=10x6", "-frames:v", "1", sys.argv[3])
entendu, bas = entendre(video, texte, modele("medium"))
print("entendu :", entendu, *bas, f"phrases à réécouter : {len(bas)} sur {len(texte['lignes'])}", sep="\n")
