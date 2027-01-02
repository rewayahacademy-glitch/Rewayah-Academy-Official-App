"""Présence continue du directeur : une suite de PLANS LONGS CALMES, changés net, sans fondu.

    python3 -I composer_directeur.py <projet> <bibliotheque> [--images 12,340,...] [--fils 4] [--graine texte]

Lit  <projet>/sortie/montage.json (écrit par rendu.cjs : plans, durées, paroles) et <bibliotheque>/index.json (les plans longs
retenus dans bibliotheque_segments.json).
Écrit <projet>/elements/directeur_alpha/%04d.png : UNE image par image de la vidéo (RGBA 1080 x 1920), recadrée (même place de
tête d'un plan à l'autre), à la même luminosité ; <projet>/elements/directeur_continu.json (le journal : plans choisis, coupes) et la
planche elements/controle_continu.jpg.

Règle du directeur (29/11/2026) : « Les transitions fondues sont très bizarres. Cherche juste un plan long qui ne fait pas de
gestes. Tu prends une seule vidéo, tu la laisses tourner. Ce qu'on veut, c'est que je sois là. Après 10 à 20 secondes, tu changes,
tu donnes un autre plan. Pas couper brusquement, et pas des fondus qui font comme si j'étais un vampire ou un sorcier. »
- AUCUN FONDU, aucune double exposition, aucune déformation : chaque image vient d'un seul plan, joué à vitesse normale ;
- un plan se tient de 10 à 20 s ; le changement de plan est une coupe NETTE, posée de préférence sur un changement de plan de la
  vidéo, sinon sur une pause de la voix (jamais au milieu d'un mot) ; deux plans de suite n'ont pas le même cadrage (le suivant est
  retourné ou rapproché de 10 %), pour que la coupe se lise comme un changement de plan voulu et non comme une saute d'image ;
- jamais d'image figée, jamais de boucle : si un plan doit durer plus que sa source, on change de plan ;
- un plan déjà employé dans la vidéo ne revient qu'une fois toutes les autres sources employées, retourné ou rapproché.

La matière manque (le plus long passage calme des prises fait 5 s) : le composeur prend alors les plans les plus longs, coupe à
la fin de chacun, et ÉCRIT « ALERTE » avec ce qu'il manque (voir SKILL.md §5 ter).
"""
import glob, hashlib, json, math, os, sys, time
import numpy as np
import cv2
from PIL import Image

cv2.setNumThreads(1)
FPS = 30
W, H = 1080, 1920
TW, TH = 108, 192
PAS = W // TW
MIN_PLAN = 8.0      # secondes : « aucun segment de moins de ~8 s »
VISE_MIN, VISE_MAX = 10.0, 20.0
MIN_DURE = int(3.0 * FPS)   # sous 3 s, on ne coupe pas (sauf obligation)


def arg(nom, defaut=None):
    return sys.argv[sys.argv.index("--" + nom) + 1] if "--" + nom in sys.argv else defaut


projet, bib = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
montage = json.load(open(os.path.join(projet, "sortie", "montage.json")))
idx = json.load(open(os.path.join(bib, "index.json")))
NB = montage["nb"]
sortie = os.path.join(projet, "elements", "directeur_alpha")
os.makedirs(sortie, exist_ok=True)
CLIPS = idx["plans"]
if not CLIPS: raise SystemExit("aucun plan long dans la bibliothèque")

# ───────── 1. Les plans : vignettes, ancre de la tête, luminosité ─────────
os.makedirs(os.path.join(bib, "vignettes"), exist_ok=True)


def chemin_image(e, i):
    return os.path.join(bib, idx["cache"], e["source"], f"{e['k0'] + i:06d}.png")


def vignettes(e):
    f = os.path.join(bib, "vignettes", f"{e['source']}_{e['k0']}_{e['images']}.npy")
    if os.path.exists(f): return np.load(f)
    out = np.zeros((e["images"], TH, TW, 2), np.uint8)
    for i in range(e["images"]):
        im = np.array(Image.open(chemin_image(e, i)).convert("RGBA").resize((TW, TH), Image.BILINEAR))
        out[i, ..., 0] = im[..., :3].mean(-1).astype(np.uint8); out[i, ..., 1] = im[..., 3]
    np.save(f, out)
    return out


