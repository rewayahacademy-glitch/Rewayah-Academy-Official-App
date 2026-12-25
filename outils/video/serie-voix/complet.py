"""Dit si une vidéo a toutes ses voix et toutes ses mesures. Usage : python complet.py v12 v13 … ; sort 1 s'il en manque.

Une vidéo ne se rend jamais avec une réplique absente, une mesure d'un ancien texte (nombre de mots différent), ou une voix là où elle doit se taire.
"""
import json, os, re, sys
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/"); faute = 0
jetons = lambda t: re.sub(r"« ", "«\u00a0", re.sub(r" ([?!:;»…])", "\u00a0\\1", t)).split(" ")
for v in sys.argv[1:]:
    L = json.load(open(f"{S}src/pubs/serie2/textes/{v}.json"))["lignes"]; f = f"{S}src/pubs/serie2/mesures/{v}.json"; M = json.load(open(f)) if os.path.exists(f) else {}
    # Une phrase muette n'a pas de voix : s'il en reste une sur le disque, on s'arrête.
    mal = [l["id"] for l in L if os.path.exists(f"{S}public/audio/{v}/{l['id']}.wav") == bool(l.get("muet")) or len(M.get(l["id"], {}).get("mots", [])) != len(jetons(l["texte"]))]
    if mal: faute = 1; print("INCOMPLET", v, *mal)
sys.exit(faute)
