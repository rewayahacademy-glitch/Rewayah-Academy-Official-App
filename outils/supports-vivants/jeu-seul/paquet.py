# paquet.py <web construit> <dossier neuf> : prend les seuls fichiers dont le jeu a besoin, écrit sa page, et refuse ce qui n'a rien à y faire.
import glob, json, os, re, shutil, sys

WEB, PAGE = sys.argv[1].rstrip("/") + "/", sys.argv[2].rstrip("/") + "/"
if os.path.isdir(PAGE) and os.listdir(PAGE):
    sys.exit(f"{PAGE} n'est pas vide : donner un dossier neuf")


def prendre(p):
    os.makedirs(os.path.dirname(PAGE + p) or PAGE, exist_ok=True)
    shutil.copyfile(WEB + p, PAGE + p)


for f in sorted(glob.glob(WEB + "main.dart.js*")):
    prendre(os.path.relpath(f, WEB))
for p in [
    "flutter_bootstrap.js",
    "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm", "canvaskit/chromium/canvaskit.js", "canvaskit/chromium/canvaskit.wasm",
    "assets/AssetManifest.bin.json", "assets/shaders/ink_sparkle.frag", "assets/shaders/stretch_effect.frag", "assets/fonts/fallback/Roboto-Regular.ttf",
] + ["assets/assets/fonts/" + f for f in (
    "PlusJakartaSans-Variable.ttf", "DMSans-Variable.ttf", "Phosphor-Regular.ttf", "Phosphor-Fill.ttf", "UthmanicHafs-v-3.0.ttf", "UthmanTahaNaskh-Regular.otf",
)]:
    prendre(p)
polices = [f for f in json.load(open(WEB + "assets/FontManifest.json")) if f["family"] in ("PlusJakartaSans", "DMSans", "Phosphor", "PhosphorFill", "Roboto")]
json.dump(polices, open(PAGE + "assets/FontManifest.json", "w"))
open(PAGE + "index.html", "w", encoding="utf8").write("""<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<title>Le jeu « Les points »</title>
<meta name="claude:search" content="Le premier jeu de l'application, à jouer seul sur une page : trois lettres arabes perdent leurs points, on les remet au doigt. Trois façons de jouer : un enfant, un adolescent, un adulte. Pour l'essayer et le filmer.">
<meta name="viewport" content="width=device-width, initial-scale=1">
<base href="./">
<style>html,body{margin:0;height:100%;background:#4E2983;color:#fff;font:600 17px/1.4 system-ui,sans-serif}#attente{position:fixed;inset:0;margin:0;display:grid;place-items:center}</style>
</head>
<body>
<p id="attente">Le jeu se prépare…</p>
<script src="flutter_bootstrap.js" async></script>
</body>
</html>
""")

# Ni clé, ni adresse de serveur, ni son : la page sort de l'académie.
interdits = re.compile(rb"supabase\.co|livekit\.cloud|r2\.cloudflarestorage|eyJhbGciOi|sb_publishable_|speechSynthesis\.speak")
fichiers = [os.path.join(r, f) for r, _, fs in os.walk(PAGE) for f in fs]
fautes = [f"{os.path.relpath(f, PAGE)} : {m[0].decode()}" for f in fichiers for m in interdits.finditer(open(f, "rb").read())]
fautes += [f"{os.path.relpath(f, PAGE)} : un son" for f in fichiers if f.endswith((".mp3", ".wav", ".m4a", ".ogg"))]
print(len(fichiers), "fichiers,", round(sum(map(os.path.getsize, fichiers)) / 1e6, 1), "Mo")
if fautes:
    sys.exit("À NE PAS METTRE EN LIGNE :\n" + "\n".join(fautes))
