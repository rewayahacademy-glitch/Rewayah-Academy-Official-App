"""Entend-on les bons sons ? Un modèle écrit les sons qu'il entend, sans rien corriger ; on les compare aux sons attendus du texte.

`entendre` devine les mots et les remet d'aplomb : il lit « plus un bruit » quand la voix dit « pluss un bruit ». Celui-ci non (23/12/2026 :
cinq défauts trouvés dans 116 vidéos que `entendre` avait laissées passer).

    python prononciation.py v71 v77 …                          les répliques en service (studio/public/audio/vNN)
    python prononciation.py --prises <répliques> v71:l6 …      chaque prise de ces répliques, une ligne par prise : pour choisir la bonne

Trois contrôles : un mot qui se lit de deux façons (plus, dix, fils, « ils rient »…) et dont la mauvaise lecture s'entend mieux ; une liaison en « z »
dite « s » ; un mot dont trois sons au moins manquent ou changent, une voyelle à l'anglaise. Un mot signalé est à écouter, pas forcément faux.
Avec /opt/outils-video/.venv ; demande phonemizer-fork et espeakng-loader (`usine.sh prononciation` les installe). Modèle : 1,2 Go, au premier usage.
"""
import glob, json, os, re, sys
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__)); S = ICI + "/../studio/"
MODELE = "facebook/wav2vec2-lv-60-espeak-cv-ft"


# ---- les sons attendus ----------------------------------------------------------------------------------------------------------------------
def attendus(textes):
    textes = [re.sub(r"\b([Vv])as-y\b", r"\1azi", t.replace("Rewayah", "Riouaya")) for t in textes]
    import espeakng_loader as e
    from phonemizer import phonemize
    from phonemizer.backend.espeak.wrapper import EspeakWrapper as W
    os.environ["ESPEAK_DATA_PATH"] = e.get_data_path(); W.set_library(e.get_library_path())
    P = phonemize(textes, language="fr-fr", backend="espeak", strip=True, preserve_punctuation=False, with_stress=False, language_switch="remove-flags") if textes else []
    return [p.replace("ʁiwɛja", "ʁiwaja") for p in P]


SONS = set("p b t d k ɡ f v s z ʃ ʒ m n ɲ ŋ l ʁ w j ɥ i e ɛ a ɑ o ɔ u y ø œ ə ɑ̃ ɔ̃ ɛ̃ œ̃ ɹ ɪ ɐ ʊ h x ɾ θ ð".split())


def ids(p):
    p = re.sub(r"[ˈˌ‿\-ː]", "", p).replace("r", "ʁ"); r = []; i = 0
    while i < len(p):
        for n in (2, 1):
            c = p[i:i + n]
            if len(c) == n and c in SONS and c in V: r.append(V[c]); i += n; break
        else: i += 1
    return r


# ---- les sons entendus ----------------------------------------------------------------------------------------------------------------------
def charger():
    global V, I, BL, modele
    for x, y in (("HF_TOKEN", "hf_proxyinjectedplaceholder000000000"), ("HF_HUB_DISABLE_PROGRESS_BARS", "1"), ("DISABLE_SAFETENSORS_CONVERSION", "1"), ("TRANSFORMERS_VERBOSITY", "error")): os.environ.setdefault(x, y)
    import torch
    from huggingface_hub import hf_hub_download
    from transformers import Wav2Vec2ForCTC
    V = json.load(open(hf_hub_download(MODELE, "vocab.json"))); I = {i: t for t, i in V.items()}; BL = V["<pad>"]
    torch.set_num_threads(int(os.environ.get("FILS", "4")))
    modele = torch.ao.quantization.quantize_dynamic(Wav2Vec2ForCTC.from_pretrained(MODELE).eval(), {torch.nn.Linear}, dtype=torch.qint8)   # deux fois plus vite, mêmes sons


def ecouter(f):
    """Une ligne par tranche de 20 ms : la vraisemblance (logarithme) de chaque son."""
    import torch, soundfile as sf
    from scipy.signal import resample_poly
    w, sr = sf.read(f, dtype="float32"); w = w if w.ndim == 1 else w.mean(1); w = resample_poly(w, 16000, sr); w = (w - w.mean()) / (w.std() + 1e-7)
    with torch.no_grad(): return modele(torch.from_numpy(w.astype(np.float32))[None]).logits[0].log_softmax(-1).numpy().astype(np.float64)


