"""Écrit `studio/src/pubs/serie2/autos.ts` : la liste des vidéos décrites dans un seul fichier (texte et mesures présents).

Usage : python index_autos.py          → les vidéos qui ont leur voix mesurée
        python index_autos.py --tout   → toutes, avec des durées estimées pour celles qui n'ont pas encore de voix (aperçu)
"""
import glob, json, os, sys
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/src/pubs/serie2/"); L = []
SANS = {"v06d", "v06s", "v11"}  # celles-ci ont leur propre fichier .tsx
for f in sorted(glob.glob(D + "textes/*.json")):
    n = os.path.basename(f)[:-5]
    if n in SANS: continue
    mes = os.path.exists(D + f"mesures/{n}.json")
    if mes or "--tout" in sys.argv: L.append((n, mes))
with open(D + "autos.ts", "w") as o:
    o.write("// Écrit par outils/video/serie-voix/index_autos.py : ne pas modifier à la main.\n")
    for n, mes in L:
        o.write(f'import t_{n} from "./textes/{n}.json";\n' + (f'import m_{n} from "./mesures/{n}.json";\n' if mes else ""))
    o.write("\nexport const AUTOS: Record<string, { texte: unknown; mesures: unknown }> = {\n" + "".join(f"  {n}: {{ texte: t_{n}, mesures: {'m_' + n if mes else '{}'} }},\n" for n, mes in L) + "};\n")
print(len(L), "vidéos :", " ".join(n for n, _ in L))
