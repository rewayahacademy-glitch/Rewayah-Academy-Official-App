"""Écrire plusieurs vidéos d'un coup, sans se battre avec le JSON.

    from outil import *
    V("v80", "Ne dites rien", "valeur", "enregistrer", [
      ("b", "Il se trompe en récitant. Ne dites rien.", "He makes a mistake. Don't say anything.", {"s": "tendre"}),
      ("k", "Rien ? Mais il faut le corriger !", "Nothing? But he needs correcting!", {"s": "surpris"}),
    ], [ {"type": "silence", "de": "l1", "n": 3, "q": "l1:fin"} ])

Écrit studio/src/pubs/serie2/textes/v80.json ; les phrases s'appellent l1, l2… ; `dit` (ce que la voix lit) est écrit tout seul pour
l'adresse, « ﷺ » et les guillemets. Ensuite : `python3 verifier.py v80`. Règles d'écriture : compétence `videos-rewayah`.
"""
import json, os, re
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/src/pubs/serie2/textes/")


def dit(t):
    d = t.replace("rewayahacademy.com", "Rewayah academy point com").replace(" ﷺ", ", paix et salut sur lui,").replace("ﷺ", ", paix et salut sur lui,")
    d = re.sub(r",\s*([.?!:;,])", r"\1", d)
    for g in ("« ", " »", "«", "»"): d = d.replace(g, "")
    return re.sub(r"\s+", " ", d).strip()


def V(n, titre, famille, demande, lignes, images=(), **k):
    L = []
    for i, x in enumerate(lignes, 1):
        q, t, en = x[:3]; o = dict(x[3]) if len(x) > 3 else {}
        l = {"id": f"l{i}", "qui": q, "texte": t}
        d = o.pop("dit", None) or dit(t)
        if d != t: l["dit"] = d
        l["en"] = en; l.update(o); L.append(l)
    json.dump({"video": n.upper(), "titre": titre, "forme": "dialogue" if len({l["qui"] for l in L}) > 1 else "seul", "famille": famille,
               "demande": demande, **k, "images": list(images), "lignes": L}, open(D + n + ".json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)


# Pour une phrase dite à la personne qui regarde.
v = {"v": True}
