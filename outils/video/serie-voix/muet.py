"""Les endroits où la voix se tait : une phrase entière qu'on lit, ou une réplique dont on ne garde que le début.

Usage : python3 muet.py v67 …                                  les phrases muettes : leur durée dans mesures/<video>.json, l'ancienne voix à l'abri hors de studio/public
        python3 muet.py --garder v12:l8 "Ça me parle, ça !"     ne garde que ces mots d'une réplique déjà enregistrée ; « … | … » : deux morceaux, un souffle entre eux
        python3 muet.py --garder v93:l11 "Je sais. … à la prière," --tait 2      les deux derniers mots de la phrase se lisent, ils ne se disent pas
Une phrase muette (`"muet": "c54_17"`, une clé de sources.json) montre la traduction publiée ; personne ne parle, les bouches restent fermées. `"muet": "nom"` : le Nom
seul, que l'image montre. `"tait": 2` : les derniers mots d'une réplique, écrits mais pas dits (« qu'Allah l'agrée »).
Le temps (le pilote, 25/12/2026 : « le texte reste assez longtemps pour être lu à voix basse ») : 0,5 s pour que la page s'ouvre, 0,42 s par mot
(143 mots par minute : une lecture posée ; la voix de Bilal en dit 170), 0,45 s pour qu'elle se referme. `"lecture": 9` dans la phrase impose une durée.
La réplique d'origine reste à l'abri (`$ATELIER/voix-retirees/<video>/`) : on recoupe toujours à partir d'elle, jamais à partir d'une coupe.
"""
import json, math, os, re, shutil, sys, unicodedata
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/"); OUVRE, MOT, FERME, IPS = 0.5, 0.42, 0.45, 30
TEXTES, MES = S + "src/pubs/serie2/textes/", S + "src/pubs/serie2/mesures/"
jetons = lambda t: re.sub(r"« ", "«\u00a0", re.sub(r" ([?!:;»…])", "\u00a0\\1", t)).split(" ")
nu = lambda m: re.sub("[^a-z0-9ﷺ]", "", "".join(c for c in unicodedata.normalize("NFD", m.lower().replace("œ", "oe")) if not unicodedata.combining(c)))
abri = lambda v: os.path.join(os.environ.get("ATELIER", "/tmp/atelier-videos"), "voix-retirees", v)
lire = lambda f: json.load(open(f, encoding="utf-8"))


