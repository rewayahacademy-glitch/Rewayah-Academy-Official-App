"""Les phrases où la voix se tait : le temps de les lire à voix basse, et plus aucun son de voix.

Usage : python3 muet.py v67 …            écrit leur durée dans mesures/<video>.json, met l'ancienne voix à l'abri hors de studio/public
Une phrase muette (`"muet": "c54_17"`, une clé de sources.json) montre la traduction publiée ; personne ne parle, les bouches restent fermées.
Le temps (le pilote, 25/12/2026 : « le texte reste assez longtemps pour être lu à voix basse ») : 0,5 s pour que la page s'ouvre, 0,42 s par mot
(143 mots par minute : une lecture posée ; la voix de Bilal en dit 170), 0,45 s pour qu'elle se referme. `"lecture": 9` dans la phrase impose une durée.
"""
import json, math, os, re, shutil, sys
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/"); OUVRE, MOT, FERME, IPS = 0.5, 0.42, 0.45, 30
jetons = lambda t: re.sub(r"« ", "«\u00a0", re.sub(r" ([?!:;»…])", "\u00a0\\1", t)).split(" ")


def mesure(l):
    """Ce que `caler2.py` écrirait si quelqu'un parlait : ici, des mots qui passent au pas de la lecture, une bouche au repos, aucune force."""
    js = jetons(l["texte"]); n = sum(bool(re.search(r"\w", m)) for m in js); d = float(l.get("lecture") or OUVRE + MOT * n + FERME)
    poids = [max(2, len(m)) for m in js]; pas = (d - OUVRE - FERME) / sum(poids); t, mots = OUVRE, []
    for p in poids: mots.append([round(t, 3), round(t + p * pas, 3)]); t += p * pas
    N = math.ceil(d * IPS) + 1
    return {"duree": round(d, 2), "mots": mots, "levres": "X" * N, "force": "0" * N}


def taire(v):
    """Aucune voix ne doit rester à cet endroit : le fichier part à l'abri, dans le dossier privé de l'atelier."""
    abri = os.path.join(os.environ.get("ATELIER", "/tmp/atelier-videos"), "voix-retirees", v)
    for l in json.load(open(f"{S}src/pubs/serie2/textes/{v}.json", encoding="utf-8"))["lignes"]:
        f = f"{S}public/audio/{v}/{l['id']}.wav"
        if l.get("muet") and os.path.exists(f): os.makedirs(abri, exist_ok=True); shutil.move(f, f"{abri}/{l['id']}.wav"); print(f"{v} {l['id']} : la voix est retirée, gardée dans {abri}")


if __name__ == "__main__":
    for v in sys.argv[1:]:
        L = json.load(open(f"{S}src/pubs/serie2/textes/{v}.json", encoding="utf-8"))["lignes"]; f = f"{S}src/pubs/serie2/mesures/{v}.json"; M = json.load(open(f, encoding="utf-8")); taire(v)
        for l in L:
            if l.get("muet"): M[l["id"]] = mesure(l); print(f"{v} {l['id']} : la voix se tait {M[l['id']]['duree']} s ({len(jetons(l['texte']))} mots)")
        json.dump({l["id"]: M[l["id"]] for l in L if l["id"] in M}, open(f, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
