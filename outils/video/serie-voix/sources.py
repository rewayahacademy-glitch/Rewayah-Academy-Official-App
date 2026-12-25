"""La banque des paroles religieuses des vidéos : recopiées des articles publiés sous le nom du directeur, jamais retapées.

Usage : python sources.py            → studio/src/pubs/serie2/sources.json
        python sources.py mots 2:286 → les mots numérotés d'un verset, pour choisir un extrait
Une vidéo ne cite que ce qui est ici. Pour ajouter une parole : un article relu par le directeur, ou `paroles_verifiees.json` (texte copié du
recueil, numéro vérifié sur sunnah.com, relu par le directeur sur la page).
"""
import json, os, re, sys
import mushaf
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

# Le Coran vient du Mushaf du dépôt, lettre pour lettre (le pilote, 25/12/2026) : premier mot, dernier mot exclu.
C = lambda n, a=0, b=None: {"ar": " ".join(mushaf.verset(n).split(" ")[a:b]), "ref": "Coran " + n, "coran": True}
H = lambda cle, ref, a=0, b=None: {"ar": hadith(cle, a, b), "ref": ref}
# Les paroles des dix premières vidéos, qui ne viennent pas d'un article ; montrées au directeur le 22/12/2026.
A = {
    "v01a": ("وَقَدْ تَعَلَّمَ أَصْحَابُ النَّبِيِّ ﷺ فِي كِبَرِ سِنِّهِمْ", 0),
    "v02": ("ٱهْدِنَا ٱلصِّرَٰطَ ٱلْمُسْتَقِيمَ", 1),
    "v04": ("فَإِنَّ مَنْعَ الصَّبِيِّ مِنَ اللَّعِبِ وَإِرْهَاقَهُ إِلَى التَّعَلُّمِ دَائِمًا يُمِيتُ قَلْبَهُ وَيُبْطِلُ ذَكَاءَهُ وَيُنَغِّصُ عَلَيْهِ الْعَيْشَ حَتَّى يَطْلُبَ الْحِيلَةَ فِي الْخَلَاصِ مِنْهُ رَأْسًا", 0),
    "v06": ("كَانَ يَلْقَاهُ فِي كُلِّ لَيْلَةٍ مِنْ رَمَضَانَ فَيُدَارِسُهُ الْقُرْآنَ", 0),
    "v07a": ("إِذَا مَاتَ الإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلاَّ مِنْ ثَلاَثَةٍ إِلاَّ مِنْ صَدَقَةٍ جَارِيَةٍ أَوْ عِلْمٍ يُنْتَفَعُ بِهِ أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ", 0),
    "v07b": ("مَنْ دَلَّ عَلَى خَيْرٍ فَلَهُ مِثْلُ أَجْرِ فَاعِلِهِ", 0),
    "v08": ("صِرَٰطَ ٱلَّذِينَ أَنْعَمْتَ عَلَيْهِمْ", 1),
}
V = lambda cle, ref: {"ar": A[cle][0], "ref": ref, **({"coran": True} if A[cle][1] else {})}
exec(open(os.path.dirname(os.path.abspath(__file__)) + "/sources_liste.py").read())
# Les paroles vérifiées une par une dans leur recueil (texte copié, jamais retapé ; adresse et date dans le fichier). Le directeur les relit
# sur la page avant toute publication.
for k, x in json.load(open(os.path.dirname(os.path.abspath(__file__)) + "/paroles_verifiees.json", encoding="utf-8")).items():
    S[k] = {c: x[c] for c in ("ar", "ref", "coran") if c in x}
# La traduction publiée d'un verset (traductions.py) : ce que l'écran montre quand la voix se tait.
f = os.path.dirname(os.path.abspath(__file__)) + "/traductions.json"
for k, x in (json.load(open(f, encoding="utf-8")) if os.path.exists(f) else {}).items(): S[k] |= {c: x[c] for c in ("fr", "en", "fr_de", "en_de", "extrait") if c in x}
for x in S.values():
    x["ar"] = x["ar"].replace("صلى الله عليه وسلم", "ﷺ")
    if x.get("extrait") and "extrait" not in x["ref"]: x["ref"] += " · extrait"
json.dump(S, open(R + "/outils/video/studio/src/pubs/serie2/sources.json", "w"), ensure_ascii=False, indent=1)
print(len(S), "paroles")