def ecrire(v, M):
    json.dump({l["id"]: M[l["id"]] for l in lire(f"{TEXTES}{v}.json")["lignes"] if l["id"] in M}, open(f"{MES}{v}.json", "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))


def mesure(l):
    """Ce que `caler2.py` écrirait si quelqu'un parlait : ici, des mots qui passent au pas de la lecture, une bouche au repos, aucune force."""
    js = jetons(l["texte"]); n = sum(bool(re.search(r"\w", m)) for m in js); d = float(l.get("lecture") or (2.4 if l["muet"] == "nom" else OUVRE + MOT * n + FERME))
    poids = [max(2, len(m)) for m in js]; pas = (d - OUVRE - FERME) / sum(poids); t, mots = OUVRE, []
    for p in poids: mots.append([round(t, 3), round(t + p * pas, 3)]); t += p * pas
    N = math.ceil(d * IPS) + 1
    return {"duree": round(d, 2), "mots": mots, "levres": "X" * N, "force": "0" * N}


def taire(v):
    """Aucune voix ne doit rester à cet endroit : le fichier part à l'abri, dans le dossier privé de l'atelier."""
    for l in lire(f"{TEXTES}{v}.json")["lignes"]:
        f = f"{S}public/audio/{v}/{l['id']}.wav"
        if l.get("muet") and os.path.exists(f): os.makedirs(abri(v), exist_ok=True); shutil.move(f, f"{abri(v)}/{l['id']}.wav"); print(f"{v} {l['id']} : la voix est retirée, gardée dans {abri(v)}")


def garder(v, i, garde, tait=0, sortie=None, pause=0.24):
    """Coupe la réplique `i` : ne reste que `garde` (« a | b » : deux morceaux). `sortie` : le nom de la nouvelle réplique, si ce n'est pas la même. Rend sa mesure."""
    import numpy as np, soundfile as sf
    d, wav = abri(v), f"{S}public/audio/{v}/{i}.wav"; os.makedirs(d, exist_ok=True)
    if not os.path.exists(f"{d}/{i}.json"):   # la première fois : l'original part à l'abri, avec son texte et sa mesure
        l = next(l for l in lire(f"{TEXTES}{v}.json")["lignes"] if l["id"] == i); json.dump({"texte": l["texte"], "mesure": lire(f"{MES}{v}.json")[i]}, open(f"{d}/{i}.json", "w", encoding="utf-8"), ensure_ascii=False)
        if not os.path.exists(f"{d}/{i}.wav"): shutil.copy(wav, f"{d}/{i}.wav")
    o = lire(f"{d}/{i}.json"); m = o["mesure"]; mots = [nu(x) for x in jetons(o["texte"])]; y, sr = sf.read(f"{d}/{i}.wav", always_2d=True); mono = y.mean(1); h = sr // 200
    niveau = lambda t: 10 * np.log10(np.mean(mono[max(0, int(t * sr) - h):int(t * sr) + h] ** 2) + 1e-10)
    fort = np.percentile([niveau(t) for t in np.arange(0.05, len(mono) / sr - 0.05, 0.02)], 90); morceaux, tout, levres, force, t0 = [], [], "", "", 0.0
    for q in garde.split("|"):
        g = [nu(x) for x in jetons(q.strip())]; k = next((k for k in range(len(mots) - len(g) + 1) if mots[k:k + len(g)] == g), None)
        if k is None: raise SystemExit(f"{v} {i} : « {q.strip()} » n'est pas dans « {o['texte']} »")
        a, b = m["mots"][k][0], m["mots"][k + len(g) - 1][1]
        # On coupe au plus bas du son : avant le premier mot gardé, après le dernier.
        if k: c = np.arange(max(m["mots"][k - 1][1] - 0.04, a - 0.3), a + 0.005, 0.005); c0 = float(max(c, key=lambda t: (-round(niveau(t) / 3), t)))
        else: c0 = 0.0
        if k + len(g) < len(mots): c = np.arange(b - 0.02, max(b, min(m["mots"][k + len(g)][0] + 0.02, b + 0.3)) + 0.005, 0.005); c1 = float(min(c, key=lambda t: (round(niveau(t) / 3), t))); c1 = min(c1 + 0.05, m["mots"][k + len(g)][0]) if niveau(min(c1 + 0.05, len(mono) / sr - 0.01)) < fort - 24 else c1
        else: c1 = len(mono) / sr
        for t, quoi in ((c0, "début"), (c1, "fin")):
            if 0 < t < len(mono) / sr and niveau(t) > fort - 22: print(f"    {v} {i} : à écouter, le {quoi} de « {q.strip()} » coupe dans un son ({niveau(t) - fort:.0f} dB)")
        z = y[int(c0 * sr):int(c1 * sr)].copy(); n1, n2 = min(len(z), int(0.008 * sr)), min(len(z), int(0.035 * sr))
        if c0: z[:n1] *= np.linspace(0, 1, n1)[:, None]
        if c1 < len(mono) / sr: z[-n2:] *= np.linspace(1, 0, n2)[:, None]
        if morceaux: morceaux.append(np.zeros((int(pause * sr), y.shape[1]))); t0 += pause
        tout += [[round(p - c0 + t0, 3), round(r - c0 + t0, 3)] for p, r in m["mots"][k:k + len(g)]]
        N0 = round(t0 * IPS); f0 = round(c0 * IPS); N = math.ceil((c1 - c0) * IPS); levres = levres.ljust(N0, "X")[:N0] + m["levres"][f0:f0 + N]; force = force.ljust(N0, "0")[:N0] + m["force"][f0:f0 + N]
        morceaux.append(z); t0 += len(z) / sr
    voix = np.concatenate(morceaux); d1 = len(voix) / sr; sf.write(f"{S}public/audio/{v}/{sortie or i}.wav", voix, sr, subtype="PCM_16")
    if tait:   # les mots qu'on lit après la voix : ils s'éclairent un à un, puis on laisse le temps
        t = max(d1, tout[-1][1]) + 0.12
        for _ in range(tait): tout.append([round(t, 3), round(t + 0.34, 3)]); t += 0.34
        d1 = t + 0.55
    N = math.ceil(d1 * IPS) + 1; print(f"{v} {sortie or i} : la voix garde « {garde} » ({len(voix) / sr:.2f} s)" + (f", puis {tait} mots se lisent ({d1:.2f} s)" if tait else ""))
    return {"duree": round(d1, 3), "mots": tout, "levres": (levres + "X" * N)[:N], "force": (force + "0" * N)[:N]}


if __name__ == "__main__":
    if sys.argv[1] == "--garder":
        v, i = sys.argv[2].split(":"); n = int(sys.argv[5]) if sys.argv[4:5] == ["--tait"] else 0; M = lire(f"{MES}{v}.json"); M[i] = garder(v, i, sys.argv[3], n); ecrire(v, M); sys.exit()
    for v in sys.argv[1:]:
        L = lire(f"{TEXTES}{v}.json")["lignes"]; M = lire(f"{MES}{v}.json"); taire(v)
        for l in L:
            if l.get("muet"): M[l["id"]] = mesure(l); print(f"{v} {l['id']} : la voix se tait {M[l['id']]['duree']} s ({len(jetons(l['texte']))} mots)")
        ecrire(v, M)
