"""La fin de chaque légende : la phrase que les gens cherchent, puis cinq mots-dièse au plus (limite de TikTok).

Usage : python3 legendes.py [v12 …]      (sans nom : toutes les vidéos ; relancer ne change plus rien)
Chaque vidéo garde son accroche écrite à la main. On ne remplace que la fin.
Relevé du 22/12/2026 sur TikTok : #coran 2 M de vidéos, #rappelislam 253,8 k, #musulmane 184,1 k. Les mots en anglais ou les
noms de villes (#muslim, #makkah, #london) amènent un public qui ne comprend pas le français : on ne les met pas.
"""
import glob, json, os, sys
T = os.path.dirname(os.path.abspath(__file__)) + "/../../studio/src/pubs/serie2/textes"
UTILE = "Apprendre à lire le Coran, en petite classe : rewayahacademy.com"
INSCRIPTION = "Inscriptions 2027 ouvertes, troisième promotion : rewayahacademy.com\nUne question ? WhatsApp : +44 20 4620 6465"
MOTS = {
    "lettres": ("#coran #apprendrelarabe #apprendrelecoran #rappelislam #musulman", "v02 v08 v28 v36 v37 v38"),
    "tajwid": ("#coran #tajwid #fatiha #rappelislam #musulman", "v30 v31 v32 v66"),
    "mamans": ("#coran #mamanmusulmane #musulmane #rappelislam #islam", "v16 v25 v51"),
    "ramadan": ("#ramadan2027 #ramadan #coran #rappelislam #musulman", "v39 v54"),
    "adultes": ("#coran #apprendrelecoran #rappelislam #musulman #islam", "v01 v03 v06d v12 v22 v24 v29 v33 v49 v50 v67 v68 v72 v75"),
    "parents": ("#coran #parentsmusulmans #educationislamique #rappelislam #islam", "v04 v05 v07 v13 v14 v15 v17 v18 v19 v20 v21 v23 v26 v27 v34 v35 v63 v64 v65 v69 v73"),
    "familles": ("#coran #coursdecoran #apprendrelecoran #parentsmusulmans #islam", ""),      # toutes les autres vidéos d'inscription
}
THEME = {v: k for k, (_, vs) in MOTS.items() for v in vs.split()}


def fin(v, d):
    theme = d.get("mots") or THEME.get(v) or ("familles" if d["famille"] != "valeur" else "parents")
    return (INSCRIPTION if d["famille"] != "valeur" else UTILE) + "\n\n" + MOTS[theme][0]


if __name__ == "__main__":
    n = 0
    for f in sorted(glob.glob(T + "/v*.json")):
        v = os.path.basename(f)[:-5]; d = json.load(open(f, encoding="utf-8"))
        if not d.get("legende") or (sys.argv[1:] and v not in sys.argv[1:]): continue
        neuve = d["legende"].split("\n\n")[0] + "\n\n" + fin(v, d)
        assert neuve.count("#") <= 5, v
        if neuve != d["legende"]:
            d["legende"] = neuve; n += 1
            open(f, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    print(n, "légendes refaites")
