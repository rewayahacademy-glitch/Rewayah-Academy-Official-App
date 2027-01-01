"""Les sons d'une leçon de lettres, lus là où ils sont publiés : la page prend le passage d'une lettre, et rien d'autre (moteur/passage.ts). Rien n'est copié
ni coupé ; aucun son n'est dans ce dépôt.

Usage : python voix/lettres_entieres.py <alphabet2.mp3> <014.mp3>      (les deux fichiers, tels que publiés, pris une fois pour mesurer)
Écrit : lecons/lettres-entieres.json, des nombres seulement
Les lettres : Rima Bitar, professeure d'arabe, « The Arabic Alphabet » (archive.org, CC0). Le verset : le cheikh al-Minshâwî, Ibrâhîm 27, son premier souffle,
jusqu'au signe d'arrêt du Mushaf (vérifié mot à mot le 26/12/2026). Une seule force : tout s'entend au même niveau."""
import json, os, sys
import numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI); from mp3 import force, images, lis
SONS = {"lettres": ("bitar", "https://archive.org/download/TheArabicAlphabet2/", "The%20Arabic%20Alphabet-2.mp3", {"l-ba": (31.115, 31.8), "l-ta": (35.285, 35.8), "l-tha": (39.205, 39.9)}),
        "verset": ("minshawi-entier", "https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/", "014.mp3", {"v-14-27": (1211.37, 1222.44)})}
S = {}
for (quoi, (source, ou, u, E)), f in zip(SONS.items(), sys.argv[1:3]):
    F, _ = images(f); S[quoi] = {"ou": ou, "source": source, "paroles": {}}
    for n, (a, b) in E.items():
        z = lis(f, a, b, 44100); g = min(.13 / force(z), .95 / float(np.abs(z).max())); S[quoi]["paroles"][n] = {"u": u, "f": F, "a": a, "b": b, "g": round(g, 2), "mots": [[0, round(b - a, 2)]]}
        print(n.ljust(8), F, "de", a, "à", b, "force", round(g, 2))
json.dump(S, open(f"{ICI}/../lecons/lettres-entieres.json", "w"), ensure_ascii=False, separators=(",", ":"))
