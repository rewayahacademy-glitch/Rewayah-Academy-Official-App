"""Mini-série animée : la banque de vrais bruits. Tous viennent de FSD50K (Freesound), seulement des clips du DOMAINE PUBLIC (CC0), vérifié à chaque fois.
Usage : python bruits_vrais.py [nom …]    → studio/public/serie-animee/bruits/<nom>.wav (48 kHz mono, pic −3 dB ; jamais versionné)
Des objets, des pas, un ronflement, et de vrais rires que leurs auteurs ont donnés au domaine public (une femme, un homme : toujours les mêmes). Jamais une parole. Ni musique, ni cloche."""
import json, os, sys, zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np, soundfile as sf
from huggingface_hub import hf_hub_download
from scipy.signal import resample_poly
from bruits import SR, S, SORTIE, attaque, bande, bords, mou, piece, pose, souffle

DEPOT, CLE, ICI = "Fhrozen/FSD50k", "hf_proxyinjectedplaceholder000000000", os.environ.get("FSD", "/tmp/fsd50k")
_info, _sons = {}, {}


def info():
    if not _info:
        for s in ("dev", "eval"):
            for k, v in json.load(open(hf_hub_download(DEPOT, f"metadata/{s}_clips_info_FSD50K.json", repo_type="dataset", local_dir=ICI, token=CLE))).items(): _info[k] = (s, v["license"], v["title"], v["uploader"])
    return _info


def son(k):
    k = str(k)
    if k not in _sons:
        s, lic, *_ = info()[k]
        if "publicdomain/zero" not in lic: sys.exit(f"ARRÊT : {k} n'est pas du domaine public")
        x, sr = sf.read(hf_hub_download(DEPOT, f"clips/{s}/{k}.wav", repo_type="dataset", local_dir=ICI, token=CLE)); x = x.mean(1) if x.ndim > 1 else x
        _sons[k] = bande(resample_poly(x, 160, 147) if sr == 44100 else x, 40, None, 1)
    return _sons[k]


def coupe(k, a, b, e=0.006, s=0.04): x = son(k)[S(a): S(b)]; return bords(x / (np.abs(x).max() + 1e-9), e, s)


def coups(k, n, long, ecart=0.24, avant=0.012, saute=0, propre=False):
    """Les n chocs les plus nets d'un enregistrement, dans l'ordre où ils viennent."""
    x = son(k); e = np.sqrt(np.convolve(x ** 2, np.ones(S(0.004)) / S(0.004), "same")); m = np.maximum(0, e - np.concatenate([np.zeros(S(0.02)), e[: -S(0.02)]])); r = []
    m[: S(0.05)] = 0; m[-S(long):] = 0
    while len(r) < n + saute and m.max() > 0: i = int(m.argmax()); r.append((m[i], i)); m[max(0, i - S(ecart)): i + S(ecart)] = 0
    f = [bords((lambda q: q / (np.abs(q).max() + 1e-9))(x[max(0, i - S(avant)): i - S(avant) + S(long)]), 0.003, long * 0.45) for _, i in sorted(r[saute:], key=lambda q: q[1])]
    return f


R = lambda nom: np.random.default_rng(zlib.crc32(nom.encode()))
def couches(d, *L):
    y = np.zeros(S(d))
    for x, t, g in L: pose(y, x, t, g)
    return y


def boite_tombe():
    r = R("boite"); y = np.zeros(S(2.4)); f = coupe(33913, 0.0, 0.7); m = coupe(414848, *_env(414848)); c = coupe(184742, 0.1, 1.7); l = coupe(398515, *_env(398515, 1.2)); cle = coupe(432913, 0, 1.05)
    for x, t, g in ((mou(r, 0.3, 78, 0.07), 0, 0.8), (m, 0.0, 0.9), (f, 0.0, 0.75), (f, 0.21, 0.42), (f, 0.36, 0.25), (c, 0.05, 0.4), (l, 0.04, 0.55), (cle, 0.42, 0.35)): pose(y, x, t, g)
    return piece(y, r, 0.12)


def _env(k, d=1.0):
    """Le début du plus fort événement et une durée : pour couper sans écouter."""
    x = son(k); e = np.sqrt(np.convolve(x ** 2, np.ones(S(0.01)) / S(0.01), "same")); i = int(np.argmax(e > 0.35 * e.max())); a = max(0, i / SR - 0.02); return a, min(len(x) / SR, a + d)


porte = lambda x, haut=1500: bande(piece(x, R("porte"), 0.06), 60, haut)
def ronfle(a, b): return porte(coupe(419783, a, b, 0.05, 0.12))


