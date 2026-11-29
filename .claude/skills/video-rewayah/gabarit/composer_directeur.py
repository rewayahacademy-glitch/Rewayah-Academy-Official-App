"""Présence continue du directeur : assemble, pour toute la durée d'une vidéo, une séquence détourée sans coupe franche.

    python3 -I composer_directeur.py <projet> <bibliotheque> [--images 12,340,...] [--fils 4] [--graine texte]

Lit  <projet>/sortie/montage.json (écrit par rendu.cjs : plans, durées, "directeur_etat" de chaque plan) et <bibliotheque>/index.json.
Écrit <projet>/elements/directeur_alpha/%04d.png : UNE image par image de la vidéo (RGBA 1080 x 1920), déjà retournée si besoin,
recadrée (même place de tête d'un segment à l'autre), à la même luminosité ; <projet>/elements/directeur_continu.json (le plan de
montage : segments, raccords, coûts) et la planche elements/controle_continu.jpg.

Règles (directeur, 29/11/2026 : « toujours en vue, jamais d'apparition brusque ») :
- aucune coupe franche : entre deux segments, un fondu enchaîné de 8 à 15 images, guidé par le flux optique (les deux images
  sont déformées l'une vers l'autre avant d'être mélangées : pas de double tête) ;
- le point de raccord est cherché automatiquement : on compare toutes les paires (image de sortie du segment qui part, image
  d'entrée du segment qui arrive) sur la tête recadrée ; on évite les clignements et les bouches ouvertes ;
- aucune image figée : un segment se joue à vitesse normale ; quand il finit, un autre le relaie ; jamais de boucle sur le même
  passage tant qu'il reste d'autres segments de l'état.
"""
import glob, hashlib, json, math, os, sys, time
import numpy as np
import cv2
from PIL import Image

cv2.setNumThreads(1)
FPS = 30
W, H = 1080, 1920
TW, TH = 108, 192          # vignettes de comparaison
PAS = W // TW


def arg(nom, defaut=None):
    return sys.argv[sys.argv.index("--" + nom) + 1] if "--" + nom in sys.argv else defaut


projet, bib = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
montage = json.load(open(os.path.join(projet, "sortie", "montage.json")))
idx = json.load(open(os.path.join(bib, "index.json")))
analyse = json.load(open(os.path.join(bib, "analyse.json")))
NB = montage["nb"]
graine = int(hashlib.sha1((arg("graine", montage.get("titre") or "") or "").encode()).hexdigest()[:8], 16)
rng = np.random.default_rng(graine)
sortie = os.path.join(projet, "elements", "directeur_alpha")
os.makedirs(sortie, exist_ok=True)

# ───────── 1. Les segments : vignettes, ancre de la tête, luminosité ─────────
os.makedirs(os.path.join(bib, "vignettes"), exist_ok=True)


def chemin_image(e, i):
    if e.get("inverse"): i = e["images"] - 1 - i          # segment joué à l'envers (la tête revient de côté vers de face)
    return os.path.join(bib, idx["cache"], e["source"], f"{e['k0'] + i:06d}.png")


def vignettes(e):
    """(n, 192, 108, 2) : gris et alpha de chaque image du segment (non retournées). Mises en cache."""
    f = os.path.join(bib, "vignettes", f"{e['source']}_{e['k0']}_{e['images']}{'_inv' if e.get('inverse') else ''}.npy")
    if os.path.exists(f): return np.load(f)
    out = np.zeros((e["images"], TH, TW, 2), np.uint8)
    for i in range(e["images"]):
        im = np.array(Image.open(chemin_image(e, i)).convert("RGBA").resize((TW, TH), Image.BILINEAR))
        out[i, ..., 0] = im[..., :3].mean(-1).astype(np.uint8); out[i, ..., 1] = im[..., 3]
    np.save(f, out)
    return out


def ancre(vig, miroir):
    """Sommet de la coiffe (x, y en vignette) : médiane sur le segment. Stable quand la tête tourne."""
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


