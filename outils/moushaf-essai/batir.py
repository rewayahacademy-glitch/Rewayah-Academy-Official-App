"""Bâtit l'essai du Moushaf à partir du vrai texte et de la vraie mise en page de l'application (web/livres).

  python3 batir.py <sortie> <couvertures> <livres>

<couvertures> : les images de `../couvertures/collection.cjs`, le dossier d'une langue (<dossier>/fr : jardin-moushaf.png, jardin-apprendre.png…).
<livres> : un dossier par livre, exporté par la session des supports (001.png à 008.png, livre.json). Rien de tout cela ne se range dans le dépôt.
"""
import glob, json, os, shutil, subprocess, sys

ICI = os.path.dirname(os.path.abspath(__file__)); RACINE = ICI + "/../.."; LIVRES = RACINE + "/web/livres/"
sortie, couvertures, livres = sys.argv[1:4]
for d in ("couv", "pages", "polices"): os.makedirs(f"{sortie}/{d}", exist_ok=True)

def webp(src, dst, largeur, qualite):
    if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(src):
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", src, "-vf", f"scale={largeur}:-2:flags=lanczos", "-quality", str(qualite), dst], check=True)

pages = [p for f in sorted(glob.glob(LIVRES + "madina15-p*.json")) for p in json.load(open(f, encoding="utf-8"))["donnees"]]; assert len(pages) == 604
madina = json.load(open(glob.glob(LIVRES + "madina15-sommaire-*.json")[0], encoding="utf-8")); tanzil = json.load(open(glob.glob(LIVRES + "tanzil-sommaire-*.json")[0], encoding="utf-8"))
NOMS = {"moushaf": None, "amma": "coran", "lettres": "lettres", "voyelles": "voyelles", "lire": "lecture", "ablutions": "ablutions", "priere": "priere", "invocations": "invocations"}
for k in ("moushaf", "amma", "apprendre", "ablutions", "priere", "invocations"): webp(f"{couvertures}/jardin-{k}.png", f"{sortie}/couv/jardin-{k}.webp", 600, 86)
en_pages = {}
for k, d in NOMS.items():
    if not d: continue
    j = json.load(open(f"{livres}/{d}/livre.json", encoding="utf-8")); en_pages[k] = [j["pages"], [r.replace("سُورَةُ ", "") for r in j["reperes"][:8]]]
    for n in range(1, 9): webp(f"{livres}/{d}/{n:03}.png", f"{sortie}/pages/{k}-{n}.webp", 660, 80)

# les polices de l'application, telles quelles : leur licence interdit de les modifier
POLICES = (("Hafs", "UthmanicHafs-v-3.0.ttf", "400", "block"), ("Naskh", "UthmanTahaNaskh-Regular.otf", "400", "block"), ("DM", "DMSans-Variable.ttf", "100 1000", "swap"), ("PJ", "PlusJakartaSans-Variable.ttf", "200 800", "swap"))
for _, f, _, _ in POLICES: shutil.copy(f"{RACINE}/assets/fonts/{f}", f"{sortie}/polices/{f}")
css = "\n".join(f"@font-face{{font-family:{n};src:url(polices/{f});font-weight:{g};font-display:{a}}}" for n, f, g, a in POLICES)

D = {"arabes": madina["sourates"], "basmala": madina["basmala"], "noms": [[x[2], x[1], x[4]] for x in tanzil["sourates"]], "juz": tanzil["juz"], "livres": en_pages}
J = lambda x: json.dumps(x, ensure_ascii=False, separators=(",", ":"))
with open(sortie + "/donnees.json", "w", encoding="utf-8") as f: f.write('{"pages":[\n' + ",\n".join(map(J, pages)) + "\n],\n" + ",\n".join(f'"{k}":{J(v)}' for k, v in D.items()) + "}\n")
for f in ("chercher.js", "programme.js"): shutil.copy(f"{ICI}/{f}", f"{sortie}/{f}")
with open(sortie + "/index.html", "w", encoding="utf-8") as f: f.write(open(ICI + "/page.html", encoding="utf-8").read().replace("/*POLICES*/", css))
print(len(pages), "pages,", sum(len(f) for _, _, f in os.walk(sortie)), "fichiers")