def lire(lp):
    g = lp.argmax(1); return " ".join(I[i] for t, i in enumerate(g) if i != BL and (t == 0 or g[t - 1] != i) and not I[i].startswith("<"))


def cout(lp, s):
    """Moins le logarithme de la vraisemblance de la suite de sons s, tous calages confondus."""
    T, n = len(lp), 2 * len(s) + 1; e = [BL] * n; e[1::2] = s; a = np.full(n, -np.inf); a[0], a[1] = lp[0, BL], lp[0, e[1]]
    saut = np.array([k > 1 and e[k] != BL and e[k] != e[k - 2] for k in range(n)])
    for t in range(1, T):
        b = a.copy(); b[1:] = np.logaddexp(b[1:], a[:-1]); c = np.full(n, -np.inf); c[2:] = a[:-2]; a = np.where(saut, np.logaddexp(b, c), b) + lp[t, e]
    return -np.logaddexp(a[-1], a[-2])


def caler(lp, s):
    """Quel son de s à chaque tranche (2k + 1 : le son k ; pair : entre deux sons)."""
    T, n = len(lp), 2 * len(s) + 1; e = np.array([BL] * n); e[1::2] = s; D = np.full((T, n), -np.inf); B = np.zeros((T, n), int); D[0, 0], D[0, 1] = lp[0, BL], lp[0, e[1]]
    for t in range(1, T):
        for k in range(n):
            c = [(D[t - 1, k], k)] + ([(D[t - 1, k - 1], k - 1)] if k else []) + ([(D[t - 1, k - 2], k - 2)] if k > 1 and e[k] != BL and e[k] != e[k - 2] else [])
            v, b = max(c); D[t, k] = v + lp[t, e[k]]; B[t, k] = b
    k = n - 1 if D[-1, -1] > D[-1, -2] else n - 2; w = []
    for t in range(T - 1, -1, -1): w.append(k); k = B[t, k]
    return np.array(w[::-1])


# ---- 1. les mots qui se lisent de deux façons ---------------------------------------------------------------------------------------------------
MOT = re.compile(r"[a-zàâäçéèêëîïôöùûüœæ']+", re.I)
EN_ENT = set("""absent accent agent appartement apprentissage argent aucunement autrement cent changement client comment complètement compliment content correctement dent différent
directement document doucement encouragement engagement enseignement ensuite événement évident excellent exactement finalement franchement gentiment heureusement honnêtement instrument
jugement justement lent lentement logement moment monument mouvement paiement parent patient probablement présent rapidement récent seulement silencieusement simplement souvent sentiment
sérieusement talent tellement tranquillement urgent vent vraiment élément également enfant""".split())


def lectures(mot, avant, apres):
    """Les mauvaises lectures d'un mot à cette place : [(ce qu'on entendrait, écrit comme on l'entend, la bonne lecture écrite de même ou None)]."""
    w, r, suite = mot.lower(), [], apres.lstrip(" ").lower()
    if w == "plus":   # « ne … plus », « non plus », « plus un bruit » : le s ne s'entend jamais ; ailleurs les deux se disent
        if re.search(r"(\bne|\bn['’]\S+|\bnon)\b[^.!?…]*$", avant, re.I) or re.match(r"(une?|rien|aucune?|personne|jamais|envie)\b", suite): r.append(("« pluss »", "plusse", "plu"))
    elif w == "tous": r.append(("« touss »", "tousse", "tou") if re.match(r"(les|ces|[mts]es|[nv]os|leurs|deux|trois|quatre)\b", suite) else ("« tou »", "tou", "tousse"))
    elif w in ("six", "dix") and not suite.startswith("-") and not re.match(r"(à|et|ou|pour|au|pas)\b", suite):
        i, sse, ze = w[0] + "i", w[0] + "isse", w[0] + "ise"
        bon = sse if not re.match(r"[a-zàâéèêîôœ]", suite) else ze if re.match(r"[aeiouyhàâéèêîôœ]", suite) else i
        r += [(f"« {x} »", x, bon) for x in (i, sse, ze) if x != bon]
    elif w == "point" and suite.startswith("com"): r += [("« ponne »", "paune", None), ("« pan »", "pan", None)]   # l'adresse, à la fin de presque toutes les vidéos
    elif w == "fils": r.append(("« fil »", "fil", "fisse"))
    elif w == "sens": r.append(("« sanss »", "sanse", "sang") if re.search(r"\b(je|tu|me|te)\s$", avant, re.I) else ("« san »", "sang", "sanse"))
    elif w in ("est", "as"): r.append((f"« {w}ss »" if w == "as" else "« esste »", {"est": "este", "as": "asse"}[w], None))
    elif re.search(r"[^tv]ient$", w) and w not in EN_ENT: r.append(("la fin « ient » comme « ien »", w[:-4] + "ien", w[:-4] + "ie"))
    elif re.search(r"[^aeoi]ent$", w) and w not in EN_ENT: r.append(("la fin « ent » comme « an »", w[:-3] + "an", None))
    elif w in ("fier", "cher", "hier", "mer", "hiver", "amer", "enfer"): r.append(("la fin « er » comme « é »", w[:-2] + "é", None))
    elif w.endswith("er") and len(w) > 4 and w != "super": r.append(("la fin « er » comme « ère »", w[:-2] + "ère", None))
    elif w in ("mille", "ville", "tranquille"): r.append(("la fin « ille » comme « iye »", w[:-4] + "iye", None))
    elif w.endswith("ille"): r.append(("la fin « ille » comme « il »", w[:-4] + "ile", None))
    return r


