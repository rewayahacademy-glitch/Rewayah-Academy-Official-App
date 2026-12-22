"""Cale chaque mot du Coran sur la voix du cheikh : quand il dit le mot, le mot s'allume. Les enfants qui répètent sont calés aussi.

Usage : python voix/caler_coran.py <dossier des lectures> <texte.json> <sortie.json> [sourates]
Lit   : <dossier>/em/SSS.npy (la probabilité de chaque son, 50 fois par seconde), <dossier>/coupes.json (qui parle, à peu près quand)
Écrit : pour chaque verset, ses phrases : les mots [début, fin] dits par le cheikh, puis le passage où les enfants répètent.

Le texte est celui du Mushaf de Médine, jamais retapé : il est seulement traduit en suite de sons, pour l'oreille de l'ordinateur. Rien ici ne
juge une récitation ; c'est un repère de temps, à faire écouter à un enseignant."""
import json, subprocess, sys, numpy as np
try: from numba import njit
except ImportError: njit = lambda f: f  # sans numba : le même résultat, cent fois plus lent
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

NOMS = {s: k for k, s in enumerate(SONS)}
def entend(E):
    """Pour chaque pas : le silence, puis la vraisemblance de chacun de nos sons (la meilleure de ses variantes)."""
    return np.stack([E[:, V["<pad>"]]] + [np.maximum(E[:, [V[x] for x in v.split() if x in V]].max(1), -7.5) for v in SONS.values()], 1).astype(np.float32)

@njit
def avance(K, S, B, garde):
    """Le chemin le plus vraisemblable dans la suite « silence, son, silence, son… » ; un son redoublé demande un silence entre les deux."""
    T, n = len(K), 2 * len(S) + 1; D = np.full(n, -1e9, np.float32); N = np.empty(n, np.float32); D[0] = K[0, 0]; D[1] = K[0, 1 + S[0]]
    for t in range(1, T):
        for j in range(n):
            m, k = D[j], 0
            if j and D[j - 1] > m: m, k = D[j - 1], 1
            if j > 2 and j & 1 and S[j >> 1] != S[(j >> 1) - 1] and D[j - 2] > m: m, k = D[j - 2], 2
            N[j] = m + (K[t, 1 + S[j >> 1]] if j & 1 else K[t, 0])
            if garde: B[t, j] = k
        D, N = N, D
    return D

def suite(blocs): return np.array([NOMS[s] for b in blocs for m in phrase(b) for s in m], np.int64)
VIDE = np.zeros((1, 1), np.int8)
@njit
def chemin(K, S):
    """À quel pas commence et finit chaque son de la suite S."""
    T, n = len(K), 2 * len(S) + 1; B = np.zeros((T, n), np.int8); D = avance(K, S, B, True); e = n - 1 if D[n - 1] >= D[n - 2] else n - 2; deb = np.zeros(len(S), np.int64); fin = np.zeros(len(S), np.int64)
    for t in range(T - 1, -1, -1):
        if e & 1:
            if not fin[e >> 1]: fin[e >> 1] = t + 1
            deb[e >> 1] = t
        e -= B[t, e]
    return deb, fin

def niveau(fichier, n):
    """La force de la voix, pas par pas, en décibels sous la voix pleine. Au-dessus de -16 on entend quelqu'un ; sous -18, c'est un silence."""
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", fichier, "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32); h = int(F * 16000)
    e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); e = 20 * np.log10(np.convolve(e, np.ones(3) / 3, "same") + 1e-6); return np.pad(e - np.percentile(e, 95), (0, max(0, n - len(e))), constant_values=-60)[:n]

def depart(E, J, W, mot):
    """Le premier mot accroché à la voix d'avant : si un silence le coupe, et que ses premiers sons s'entendent bien mieux après, il commence après."""
    a, z = W[0]; o = np.flatnonzero(np.diff(np.concatenate([[0], (J[a:z] < -18).astype(int), [0]]))); S = suite([[mot]])[:3]
    for x, y in zip(o[::2], o[1::2]):
        if y - x >= 10 and y < z - a - 1:
            if E[a + y:z, 1 + S].max(0).sum() > E[a:a + x + 1, 1 + S].max(0).sum() + 6: W[0][0] = a + int(y)
            return

