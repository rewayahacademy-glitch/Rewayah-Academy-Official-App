"""Une deuxième paire de voix sur la même parole : mêmes coupes, donc même image et mêmes lèvres.

Usage : python meme_coupe.py <dossier mesuré par caler2.py> <dossier de l'autre voix> <nom sous public/audio>
"""
import json, os, sys
import numpy as np, soundfile as sf

ref, autre, nom = sys.argv[1:4]
sortie = f"{os.path.dirname(os.path.abspath(__file__))}/../studio/public/audio/{nom}"; os.makedirs(sortie, exist_ok=True)
for i, (a, d) in json.load(open(f"{ref}/coupes.json")).items():
    y, sr = sf.read(f"{autre}/{i}.wav"); z = y[int(a * sr):int((a + d) * sr)].copy()
    n1, n2 = int(0.012 * sr), int(0.05 * sr); z[:n1] *= np.linspace(0, 1, n1); z[-n2:] *= np.linspace(1, 0, n2)
    sf.write(f"{sortie}/{i}.wav", z, sr, subtype="PCM_16")
print("MEME_COUPE", nom, len(os.listdir(sortie)), "répliques")
