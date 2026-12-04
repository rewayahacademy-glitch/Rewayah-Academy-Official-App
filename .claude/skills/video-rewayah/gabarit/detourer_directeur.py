"""Détoure la prise du directeur : une vidéo verticale -> <projet>/elements/directeur_alpha/%04d.png (RGBA, 30 i/s).

    python3 detourer_directeur.py <prise.mp4> <projet> [ratio]

Préparer une fois, hors du dépôt :
    pip install torch torchvision pillow numpy
    git clone https://github.com/PeterL1n/RobustVideoMatting /tmp/rvm/repo      (licence GPL-3.0 : outil seulement)
    télécharger rvm_resnet50.pth (page « Releases » du même dépôt) dans /tmp/rvm/
Variables : RVM_DEPOT (défaut /tmp/rvm/repo), RVM_POIDS (défaut /tmp/rvm/rvm_resnet50.pth).

Ce fichier réunit les deux scripts qui ont produit le pilote du 29/11/2026 ; la version réunie n'a pas été
relancée : au premier usage, regarder la planche de contrôle qu'il écrit (elements/controle_detourage.jpg).
"""
import glob
import os
import subprocess
import sys

import numpy as np
import torch
from PIL import Image

prise, projet = sys.argv[1], sys.argv[2]
ratio = float(sys.argv[3]) if len(sys.argv) > 3 else 0.4
sys.path.insert(0, os.environ.get("RVM_DEPOT", "/tmp/rvm/repo"))
from model import MattingNetwork  # noqa: E402

rgb = os.path.join(projet, "travail", "directeur_rgb")
sortie = os.path.join(projet, "elements", "directeur_alpha")
os.makedirs(rgb, exist_ok=True)
os.makedirs(sortie, exist_ok=True)
# 1080 x 1920, 30 i/s, rotation du téléphone appliquée, son retiré.
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", prise, "-vf",
                "fps=30,scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920", "-an",
                os.path.join(rgb, "%04d.png")], check=True)

torch.set_num_threads(4)
m = MattingNetwork("resnet50").eval()
m.load_state_dict(torch.load(os.environ.get("RVM_POIDS", "/tmp/rvm/rvm_resnet50.pth"), map_location="cpu"))
fichiers = sorted(glob.glob(os.path.join(rgb, "*.png")))


def tenseur(f):
    return torch.from_numpy(np.array(Image.open(f).convert("RGB"))).permute(2, 0, 1).float().div(255)[None]


rec = [None] * 4
with torch.no_grad():
    t0 = tenseur(fichiers[0])
    for _ in range(12):  # le réseau a une mémoire : on la chauffe sur la première image
        _, _, *rec = m(t0, *rec, ratio)
    for i, f in enumerate(fichiers):
        _, pha, *rec = m(tenseur(f), *rec, ratio)
        a = pha[0, 0].clamp(0, 1).numpy()
        a = np.clip((a - 0.03) / 0.94, 0, 1)  # nettoie le voile du fond et ferme les demi-transparences
        couleur = np.array(Image.open(f).convert("RGB"))
        Image.fromarray(np.dstack([couleur, (a * 255 + 0.5).astype(np.uint8)]), "RGBA").save(
            os.path.join(sortie, f"{i + 1:04d}.png"), compress_level=3)
        if i % 40 == 0:
            print(i, "/", len(fichiers), flush=True)

# Planche de contrôle : une image par seconde, sur violet, pour voir le liseré et lire les gestes.
vues = fichiers[::30][:16]
planche = Image.new("RGB", (270 * len(vues), 480), (134, 82, 230))
for k, f in enumerate(vues):
    im = Image.open(os.path.join(sortie, os.path.basename(f))).resize((270, 480))
    planche.paste(im, (k * 270, 0), im)
planche.save(os.path.join(projet, "elements", "controle_detourage.jpg"), quality=88)
print(len(fichiers), "images ;", len(fichiers) / 30, "s ; planche : elements/controle_detourage.jpg")