def caler(E, blocs):
    """`blocs` : des phrases (listes de mots), dans l'ordre où on les entend. Rend, pour chacune, [début, fin] de chaque mot et sa note."""
    P = [phrase(b) for b in blocs]; S = suite(blocs); deb, fin = chemin(E, S); notes = [float(E[a:b, 1 + x].max()) for a, b, x in zip(deb, fin, S)]; R = []; k = 0
    for p in P:
        W = []; N = []
        for m in p: W.append([int(deb[k]), int(fin[k + len(m) - 1])]); N += notes[k:k + len(m)]; k += len(m)
        R.append((W, float(np.mean(N))))
    return R

def une(d, s, texte, coupes):
    """Une sourate. Chaque verset est d'abord supposé lu d'un trait ; on cherche ensuite, à l'oreille, où le cheikh l'a coupé, et s'il a repris
    quelques mots avant de continuer. Une phrase = [premier mot, mot d'après le dernier]."""
    E = entend(np.load(f"{d}/em/{s:03d}.npy").astype(np.float32)); J = niveau(f"{d}/menshawi_{s:03d}.mp3", len(E)); Q = J > -16; t = texte[str(s)]; joint = coupes[str(s)].get("ensemble") or []
    G = [("b", 0, t["b"].split())] if s != 1 else [("p", 0, "أَعُوذُ بِٱللَّهِ مِنَ ٱلشَّيۡطَٰنِ ٱلرَّجِيمِ".split())]
    for i, v in enumerate(t["v"], 1):
        if joint and i == joint[1]: G[-1][2].extend(v.split())
        else: G.append(("v", i, v.split()))
    PH = [[(0, len(M))] for _, _, M in G]
    def tout():
        blocs, plan = [], []
        for n, (_, _, M) in enumerate(G):
            for u, w in PH[n]: blocs += [M[u:w], M[u:w]]; plan.append((n, u))
        return caler(E, blocs), plan
    R, plan = tout(); change = False
    for n, (g, i, M) in enumerate(G):
        a, z = R[2 * n][0][0][0], R[2 * n + 1][0][-1][1]; H = coupes[str(s)]["versets"][i - 1] if g == "v" else []
        # Un long verset coupé dérègle ses voisins : on cherche alors dans l'intervalle donné par la hauteur des voix, qui ne connaît pas le texte.
        if H and (sum(1 for b in H if b[0] == 1) > 1 or H[-1][2] - H[0][1] > 14): a, z = int(H[0][1] / F) - 38, int(H[-1][2] / F) + 10
        if len(M) < 2 or ((z - a) * F < 8 and not M[0].startswith("كَلَّا")): continue
        e, q0 = E[max(0, a - 12):z + 30], Q[max(0, a - 12):z + 30]; L = PH[n]
        def peine(L):
            """Ce qui ne va pas : une reprise de trop, des enfants bien plus longs ou plus courts que le cheikh, une voix que rien n'explique."""
            deb, fin = chemin(e, suite([b for u, w in L for b in (M[u:w], M[u:w])])); k, bouts = 0, []
            for u, w in L:
                m = sum(map(len, phrase(M[u:w])))
                for _ in (0, 1): bouts.append((deb[k], fin[k + m - 1])); k += m
            D = [sorted((x[1] - x[0], y[1] - y[0])) for x, y in zip(bouts[::2], bouts[1::2])]; p = sum(100 * max(0, np.log((g - .7 / F) / max(1, c))) for c, g in D if g > .7 / F + c)
            for (_, x), (y, _) in zip(bouts, bouts[1:]):  # une voix qui commence et finit entre deux passages
                g = q0[x:max(x, y - 5)].astype(int); o = np.flatnonzero(np.diff(np.concatenate([[1], g, [0]])))
                r = [(o[c], o[c + 1]) for c in range(1 if len(o) % 2 else 0, len(o) - 1, 2)]; p += 20 * F * sum(v - u for u, v in r if v - u >= 9)
            return p + sum(4 for k in range(len(L) - 1) if L[k + 1][0] < L[k][1])
        def vaut(b): S = suite(b); return float(avance(e, S, VIDE, False)[-2:].max()) + 0.6 * len(S)       # un mot de plus à entendre ne doit pas être un défaut
        def meilleur(C, seuil=None):
            """Le meilleur découpage : la peine se calcule seulement tant qu'elle peut encore changer l'ordre."""
            R = sorted(((vaut([b for u, w in x for b in (M[u:w], M[u:w])]), x) for x in C), key=lambda r: -r[0]); top = seuil or (-1e9, None)
            for v, x in R:
                if v <= top[0]: break
                p = v - peine(x)
                if p > top[0]: top = (p, x)
            return top
        n0 = meilleur([L])[0]
        juste = lambda L: all(w > u for u, w in L) and all(L[k][0] <= L[k + 1][0] <= L[k][1] < L[k + 1][1] for k in range(len(L) - 1))
        def avec(L, q, y, b): return [(L[k][0], y) if k == q else (y - b, L[k][1]) if k == q + 1 else L[k] for k in range(len(L))]
        def voisins(L, q, e, r=7): return [x for x in (avec(L, q, L[q][1] + dy, b) for dy in range(-e, e + 1) for b in range(r)) if x[q + 1][0] >= 0]
        for _ in range(6):
            essais = [y for y in (L[:q] + [(u, x), (x - b, w)] + L[q + 1:] for q, (u, w) in enumerate(L) for x in range(u + 1, w) for b in range(5)) if juste(y)]
            if not essais: break
            top = meilleur(essais)
            # Les coupes se tiennent entre elles : on les ajuste ensemble, avec les mots que le cheikh reprend.
            for _ in range(3):
                avant = top[0]
                for q in range(len(top[1]) - 1): x = top[1]; top = meilleur([y for y in voisins(x, q, 3) + ([z for y in voisins(x, q, 1, 5) for z in voisins(y, q + 1, 1, 5)] if q + 2 < len(x) else []) if juste(y)], top)
                if top[0] <= avant: break
            if top[0] < n0 + 20: break
            n0, L = top; change = True
        PH[n] = L
    if change: R, plan = tout()
    out = {"avant": [], "v": {}}; pire = []
    for k, (n, u) in enumerate(plan):
        g, i, M = G[n]; (T, nt), (K, nk) = R[2 * k], R[2 * k + 1]; depart(E, J, T, M[u]); depart(E, J, K, M[u])
        x = {"i": u, "m": [[round(a * F, 2), round(b * F, 2)] for a, b in T], "e": [round(K[0][0] * F, 2), round(K[-1][1] * F, 2)], "k": [[round(a * F, 2), round(b * F, 2)] for a, b in K], "n": [round(nt, 2), round(nk, 2)]}
        pire.append((round(nt, 2), i)); c = len(t["v"][i - 1].split()) if g == "v" and joint and i == joint[0] else 0
        if c and len(PH[n]) == 1:  # deux versets lus d'un seul souffle : chacun retrouve ses mots (`j` : la suite est au verset d'après ; `z` : là où les enfants reprennent le tout)
            out["v"][str(i)] = [{**x, "m": x["m"][:c], "k": x["k"][:c], "e": [x["e"][0], x["k"][c - 1][1]], "j": 1}]; out["v"][str(i + 1)] = [{**x, "m": x["m"][c:], "k": x["k"][c:], "e": [x["k"][c][0], x["e"][1]], "z": x["e"][0]}]
        else: (out["avant"] if g != "v" else out["v"].setdefault(str(i), [])).append(x)
    return out, sorted(pire)[:3]

if __name__ == "__main__":
    d, ft, sortie = sys.argv[1:4]; texte = json.load(open(ft)); coupes = json.load(open(f"{d}/coupes.json")); V = json.load(open(f"{d}/vocab.json")); tout = {}
    try: tout = json.load(open(sortie))
    except Exception: pass
    for s in [int(x) for x in sys.argv[4:]]:
        out, pire = une(d, s, texte, coupes); tout[str(s)] = out; print(s, "notes les plus basses :", pire, "| phrases :", {k: len(v) for k, v in out["v"].items() if len(v) > 1}, flush=True); json.dump(tout, open(sortie, "w"))
