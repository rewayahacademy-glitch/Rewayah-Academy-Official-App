"""La cloche de fin de seance (FERMETURE-15), synthetisee : aucune source
enregistree, aucun droit d'auteur. Deux coups (ding, dong), partiels
inharmoniques d'une cloche, decroissance exponentielle, 2,2 s.

    python3 cloche.py sortie.wav
"""
import math
import struct
import sys
import wave

TAUX = 44100
DUREE = 2.2

# (rapport a la fondamentale, amplitude, temps de decroissance en s)
PARTIELS = [
    (0.50, 0.20, 1.6),   # bourdon
    (1.00, 0.55, 1.2),   # fondamentale
    (1.19, 0.25, 0.9),   # tierce mineure
    (1.50, 0.18, 0.8),   # quinte
    (2.00, 0.35, 0.7),   # nominale
    (2.52, 0.12, 0.45),
    (3.01, 0.08, 0.35),
    (4.07, 0.05, 0.25),
]


def coup(t, frequence):
    if t < 0:
        return 0.0
    # Attaque de 4 ms : pas de clic.
    attaque = min(1.0, t / 0.004)
    s = 0.0
    for rapport, amplitude, decroissance in PARTIELS:
        s += amplitude * math.exp(-t / decroissance) * math.sin(2 * math.pi * frequence * rapport * t)
    # Le choc du battant, tres court.
    s += 0.15 * math.exp(-t / 0.012) * math.sin(2 * math.pi * frequence * 5.4 * t)
    return attaque * s


def main(chemin):
    n = int(TAUX * DUREE)
    echantillons = []
    for i in range(n):
        t = i / TAUX
        v = coup(t, 784.0) + 0.9 * coup(t - 0.55, 622.25)
        # Fin douce sur les 150 dernieres ms.
        reste = DUREE - t
        if reste < 0.15:
            v *= reste / 0.15
        echantillons.append(v)
    crete = max(abs(v) for v in echantillons)
    gain = 0.7 / crete  # environ -3 dBFS
    with wave.open(chemin, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAUX)
        w.writeframes(b''.join(struct.pack('<h', int(v * gain * 32767)) for v in echantillons))


if __name__ == '__main__':
    main(sys.argv[1])
