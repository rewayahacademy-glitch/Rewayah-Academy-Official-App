"""La page du directeur : le plan (la date de chaque vidéo), les vidéos (« Je garde », « À revoir », tout pour publier) et les réponses aux familles.

Usage : python faire.py <dossier de sortie> [v12 v13 …]     (sans nom : toutes celles de VAL et INS qui sont rendues)
Lit   : studio/out/vNN-fini.mp4, serie2/textes/vNN.json, serie2/sources.json, <sortie>/pleines.json s'il existe, et dans ../publication : plan.json
        (à refaire avant : python3 calendrier.py --plan), bibliotheque.json (sujets), titres_youtube.json, questions.json ;
        <sortie>/drive.json : les numéros des fichiers dans Drive (privé, jamais dans le dépôt : un numéro suffit à ouvrir un dossier partagé par lien)
Écrit : <sortie>/index.html (la page complète, celle qu'on envoie), <sortie>/videos.html (la même sans son cadre), <sortie>/polices/, <sortie>/apercus/vNN.mp4 (540 x 960, léger) et vNN.jpg
Se met à jour à la même adresse, https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH : outil `publish_files` du serveur claude-artifacts, avec
        slug e894ed12-86b1-4dd9-9d0b-5d88fd702724, base_version (celle que rend `get_artifact`), files [{as: "index.html", path: "<sortie>/index.html"}]
        et, pour une vidéo nouvelle ou refaite, ses deux fichiers d'apercus/ (32 Mo par fichier, 64 Mo par envoi). Ce qu'on ne nomme pas est gardé.
(capacités db, assets, downloads). Les choix du directeur : collection `avis`, un document par vidéo (choix, note, le). Les liens des vidéos en ligne :
collection `publie`, un document par vidéo (tiktok, facebook, youtube), à écrire après chaque publication ; la page les montre sans être refaite.
Les vidéos en pleine définition s'envoient comme fichiers de l'artefact (asset: true, 25 par appel) ; on note leur numéro avec
        python faire.py <sortie> --pleines v12=<id> v13=<id> …      (écrit <sortie>/pleines.json, à ranger en privé)
Une vidéo refaite depuis n'a plus la même empreinte : son ancien fichier n'est plus proposé, il faut l'envoyer de nouveau.
Aucune vidéo ne va jamais dans le dépôt.
"""
import hashlib, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__)); STUDIO = ICI + "/../../studio"; S2 = STUDIO + "/src/pubs/serie2"
sys.path.insert(0, ICI)
from listes import AVANT, COMPARER, CORRIGEES, DEPUIS, FRANC, INS, NEUVES, PAQUETS, RAISONS, REFAITES, VAL  # noqa: E402
PUB = lambda f: json.load(open(f"{ICI}/../publication/{f}", encoding="utf-8"))
PLAN, BIB, YT, QUESTIONS = PUB("plan.json"), PUB("bibliotheque.json"), PUB("titres_youtube.json"), PUB("questions.json")
SUJET = {v: d["nom"].split(" · ", 1)[1] for d in BIB["dossiers"] for v in d["videos"]}
SOURCES = json.load(open(S2 + "/sources.json", encoding="utf-8"))
out = sys.argv[1]; voulues = sys.argv[2:]
DRIVE = json.load(open(out + "/drive.json", encoding="utf-8"))["fichiers"] if os.path.exists(out + "/drive.json") else {}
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


def corrigee(c):
    """Le film corrigé qui attend sa réponse (rangé hors du dépôt, dans <sortie>/attente/), et la phrase seule, avant et après : deux petits films, pour ne dépendre d'aucun saut dans le temps."""
    neuf = f"{out}/attente/{c['v']}-fini.mp4"
    for src, fin, coupe in ((neuf, "", None), (fini(c["v"]), "-ancienne", c["ancienne"]), (neuf, "-corrigee", c["corrigee"])):
        mp4 = f"{out}/apercus/{c['id']}{fin}.mp4"
        if os.path.exists(mp4) and os.path.getmtime(mp4) > os.path.getmtime(src): continue
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", src, *(["-ss", str(coupe[0]), "-to", str(coupe[1])] if coupe else []), "-vf", "scale=540:-2", "-c:v", "libx264", "-preset", "veryfast", "-crf", "27", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "112k", "-movflags", "+faststart", mp4], check=True)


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


def fiche(v):
    t = json.load(open(f"{S2}/textes/{v}.json", encoding="utf-8")); p = pleines.get(v); pl = PLAN[v]; desc, tags = t["legende"].rsplit("\n\n", 1); assert tags.startswith("#"), v
    return {"id": v, "n": int("".join(c for c in v if c.isdigit())), "titre": t["titre"], "sujet": SUJET[v], "quand": pl["quand"], "fb": pl.get("facebook", ""), "yt": pl["youtube"], "etat": pl["etat"], "attend": pl["attend"], "neuve": v in NEUVES or v in REFAITES,
            "refaite": REFAITES.get(v) or CORRIGEES.get(v, ""), "depuis": DEPUIS if v in NEUVES or v in REFAITES else "", "s": duree[v], "desc": desc, "tags": tags, "ty": YT[v], "drive": DRIVE.get(v, ""), "dit": " ".join(l["texte"] for l in t["lignes"]),
            "rel": paroles(v, t), "avant": AVANT.get(v, ""), "franc": FRANC.get(v, ""), "raison": RAISONS.get(v, ""), "pleine": p["id"] if p and p["md5"] == empreinte(v) else ""}


with ThreadPoolExecutor(int(os.environ.get("FILS", "4"))) as p: duree = dict(p.map(apercu, val + ins))
ordre = {v: i for i, v in enumerate(dict.fromkeys(NEUVES + list(REFAITES) + sorted(PLAN, key=lambda v: PLAN[v]['quand'] or '9')))}
D = [fiche(v) for v in sorted(val + ins, key=ordre.get)]
for c in COMPARER: corrigee(c)
modele = open(ICI + "/modele.html", encoding="utf-8").read()
json_page = lambda x: json.dumps(x, ensure_ascii=False).replace("<", "\\u003c")
for repere, x in (("/*DONNEES*/[]", D), ("/*COMPARER*/[]", COMPARER), ("/*QUESTIONS*/[]", QUESTIONS), ("/*SUJETS*/[]", list(dict.fromkeys(SUJET.values()))), ("/*PAQUETS*/[]", [p for p in ([v for v in x if rendue(v)] for x in PAQUETS) if p])): assert repere in modele; modele = modele.replace(repere, json_page(x))
open(out + "/videos.html", "w", encoding="utf-8").write(modele)
CADRE = ('<!doctype html><html><head><meta charset=utf8><meta name=viewport content="width=device-width,initial-scale=1,viewport-fit=cover"><style>:root{color-scheme:light;box-sizing:border-box;'
         'padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)}html{scroll-padding-top:env(safe-area-inset-top,0px)}body{margin:0;padding:0;font:14px -apple-system,'
         'BlinkMacSystemFont,sans-serif;background:#fff;color:#000}img{max-width:100%}[hidden]:not([hidden=until-found i]){display:none!important}</style></head><body>\n')
open(out + "/index.html", "w", encoding="utf-8").write(CADRE + modele + "\n</body></html>")
print(len(D), "vidéos,", len(val), "utiles et", len(ins), "d'inscription ;", sum(os.path.getsize(f"{out}/apercus/{x['id']}.mp4") for x in D) // 1000000, "Mo d'aperçus ; pleine définition à envoyer :", " ".join(x["id"] for x in D if not x["pleine"]) or "aucune")