def ronfle_coupe():
    """Il ronfle… et s'arrête net au milieu : c'est le silence qu'on entend."""
    x = coupe(419783, 13.95, 14.52, 0.03, 0.02); return porte(np.concatenate([x, np.zeros(S(0.4))]))


B = {
    "ronfle": lambda: ronfle(1.9, 16.6), "ronfle-un": lambda: ronfle(5.4, 6.6), "ronfle-coupe": ronfle_coupe,
    "boite-tombe": boite_tombe, "boite-vacille": lambda: piece(coupe(405761, *_env(405761, 2.2)), R("v"), 0.1),
    "bouton-roule": lambda: piece(coupe(329031, 0.5, 2.6), R("b"), 0.1), "bouton-roule-2": lambda: piece(coupe(329033, 0.0, 2.1), R("b"), 0.1), "cle-tombe": lambda: piece(coupe(432913, 0, 1.05), R("c"), 0.12),
    "papier": lambda: coupe(341805, 0.0, 2.6, 0.02, 0.3), "papier-2": lambda: coupe(341805, 4.3, 6.4, 0.02, 0.3), "page": lambda: coupe(211246, 0.1, 1.7, 0.02, 0.2),
    "vol-1": lambda: coupe(395265, 0, 0.55, 0.004, 0.1), "vol-2": lambda: coupe(389690, 0.32, 0.8, 0.01, 0.1), "chat": lambda: coupe(415107, 0, 0.84, 0.01, 0.1),
    "marmite": lambda: bande(coupe(180935, 1, 17, 0.5, 0.5), 90, 3800), "frigo": lambda: coupe(413566, 0, 15.9, 0.4, 0.4), "horloge": lambda: piece(np.tile(coupe(418896, 0, 2.0, 0.001, 0.01), 4), R("h"), 0.14), "chaise": lambda: piece(coupe(188204, 12.0, 12.75, 0.03, 0.12), R("ch"), 0.12),
}
for nom, k, n, d in (("pas-claque", 260118, 6, 0.3), ("pas-doux", 272539, 6, 0.26), ("ciseaux", 412865, 4, 0.42), ("couteau", 404969, 5, 0.3), ("claque", 395375, 3, 0.35)):
    for i in range(n): B[f"{nom}-{i + 1}"] = (lambda k=k, n=n, d=d, i=i: coups(k, n, d)[i])
def gorgee():
    """Une longue gorgée de thé brûlant : l'air qu'on aspire (un vrai), qui monte et qui frise, puis on avale."""
    d = 0.8; x = coupe(344002, 0.1, 0.1 + d, 0.04, 0.03); t = np.arange(len(x)) / SR; u = t / d
    y = (bande(x, 520, 1700) * (1 - u) * 1.3 + bande(x, 1500, 5200) * u) * (0.45 + 0.55 * np.clip(np.sin(2 * np.pi * (20 + 9 * u) * t), 0, 1)) * u ** 0.6
    z = np.zeros(S(1.5)); pose(z, y / (np.abs(y).max() + 1e-9), 0, 1.0); pose(z, coupe(320139, 1.64, 2.0, 0.004, 0.08), d + 0.1, 0.3); return piece(z, R("gorgee"), 0.09)


# De quoi faire une nuit : du bois qui craque, du thé, une lampe de poche, des grillons dehors.
B.update({
    "bois-craque": lambda: piece(coupe(264156, 0.0, 0.72, 0.004, 0.12), R("bois"), 0.16), "bois-craque-2": lambda: piece(coupe(264154, 0.0, 0.53, 0.004, 0.1), R("bois2"), 0.16),
    "gorgee": gorgee,
    # Un trousseau : il glisse sur la table (trois fois, jamais le même), il tombe dans une main.
    "cles-1": lambda: piece(coupe(336204, 0, 0.6), R("cles"), 0.14), "cles-2": lambda: piece(coupe(336198, 0, 0.5), R("cles"), 0.14), "cles-3": lambda: piece(coupe(336199, 0, 0.6), R("cles"), 0.14), "cles-main": lambda: piece(coupe(405698, 0, 1.6), R("cles"), 0.1),
    "verre-pose": lambda: piece(coupe(272022, *_env(272022, 0.4)), R("verre"), 0.12), "lampe-clic": lambda: piece(coupe(249931, 0.68, 0.98, 0.003, 0.05), R("clic"), 0.06), "grillons": lambda: bande(coupe(395222, 0.2, 13.4, 0.8, 0.8), 1800, 9000),
})
for i, k in enumerate((406271, 406273, 406276, 406278)): B[f"toc-{i + 1}"] = (lambda k=k: bords(son(k)[: S(0.34)], 0.002, 0.15))

