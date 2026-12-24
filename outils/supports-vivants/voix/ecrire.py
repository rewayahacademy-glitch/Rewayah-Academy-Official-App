"""Écrit le `repliques.json` d'une leçon à partir de ses scènes. Le même pour tous les supports.

Une ligne : (nom, qui parle, ce qui se dit et s'écrit, réglages). « | » coupe une réplique en morceaux qu'on joue un par un.
Réglages : s, visage de celui qui parle ; e, visage de celui qui écoute (« surpris points:rire » : au début, puis sur le mot « points ») ;
g, ge, leurs mains ; vif, une repartie, qui part sur les talons de la réplique d'avant ; son, le son que `voix/sons.py` doit entendre ; ar, une parole écrite en arabe sous le français, que la voix ne dit
pas ; dit, ce que la voix lit quand ce n'est pas ce qui est écrit.
Règle qui ne se discute pas : la voix de synthèse ne prononce jamais l'arabe. Une parole en arabe s'écrit, et attend le lecteur humain.
"""
import json, os

dit = lambda t: " ".join(t.replace("|", " ").split())


def ecrire(scenes, tons, fichier):
    out, vus = {"tons": tons, "scenes": {}}, set()
    for s, L in scenes.items():
        out["scenes"][s] = []
        for nom, qui, texte, r in L:
            assert nom not in vus, nom; vus.add(nom)
            assert not any("\u0600" <= c <= "\u06ff" for c in texte), f"{nom} : de l'arabe dans la voix"
            assert "—" not in texte and "–" not in texte, f"{nom} : tiret long"
            o = {"id": nom, "qui": qui, "texte": " ".join(texte.split())}
            if "|" in texte: o["dit"] = dit(texte)
            o.update(r); out["scenes"][s].append(o)
    p = os.path.join(os.path.dirname(os.path.abspath(fichier)), "repliques.json")
    json.dump(out, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("REPLIQUES", {t: sum(len(out["scenes"][s]) for s in S if s in out["scenes"]) for t, S in tons.items()}, "mots", {t: sum(len(dit(l["texte"]).split()) for s in S if s in out["scenes"] for l in out["scenes"][s]) for t, S in tons.items()})
