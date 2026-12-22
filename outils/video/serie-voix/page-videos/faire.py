"""La page où le directeur regarde toutes les vidéos, dit « Je garde » ou « À revoir », copie le texte et télécharge la vidéo.

Usage : python faire.py <dossier de sortie> [v12 v13 …]     (sans nom : toutes celles de VAL et INS qui sont rendues)
Lit   : studio/out/vNN-fini.mp4, serie2/textes/vNN.json, serie2/sources.json, et <sortie>/pleines.json s'il existe
Écrit : <sortie>/videos.html, <sortie>/polices/, <sortie>/apercus/vNN.mp4 (540 x 960, léger) et vNN.jpg
Se publie avec l'outil Artifact, à la même adresse : https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH
(capacités db, assets, downloads). Les choix du directeur : collection `avis`, un document par vidéo (choix, note, le).
Les vidéos en pleine définition s'envoient comme fichiers de l'artefact (asset: true, 25 par appel) ; on note leur numéro avec
        python faire.py <sortie> --pleines v12=<id> v13=<id> …      (écrit <sortie>/pleines.json, à ranger en privé)
Une vidéo refaite depuis n'a plus la même empreinte : son ancien fichier n'est plus proposé, il faut l'envoyer de nouveau.
Aucune vidéo ne va jamais dans le dépôt.
"""
import hashlib, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__)); STUDIO = ICI + "/../../studio"; S2 = STUDIO + "/src/pubs/serie2"
# L'ordre proposé, de la plus forte à la moins forte : une utile le matin, une d'inscription le soir.
VAL = "v65 v36 v18 v26 v15 v28 v69 v14 v24 v67 v19 v02 v16 v21 v13 v32 v31 v27 v37 v22 v20 v34 v06d v12 v64 v73 v25 v29 v66 v39 v38 v17 v35 v63 v68 v23 v01 v08 v30 v33 v03 v04 v05 v07".split()
INS = "v75 v74 v40 v56 v43 v71 v55 v46 v50 v42 v62 v45 v41 v72 v49 v51 v44 v78 v53 v61 v54 v48 v70 v59 v57 v60 v58 v77 v47 v76 v10 v09 v11 v52".split()
SITE = "Notre site dit encore que rien n'est facturé avant l'ouverture de la classe. Cette vidéo dit la vérité : le premier mois se paie avec la demande, et il est rendu si la classe n'ouvre pas. Corrigeons le site d'abord."
AVANT = {"v09": SITE, "v11": SITE, "v52": SITE,
         "v01": "Les voyelles de la phrase d'al-Boukhari ont été ajoutées par nous. Relisez-les.",
         "v07": "Nous appliquons ce hadith à la Fatiha apprise à un enfant. Dites-nous si c'est juste."}
SOURCES = json.load(open(S2 + "/sources.json", encoding="utf-8"))
out = sys.argv[1]; voulues = sys.argv[2:]
for d in ("/apercus", "/polices"): os.makedirs(out + d, exist_ok=True)
for a, b in (("UthmanTahaNaskh-Regular.otf", "naskh.otf"), ("UthmanicHafs-v-3.0.ttf", "hafs.ttf")): shutil.copy(f"{STUDIO}/public/polices/{a}", f"{out}/polices/{b}")
fini = lambda v: f"{STUDIO}/out/{v}-fini.mp4"
empreinte = lambda v: hashlib.md5(open(fini(v), "rb").read()).hexdigest()
pleines = json.load(open(out + "/pleines.json")) if os.path.exists(out + "/pleines.json") else {}
if voulues[:1] == ["--pleines"]:
    pleines |= {v: {"id": i, "md5": empreinte(v)} for v, i in (x.split("=") for x in voulues[1:])}
    json.dump(pleines, open(out + "/pleines.json", "w"), indent=1); print(len(pleines), "vidéos en pleine définition"); sys.exit()
rendue = lambda v: os.path.exists(fini(v)) and (not voulues or v in voulues)
val, ins = [v for v in VAL if rendue(v)], [v for v in INS if rendue(v)]


def apercu(v):
    src, mp4, jpg = fini(v), f"{out}/apercus/{v}.mp4", f"{out}/apercus/{v}.jpg"
    vieux = lambda f: not os.path.exists(f) or os.path.getmtime(f) < os.path.getmtime(src)
    if vieux(mp4):
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", src, "-vf", "scale=540:-2", "-c:v", "libx264", "-preset", "veryfast", "-crf", "27", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "112k", "-movflags", "+faststart", mp4], check=True)
    if vieux(jpg):   # à 0,5 s, les deux présentateurs ont les yeux ouverts
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-ss", "0.5", "-i", src, "-frames:v", "1", "-vf", "scale=360:-2", "-q:v", "4", jpg], check=True)
    d = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", mp4], capture_output=True, text=True).stdout)
    return v, round(d)


def paroles(v, t):
    """Les textes religieux de la vidéo : l'arabe montré, la source, et ce que la voix dit en français."""
    ids = [l["id"] for l in t["lignes"]]; dit = {l["id"]: l["texte"] for l in t["lignes"]}
    ims = t.get("images", []) if v != "v06d" else [{"source": "jibril", "de": "d8", "a": "d9"}]
    R = []
    for im in ims:
        if not im.get("source"): continue
        s, i = SOURCES[im["source"]], ids.index(im["de"]); j = ids.index(im.get("a") or im["de"])
        R.append({"ar": s["ar"], "coran": bool(s.get("coran")), "ref": s["ref"], "fr": " ".join(dit[x] for x in ids[i:j + 1])})
    return R


def fiche(v, jour, moment):
    t = json.load(open(f"{S2}/textes/{v}.json", encoding="utf-8")); p = pleines.get(v)
    pleine = p["id"] if p and p["md5"] == empreinte(v) else ""
    return {"id": v, "n": int("".join(c for c in v if c.isdigit())), "titre": t["titre"], "fam": t["famille"], "jour": jour, "moment": moment, "s": duree[v],
            "leg": t.get("legende", ""), "rel": paroles(v, t), "avant": AVANT.get(v, ""), "pleine": pleine}


with ThreadPoolExecutor(int(os.environ.get("FILS", "4"))) as p: duree = dict(p.map(apercu, val + ins))
D = []
for j in range(max(len(val), len(ins))):
    D += [fiche(v, j + 1, "matin") for v in val[j:j + 1]] + [fiche(v, j + 1, "soir") for v in ins[j:j + 1]]
modele = open(ICI + "/modele.html", encoding="utf-8").read()
open(out + "/videos.html", "w", encoding="utf-8").write(modele.replace("/*DONNEES*/[]", json.dumps(D, ensure_ascii=False).replace("<", "\\u003c")).replace("/*TOTAL*/0", str(len(VAL + INS))))
print(len(D), "vidéos,", len(val), "utiles et", len(ins), "d'inscription ;", sum(os.path.getsize(f"{out}/apercus/{x['id']}.mp4") for x in D) // 1000000, "Mo d'aperçus ; pleine définition à envoyer :", " ".join(x["id"] for x in D if not x["pleine"]) or "aucune")