# ---- 2 et 3. les liaisons, les sons remplacés -----------------------------------------------------------------------------------------------------
PROCHES = {}
for g in ("a ɑ ɐ ʌ aː ɑː æ", "e ɛ eː ɛː ɪ eɪ", "i iː ɪ j y", "o ɔ oː ɔː oʊ ʊ u", "u uː ʊ o w y ʊɹ", "ø œ ə ɜː əɜ ɚ ɐ ᵻ e ɛ o y", "y yː u i ɥ ʏ", "ɑ̃ ɔ̃ ɑ", "ɔ̃ ɑ̃ o ɔ", "ɛ̃ œ̃ a ɛ ɑ̃ æ", "p b", "t d ɾ", "k ɡ g c",
          "f v", "s z", "ʃ ʒ s tʃ dʒ", "m b", "n ɲ m ŋ nʲ d", "ɲ n nj j", "l ɫ w j", "ʁ ɹ r x χ ɡ ɣ h k w ə", "w u ʁ v o", "j i ʎ"):
    PROCHES.setdefault(g.split()[0], set()).update(g.split())
for a, b in ("bp", "dt", "ɡk", "gk", "vf", "zs", "ʒʃ", "œø", "əø", "ɔo", "ɛe", "ɑa", ("œ̃", "ɛ̃"), "ɥy", "ɹʁ", "ɪi", "ɐa"): PROCHES.setdefault(a, set()).update(PROCHES[b] | {a, b})
VOYELLES, ANGLAIS = tuple("aɑeɛiIoɔuyøœə"), ("eɪ", "oʊ", "aɪ", "aʊ")


