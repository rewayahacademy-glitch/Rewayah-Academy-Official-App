"""Assemble les voix mesurées d'un support : un seul fichier de voix par ton, un petit fichier de bruits, et les nombres dont la page a besoin.

Usage : ATELIER=… python voix/rassembler.py <support> <dossier de la page> [dossier des bruits]      (support : lettres, ablutions, priere, coran)
Lit   : $ATELIER/<leçon>/studio/public/audio/<scène>/<id>.wav et …/mesures/<scène>.json (atelier.sh mesurer), page/donnees.mjs (qui dit quoi)
Écrit : <page>/voix/<support>-<ton>.mp4, <page>/voix/bruits.mp4      (jamais dans le dépôt, qui est public)
        lecons/<leçon>/mesures.json                                 (des nombres seulement : débuts, mots, lèvres, force)

Chaque fichier commence par un repère (un clic, à 0,10 s, qu'on n'entend jamais) : selon l'appareil, le décodage ajoute ou retire quelques
centièmes au début ; la page retrouve le repère et recale tout, les lèvres restent justes. Une réplique sans voix reste écrite, en silence.
"""
import json, os, subprocess, sys
import numpy as np, soundfile as sf
from scipy.signal import resample_poly
from math import gcd

ICI = os.path.dirname(os.path.abspath(__file__)); SUPPORT, PAGE = sys.argv[1], sys.argv[2]; ATELIER = os.environ.get("ATELIER", "/tmp/atelier-supports")
J = json.loads(subprocess.run(["node", "--input-type=module", "-e", f"import {{ LECONS, lignes, repliques }} from '{ICI}/../page/donnees.mjs'; const s = '{SUPPORT}'; console.log(JSON.stringify({{ lecon: LECONS[s], tons: Object.fromEntries(Object.keys(repliques(LECONS[s]).tons).map((t) => [t, lignes(s, t).map((l) => [l.id, l.de, l.scene])])) }}))"], capture_output=True, text=True, check=True).stdout)
LECON = J["lecon"]; L = f"{ICI}/../lecons/{LECON}"; A = f"{ATELIER}/{LECON}"
BRUITS = sys.argv[3] if len(sys.argv) > 3 else f"{ICI}/../../video/studio/public/audio/bruits"
SR, REPERE, VIDE = 44100, 0.10, 0.16
NOMS = ["tic-1", "tic-2", "tic-3", "tic-4", "pose-1", "pose-2", "pose-3", "bulle-1", "bulle-2", "appui-1", "appui-2"]
os.makedirs(f"{PAGE}/voix", exist_ok=True)

def lis(f):
    x, sr = sf.read(f, always_2d=True); x = x.mean(1)
    if sr != SR: g = gcd(sr, SR); x = resample_poly(x, SR // g, sr // g)
    return x.astype(np.float32)

def fichier(nom, morceaux, debit, cible=None):
    """Met les morceaux bout à bout ; rend leurs débuts et le poids du fichier."""
    tete = np.zeros(int(0.4 * SR), np.float32); k = int(REPERE * SR); tete[k:k + 24] = 0.9
    vide = np.zeros(int(VIDE * SR), np.float32); suite, debuts, n = [tete], [], len(tete)
    gain = 1.0
    if cible is not None:  # même force d'une version à l'autre (voix à -16 LUFS environ)
        tmp = f"{A}/{nom}.mesure.wav"; sf.write(tmp, np.concatenate(morceaux), SR)
        s = subprocess.run(["ffmpeg", "-hide_banner", "-i", tmp, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr.split("Summary:")[-1]; os.remove(tmp)
        lufs = float(s.split("I:")[1].split("LUFS")[0]); db = min(6.0, cible - lufs); gain = 10 ** (db / 20); print(f"  {nom} : {lufs:.1f} LUFS, monté de {db:+.1f} dB, crêtes tenues à -1,5 dB")
    for m in morceaux: debuts.append(n / SR); suite += [m * gain, vide]; n += len(m) + len(vide)
    wav, mp4 = f"{A}/{nom}.wav", f"{PAGE}/voix/{nom}.mp4"; sf.write(wav, np.concatenate(suite), SR, subtype="FLOAT")
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-af", "alimiter=limit=0.84:level=false:attack=4:release=70:latency=1", "-ac", "1", "-c:a", "aac", "-b:a", debit, "-movflags", "+faststart", "-f", "mp4", mp4], check=True); os.remove(wav)
    return debuts, os.path.getsize(mp4), n / SR

M = {}
def mesure(i, de, scene):
    f = f"{ATELIER}/{de}/studio/src/pubs/serie2/mesures/{scene}.json"; w = f"{ATELIER}/{de}/studio/public/audio/{scene}/{i}.wav"
    if (de, scene) not in M: M[(de, scene)] = json.load(open(f)) if os.path.exists(f) else {}
    m = M[(de, scene)].get(i); return (m, w) if m and os.path.exists(w) else None

sortie = {"tons": {}, "bruits": None}; r = lambda v: round(float(v), 3)
for ton, L0 in J["tons"].items():
    P = [(i, mesure(i, de, s)) for i, de, s in L0]; muettes = [i for i, x in P if not x]; P = [(i, x) for i, x in P if x]
    if muettes: print(f"  {ton}, sans voix : {' '.join(muettes)}")
    if not P: continue
    nom = f"{SUPPORT}-{ton}"; debuts, poids, duree = fichier(nom, [lis(w) for _, (_, w) in P], "64k", -16.0); rep = {}
    for (i, (m, _)), a in zip(P, debuts): rep[i] = {"a": r(a), "d": r(m["duree"]), "m": [[r(p), r(q)] for p, q in m["mots"]], "l": m["levres"], "f": m["force"]}
    sortie["tons"][ton] = {"piste": {"fichier": f"voix/{nom}.mp4", "repliques": rep}, "poids": poids}; print(f"{nom} : {len(P)} répliques, {duree:.0f} s, {poids / 1024:.0f} Ko")
if SUPPORT == "lettres":
    V = json.load(open(f"{ICI}/../../video/studio/src/pubs/serie2/bruits.json")); X = [lis(f"{BRUITS}/{n}.wav") for n in NOMS]
    debuts, poids, duree = fichier("bruits", X, "96k")
    sortie["bruits"] = {"fichier": "voix/bruits.mp4", "poids": poids, "b": {n: [r(a), r(len(x) / SR), V[n]["volume"]] for n, a, x in zip(NOMS, debuts, X)}}; print(f"bruits : {poids / 1024:.0f} Ko")
json.dump(sortie, open(f"{L}/mesures.json", "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":")); print("RASSEMBLE", f"{os.path.getsize(f'{L}/mesures.json') / 1024:.0f} Ko de nombres")