def ancre(vig, miroir):
    """Sommet de la coiffe (x, y en vignette) : médiane sur le plan."""
    xs, ys = [], []
    for v in vig[:: max(1, len(vig) // 12)]:
        a = v[..., 1] > 128
        if miroir: a = a[:, ::-1]
        r = np.where(a.any(1))[0]
        if not len(r): continue
        y0 = r[0]; band = a[y0 + 1: y0 + 7]
        c = np.where(band.any(0))[0]
        if len(c): xs.append(float(c.mean())); ys.append(float(y0))
    return float(np.median(xs)), float(np.median(ys))


ANCRES = {}
def ancre_de(e, miroir):
    cle = (e["id"], miroir)
    if cle not in ANCRES: ANCRES[cle] = ancre(vignettes(e), miroir)
    return ANCRES[cle]


bons = [e for e in CLIPS if e["qualite"] == "bon"] or CLIPS
CAN_A = np.median([ancre_de(e, False) for e in bons], axis=0)
CAN_IPD = float(np.median([e["tete"]["ipd"] for e in bons]))
CAN_LUM = float(np.median([e["luminosite"] for e in bons if e["luminosite"]]))


def transformation(e, miroir, zoom):
    """Matrice 2x3 (src -> dst) : sommet de la coiffe ramené au point canonique, taille sur l'écart des yeux, `zoom` autour de la coiffe."""
    ax, ay = ancre_de(e, miroir)
    s = float(np.clip(CAN_IPD / max(e["tete"]["ipd"], 1e-3), 0.93, 1.07)) * zoom
    cx, cy = ax * PAS, ay * PAS
    tx, ty = CAN_A[0] * PAS, CAN_A[1] * PAS
    return np.array([[s, 0, tx - s * cx], [0, s, ty - s * cy]], np.float32)


def gain(e):
    return float(np.clip(CAN_LUM / e["luminosite"], 0.8, 1.45)) if e.get("luminosite") else 1.0


def image(v, i):
    """Image `i` de la variante v = (clip, miroir, zoom) : retournée, recadrée, à la bonne luminosité. Aucun mélange avec une autre image."""
    e, miroir, zoom = v
    im = cv2.imread(chemin_image(e, int(np.clip(i, 0, e["images"] - 1))), cv2.IMREAD_UNCHANGED)
    im = cv2.cvtColor(im, cv2.COLOR_BGRA2RGBA)
    if miroir: im = im[:, ::-1]
    im = cv2.warpAffine(np.ascontiguousarray(im), transformation(e, miroir, zoom), (W, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    g = gain(e)
    if abs(g - 1) > 0.02:
        im = im.copy(); im[..., :3] = np.clip(im[..., :3].astype(np.float32) * g, 0, 255).astype(np.uint8)
    return im


# ───────── 2. Les coupes possibles ─────────
# 0 : début d'un plan de la vidéo ; 1 : milieu d'une pause de la voix (jamais au milieu d'un mot) ; 2 : n'importe où (dernier recours)
coupes = {}
for p in montage["plans"][1:]:
    coupes[int(round(p["debut"] * FPS))] = 0
par = sorted(montage.get("paroles") or [])
for (a0, b0), (a1, b1) in zip(par, par[1:]):
    if a1 - b0 >= 0.12:
        g = int(round((b0 + a1) / 2 * FPS)); coupes.setdefault(g, 1)
coupes = {g: c for g, c in coupes.items() if 0 < g < NB}


def cout_coupe(g): return coupes.get(g, 2)


# ───────── 3. Le choix des plans (un seul passage, du début à la fin) ─────────
def variantes():
    """Chaque plan en quatre cadrages : normal, retourné, rapproché de 10 %, rapproché et retourné. Les normaux d'abord."""
    out = []
    for rang, (miroir, zoom) in enumerate([(False, 1.0), (True, 1.0), (False, 1.10), (True, 1.10)]):
        for e in CLIPS: out.append((e, miroir, zoom, rang))
    return out


VARS = variantes()
graine = int(hashlib.sha1((arg("graine", montage.get("titre") or "") or "").encode()).hexdigest()[:8], 16)
rng = np.random.default_rng(graine)
choix = []          # { v, g_in, g_out, cut_cout }
vus = {}            # (id, miroir, zoom) -> fois
utilises = {}       # id du plan -> fois
journal, alertes = [], []
g0 = 0
prec = None
while g0 < NB:
    reste = NB - g0
    meilleur = None
    for (e, miroir, zoom, rang) in VARS:
        if prec is not None and e["id"] == prec[0]["id"]: continue
        n = e["images"]
        fin_max = min(NB, g0 + n)
        # fins possibles : une coupe de la liste, ou la fin de la vidéo ; le reste ne doit pas être trop court
        if g0 + n >= NB: fins = [(NB, 0)]
        else:
            fins = [(g, cout_coupe(g)) for g in sorted(coupes) if g0 + MIN_DURE <= g <= fin_max and NB - g >= MIN_DURE]
            if not fins:
                g = fin_max if NB - fin_max >= MIN_DURE else max(g0 + MIN_DURE, NB - MIN_DURE)
                if g > g0 + n: continue
                fins = [(g, 2)]
        for g1, c in fins:
            dure = (g1 - g0) / FPS
            # préférence : durée longue (jusqu'à 20 s), coupe sur un plan de la vidéo, plan encore jamais employé, cadrage peu employé, autre prise que le précédent
            score = min(dure, VISE_MAX) - 2.2 * c - 3.0 * utilises.get(e["id"], 0) - 1.0 * rang - (0.6 if e["qualite"] != "bon" else 0.0) \
                - (1.0 if prec is not None and prec[0]["prise"] == e["prise"] else 0.0) - 8.0 * vus.get((e["id"], miroir, zoom), 0) + 0.01 * rng.random()
            if prec is not None and (miroir, zoom) == (prec[1], prec[2]): score -= 2.5   # deux plans de suite : deux cadrages différents
            if meilleur is None or score > meilleur[0]: meilleur = (score, e, miroir, zoom, g1, c)
    if meilleur is None: raise SystemExit(f"aucun plan possible à l'image {g0}")
    _, e, miroir, zoom, g1, c = meilleur
    utilises[e["id"]] = utilises.get(e["id"], 0) + 1
    vus[(e["id"], miroir, zoom)] = vus.get((e["id"], miroir, zoom), 0) + 1
    choix.append({"v": (e, miroir, zoom), "g_in": g0, "g_out": g1, "coupe": c})
    prec = (e, miroir, zoom)
    g0 = g1

for k, it in enumerate(choix):
    e, miroir, zoom = it["v"]
    cad = ("retourné" if miroir else "normal") + (", rapproché" if zoom > 1 else "")
    sur = {0: "début de plan de la vidéo", 1: "pause de la voix", 2: "libre"}[it["coupe"]] if k < len(choix) - 1 else "fin de la vidéo"
    dure = (it["g_out"] - it["g_in"]) / FPS
    journal.append(f"plan {k + 1} : de {it['g_in'] / FPS:.2f} à {it['g_out'] / FPS:.2f} s ({dure:.1f} s) : {e['id']} ({e['source'][-6:]}, {e['de']}-{e['a']} s), cadrage {cad}, coupe nette sur {sur}")
courts = [(it["g_out"] - it["g_in"]) / FPS for it in choix if (it["g_out"] - it["g_in"]) / FPS < MIN_PLAN - 0.01]
plus_long = max(e["images"] for e in CLIPS) / FPS
repris = sum(1 for v in utilises.values() if v > 1)
nb_var = len({(it["v"][0]["id"], it["v"][1], it["v"][2]) for it in choix})
if courts:
    duree = NB / FPS
    besoin = math.ceil(duree / VISE_MAX), math.ceil(duree / VISE_MIN)
    alertes.append(f"ALERTE directeur : {len(courts)} plans sur {len(choix)} font moins de {MIN_PLAN:.0f} s (la règle : 10 à 20 s ; moyenne {duree / len(choix):.1f} s, le plus long {max((it['g_out'] - it['g_in']) for it in choix) / FPS:.1f} s) : "
                   f"le plus long passage calme des prises fait {plus_long:.1f} s. Pour {duree:.0f} s de vidéo il faut {besoin[0]} à {besoin[1]} plans de 10 à 20 s ; il en manque autant. "
                   f"Une vidéo d'écoute neutre de 2 à 3 minutes (face caméra, sans geste, sans regarder l'iPad) les fournirait pour toute la série.")
if nb_var < len(choix):
    alertes.append(f"ALERTE directeur : {len(choix) - nb_var} plans sont le même passage employé deux ou trois fois (retourné ou rapproché) : {len(CLIPS)} passages seulement.")

# ───────── 4. Le rendu image par image (aucun mélange) ─────────
t0 = time.time()


def ecrire(g):
    k = max(m for m, it in enumerate(choix) if it["g_in"] <= g)
    it = choix[k]
    im = image(it["v"], g - it["g_in"])
    cv2.imwrite(os.path.join(sortie, f"{g + 1:04d}.png"), cv2.cvtColor(im, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_PNG_COMPRESSION, 1])
    return g


if __name__ == "__main__":
    cle = hashlib.sha1(json.dumps([[it["v"][0]["id"], it["v"][1], it["v"][2], it["g_in"], it["g_out"]] for it in choix]).encode() + open(__file__, "rb").read()).hexdigest()[:12]
    plan = {"cle": cle, "images": NB, "canon": {"ancre": [float(CAN_A[0]), float(CAN_A[1])], "ipd": CAN_IPD, "lum": CAN_LUM},
            "plans": [{"id": it["v"][0]["id"], "source": it["v"][0]["source"], "retourne": it["v"][1], "zoom": it["v"][2], "de": round(it["g_in"] / FPS, 2), "a": round(it["g_out"] / FPS, 2), "coupe": it["coupe"]} for it in choix],
            "journal": journal, "alertes": alertes}
    json.dump(plan, open(os.path.join(projet, "elements", "directeur_continu.json"), "w"), indent=1, ensure_ascii=False)
    print("\n".join(journal + alertes), flush=True)
    voulues = [int(x) for x in arg("images").split(",")] if arg("images") else list(range(NB))
    deja = os.path.join(projet, "elements", "directeur_continu.cle")
    complet = (not arg("images")) and os.path.exists(deja) and open(deja).read() == cle and len(glob.glob(sortie + "/*.png")) == NB
    if complet:
        print("séquence déjà à jour (clé", cle + ")")
    else:
        if not arg("images"):
            for f in glob.glob(sortie + "/*.png"): os.unlink(f)
        import multiprocessing as mp
        fils = int(arg("fils", "4"))
        with mp.get_context("fork").Pool(fils) as pool:
            for n, g in enumerate(pool.imap_unordered(ecrire, voulues, chunksize=8)):
                if n % 200 == 0: print(f"  {n}/{len(voulues)} images ({time.time() - t0:.0f} s)", flush=True)
        if not arg("images"): open(deja, "w").write(cle)
        pas = max(15, NB // 120)
        vues = [g for g in range(0, NB, pas) if os.path.exists(os.path.join(sortie, f"{g + 1:04d}.png"))][:120]
        if vues:
            cols = 24; rows = (len(vues) + cols - 1) // cols
            pl = Image.new("RGB", (108 * cols, 192 * rows), (134, 82, 230))
            for k, g in enumerate(vues):
                im = Image.open(os.path.join(sortie, f"{g + 1:04d}.png")).resize((108, 192)); pl.paste(im, ((k % cols) * 108, (k // cols) * 192), im)
            pl.save(os.path.join(projet, "elements", "controle_continu.jpg"), quality=88)
        print("fini", len(voulues), "images en", f"{time.time() - t0:.0f} s")