# Une poignée qu'on baisse, une porte qui grince en s'ouvrant, quatre pattes qui se posent, un ronronnement, une laine qu'on tire et qui lâche.
B.update({
    "poignee": lambda: piece(coupe(345312, 1.03, 1.5, 0.004, 0.08), R("poignee"), 0.14), "porte-grince": lambda: piece(coupe(352716, 0.36, 1.62, 0.05, 0.25), R("grince"), 0.16),
    "pof": lambda: piece(coupe(405705, 0.0, 0.4, 0.003, 0.14), R("pof"), 0.1), "ronron": lambda: coupe(401825, 0.9, 7.4, 0.35, 0.5),
    "laine-tend": lambda: bande(coupe(330247, 0.38, 1.06, 0.05, 0.08), 200, 4200), "laine-claque": lambda: piece(coupe(82802, 0.88, 1.08, 0.003, 0.06), R("laine"), 0.08),
})

# Une porte qu'on ferme sans la claquer, une bouchée de biscuit, un doigt sur un téléphone, une nappe qui bat, une semelle qui glisse.
B.update({
    "porte-ferme": lambda: piece(coupe(413272, 0.42, 1.5, 0.02, 0.2), R("pf"), 0.1), "croque": lambda: piece(coupe(215639, 0.16, 0.86, 0.01, 0.12), R("cr"), 0.05),
    "nappe": lambda: bande(coupe(280205, 0.2, 1.0, 0.06, 0.25), 90, 5200), "glisse": lambda: bande(coupe(14186, 0.8, 1.5, 0.05, 0.2), 120, 5000),
})
for i in range(5): B[f"touche-{i + 1}"] = (lambda i=i: coups(428634, 5, 0.09, 0.14)[i])

# Une vraie chèvre, des bouchées molles, un coton qui se déchire.
B.update({
    "belement": lambda: piece(np.tanh(2.4 * coupe(273911, 0.46, 1.4, 0.008, 0.16)), R("be"), 0.1),
    "dechire-1": lambda: piece(coupe(389805, 0.72, 0.94, 0.004, 0.06), R("d1"), 0.08), "dechire-2": lambda: piece(coupe(389805, 0.38, 0.58, 0.004, 0.05), R("d2"), 0.08), "dechire-3": lambda: piece(coupe(389805, 2.02, 2.16, 0.004, 0.05), R("d3"), 0.08),
})
for i in range(4): B[f"mache-{i + 1}"] = (lambda i=i: piece(bande(coups(389654, 4, 0.2, 0.3)[i], 120, 6500), R("m"), 0.05))

# Un frigo qu'on ouvre et qu'on referme (les bouteilles tremblent), des assiettes qu'on pose et qu'on fait glisser, un couvercle, un vrai soupir.
B.update({
    "frigo-ouvre": lambda: piece(coupe(427089, 1.18, 1.96, 0.02, 0.2), R("fo"), 0.08), "frigo-ferme": lambda: piece(couches(0.9, (coupe(427089, 4.6, 5.24, 0.003, 0.2), 0, 1.0), (coupe(344364, 3.6, 4.06, 0.003, 0.14), 0, 0.5)), R("ff"), 0.1),
    "assiette-pose": lambda: piece(coupe(418523, 2.2, 2.62, 0.003, 0.12), R("ap"), 0.08), "assiette-pose-2": lambda: piece(coupe(418523, 2.38, 2.62, 0.003, 0.1), R("ap2"), 0.08),
    "assiette-glisse": lambda: piece(coupe(418513, 2.24, 3.04, 0.05, 0.2), R("ag"), 0.06), "assiette-glisse-2": lambda: piece(coupe(418513, 2.86, 3.48, 0.05, 0.16), R("ag2"), 0.06), "assiette-glisse-3": lambda: piece(coupe(418513, 2.56, 3.2, 0.05, 0.16), R("ag3"), 0.06),
    "couvercle": lambda: piece(coupe(389685, 1.06, 1.5, 0.004, 0.14), R("cv"), 0.1), "couvercle-leve": lambda: piece(coupe(389685, 0.78, 1.04, 0.004, 0.1), R("cv2"), 0.1),
    "soupir": lambda: piece(coupe(411022, 0.94, 1.76, 0.03, 0.2), R("so"), 0.06),
})

