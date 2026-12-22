"""Prépare les vraies voix trouvées (lecons/lecteur.json) pour la page : les paroles et les lettres dans un fichier, le Coran en petits morceaux.

Usage : python voix/lecteur.py <dossier des sources> <dossier de la page> [sourates]
Écrit : <page>/lecteur/paroles.mp4, <page>/lecteur/cSSS-K.mp4 et coran.json (les mots calés)              (jamais dans le dépôt)
        lecons/lecteur-mesures.json                                                                    (des nombres seulement)
Le contenu n'est jamais changé : on coupe entre deux paroles, on met à la même force ; pour les paroles, on baisse aussi le souffle et l'écho (voix/nettoyer.py).
Il faut alors le modèle de nettoyage : NETTOYEUR=<deepfilter.onnx>. Après, chaque mot se cale : python voix/caler_paroles.py <dossier de la page>."""
import json, os, subprocess, sys
import numpy as np, soundfile as sf
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI); SRC, PAGE = sys.argv[1:3]; SR, REPERE, TETE, MAX = 44100, 0.10, 0.4, 72.0
# Une lettre seule : sa consonne est bien plus faible que sa voyelle ; on la relève un peu, pour qu'on l'entende aussi sur un petit téléphone.
CLAIR = "highpass=f=70,compand=attacks=0.004:decays=0.06:soft-knee=6:points=-90/-90|-66/-68|-52/-46|-40/-34|-28/-24|-14/-12|0/-3:gain=0:volume=-60:delay=0.004"
J = json.load(open(f"{ICI}/../lecons/lecteur.json", encoding="utf-8")); os.makedirs(f"{PAGE}/lecteur", exist_ok=True); r = lambda v: round(float(v), 3)

def lis(f, a=None, b=None, filtre=None):
    c = ["ffmpeg", "-v", "error"] + ([] if a is None else ["-ss", str(max(0, a - .5)), "-t", str(b - max(0, a - .5) + .5)]) + ["-i", f] + (["-af", filtre] if filtre else []) + ["-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(c, capture_output=True, check=True).stdout, np.float32).copy()
    return x if a is None else x[int(min(a, .5) * SR):int((min(a, .5) + b - a) * SR)]
def propre(f, a, b, o):
    """La parole, sans le souffle ni l'écho de la pièce. Le nettoyeur prend quatre secondes d'élan avant elle : il apprend le bruit du lieu."""
    from nettoyer import nettoyer
    a0 = max(0, a - 4); x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-ss", str(a0), "-t", str(b - a0), "-i", f, "-ac", "1", "-ar", "48000", "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()
    w = f"{SRC}/_net.wav"; sf.write(w, nettoyer(x, os.environ["NETTOYEUR"], o["net"])[int((a - a0) * 48000):], 48000, subtype="FLOAT"); y = lis(w, None, None, f"highpass=f=70,treble=g={o['aigus']}:f=3200:w=0.6"); os.remove(w); return y
def bords(x, a=.012, z=.05):
    n, m = int(a * SR), int(z * SR); x[:n] *= np.linspace(0, 1, n) ** 2; x[-m:] *= np.linspace(1, 0, m) ** 2; return x
def force(x):
    """La force de la voix, sans compter les silences."""
    h = int(.03 * SR); e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); return float(np.sqrt((e[e > e.max() * .16] ** 2).mean()))
def ecrire(nom, x, debit):
    tete = np.zeros(int(TETE * SR), np.float32); k = int(REPERE * SR); tete[k:k + 24] = .9; w = f"{SRC}/_{nom}.wav"; o = f"{PAGE}/lecteur/{nom}.mp4"; sf.write(w, np.concatenate([tete, x, np.zeros(int(.12 * SR), np.float32)]), SR, subtype="FLOAT")
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", w, "-af", "alimiter=limit=0.84:level=false:attack=4:release=70:latency=1", "-ac", "1", "-c:a", "aac", "-b:a", debit, "-movflags", "+faststart", "-f", "mp4", o], check=True); os.remove(w); return os.path.getsize(o)

