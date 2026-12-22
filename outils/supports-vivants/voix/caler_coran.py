"""Cale chaque mot du Coran sur la voix du cheikh : quand il dit le mot, le mot s'allume. Les enfants qui répètent sont calés aussi.

Usage : python voix/caler_coran.py <dossier des lectures> <texte.json> <sortie.json> [sourates]
Lit   : <dossier>/em/SSS.npy (la probabilité de chaque son, 50 fois par seconde), <dossier>/coupes.json (qui parle, à peu près quand)
Écrit : pour chaque verset, ses phrases : les mots [début, fin] dits par le cheikh, puis le passage où les enfants répètent.

Le texte est celui du Mushaf de Médine, jamais retapé : il est seulement traduit en suite de sons, pour l'oreille de l'ordinateur. Rien ici ne
juge une récitation ; c'est un repère de temps, à faire écouter à un enseignant."""
import json, sys, numpy as np
F = 0.02  # un pas = 20 ms
V = None
CONS = {"ء": "ʔ", "أ": "ʔ", "إ": "ʔ", "ؤ": "ʔ", "ئ": "ʔ", "ٔ": "ʔ", "ب": "b", "ت": "t", "ث": "θ", "ج": "J", "ح": "H", "خ": "x", "د": "d", "ذ": "ð", "ر": "r", "ز": "z", "س": "s", "ش": "ʃ", "ص": "S", "ض": "D", "ط": "T", "ظ": "Z", "ع": "ʕ", "غ": "ɣ", "ف": "f", "ق": "q", "ك": "k", "ل": "l", "م": "m", "ن": "n", "ه": "h", "و": "w", "ي": "j", "ة": "t"}
SONS = {"ʔ": "ʔ", "b": "b", "t": "t t̪", "θ": "θ s f", "J": "dʒ ʒ ɡ ɟ", "H": "ħ h χ x", "x": "x χ ħ", "d": "d", "ð": "ð z d", "r": "r ɾ ɹ", "z": "z", "s": "s", "ʃ": "ʃ", "S": "s sx", "D": "d dˤ ð", "T": "t t̪", "Z": "ð z dˤ d", "ʕ": "ʕ ʔ a ɑ", "ɣ": "ɣ ʁ ɡ ɹ", "f": "f", "q": "q k", "k": "k", "l": "l ɫ", "m": "m", "n": "n ŋ", "h": "h ħ", "w": "w v ʋ β", "j": "j i iː", "a": "a aː ɑ ɑː ɛ æ ɐ ʌ ɔ", "i": "i iː ɪ e eː ɛ", "u": "u uː ʊ o oː ɔ"}
VOY = {"َ": "a", "ِ": "i", "ُ": "u"}; TAN = {"ً": "a", "ࣰ": "a", "ٌ": "u", "ࣱ": "u", "ٍ": "i", "ࣲ": "i"}; SUK = "ۡ"; CHA = "ّ"
MARQUES = set("ًٌٍَُِّْٰٕٓٔۖۗۘۙۚۛۜ۟۠ۡۢۤۥۦࣰࣱࣲ۪ۭۧۨ۫۬")

def sons(mot, premier, dernier):
    """La suite de sons d'un mot : ce qui s'entend, avec ou sans pause après lui."""
    L = []; i = 0
    while i < len(mot):  # chaque lettre et ses signes
        j = i + 1
        while j < len(mot) and mot[j] in MARQUES: j += 1
        L.append((mot[i], mot[i + 1:j])); i = j
    out = []
    for k, (c, m) in enumerate(L):
        suiv = L[k + 1] if k + 1 < len(L) else None; fin = suiv is None; hamza = "ٔ" in m or "ٕ" in m
        v = next((VOY[x] for x in m if x in VOY), None); t = next((TAN[x] for x in m if x in TAN), None)
        if c == "ٱ":
            if premier and k == 0: out.append("a" if suiv and suiv[0] == "ل" else "i")
            continue
        if c in "اىٰـ" and not hamza:
            if ("ٰ" in m) and (not out or out[-1] != "a"): out.append("a")
            continue
        if c == "ل" and not m and suiv and (CHA in suiv[1]): continue                          # le lam de l'article, fondu dans la lettre solaire
        if c in "وي" and not m.strip("ٓٔ") and not hamza: continue                       # une voyelle longue : rien de plus à entendre
        if c == "ن" and not m: continue                                                         # un nûn fondu dans la lettre qui suit
        s = "ʔ" if hamza and c not in CONS else CONS.get(c)
        if hamza and c in "وي": s = "ʔ"
        if s is None: continue
        if c == "ة" and fin and dernier: out.append("h"); continue
        out.append(s)
        if v and not (fin and dernier): out.append(v)
        elif t:
            if not (fin and dernier): out += [t, "n"] if t and "ࣰ" not in m and "ࣱ" not in m and "ࣲ" not in m else [t]
            elif t == "a" and c != "ة": out.append("a")
        if "ٰ" in m and (not out or out[-1] != "a"): out.append("a")
    # à la pause, un tanwin en « an » écrit avec un alif s'entend « â »
    if dernier and len(L) >= 2 and L[-1][0] in "اى" and any(x in L[-2][1] for x in "ًࣰ") and (not out or out[-1] != "a"): out.append("a")
    return out or ["a"]

def phrase(mots): return [sons(m, i == 0, i == len(mots) - 1) for i, m in enumerate(mots)]