def remplaces(lp, texte, sons):
    """[(mot, seconde, ce qu'on attendait, ce qu'on entend)] : liaisons dites « s », puis sons absents ou en trop."""
    P, mots, s, qui = np.exp(lp), sons.split(" "), [], []
    for n, m in enumerate(mots):
        for i in ids(m): s.append(i); qui.append(n)
    if not s or 2 * len(s) + 1 > 2 * len(lp): return []
    w, g, T, par, R = caler(lp, s), lp.argmax(1), len(lp), {}, []
    ecrits = [x for x in re.split(r"[\s-]+", texte) if MOT.search(x)]; meme = len(ecrits) == len(mots); mot = lambda n: ecrits[n] if meme else f"/{mots[n]}/"
    for k, i in enumerate(s):
        z = np.where(w == 2 * k + 1)[0]; a, b = (z[0], z[-1]) if len(z) else (0, 0); n = qui[k]
        if I[i] == "z" and k and k + 1 < len(s) and qui[k + 1] != n and qui[k - 1] == n and I[s[k - 1]] != "s" and I[s[k + 1]][0] in VOYELLES and not (meme and re.search(r"[,.;:!?…»]$", ecrits[n])):
            c, d = max(0, a - 3), min(T, b + 4)
            if P[c:d, V["s"]].max() > .7 and P[c:d, V["z"]].max() < .15: R.append((f"{mot(n)} {mot(n + 1)}", a * .02, "liaison en z", "s")); continue
        if I[i] in ("ə", "h") or I[i] == "z" and (k + 1 == len(s) or qui[k + 1] != n): continue   # ces sons-là peuvent se taire
        c = [V[x] for x in PROCHES.get(I[i], {I[i]}) | {I[i]} if x in V]
        c0, c1 = max(0, a - 2), min(T, b + 3)
        if I[i][0] in VOYELLES and (e := max(ANGLAIS, key=lambda x: P[c0:c1, V[x]].max())) and P[c0:c1, V[e]].max() > .5 and P[c0:c1][:, c].sum(1).max() < .1: R.append((mot(n), a * .02, I[i], e + ", à l'anglaise")); continue
        if P[max(0, a - 4):min(T, b + 5)][:, c].sum(1).max() < .03: par.setdefault(n, []).append((I[i], a * .02))
    for t in range(T):   # un son net, sans rien de semblable autour dans le texte
        i = g[t]
        if i == BL or P[t, i] < .85 or I[i] == "ə" or I[i].startswith("<") or (t and g[t - 1] == i): continue
        pres = [s[(k - 1) // 2] for k in range(max(1, w[max(0, t - 5)] - 2) | 1, w[min(T - 1, t + 5)] + 3, 2) if (k - 1) // 2 < len(s)]
        if not any(i == x or I[i] in PROCHES.get(I[x], ()) or I[x] in PROCHES.get(I[i], ()) for x in pres): par.setdefault(qui[min(len(s) - 1, max(0, (w[t] - 1) // 2))], []).append(("+" + I[i], t * .02))
    for n, q in par.items():   # un mot perdu ou changé pour de bon : trois sons au moins
        moins, plus = [x[0] for x in q if x[0][0] != "+"], [x[0][1:] for x in q if x[0][0] == "+"]
        if len(q) >= 3: R.append((mot(n), q[0][1], " ".join(moins) or "rien", " ".join(plus) or "rien"))
    return R


def relire(taches):
    """taches : [(nom, texte, fichier)] → [(nom, texte, sons entendus, [défauts])]"""
    charger(); T = [t for _, t, _ in taches]; E, ou = [], []
    for n, t in enumerate(T):
        for m in MOT.finditer(t):
            av, ap = t[:m.start()], t[m.end():]
            for quoi, faux, bon in lectures(m.group(0), av, ap): E += [av + faux + ap, av + (bon or m.group(0)) + ap]; ou.append((n, m.group(0), quoi))
    A = attendus(T + E); A, E = A[:len(T)], A[len(T):]; sortie = []
    for n, (nom, t, f) in enumerate(taches):
        lp = ecouter(f); s = ids(A[n]); D = []
        for j, (k, m, quoi) in enumerate(ou):
            if k != n: continue
            faux, bons = ids(E[2 * j]), [x for x in (ids(E[2 * j + 1]), s) if x and x != ids(E[2 * j])]   # la bonne lecture, avec ou sans sa liaison
            if faux and bons and (e := min(cout(lp, x) for x in bons) - cout(lp, faux)) > 2: D.append(f"« {m} » s'entend {quoi} (écart {e:.0f})")
        D += [f"« {m} » à {q:.1f} s : attendu {x}, entendu {y}" for m, q, x, y in remplaces(lp, t, A[n])]
        sortie.append((nom, t, lire(lp), D))
    return sortie


if __name__ == "__main__":
    a = sys.argv[1:]; prises = a.pop(1) if a[:1] == ["--prises"] else None; a = a[1:] if prises else a
    taches = []
    for x in a:
        v, _, l = x.partition(":"); L = json.load(open(f"{S}src/pubs/serie2/textes/{v}.json", encoding="utf-8"))["lignes"]
        for r in L:
            if l and r["id"] != l: continue
            t = r.get("dit") or r["texte"]
            for f in (sorted(glob.glob(f"{prises}/{v}/{r['id']}.p*.wav")) if prises else [f"{S}public/audio/{v}/{r['id']}.wav"]): taches.append((v + " " + (os.path.basename(f)[:-4] if prises else r["id"]), t, f))
    R = relire(taches); n = 0
    for nom, t, sons, D in R:
        n += bool(D)
        if D or prises: print(f"{nom} | {t}" + "".join("\n    A ECOUTER " + d for d in D) + (f"\n    entendu : {sons}" if prises or D else ""))
    print(f"PRONONCIATION_OK {len(R)} répliques, {n} à écouter")