M = f"{ICI}/../lecons/lecteur-mesures.json"; sortie = json.load(open(M)) if os.path.exists(M) else {"paroles": None, "coran": {}}
if not sys.argv[3:]:
    suite, t, sons = [], TETE, {}
    for i, (s, f, a, b, *o) in J["extraits"].items():
        x = bords(propre(f"{SRC}/{f}", a, b, o[0]) if o else lis(f"{SRC}/{f}", a, b, CLAIR if s == "bitar" else "highpass=f=60"), z=.3 if i[0] == "v" else .09 if i[0] == "p" else .05); x *= min(.15 / force(x), .97 / float(np.abs(x).max()) * 1.5); sons[i] = [r(t), r(len(x) / SR), s]; suite += [x, np.zeros(int(.2 * SR), np.float32)]; t += len(x) / SR + int(.2 * SR) / SR
    sortie["paroles"] = {"fichier": "lecteur/paroles.mp4", "poids": ecrire("paroles", np.concatenate(suite), "72k"), "sons": sons}; print("paroles et lettres :", len(sons), "sons,", sortie["paroles"]["poids"] // 1024, "Ko")
for s in [int(k) for k in sys.argv[3:]]:
    C = json.load(open(f"{SRC}/coran/cale.json"))[str(s)]; x = lis(f"{SRC}/coran/menshawi_{s:03d}.mp3"); x *= .15 / force(x); L = []  # chaque lecture : [verset, phrases]
    if s != 1: L.append((0, C["avant"]))
    for v, P in sorted(C["v"].items(), key=lambda q: int(q[0])): L.append((int(v), P))
    bout = lambda P: (P[0]["m"][0][0], max(P[-1]["e"][1], P[-1]["m"][-1][1])); G = []
    for v, P in L:
        a, b = bout(P)
        if G and (b - bout(G[-1][0][1])[0] <= MAX or G[-1][-1][1][-1].get("j")): G[-1].append((v, P))
        else: G.append([(v, P)])
    V, F = {}, []; limites = [bout(P) for _, P in L]; h = int(.02 * SR)
    def creux(p, q):  # le point le plus silencieux entre deux lectures
        i, j = int(p * SR), int(q * SR)
        if j - i < 3 * h: return (p + q) / 2
        e = [float((x[k:k + h] ** 2).mean()) for k in range(i, j - h, h)]; return (i + (int(np.argmin(e)) + .5) * h) / SR
    n = 0
    for g in G:
        a0, b0 = limites[n][0], limites[n + len(g) - 1][1]; av = limites[n - 1][1] if n else max(0, a0 - .5); ap = limites[n + len(g)][0] if n + len(g) < len(limites) else min(len(x) / SR, b0 + .6)
        a, b = max(creux(av, a0) if n else a0 - .2, a0 - .3, 0), min(creux(b0, ap) if n + len(g) < len(limites) else b0 + .5, b0 + .5, len(x) / SR); nom = f"c{s:03d}-{len(F) + 1}"; F.append([f"lecteur/{nom}.mp4", ecrire(nom, bords(x[int(a * SR):int(b * SR)].copy(), .02, .12), "56k")])
        c = lambda t: r(t - a + TETE)
        for v, P in g: V[v] = {"f": len(F) - 1, "p": [{"i": y.get("i", 0), "m": [[c(p), c(q)] for p, q in y["m"]], "e": [c(y["e"][0]), c(y["e"][1])], **({"k": [[c(p), c(q)] for p, q in y["k"]]} if "k" in y else {}), **({"j": 1} if y.get("j") else {}), **({"z": c(y["z"])} if "z" in y else {})} for y in P]}
        n += len(g)
    T = f"{PAGE}/lecteur/coran.json"; tout = json.load(open(T)) if os.path.exists(T) else {}; tout[str(s)] = {"f": F, "v": V}; json.dump(tout, open(T, "w"), separators=(",", ":")); pauses = {str(v): [y["i"] + len(y["m"]) - 1 for y in P[:-1]] for v, P in L if v and len(P) > 1}; sortie["coran"][str(s)] = {"n": len(F), "poids": sum(k for _, k in F), **({"p": pauses} if pauses else {})}; print("sourate", s, ":", len(F), "morceaux,", sum(k for _, k in F) // 1024, "Ko", flush=True)
json.dump(sortie, open(M, "w"), separators=(",", ":"))
