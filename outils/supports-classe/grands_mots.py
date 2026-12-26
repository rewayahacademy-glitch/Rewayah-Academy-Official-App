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
# Ce qui reste en suspens d'un verset a l'autre : « quand… » jusqu'a ce qui arrive alors, un serment jusqu'a ce qu'il jure, « as-tu vu celui qui empeche / un serviteur qui prie ? ». (sourate, premier verset, celui qui repond, ce que
# coute une page qui finit entre les deux). Ce n'est pas interdit : quatorze versets (81:1 a 14) ne tiennent sur aucune page d'enfant. Ce qui reste en suspens est ecrit dans `suspens.json`, pour la page que relit le directeur ;
# jamais juste apres le premier « quand » (79:34, relecture du pilote, 24/12/2026).
SUSPENS = [(79, 34, 37, 200), (80, 11, 12, 30), (80, 33, 37, 200), (81, 1, 14, 200), (81, 15, 19, 60), (82, 1, 5, 200), (84, 1, 5, 200), (84, 16, 19, 60), (85, 1, 4, 60), (86, 1, 4, 60), (86, 11, 13, 60), (89, 1, 5, 60), (89, 21, 23, 200), (90, 1, 4, 60),
           (91, 1, 9, 12), (92, 1, 4, 60), (93, 1, 3, 60), (95, 1, 4, 60), (96, 9, 10, 200), (96, 11, 14, 40), (99, 1, 4, 200), (100, 1, 6, 60), (100, 9, 11, 60), (103, 1, 2, 60), (110, 1, 3, 200)]

# Dans At-Takwir, s'il faut tourner la page, c'est apres le sixieme signe : la mer finit ce qui arrive au monde, et le septieme commence ce qui arrive aux ames. Jamais juste avant la reponse (81:14).
COUPURES = {(81, 6): 60, (81, 13): 900}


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
    if (s, b) in JAMAIS or sans_reponse(b, V):
        return 1e6
    if b >= len(V):
        return 0
    mot = "".join(c for c in V[b][0].replace("ٱ", "ا") if "\u0621" <= c <= "\u064a")
    return max(5 if mot in SUITE else 0, suspens(s, b))


def suspens(s, b):
    """Ce que coute une page qui finit apres le verset b, quand une condition ou un serment y attend encore sa reponse ; 0 sinon."""
    return COUPURES.get((s, b)) or max((c for q, a, z, c in SUSPENS if q == s and a <= b < z), default=0)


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
        P, lus, milieu, lignes, attendent = d["donnees"], {}, [], 0, []
        assert {int(s): n for s, n in d["debuts"].items()} == {s: next(n for n, p in enumerate(P, 1) if p[0] == s) for s in V}, f"{age} : une sourate ne commence pas ou le livre le dit"
        assert [p[0] for p in P] == sorted(p[0] for p in P), f"{age} : les sourates ne se suivent pas"
        for n, (s, _, L) in enumerate(P, 1):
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
                assert (s, v) not in JAMAIS, f"{age}, page {n} : elle finit sur {s}:{v}, sans la suite"
                if suspens(s, v):
                    a, z = next((a, z) for q, a, z, _ in SUSPENS if q == s and a <= v < z)
                    assert v > a, f"{age}, page {n} : elle finit sur {s}:{v}, et la suite commence a peine"
                    pendent.append({"age": age, "page": n, "ou": f"{s}:{v}", "de": a, "a": z, "fin": " ".join(m)})
        assert {s: [x[v] for v in sorted(x)] for s, x in lus.items()} == V, f"{age} : un mot a change"
        print(f"{age} : {len(P)} pages, {lignes} lignes, le texte entier ; pages finies a un signe de pause : {', '.join(milieu) or 'aucune'} ; lignes finies sur un petit mot qui attend la suite : {len(attendent)} ({', '.join(attendent)})")
    json.dump(restent, open(os.path.join(dossier, "attendent.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
    json.dump(pendent, open(os.path.join(dossier, "suspens.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
    print("pages qui finissent avant la reponse d'un « quand » ou d'un serment :", " ; ".join(f"{x['age']} {x['ou']} (de {x['de']} a {x['a']})" for x in pendent) or "aucune")


def attribution(depot):
    """Celle du livre d'ou vient le texte, et ce qu'on a fait ici."""
    d = json.load(open(sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json")))[0], encoding="utf8"))
    return d["attribution"][:2] + ["Rewayah Academy a choisi ou finissent les lignes et les pages, et allonge des traits a l'affichage ; le texte des mots n'est pas modifie."]


if __name__ == "__main__":
    controler(*sys.argv[1:3])
