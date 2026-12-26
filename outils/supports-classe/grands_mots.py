#!/usr/bin/env python3
"""Le Coran aux grands mots : Al-Fatiha, puis d'An-Naba' a An-Nas, en trois tailles. Ce programme lit le texte du Mushaf de l'application, puis relit les pages que `page/composer.mjs` a composees.

    python3 grands_mots.py ../.. livres      s'arrete si un mot manque ou change de place, si une page finit la ou l'on ne s'arrete pas, ou si une ligne coupe ce qui ne se coupe pas

Le texte n'est jamais retape : il vient de web/livres/madina15-* (KFGQPC, UthmanicHafs), le livre que l'application sert deja, et les pages ne gardent que des rangs de mots.
Trois regles : chaque sourate commence en haut d'une page ; une page finit avec un verset, ou a un signe de pause du Mushaf, jamais ailleurs ; une ligne ne finit pas entre un « ne… pas », un « sauf » ou un « si » et ce
qu'il porte (versets.py, `separe`) : ce n'est pas un arret, mais un eleve y reprend son souffle. Ce que coute chaque fin de ligne et de page : couts.py.
"""
import glob, json, os, sys

from versets import coupes, os_de, separe

# Ou une page peut finir au milieu d'un verset, et ce que cela coute : « qala », « jim », « sala » (continuer est mieux). Le signe est celui du mushaf, jamais un choix d'ici.
FIN_DE_PAGE = {"ۗ": 3, "ۚ": 4, "ۖ": 9}
# Une page ne finit jamais sur « malheur a ceux qui prient » (107:4), sur « l'homme est certes en perdition » (103:2) ni sur « Nous l'avons ramene au plus bas des bas » (95:5) sans la suite, « sauf ceux qui croient » pour les
# deux dernieres ; ni sur « quant a celui qui… » sans son « alors… » (`sans_reponse` : 79:37, 80:5, 84:7, 92:5, 101:6…) ; et, quand c'est possible, pas juste avant un verset qui commence par « sauf », « ceux qui »
# ou « celui qui » : la suite est sous les yeux.
JAMAIS = {(95, 5), (103, 2), (107, 4)}
SUITE = ("إلا", "الذين", "الذي", "التي", "إذ")
# Ce qui ne se separe jamais en tournant la page (pilote, 24/12/2026 : « jamais un serment, une condition ou une question separes de ce qu'ils portent »), et pourquoi : passages.json, que le directeur relit. Aucune page ne finit en
# chemin, ni apres un verset, ni a un signe d'arret au milieu d'un verset : [(sourate, premier verset, dernier)].
PASSAGES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "passages.json"), encoding="utf8"))
LIES = [(x["s"], x["de"], x["a"]) for x in PASSAGES["jamais"]]
# Les seules exceptions : une suite trop longue pour une page a la taille de l'age. La page tourne une fois, a la seule place juste, et la suivante porte en haut, en gris, le premier verset : un rappel pour les yeux, jamais une
# repetition a reciter. {sourate : (premier verset, celui apres lequel la page tourne, celui qui repond)}
RAPPELS = {x["s"]: (x["de"], x["apres"], x["a"]) for x in PASSAGES["deux_pages"]}
# La premiere page d'une sourate, laissee ou elle finit en ligne, a un seul age : {(sourate, age) : le verset qui la ferme}.
EN_LIGNE = {(x["s"], x["age"]): x["apres"] for x in PASSAGES["en_ligne"]}
# Ce qui se suit aussi, mais peut se separer quand il le faut : (sourate, premier verset, dernier, ce que coute une page qui finit en chemin).
PLUTOT = [(x["s"], x["de"], x["a"], x["cout"]) for x in PASSAGES["plutot"]]


def lire(depot):
    """Les versets du mushaf : {sourate: [[mots], ...]}, et le quart de hizb de chacun."""
    V, repere = {}, {}
    for f in sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json"))):
        d = json.load(open(f, encoding="utf8"))
        for page in d["donnees"]:
            L = page.split("\n")
            tete = L[0]
            for l in L[1:]:
                if not l.startswith("T;"):
                    continue
                for s in l.split(";", 2)[2].split("¦"):
                    a, b, _, texte = s.split(":", 3)
                    a, b = int(a), int(b)
                    if a == 1 or a >= 78:
                        V.setdefault(a, {}).setdefault(b, []).extend(texte.split(" "))
                        repere.setdefault((a, b), tete.split(";")[:3])
    return {a: [v[b] for b in sorted(v)] for a, v in V.items()}, repere


def liee(s, b, V):
    """Ce que coute une page qui finit apres le verset b, quand la suite en depend."""
    if (s, b) in JAMAIS or sans_reponse(b, V) or lien(s, b):
        return 1e6
    if b >= len(V):
        return 0
    mot = "".join(c for c in V[b][0].replace("ٱ", "ا") if "\u0621" <= c <= "\u064a")
    return max(5 if mot in SUITE else 0, max((c for q, a, z, c in PLUTOT if q == s and a <= b < z), default=0))


def lien(s, b, dedans=False):
    """La suite que le verset b laisse en chemin : (premier verset, dernier), ou rien. `dedans` : une page qui finirait au milieu du verset b, meme le dernier de la suite."""
    return next(((a, z) for q, a, z in LIES if q == s and a <= b < z + dedans), None)


def sans_reponse(b, V):
    """Vrai quand, au bout du verset b, « quant a celui dont la balance sera lourde… » attend encore son « alors… » (101:6)."""
    for k in range(b, 0, -1):
        tete = os_de(V[k - 1][0]) in ("اما", "فاما", "واما")
        if any(m.startswith("فَ") for m in V[k - 1][1 if tete else 0:]):
            return False
        if tete:
            return True
    return False


