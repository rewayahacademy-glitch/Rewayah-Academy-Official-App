"""Contrôle d'une vidéo finie, avant de l'envoyer : format, son, images figées, et ce que la machine entend vraiment.

Usage : python controle.py <video.mp4> <texte.json> [planche.png | --vite]
--vite : format, son et images figées seulement (dans la série, `decouper.py` a déjà réécouté chaque réplique).
Compare la transcription (Whisper medium) au texte : chaque phrase est notée, celles sous 0,9 sont à réécouter.
Une machine n'entend pas comme une personne : ce contrôle écarte les fautes, il ne remplace pas une oreille.
"""
import difflib, json, re, subprocess, sys, tempfile, unicodedata
from pathlib import Path

video, texte = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8"))
ff = lambda *a: subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", *a], capture_output=True, text=True).stderr
info = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", video], capture_output=True, text=True).stdout)
v = [s for s in info["streams"] if s["codec_type"] == "video"][0]; a = [s for s in info["streams"] if s["codec_type"] == "audio"][0]
duree, poids = float(info["format"]["duration"]), int(info["format"]["size"]) / 1e6
print(f"{Path(video).name} : {v['width']}x{v['height']} {v['avg_frame_rate']} {v['codec_name']} {v['pix_fmt']}, {duree:.1f} s, {poids:.1f} Mo, son {a['codec_name']} {a['sample_rate']} Hz {a['channels']} voies")
m = re.findall(r"I:\s+(-?[\d.]+) LUFS|Peak:\s+(-?[\d.]+) dBFS", ff("-i", video, "-af", "ebur128=peak=true", "-f", "null", "-")[-900:])
print("force et pic :", [x[0] or x[1] for x in m])
fige = re.findall(r"freeze_start: ([\d.]+)|freeze_duration: ([\d.]+)", ff("-i", video, "-vf", "scale=270:-1,freezedetect=n=0.0002:d=1", "-an", "-f", "null", "-"))
print("images figées plus d'une seconde :", [x[0] or f"{float(x[1]):.1f} s" for x in fige] or "aucune")
if sys.argv[3:] == ["--vite"]: sys.exit()
if len(sys.argv) > 3:
    ff("-y", "-i", video, "-vf", "fps=1.25,scale=216:-1,tile=10x6", "-frames:v", "1", sys.argv[3])

import torch
torch.set_num_threads(3)
from faster_whisper import WhisperModel
wav = tempfile.mktemp(suffix=".wav")
subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", video, "-ac", "1", "-ar", "16000", wav], check=True)
import soundfile as sf
son, _ = sf.read(wav, dtype="float32"); Path(wav).unlink()
segs, _ = WhisperModel("medium", device="cpu", compute_type="int8", cpu_threads=3).transcribe(son, language="fr", beam_size=3, word_timestamps=False)
entendu = " ".join(s.text.strip() for s in segs)
print("entendu :", entendu)
CH = {"100": "cent", "3": "trois", "2": "deux", "1": "un", "17": "dix sept"}


def nu(s):
    s = s.lower().replace("riwaya", "rewayah").replace("rewaya ", "rewayah ").replace("ﷺ", " paix et salut sur lui ").replace(".com", " point com")
    s = "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))
    return " ".join(CH.get(x, x) for x in re.sub(r"[^a-z0-9 ]", " ", s).split())


e = nu(entendu).split(); pos = 0; bas = 0
for l in texte["lignes"]:
    d = nu(l.get("dit") or l["texte"]).split()
    meilleur = max(((difflib.SequenceMatcher(None, " ".join(d), " ".join(e[i:i + n])).ratio(), i, n) for i in range(max(0, pos - 3), min(len(e), pos + 12)) for n in range(max(1, len(d) - 2), len(d) + 4)), default=(0, pos, 0))
    pos = meilleur[1] + meilleur[2]
    if meilleur[0] < 0.9:
        bas += 1; print(f"  à réécouter {l['id']} ({meilleur[0]:.2f}) : « {l['texte']} » entendu « {' '.join(e[meilleur[1]:pos])} »")
print("phrases à réécouter :", bas, "sur", len(texte["lignes"]))