# Un petit aspirateur : il tourne, il force, il démarre, il s'éteint (un vrai, joué un peu plus vite pour qu'il paraisse petit).
def moteur(k, a, b, v=1.24): x = coupe(k, a, b, 0.04, 0.04); return bande(np.interp(np.arange(0, len(x) - 1, v), np.arange(len(x)), x), 140, 6200)
def demarre():
    x = coupe(28012, 0.2, 3.4); t = np.arange(S(1.1)) / SR; v = 0.35 + 0.89 * np.clip(t / 0.55, 0, 1) ** 1.4; return bande(np.interp(np.cumsum(v), np.arange(len(x)), x) * np.clip(t / 0.2, 0.15, 1), 120, 6200)
B.update({"robot-tourne": lambda: moteur(28012, 0.2, 3.5), "robot-vite": lambda: moteur(28013, 0.2, 5.6, 1.5), "robot-arret": lambda: moteur(28012, 3.4, 5.3), "robot-demarre": demarre})

# Quelqu'un qui dort tout près : trois ronflements, l'air qui ressort, les mêmes dans un coussin ou sous un chat, un nez pincé qui siffle, des joues pleines qui lâchent.
def ralenti(x, v): return np.interp(np.arange(0, len(x) - 1, v), np.arange(len(x)), x)
def siffle(k, d=0.92):
    r = R(f"siffle{k}"); n = S(d); t = np.arange(n) / SR; c = np.interp(t, [0, 0.16, 0.62, d], [[1750, 2250, 2150, 1650], [1850, 2500, 2380, 1700]][k]); h = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.6 * (1 + 0.22 * np.sin(2 * np.pi * 8.5 * t + k))
    return piece((souffle(n, r, c, 0.13) * 1.0 + souffle(n, r, 5200, 1.1) * 0.16) * h, r, 0.08)
def pfff(k, a, b, v):
    x = ralenti(coupe(k, a, b, 0.02, 0.12), v); t = np.arange(len(x)) / SR; return piece(x * (1 - 0.34 * (0.5 + 0.5 * np.sin(2 * np.pi * 27 * t))), R("pf"), 0.07)
for i, (a, b) in enumerate(((0.24, 1.56), (5.0, 6.34), (10.8, 12.14))):
    B[f"ronfle-gros-{i + 1}"] = (lambda a=a, b=b: piece(coupe(432996, a, b, 0.05, 0.12), R("rg"), 0.1)); B[f"ronfle-doux-{i + 1}"] = (lambda a=a, b=b: bande(piece(coupe(432996, a, b, 0.05, 0.12), R("rd"), 0.05), 60, 620, 3))
B.update({"souffle-dort": lambda: piece(coupe(432996, 2.46, 3.4, 0.08, 0.2), R("sd"), 0.06), "siffle-nez-1": lambda: siffle(0), "siffle-nez-2": lambda: siffle(1), "pfff-1": lambda: pfff(406648, 2.28, 2.8, 0.82), "pfff-2": lambda: pfff(406643, 1.18, 1.72, 0.86)})

# Une gorgée qu'on avale de travers : seulement la gorge, tout près.
B["gloup"] = lambda: piece(coupe(320139, 1.64, 2.0, 0.004, 0.08), R("gloup"), 0.06)

# Les rires : une seule femme, un seul homme, pour que chaque narrateur garde le sien.
RIRES = {"rire-k-1": 241500, "rire-k-2": 241574, "rire-k-long": 241537, "rire-k-doux": 344001, "rire-k-petit": 343991, "rire-b-1": 154507, "rire-b-2": 154504, "rire-b-3": 154580, "rire-b-petit": 154529}
for nom, k in RIRES.items(): B[nom] = (lambda k=k: piece(bords(bande(son(k), 90, None, 2), 0.01, 0.08), R("rire"), 0.08))

if __name__ == "__main__":
    SORTIE.mkdir(parents=True, exist_ok=True); noms = sys.argv[1:] or list(B); info()
    with ThreadPoolExecutor(8) as ex: list(ex.map(son, [419783, 33913, 414848, 184742, 398515, 432913, 405761, 329031, 329033, 341805, 211246, 395265, 389690, 415107, 180935, 413566, 418896, 188204, 260118, 272539, 412865, 404969, 395375, 413272, 215639, 280205, 14186, 428634, 406271, 406273, 406276, 406278, *RIRES.values()]))
    for n in noms:
        x = np.asarray(B[n](), float); x = x / (np.abs(x).max() + 1e-9) * 10 ** (-3 / 20); sf.write(SORTIE / f"{n}.wav", x, SR, subtype="PCM_16")
    print(len(noms), "bruits prêts")