def colles(v):
    """Ce que coute, en plus, une ligne qui finit sur chaque mot d'un verset. Un peu, aussi, entre un nom et celui qui le complete (« le Seigneur / des mondes ») ; un verbe et son sujet se voient pareil, sans dommage.
    « Ton Seigneur » est complet, lui, et « celui qui » ouvre bien une ligne."""
    os_ = [os_de(m) for m in v]
    lie = [v[i][-1] in "\u064e\u064f\u0650" and os_[i][-1] not in "هك" and "ال" not in os_[i][:3] and v[i + 1].startswith("ٱل") and os_[i + 1] not in SUITE for i in range(len(v) - 1)]
    return [c or 1.5 * x for (c, _), x in zip(coupes(v), lie)]


def controler(depot, dossier):
    """Les pages composees, relues mot apres mot contre le livre de l'application. Les lignes qui finissent encore sur un petit mot en attente vont dans `attendent.json`, pour la page que relit le directeur."""
    V, _ = lire(depot)
    assert sorted(V) == [1, *range(78, 115)], sorted(V)
    restent, pendent = [], []
    for age in ("enfants", "adolescents", "adultes"):
        d = json.load(open(os.path.join(dossier, f"grands-mots-{age}.json"), encoding="utf8"))
        P, lus, milieu, lignes, attendent, rappel = d["donnees"], {}, [], 0, [], None
        assert P[0] == [0, 0, []] and all(p[0] for p in P[1:]), f"{age} : la premiere page est celle qui ouvre le livre, et elle seule n'a pas de sourate"
        assert {int(s): n for s, n in d["debuts"].items()} == {s: next(n for n, p in enumerate(P, 1) if p[0] == s) for s in V}, f"{age} : une sourate ne commence pas ou le livre le dit"
        assert [p[0] for p in P] == sorted(p[0] for p in P), f"{age} : les sourates ne se suivent pas"
        for n, (s, _, L, *en_haut) in enumerate(P[1:], 2):
            assert en_haut == ([rappel] if rappel else []), f"{age}, page {n} : le rappel, en haut de la page, n'est pas a sa place"
            for l in L:
                lignes += 1
                for v, a, b in zip(l[::3], l[1::3], l[2::3]):
                    mots = lus.setdefault(s, {}).setdefault(v, [])
                    assert a == len(mots) < b <= len(V[s][v - 1]), f"{age}, page {n} : {s}:{v}, un mot manque ou revient"
                    mots += V[s][v - 1][a:b]
                m = V[s][v - 1]
                if b < len(m):
                    cout, raison = separe(m[b - 1], m[b])
                    assert cout < 12, f"{age}, page {n}, {s}:{v} : {raison}"
                    if coupes(m)[b - 1][0] > 0:
                        attendent.append(f"{s}:{v} {m[b - 1]}")
                        restent.append({"age": age, "page": n, "ou": f"{s}:{v}", "ligne": " ".join(m[l[-2]:b]), "suite": " ".join(m[b:])})
            if b < len(m):  # la page finit au milieu d'un verset
                assert any(x in m[b - 1] for x in FIN_DE_PAGE), f"{age}, page {n} : elle finit la ou l'on ne s'arrete pas, {s}:{v}"
                assert b > 2, f"{age}, page {n} : elle finit sur le debut d'un verset, {s}:{v}"
                milieu.append(f"{s}:{v}")
            else:
                assert (s, v) not in JAMAIS and not sans_reponse(v, V[s]), f"{age}, page {n} : elle finit sur {s}:{v}, sans la suite"
            rappel, suite = None, None if b == len(m) and EN_LIGNE.get((s, age)) == v else lien(s, v, dedans=b < len(m))
            if suite:  # une seule raison : la suite ne tient pas sur une page ; et la page d'apres en rappelle le debut
                a, ici, z = RAPPELS.get(s, (0, 0, 0))
                assert (a, z) == suite and v == ici and b == len(m), f"{age}, page {n} : elle finit sur {s}:{v}, et separe ce qui va de {suite[0]} a {suite[1]}"
                rappel = [a, 0, len(V[s][a - 1])]
                pendent.append({"age": age, "page": n, "ou": f"{s}:{v}", "de": a, "a": z, "fin": " ".join(m), "rappel": " ".join(V[s][a - 1])})
        assert {s: [x[v] for v in sorted(x)] for s, x in lus.items()} == V, f"{age} : un mot a change"
        print(f"{age} : {len(P)} pages avec l'ouverture, {lignes} lignes, le texte entier ; pages finies a un signe de pause : {', '.join(milieu) or 'aucune'} ; lignes finies sur un petit mot qui attend la suite : {len(attendent)} ({', '.join(attendent)})")
    json.dump(restent, open(os.path.join(dossier, "attendent.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
    json.dump(pendent, open(os.path.join(dossier, "suspens.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
    print("pages qui finissent avant la reponse d'un « quand » ou d'un serment, et dont la suivante rappelle le debut :", " ; ".join(f"{x['age']} {x['ou']} (de {x['de']} a {x['a']})" for x in pendent) or "aucune")


def attribution(depot):
    """Celle du livre d'ou vient le texte, et ce qu'on a fait ici."""
    d = json.load(open(sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json")))[0], encoding="utf8"))
    return d["attribution"][:2] + ["Rewayah Academy a choisi ou finissent les lignes et les pages, et allonge des traits a l'affichage ; le texte des mots n'est pas modifie."]


if __name__ == "__main__":
    controler(*sys.argv[1:3])
