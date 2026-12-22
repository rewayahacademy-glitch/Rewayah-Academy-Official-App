"""Cale une série de voix : coupe chaque fichier autour de la parole, mesure l'instant de chaque mot, écrit le module TS.

Usage : python caler.py <lignes id|texte> <dossier des wav> <dossier public de sortie> <module ts de sortie>
Le texte des lignes est celui de la voix (Riwaya, Corane) ; on le remet en orthographe normale pour le module.
"""
import sys, json, re, unicodedata, subprocess, difflib
import torchaudio as ta
from faster_whisper import WhisperModel

lignes_f, src, pub, ts = sys.argv[1:5]
m = WhisperModel("small", device="cpu", compute_type="int8")


def norme(s):
    s = unicodedata.normalize("NFD", s.lower())
    s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9]+", " ", s).strip()


def normal(t):
    return t.replace("Riwaya", "Rewayah").replace("Corane", "Coran").replace("Sayyide", "Sayyid").replace("point comme", "point com")


out = {}
for l in open(lignes_f, encoding="utf-8"):
    if "|" not in l:
        continue
    i, dit = l.rstrip("\n").split("|", 1)
    dit = normal(dit)
    w0, sr = ta.load(f"{src}/{i}.wav")
    mono = w0.mean(0)
    w16 = ta.functional.resample(mono, sr, 16000).numpy()
    segs, _ = m.transcribe(w16, language="fr", word_timestamps=True)
    ws = [(w.word.strip(), w.start, w.end) for s in segs for w in s.words]
    if not ws:
        print(i, "AUCUN MOT"); continue
    debut = max(0.0, ws[0][1] - 0.08)
    fin = min(mono.shape[0] / sr, ws[-1][2] + 0.18)
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-i", f"{src}/{i}.wav", "-ss", f"{debut:.3f}", "-to", f"{fin:.3f}",
                    "-af", "afade=t=in:d=0.02,areverse,afade=t=in:d=0.06,areverse", f"{pub}/{i}.wav"], check=True)
    # Les mots du texte, avec leur position dans le texte dit.
    toks = [(mt.start(), norme(mt.group())) for mt in re.finditer(r"[^\s]+", dit)]
    toks = [(p, n) for p, n in toks if n]
    reperes, k = [], 0
    for w, a, b in ws:
        nw = norme(w)
        for j in range(k, min(k + 4, len(toks))):
            if toks[j][1] == nw or (len(nw) > 3 and difflib.SequenceMatcher(None, toks[j][1], nw).ratio() > 0.75):
                reperes.append([round(toks[j][0] / len(dit), 4), round(a - debut, 2)])
                k = j + 1
                break
    duree = round(fin - debut, 2)
    score = difflib.SequenceMatcher(None, norme(dit), norme(" ".join(w[0] for w in ws))).ratio()
    out[i] = {"duree": duree, "de": round(ws[0][1] - debut, 2), "a": round(ws[-1][2] - debut, 2), "reperes": reperes}
    print(f"{i} {duree:.2f}s score={score:.2f} mots={len(reperes)}/{len(toks)} :: {' '.join(w[0] for w in ws)}")

with open(ts, "w", encoding="utf-8") as f:
    f.write("// Écrit par caler.py : durée de chaque phrase, début et fin de la parole, instant de chaque mot (fraction du texte, secondes).\n")
    f.write("import type { Voix } from \"./moteur\";\n\n")
    f.write("export const VOIX: Voix = " + json.dumps(out, ensure_ascii=False) + ";\n")
