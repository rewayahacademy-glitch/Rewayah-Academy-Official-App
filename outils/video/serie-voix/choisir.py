"""Choisit, pour chaque réplique, la meilleure prise ; dit lesquelles sont à refaire.

Usage : python choisir.py <dossier des répliques> v12 v13 …
Lit   : <dossier>/<video>/bilan.pNN.json (decouper.py) ; écrit : <dossier>/<video>/choix.json

Une réplique vaut par ses mots justes, puis par sa mélodie ; une voix intruse l'écarte. On garde le plus possible la même
prise d'un bout à l'autre : c'est ce qui fait qu'ils se répondent vraiment. Sort la liste « A REFAIRE vNN l3 … ».
Pour imposer une prise (un mot qui traîne, un nombre mal dit) : <dossier>/<video>/force.json, par exemple {"l1": "p02"}.
"""
import glob, json, os, sys
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/src/pubs/serie2/textes/")
for v in sys.argv[2:]:
    d = f"{sys.argv[1]}/{v}"; L = [l for l in json.load(open(f"{D}{v}.json"))["lignes"] if not l.get("muet")]; B = {os.path.basename(f)[6:-5]: json.load(open(f)) for f in sorted(glob.glob(d + "/bilan.*.json"))}
    F = json.load(open(d + "/force.json")) if os.path.exists(d + "/force.json") else {}

    def note(p, l):
        e = B[p].get(l["id"])
        if F.get(l["id"], p) != p: return -50.0
        if not e or not os.path.exists(f"{d}/{l['id']}.{p}.wav"): return -20.0
        n = len((l.get("dit") or l["texte"]).split()); s = e["b"] - e["a"]; debit = n / max(0.2, s)
        r = -7 * (1 - e["justes"]) * (0.3 if n <= 3 and e["justes"] < 0.5 else 1) + 0.55 * min(e["melodie"], 4)  # « Deux ? » : trop court pour que la machine le reconnaisse
        # Sous 165 Hz pendant un moment : l'autre voix, ou seulement une fin de phrase éraillée quand la voix reste la bonne.
        if e["intrus"] > 60: r -= 6 if e["voix"] < 0.08 or e["intrus"] > 300 else 1.2
        if e["voix"] < 0.0: r -= 2.5
        if debit > 5.6 or (n > 3 and debit < 1.5): r -= 1.5  # avalée, ou traînée
        return r
    if not B: print(v, "PAS DE PRISE"); continue
    # Le chemin le plus fort à travers les prises ; changer de prise coûte un peu.
    P = list(B); T = [{p: (note(p, L[0]), None) for p in P}]
    for l in L[1:]:
        av = T[-1]; T.append({p: max(((av[q][0] + note(p, l) - (0 if q == p else 0.6), q) for q in P), key=lambda x: x[0]) for p in P})
    p = max(P, key=lambda x: T[-1][x][0]); ch = []
    for i in range(len(L) - 1, -1, -1): ch.append(p); p = T[i][p][1] or p
    ch.reverse(); json.dump({l["id"]: f"{l['id']}.{q}.wav" for l, q in zip(L, ch)}, open(d + "/choix.json", "w"))
    mal = [l["id"] for l, q in zip(L, ch) if note(q, l) < -2.6]
    e = [B[q][l["id"]] for l, q in zip(L, ch) if l["id"] in B[q]]
    print(f"{v} {len(L)} répliques, {sum(x['b'] - x['a'] for x in e):.0f} s, mélodie {sum(x['melodie'] for x in e) / max(1, len(e)):.2f}, prises {' '.join(ch)}" + (f"\nA REFAIRE {v} " + " ".join(f"{i} [{(B[ch[[l['id'] for l in L].index(i)]].get(i) or {}).get('entendu', '?')}]" for i in mal) if mal else ""))
