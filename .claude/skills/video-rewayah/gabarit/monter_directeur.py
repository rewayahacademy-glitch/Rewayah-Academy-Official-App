"""Assemble la matière détourée du directeur d'une vidéo à partir d'une liste de plans/morceaux.
python3 -I monter_directeur.py <plan_json> <projet> [threads]
plan_json : {"prises": {"A": "/chemin/prise.mp4"}, "plans": [ {"nom": "p1", "morceaux": [["A", 2.0, 8.4], ...], "fondu": 5} ]}
Écrit <projet>/elements/directeur_alpha/%04d.png (RGBA 1080x1920, 30 i/s), <projet>/elements/directeur_fenetres.json
(pour chaque plan : de, a en secondes de la séquence), et la planche de contrôle.
"""
import glob, json, os, subprocess, sys, time
import numpy as np, torch
from PIL import Image
plan = json.load(open(sys.argv[1])); projet = sys.argv[2]
torch.set_num_threads(int(sys.argv[3]) if len(sys.argv) > 3 else 2)
sys.path.insert(0, "/tmp/rvm/repo")
from model import MattingNetwork
m = MattingNetwork("resnet50").eval()
m.load_state_dict(torch.load("/tmp/rvm/rvm_resnet50.pth", map_location="cpu"))
travail = os.path.join(projet, "travail", "dir_morceaux"); os.makedirs(travail, exist_ok=True)
sortie = os.path.join(projet, "elements", "directeur_alpha")
if os.path.isdir(sortie) and not os.path.exists(os.path.join(projet, "elements", "directeur_alpha_pilote")):
    os.rename(sortie, os.path.join(projet, "elements", "directeur_alpha_pilote"))
os.makedirs(sortie, exist_ok=True)
for f in glob.glob(os.path.join(sortie, "*.png")): os.unlink(f)

def tens(a): return torch.from_numpy(a).permute(2, 0, 1).float().div(255)[None]

def detourer(prise, t0, t1, tag):
    d = os.path.join(travail, tag); os.makedirs(d, exist_ok=True)
    for f in glob.glob(d + "/*.png"): os.unlink(f)
    n = int(round((t1 - t0) * 30))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(t0), "-i", prise, "-frames:v", str(n), "-vf",
                    "fps=30,scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920", "-an", d + "/%04d.png"], check=True)
    fs = sorted(glob.glob(d + "/*.png")); out = []
    rec = [None] * 4
    with torch.no_grad():
        t = tens(np.array(Image.open(fs[0]).convert("RGB")))
        for _ in range(12): _, _, *rec = m(t, *rec, 0.4)
        for f in fs:
            rgb = np.array(Image.open(f).convert("RGB"))
            _, pha, *rec = m(tens(rgb), *rec, 0.4)
            a = np.clip((pha[0, 0].clamp(0, 1).numpy() - 0.03) / 0.94, 0, 1)
            out.append(np.dstack([rgb, (a * 255 + 0.5).astype(np.uint8)]))
    return out

idx = 0; fen = {}; tous = []
t_deb = time.time()
for p in plan["plans"]:
    seq = []; fond = p.get("fondu", 5)
    for k, (pr, t0, t1) in enumerate(p["morceaux"]):
        fr = detourer(plan["prises"][pr], t0, t1, f"{p['nom']}_{k}")
        print(p["nom"], k, pr, t0, t1, len(fr), "images", "%.0fs" % (time.time() - t_deb), flush=True)
        if not seq: seq = fr
        else:
            n = min(fond, len(seq), len(fr))
            for i in range(n):
                w = (i + 1) / (n + 1)
                A, B = seq[len(seq) - n + i].astype(np.float32), fr[i].astype(np.float32)
                al = (A[..., 3:4] * (1 - w) + B[..., 3:4] * w)
                col = (A[..., :3] * A[..., 3:4] * (1 - w) + B[..., :3] * B[..., 3:4] * w) / np.maximum(al, 1)
                seq[len(seq) - n + i] = np.dstack([col, al]).clip(0, 255).astype(np.uint8)
            seq += fr[n:]
    fen[p["nom"]] = {"de": round(idx / 30, 3), "a": round((idx + len(seq)) / 30, 3), "images": len(seq)}
    for a in seq:
        idx += 1; Image.fromarray(a, "RGBA").save(os.path.join(sortie, f"{idx:04d}.png"), compress_level=3)
        tous.append(idx)
json.dump(fen, open(os.path.join(projet, "elements", "directeur_fenetres.json"), "w"), indent=1)
vues = tous[::15][:40]
cols = 20; rows = (len(vues) + cols - 1) // cols
pl = Image.new("RGB", (135 * cols, 240 * rows), (134, 82, 230))
for k, i in enumerate(vues):
    im = Image.open(os.path.join(sortie, f"{i:04d}.png")).resize((135, 240)); pl.paste(im, ((k % cols) * 135, (k // cols) * 240), im)
pl.save(os.path.join(projet, "elements", "controle_detourage.jpg"), quality=88)
print("fini", idx, "images", fen)