DONNEES = {}
def donnees(e):
    cle = (e["id"], e["miroir"], bool(e.get("inverse")))
    if cle not in DONNEES:
        v = vignettes(e)
        DONNEES[cle] = {"vig": v[:, :, ::-1] if e["miroir"] else v, "ancre": ancre(v, e["miroir"])}
    return DONNEES[cle]


ecoutes = [e for e in idx["segments"] if e["etat"] == "ecoute" and e["qualite"] == "bon"]
CAN_A = np.median([donnees(e)["ancre"] for e in ecoutes], axis=0)           # place canonique de la coiffe
CAN_IPD = float(np.median([e["tete"]["ipd"] for e in ecoutes]))
CAN_LUM = float(np.median([e["luminosite"] for e in ecoutes if e["luminosite"]]))


def transformation(e, echelle=1.0):
    """Matrice 2x3 (src -> dst), à l'échelle `echelle` de l'image pleine. Ancre sur la coiffe, taille sur l'écart des yeux."""
    d = donnees(e); ax, ay = d["ancre"]
    s = float(np.clip(CAN_IPD / max(e["tete"]["ipd"], 1e-3), 0.93, 1.07))
    k = echelle
    cx, cy = ax * PAS * k, ay * PAS * k                                      # ancre du segment (pixels à cette échelle)
    tx, ty = CAN_A[0] * PAS * k, CAN_A[1] * PAS * k
    return np.array([[s, 0, tx - s * cx], [0, s, ty - s * cy]], np.float32)


def gain(e):
    return float(np.clip(CAN_LUM / e["luminosite"], 0.8, 1.45)) if e.get("luminosite") else 1.0


