"""La banque des paroles religieuses des vidéos : recopiées des articles publiés sous le nom du directeur, jamais retapées.

Usage : python sources.py            → studio/src/pubs/serie2/sources.json
        python sources.py mots 2:286 → les mots numérotés d'un verset, pour choisir un extrait
Une vidéo ne cite que ce qui est ici. Pour ajouter une parole : la publier d'abord dans un article relu par le directeur.
"""
import json, os, re, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
P = json.load(open(R + "/site-public/content/pages.json"))["pages"]; T = []


def w(v):
    if isinstance(v, str): T.append(v.strip())
    elif isinstance(v, (dict, list)): [w(x) for x in (v.values() if isinstance(v, dict) else v)]


for p in P:
    if "/articles/" in p: w(P[p])
arabe = lambda s: bool(re.search("[ء-ي]", s))


def verset(n, a=0, b=None):
    i = T.index(n); s = next(x for x in T[i + 1:i + 4] if arabe(x)); m = s.split(" ")
    return " ".join(m[a:b])


def hadith(ref, a=0, b=None):
    """Le texte arabe qui précède, dans l'article, sa ligne « Texte arabe : … <ref> »."""
    for i, s in enumerate(T):
        if s.startswith("Texte arabe") and re.search(re.escape(ref) + r"(?!\d)", s):
            for x in reversed(T[max(0, i - 3):i]):
                if arabe(x): return " ".join(re.sub("[\u200e\u200f.]", "", x).split(" ")[a:b])
    raise SystemExit("introuvable : " + ref)


if len(sys.argv) > 2:
    s = verset(sys.argv[2]) if ":" in sys.argv[2] else hadith(sys.argv[2])
    print(" ".join(f"{i}:{x}" for i, x in enumerate(s.split(" ")))); sys.exit()

C = lambda n, a=0, b=None: {"ar": verset(n, a, b), "ref": "Coran " + n, "coran": True}
H = lambda cle, ref, a=0, b=None: {"ar": hadith(cle, a, b), "ref": ref}
# Les paroles des dix premières vidéos, déjà montrées au directeur (page de stratégie).
import ast
A = next(ast.literal_eval(n.value) for n in ast.parse(open(os.path.dirname(os.path.abspath(__file__)) + "/page-strategie/faire.py").read()).body if isinstance(n, ast.Assign) and getattr(n.targets[0], "id", "") == "ARABE")
V = lambda cle, ref: {"ar": A[cle][0], "ref": ref, **({"coran": True} if A[cle][1] else {})}
exec(open(os.path.dirname(os.path.abspath(__file__)) + "/sources_liste.py").read())
for x in S.values(): x["ar"] = x["ar"].replace("صلى الله عليه وسلم", "ﷺ")
json.dump(S, open(R + "/outils/video/studio/src/pubs/serie2/sources.json", "w"), ensure_ascii=False, indent=1)
print(len(S), "paroles")