def viterbi(E, S):
    """Le chemin le plus vraisemblable : à quel pas commence et finit chaque son de la suite S. Rend aussi une note par son."""
    vide = E[:, V["<pad>"]]; K = {s: np.maximum(E[:, [V[x] for x in SONS[s].split() if x in V]].max(1), -7.5) for s in set(S)}
    n = 2 * len(S) + 1; T = len(E); D = np.full(n, -1e9, np.float32); B = np.zeros((T, n), np.int8); C = np.empty((T, n), np.float32); C[:, 0::2] = vide[:, None]
    for i, s in enumerate(S): C[:, 2 * i + 1] = K[s]
    double = np.zeros(n, bool)
    for i in range(1, len(S)): double[2 * i + 1] = S[i] == S[i - 1]
    D[0], D[1] = C[0, 0], C[0, 1]
    for t in range(1, T):
        a = D; b = np.concatenate([[-1e9], D[:-1]]); c = np.concatenate([[-1e9, -1e9], D[:-2]]); c[0::2] = -1e9; c[double] = -1e9
        M = np.stack([a, b, c]); k = M.argmax(0); B[t] = k; D = M[k, np.arange(n)] + C[t]
    e = n - 1 if D[n - 1] >= D[n - 2] else n - 2; tot = float(D[e]); Z = np.zeros(T, int)
    for t in range(T - 1, -1, -1):
        Z[t] = e; e -= int(B[t, e])
    deb, fin, note = [], [], []
    for i in range(len(S)):
        I = np.flatnonzero(Z == 2 * i + 1); deb.append(int(I[0])); fin.append(int(I[-1]) + 1); note.append(float(C[I, 2 * i + 1].max()))
    return deb, fin, note, tot

def caler(E, blocs):
    """`blocs` : des phrases (listes de mots), dans l'ordre où on les entend. Rend, pour chacune, [début, fin] de chaque mot et sa note."""
    P = [phrase(b) for b in blocs]; S = [s for p in P for m in p for s in m]; deb, fin, note, tot = viterbi(E, S); R = []; k = 0
    for p in P:
        W = []; N = []
        for m in p: W.append([deb[k], fin[k + len(m) - 1]]); N += note[k:k + len(m)]; k += len(m)
        R.append((W, float(np.mean(N))))
    return R, tot

def une(d, s, B, texte, coupes):
    E = np.load(f"{d}/em/{s:03d}.npy").astype(np.float32); c = coupes[str(s)]; t = texte[str(s)]; joint = c.get("ensemble") or []
    G = [("b", 0, t["b"].split())] if s != 1 else [("p", 0, "أَعُوذُ بِٱللَّهِ مِنَ ٱلشَّيۡطَٰنِ ٱلرَّجِيمِ".split())]
    for i, v in enumerate(t["v"], 1):
        if joint and i == joint[1]: G[-1][2].extend(v.split())
        else: G.append(("v", i, v.split()))
    cadre = {}
    for i, v in enumerate(c["versets"], 1):
        if v: cadre[i] = (v[0][1], v[-1][2])
    blocs = []; plan = []
    for g, i, M in G:
        k = sum(1 for b in c["versets"][i - 1] if b[0] == 1) if g == "v" else 1; P = [M]
        if k > 1 and len(M) >= 6:  # le cheikh a coupé le verset : la durée de chacune de ses phrases dit à peu près où, on essaie les mots voisins
            a, z = cadre[i]; e = E[max(0, int((a - 1.2) / F)):int((z + 1.0) / F)]; D = [b[2] - b[1] for b in c["versets"][i - 1] if b[0] == 1]; poids = np.cumsum([len(x) for x in phrase(M)]); vise = [int(np.searchsorted(poids, poids[-1] * f)) + 1 for f in np.cumsum(D)[:-1] / sum(D)]
            essais = [()]
            for m in vise: essais = [q + (x,) for q in essais for x in range(max(2, m - 2), min(len(M) - 1, m + 2) + 1) if not q or x >= q[-1] + 2]
            P = max(([M[u:w] for u, w in zip((0,) + q, q + (len(M),))] for q in essais + [()]), key=lambda q: caler(e, [r for p in q for r in (p, p)])[1])
        for p in P: blocs += [p, p]; plan.append((g, i, len(p)))
    R, _ = caler(E, blocs); out = {"avant": [], "v": {}}; pire = []
    for n, (g, i, nb) in enumerate(plan):
        (T, nt), (K, nk) = R[2 * n], R[2 * n + 1]; x = {"m": [[round(a * F, 2), round(b * F, 2)] for a, b in T], "e": [round(K[0][0] * F, 2), round(K[-1][1] * F, 2)], "k": [[round(a * F, 2), round(b * F, 2)] for a, b in K], "n": [round(nt, 2), round(nk, 2)]}
        (out["avant"] if g != "v" else out["v"].setdefault(str(i), [])).append(x); pire.append((round(nt, 2), i))
    return out, sorted(pire)[:3]

if __name__ == "__main__":
    d, ft, sortie = sys.argv[1:4]; texte = json.load(open(ft)); coupes = json.load(open(f"{d}/coupes.json")); V = json.load(open(f"{d}/vocab.json")); tout = {}
    try: tout = json.load(open(sortie))
    except Exception: pass
    for s in [int(x) for x in sys.argv[4:]]:
        out, pire = une(d, s, None, texte, coupes); tout[str(s)] = out; print(s, "notes les plus basses :", pire, "| phrases :", {k: len(v) for k, v in out["v"].items() if len(v) > 1}, flush=True); json.dump(tout, open(sortie, "w"))
