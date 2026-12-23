"""Mini-série animée : la voix d'une machine (un robot, un appareil), jamais celle d'une personne.
eSpeak NG fabrique les sons par calcul, sans la voix de qui que ce soit (logiciel libre, GPL 3 ; ce qu'il dit nous appartient). Puis un petit haut-parleur : peu de graves, peu d'aigus, un grain régulier.
Usage : python voix_machine.py "Le texte." sortie.wav [vitesse 128] [hauteur 42] [voix fr+f2]      (avec /opt/outils-video/.venv ; une fois : apt-get install espeak-ng)"""
import subprocess, sys, tempfile
import numpy as np, soundfile as sf
from scipy.signal import resample_poly
from bruits import SR, bande, bords, piece


def main(texte, sortie, vitesse="128", hauteur="42", voix="fr+f2"):
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        subprocess.run(["espeak-ng", "-v", voix, "-s", vitesse, "-p", hauteur, "-g", "3", "-a", "170", "-w", f.name, texte], check=True)
        x, sr = sf.read(f.name)
    x = resample_poly(x, SR, sr); x = x / (np.abs(x).max() + 1e-9); t = np.arange(len(x)) / SR
    y = 0.72 * x + 0.28 * x * np.sign(np.sin(2 * np.pi * 92 * t))  # un grain de machine, sans changer la hauteur
    pas = 5; y = np.repeat(y[::pas], pas)[: len(x)]; y = np.round(y * 44) / 44  # un petit haut-parleur bon marché
    y = bande(np.tanh(1.7 * y), 340, 4300); y = piece(bords(y / (np.abs(y).max() + 1e-9), 0.005, 0.04), np.random.default_rng(4), 0.07)
    e = np.abs(y) > 0.02 * np.abs(y).max(); a, b = int(np.argmax(e)), len(e) - int(np.argmax(e[::-1])); y = y[max(0, a - SR // 50): b + SR // 20]
    sf.write(sortie, y / (np.abs(y).max() + 1e-9) * 10 ** (-3 / 20), SR, subtype="PCM_16"); print(sortie, f"{len(y) / SR:.2f} s")


if __name__ == "__main__": main(*sys.argv[1:])