def image(e, i):
    """Image `i` du segment, en pleine taille, retournée, recadrée, à la bonne luminosité."""
    im = cv2.imread(chemin_image(e, int(np.clip(i, 0, e["images"] - 1))), cv2.IMREAD_UNCHANGED)   # BGRA
    im = cv2.cvtColor(im, cv2.COLOR_BGRA2RGBA)
    if e["miroir"]: im = im[:, ::-1]
    im = cv2.warpAffine(np.ascontiguousarray(im), transformation(e), (W, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    g = gain(e)
    if abs(g - 1) > 0.02:
        im = im.copy(); im[..., :3] = np.clip(im[..., :3].astype(np.float32) * g, 0, 255).astype(np.uint8)
    return im


# Les clignements et bouches ouvertes (analyse à 15 i/s, ramenée à 30 i/s) : on ne raccorde pas à travers.
def drapeaux(e):
    a = analyse[e["source"]]
    n = e["images"]; clign = np.zeros(n, bool)
    for i in range(n):
        t = e["de"] + ((n - 1 - i) if e.get("inverse") else i) / FPS
        x = a[min(len(a) - 1, int(t * 15))]
        clign[i] = bool(x["face"] and (x["paup"] > 0.4 or x["bouche"] > 0.25))
    return clign


FLAGS = {}
def clign(e):
    if e["id"] not in FLAGS: FLAGS[e["id"]] = drapeaux(e)
    return FLAGS[e["id"]]


def crop(v):
    y0 = int(round(CAN_A[1])); x0 = int(round(CAN_A[0]))
    return v[max(0, y0 - 2): y0 + 80, max(0, x0 - 32): x0 + 32]


def feat(e):
    """Tête recadrée après transformation, gris prémultiplié par l'alpha : (n, h, w) float32 0..1."""
    d = donnees(e)
    if "feat" not in d:
        M = transformation(e, 1.0 / PAS); out = []
        for v in d["vig"]:
            g = cv2.warpAffine(np.ascontiguousarray(v[..., 0]), M, (TW, TH), flags=cv2.INTER_LINEAR)
            a = cv2.warpAffine(np.ascontiguousarray(v[..., 1]), M, (TW, TH), flags=cv2.INTER_LINEAR)
            out.append(crop((g.astype(np.float32) * a.astype(np.float32) / 255.0 / 255.0 * gain(e))))
        d["feat"] = np.array(out, np.float32)
    return d["feat"]


# ───────── 2. Les états voulus, plan par plan ─────────
spans = []   # (g0, g1, etat)
for p in montage["plans"]:
    g0, g1 = int(round(p["debut"] * FPS)), int(round(p["fin"] * FPS))
    if p.get("directeur_etats"):
        liste = sorted(p["directeur_etats"], key=lambda x: x["quand"])
        pts = [(g0, p.get("directeur_etat") or "ecoute")] + [(int(round(x["quand"] * FPS)), x["etat"]) for x in liste]
        for k, (a, et) in enumerate(pts):
            b = pts[k + 1][0] if k + 1 < len(pts) else g1
            if b > a: spans.append((a, b, et))
    else: spans.append((g0, g1, p.get("directeur_etat") or "ecoute"))
if spans[-1][1] < NB: spans[-1] = (spans[-1][0], NB, spans[-1][2])
# fusionne deux plans de suite dans le même état : pas de raccord inutile
fus = []
for s in spans:
    if fus and fus[-1][2] == s[2]: fus[-1] = (fus[-1][0], s[1], s[2])
    else: fus.append(s)
spans = fus

# prises réelles futures : { "directeur": { "prise": "...", "de", "a" } } -> à ajouter comme segment par l'appelant (non géré ici : voir SKILL.md)

BY = {}
for e in idx["segments"]: BY.setdefault(e["etat"], []).append(e)
for e in list(idx["segments"]):
    if e.get("role") == "entree":
        r = dict(e); r["id"] = e["id"] + "r"; r["etat"] = "retour"; r["inverse"] = True; r["tourne"] = False; r["role"] = "retour"
        BY.setdefault("retour", []).append(r)
BY["tenue_praxis"] = [e for e in BY.get("regarde_praxis", []) if e.get("role") == "tenue"]
usage = {}


def cout(A, i, B, j, X):
    fa, fb = feat(A), feat(B)
    d = 0.0; n = 0
    for k in range(0, X + 1, 3):
        a = fa[min(i + k, len(fa) - 1)]; b = fb[min(j + k, len(fb) - 1)]
        if a.shape != b.shape: return 9.0
        d += float(np.abs(a - b).mean()); n += 1
    d /= n
    ca, cb = clign(A), clign(B)
    if ca[i: i + X + 1].any() or cb[j: j + X + 1].any(): d += 0.12
    return d


def meilleur(cur, g_cur0, j_cur0, cibles, fen, jmax_frac, X=12, interdits=()):
    """Cherche (cout, B, j, g_sortie) : B parmi `cibles`, sortie de `cur` à une image globale de `fen` (a, b)."""
    best = None
    for B in cibles:
        if B["id"] in interdits and len(cibles) > 1: continue
        jmax = max(0, min(B["images"] - 2 * X - 12, int(B["images"] * jmax_frac)))
        pen = (0.03 if B["qualite"] != "bon" else 0.0) + 0.06 * usage.get(B["id"], 0)
        pj = 0.35   # entrer tard dans un segment, c'est le gaspiller
        for g in range(fen[0], fen[1] + 1, 2):
            i = j_cur0 + (g - g_cur0)
            if i < 2 or i + X >= cur["images"]: continue
            for j in range(0, jmax + 1, 3):
                c = cout(cur, i, B, j, X) + pen + pj * j / B["images"]
                if best is None or c < best[0]: best = (c, B, j, g)
    return best


items = []   # { e, g_in, j_in, X }  : l'image globale g montre e[j_in + g - g_in]


def couvre(it): return it["g_in"] + (it["e"]["images"] - 1 - it["j_in"])   # dernière image globale que l'item peut montrer


def choisir_depart(etat):
    c = sorted(BY[etat], key=lambda e: (e["qualite"] != "bon", usage.get(e["id"], 0), rng.random()))
    return c[0]


t0 = time.time()
e0 = choisir_depart(spans[0][2]); usage[e0["id"]] = 1
j0 = 0
items.append({"e": e0, "g_in": 0, "j_in": j0, "X": 0, "cout": 0.0})
log = []


def raccorder(g_cible, etat, fen_avant=14, fen_apres=6, jfrac=0.35):
    """Ajoute un item `etat` en partant du dernier, au plus près de l'image globale g_cible."""
    cur = items[-1]
    X = 12
    fin_possible = couvre(cur) - X - 1
    debut_ok = cur["g_in"] + cur["X"] + 6
    a = max(debut_ok, g_cible - fen_avant); b = min(g_cible + fen_apres, fin_possible)
    if b < a: a = b = fin_possible                              # l'item courant s'épuise : on part au dernier moment possible
    cibles = [e for e in BY.get(etat, []) if e["id"] != cur["e"]["id"]] or BY["ecoute"]
    if etat in ("tenue_praxis", "retour") and not BY.get(etat): cibles = BY["ecoute"]
    r = meilleur(cur["e"], cur["g_in"], cur["j_in"], cibles, (a, b), jfrac, X, interdits=(cur["e"]["id"],))
    if r is None: raise SystemExit(f"aucun raccord possible vers {etat} vers l'image {g_cible}")
    c, B, j, g = r
    X = 15 if c > 0.10 else (12 if c > 0.05 else 9)
    usage[B["id"]] = usage.get(B["id"], 0) + 1
    items.append({"e": B, "g_in": g, "j_in": j - 0, "X": X, "cout": round(c, 4), "etat": etat})
    log.append(f"image {g} ({g / FPS:.2f} s) : {cur['e']['id']} -> {B['id']} ({etat}), fondu {X} images, coût {c:.3f}")


items[0]["etat"] = spans[0][2]
BY["entree_praxis"] = [e for e in BY.get("regarde_praxis", []) if e.get("role") == "entree"]
BY["bref_praxis"] = [e for e in BY.get("regarde_praxis", []) if not e.get("role")]


def suite_pour(it, etat):
    """Quel état relaie le segment courant quand il s'épuise : la tête tournée revient de face (jamais de fondu direct de côté vers de face)."""
    r = it["e"].get("role")
    if r == "entree": return "tenue_praxis"
    if r == "tenue": return "retour"
    return "ecoute"


for (a, b, etat) in spans:
    cur = items[-1]
    if a > 0 and cur.get("etat") != etat:
        if cur["e"].get("tourne") and etat != "regarde_praxis":
            raccorder(a - 36, "retour", fen_avant=20, fen_apres=8); items[-1]["etat"] = "retour"
            raccorder(couvre(items[-1]) - 14, etat, fen_avant=8, fen_apres=0, jfrac=0.4); items[-1]["etat"] = etat
        elif etat == "regarde_praxis":
            ch = "entree_praxis" if (b - a) >= 66 and BY["entree_praxis"] else "bref_praxis"
            raccorder(a, ch); items[-1]["etat"] = etat
        else:
            raccorder(a, etat)
    # tant que l'item courant ne couvre pas la suite, un autre segment le relaie
    while couvre(items[-1]) < min(NB, b + 8):
        st = suite_pour(items[-1], etat)
        raccorder(couvre(items[-1]) - 14, st, fen_avant=20, fen_apres=0, jfrac=0.3)
        items[-1]["etat"] = etat if st == "tenue_praxis" else st

# ───────── 3. Le rendu image par image ─────────
def mont(g):
    """Les items actifs à l'image g : [(item, j, poids)]."""
    k = max(m for m, it in enumerate(items) if it["g_in"] <= g)
    it = items[k]
    if k > 0 and g < it["g_in"] + it["X"]:
        w = (g - it["g_in"] + 1) / (it["X"] + 1)
        w = w * w * (3 - 2 * w)
        prev = items[k - 1]
        return [(prev, None, 1 - w), (it, None, w)]
    return [(it, None, 1.0)]


DIS = None


def flux(A, B):
    """Déplacement des pixels de B vers A (grille de B), calculé en 1/4 de taille, ramené en pleine taille."""
    global DIS
    if DIS is None: DIS = cv2.DISOpticalFlow.create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    def g(im): return (cv2.cvtColor(im[..., :3], cv2.COLOR_RGB2GRAY).astype(np.float32) * (im[..., 3] / 255.0) + 0.0).astype(np.uint8)
    ga, gb = cv2.resize(g(A), (W // 4, H // 4), interpolation=cv2.INTER_AREA), cv2.resize(g(B), (W // 4, H // 4), interpolation=cv2.INTER_AREA)
    f = DIS.calc(gb, ga, None) * 4.0
    return cv2.resize(f, (W, H), interpolation=cv2.INTER_LINEAR)


def morph(A, B, w):
    """A et B (RGBA uint8) ; w de 0 (A) à 1 (B). Chaque image est déformée vers l'autre avant le mélange."""
    f = flux(A, B)
    gx, gy = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))
    def pm(im): x = im.astype(np.float32); x[..., :3] *= x[..., 3:4] / 255.0; return x
    Aw = cv2.remap(pm(A), gx + w * f[..., 0], gy + w * f[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
    Bw = cv2.remap(pm(B), gx - (1 - w) * f[..., 0], gy - (1 - w) * f[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
    m = Aw * (1 - w) + Bw * w
    al = m[..., 3:4]
    rgb = m[..., :3] / np.maximum(al / 255.0, 1e-3)
    return np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8)


def rendre(g):
    act = mont(g)
    ims = [image(it["e"], it["j_in"] + g - it["g_in"]) for it, _, _ in act]
    if len(act) == 1: return ims[0]
    return morph(ims[0], ims[1], act[1][2])


def ecrire(g):
    im = rendre(g)
    cv2.imwrite(os.path.join(sortie, f"{g + 1:04d}.png"), cv2.cvtColor(im, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_PNG_COMPRESSION, 1])
    return g


if __name__ == "__main__":
    cle = hashlib.sha1(json.dumps([[i["e"]["id"], i["e"]["miroir"], i["g_in"], i["j_in"], i["X"]] for i in items]).encode() + (open(__file__, "rb").read())).hexdigest()[:12]
    plan = {"cle": cle, "images": NB, "canon": {"ancre": [float(CAN_A[0]), float(CAN_A[1])], "ipd": CAN_IPD, "lum": CAN_LUM},
            "spans": [{"de": a / FPS, "a": b / FPS, "etat": e} for a, b, e in spans],
            "items": [{"id": i["e"]["id"], "etat": i.get("etat"), "source": i["e"]["source"], "miroir": i["e"]["miroir"], "qualite": i["e"]["qualite"], "g_in": i["g_in"], "t_in": round(i["g_in"] / FPS, 2),
                       "j_in": i["j_in"], "fondu": i["X"], "cout": i.get("cout")} for i in items], "journal": log}
    fplan = os.path.join(projet, "elements", "directeur_continu.json")
    json.dump(plan, open(fplan, "w"), indent=1, ensure_ascii=False)
    print("\n".join(log), flush=True)
    voulues = [int(x) for x in arg("images").split(",")] if arg("images") else list(range(NB))
    # un aperçu demande l'image et son voisinage : les raccords sont déterministes, on rend seulement ce qui est demandé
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
                if n % 100 == 0: print(f"  {n}/{len(voulues)} images ({time.time() - t0:.0f} s)", flush=True)
        if not arg("images"): open(deja, "w").write(cle)
        # planche de contrôle : une image toutes les 0,5 s sur violet
        vues = [g for g in range(0, NB, 15) if os.path.exists(os.path.join(sortie, f"{g + 1:04d}.png"))][:60]
        if vues:
            cols = 20; rows = (len(vues) + cols - 1) // cols
            pl = Image.new("RGB", (108 * cols, 192 * rows), (134, 82, 230))
            for k, g in enumerate(vues):
                im = Image.open(os.path.join(sortie, f"{g + 1:04d}.png")).resize((108, 192)); pl.paste(im, ((k % cols) * 108, (k // cols) * 192), im)
            pl.save(os.path.join(projet, "elements", "controle_continu.jpg"), quality=88)
        print("fini", len(voulues), "images en", f"{time.time() - t0:.0f} s")
