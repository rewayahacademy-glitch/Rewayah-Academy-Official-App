"""Regarder les endroits qui comptent d'une vidéo finie, une rangée par passage : neuf images, de juste avant à juste après.

Usage : python3 pellicule.py planche.png v24 v12          les passages où la voix se tait (`muet`, `tait`)
        python3 pellicule.py planche.png v97:l10 v98:l9   une réplique précise (un hadith dit par la voix : sa référence se lit-elle dès l'ouverture ?)
"""
import concurrent.futures as cf, json, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/"); SERIE = S + "src/pubs/serie2/"; L, H, N = 236, 420, 9


def passages(quoi):
    v, _, une = quoi.partition(":"); d = json.load(open(f"{SERIE}textes/{v}.json", encoding="utf-8")); M = json.load(open(f"{SERIE}mesures/{v}.json", encoding="utf-8")); t = 0.12
    for l in d["lignes"]:
        t += l.get("avant", 0); duree = M[l["id"]]["duree"]
        if l["id"] == une or not une and (l.get("muet") or l.get("tait")): yield v, l["id"], t, t + duree
        t += duree + 0.12 + l.get("apres", 0)


rangees = [p for q in sys.argv[2:] for p in passages(q)]
planche = Image.new("RGB", (N * L, (H + 20) * len(rangees)), "white"); mots = ImageDraw.Draw(planche)
with tempfile.TemporaryDirectory() as tmp:
    def une(x):
        k, v, i, j, t = x; f = f"{tmp}/{k}-{j}.png"
        subprocess.run(["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-ss", f"{max(0, t):.3f}", "-i", f"{S}out/{v}-fini.mp4", "-frames:v", "1", "-vf", f"scale={L}:{H}", f], check=True); return x, f
    vues = [(k, v, i, j, t) for k, (v, i, a, b) in enumerate(rangees) for j, t in enumerate([a - 0.35, a + 0.15, a + 0.6] + [a + 0.6 + (b - a - 0.9) * x / 4 for x in (1, 2, 3)] + [b - 0.25, b + 0.02, b + 0.35])]
    with cf.ThreadPoolExecutor(4) as e:
        for (k, v, i, j, t), f in e.map(une, vues): planche.paste(Image.open(f), (j * L, k * (H + 20) + 20)); mots.text((j * L + 4, k * (H + 20) + 4), f"{v} {i} {t:.2f}", fill="black")
planche.save(sys.argv[1]); print("PELLICULE_OK", len(rangees), "passages")
