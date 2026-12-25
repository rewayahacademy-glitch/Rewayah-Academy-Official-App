"""Ce qui accompagne les vidéos dans Google Drive (dossier « Rewayah · Vidéos courtes », demandé par le directeur le 22/12/2026) :
un document « Textes à copier » par sujet, et un tableau de toutes les vidéos.

    python3 calendrier.py --plan && python3 drive.py <dossier> <drive.json>      écrit <dossier>/textes-01.html … et <dossier>/tableau.xlsx, puis la liste à envoyer

    python3 drive.py --dates 36 69 75 …          après un changement du plan : les numéros dans l'ordre du tableau en ligne (colonne A), et il rend les colonnes D à L à écrire
Les dates ne sont écrites que dans le tableau (et sur la page du directeur), jamais dans les documents de textes : le plan change, un seul endroit à corriger. Tableau en ligne : lire
A2:A200 (`get_values`), écrire ce que rend `--dates` (`update_values`), puis trier A2:L sur la colonne L et vider L (`update_spreadsheet` : `sortRange`, puis `updateCells`).

L'envoi se fait avec l'outil create_file du connecteur Google Drive : `base64Content` accepte une référence `sha256:<empreinte>:<chemin>` (jamais le contenu).
Limite de cet accès, relevée le 22/12/2026 : 7,5 Mo par fichier. Les vidéos plus lourdes n'y sont pas ; elles se téléchargent sur la page.
bibliotheque.json : les sujets et leurs vidéos. drive.json : les numéros des dossiers et des fichiers dans Drive ; il est privé (dépôt Hugging Face privé,
`serie-2026-12/videos-2026-12-22/drive.json`), jamais dans ce dépôt public."""
import hashlib, html, json, os, sys
from datetime import datetime, timezone
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
ICI = os.path.dirname(os.path.abspath(__file__)); T = ICI + "/../../studio/src/pubs/serie2/textes"
sys.path.insert(0, ICI + "/../page-videos")
from listes import GARDEES  # noqa: E402
L = lambda f: json.load(open(f"{ICI}/{f}", encoding="utf-8")); PLAN, BIB, YT, Q = L("plan.json"), L("bibliotheque.json"), L("titres_youtube.json"), L("questions.json")
DATES = sys.argv[1] == "--dates"; out = sys.argv[1]
if DATES: FICHIERS = {}
else: os.makedirs(out, exist_ok=True); D = json.load(open(sys.argv[2], encoding="utf-8")); FICHIERS = D["fichiers"]
JOURS, MOIS = "lundi mardi mercredi jeudi vendredi samedi dimanche".split(), "janvier février mars avril mai juin juillet août septembre octobre novembre décembre".split()
num = lambda v: int("".join(c for c in v if c.isdigit()))


def dit(q):
    if not q: return "Pas de date"
    d = datetime.fromisoformat(q); return f"{JOURS[d.weekday()]} {'1er' if d.day == 1 else d.day} {MOIS[d.month - 1]}, {d.hour} h" + (f" {d.minute:02d}" if d.minute else "")


def fiche(v):
    t = json.load(open(f"{T}/{v}.json", encoding="utf-8")); desc, tags = t["legende"].rsplit("\n\n", 1); p = PLAN[v]
    etat = "Attend votre « Je garde »" if p["attend"] == "garder" else "Attend la correction du site" if p["attend"] == "site" else "Mise de côté" if not p["quand"] else "En ligne" if p["quand"] < datetime.now(timezone.utc).isoformat() else p["etat"].capitalize()
    lien = f"https://drive.google.com/file/d/{FICHIERS[v]}/view" if v in FICHIERS else ""
    return {"n": num(v), "titre": t["titre"], "desc": desc, "tags": tags, "yt": YT[v], "quand": dit(p["quand"]) + (f" (Facebook à {dit(p['facebook']).split(', ')[1]})" if p.get("facebook", p["quand"]) != p["quand"] else ""), "quand_yt": dit(p["youtube"]), "etat": etat, "lien": lien}


ORDRE = sorted(PLAN, key=lambda v: PLAN[v]["quand"] or "9")       # celles mises de côté à la fin
if DATES:
    NOM = {num(v): v for v in PLAN}; lus = [int(n) for n in sys.argv[2:]]
    if sorted(lus) != sorted(NOM): sys.exit("Le tableau et le plan n'ont pas les mêmes vidéos : " + " ".join(map(str, sorted(set(lus) ^ set(NOM)))))
    N = [NOM[n] for n in lus]
    print(json.dumps([[f["quand"], f["quand_yt"], f["etat"], None, None, None, None, None, ORDRE.index(v) + 1] for v, f in ((v, fiche(v)) for v in N)], ensure_ascii=False, separators=(",", ":"))); sys.exit()
F = {v: fiche(v) for d in BIB["dossiers"] for v in d["videos"] if os.path.exists(f"{ICI}/../../studio/out/{v}-fini.mp4")}
E = html.escape; envoi = []
for d in BIB["dossiers"]:
    sujet = d["nom"].split(" · ", 1)[1]; corps = [f"<h1>{E(sujet)}</h1><p>Pour chaque vidéo : le texte à coller, les mots-dièse, le titre pour YouTube. Les dates sont dans le tableau « 00 · Toutes les vidéos ».</p>"]
    for v in d["videos"]:
        if v not in F: continue
        f = F[v]; voir = f'<p><a href="{f["lien"]}">Ouvrir la vidéo</a></p>' if f["lien"] else "<p>Trop lourde pour cet accès à Drive : elle se télécharge sur votre page « Vos vidéos ».</p>"
        corps.append(f"<h2>{f['n']}. {E(f['titre'])}</h2><p>{E(f['desc']).replace(chr(10) * 2, '</p><p>').replace(chr(10), '<br>')}</p><p>{E(f['tags'])}</p><p><b>Titre pour YouTube</b><br>{E(f['yt'])}</p>{voir}<p>&nbsp;</p>")
    n = f"{out}/textes-{d['nom'][:2]}.html"; open(n, "w", encoding="utf-8").write('<!doctype html><html lang="fr"><head><meta charset="utf-8"></head><body>' + "".join(corps) + "</body></html>")
    envoi.append({"title": "000 · Textes à copier", "parentId": D["dossiers"][d["nom"]], "contentMimeType": "text/html", "fichier": n})

SUJET = {v: d["nom"].split(" · ", 1)[1] for d in BIB["dossiers"] for v in d["videos"]}; REPOND = {}
for g in Q:
    for q in g["questions"]:
        for v in q["v"]: REPOND.setdefault(v, []).append("« " + q["q"] + " »")
VIOLET, LILAS, ENCRE = "7A45DE", "F1EAFD", "1A1430"; P = "Plus Jakarta Sans"
bord = Border(bottom=Side(style="thin", color="E2DAF3")); haut = Alignment(vertical="top", wrap_text=True)
w = Workbook(); a = w.active; a.title = "Toutes les vidéos"
COL = [("N°", 6), ("Titre", 30), ("Sujet", 26), ("TikTok et Facebook", 24), ("YouTube", 24), ("Où elle en est", 22), ("Texte à copier", 62), ("Mots-dièse", 34), ("Titre pour YouTube", 40), ("Pour répondre à…", 34), ("La vidéo", 18)]


def tete(f, cols):
    for i, (t, l) in enumerate(cols, 1):
        c = f.cell(1, i, t); c.font = Font(name=P, bold=True, color="FFFFFF", size=11); c.fill = PatternFill("solid", fgColor=VIOLET); c.alignment = Alignment(vertical="center", wrap_text=True); f.column_dimensions[get_column_letter(i)].width = l
    f.row_dimensions[1].height = 30


def pose(f, r, i, x, lien="", gras=False):
    c = f.cell(r, i, x); c.font = Font(name=P, size=10.5, color="7A45DE" if lien else ENCRE, bold=gras, underline="single" if lien else None); c.alignment = haut; c.border = bord
    if lien: c.hyperlink = lien


tete(a, COL); a.freeze_panes = "C2"
for r, v in enumerate([v for v in ORDRE if v in F], 2):
    f = F[v]
    for i, x in enumerate([f["n"], f["titre"], SUJET[v], f["quand"], f["quand_yt"], f["etat"], f["desc"], f["tags"], f["yt"], "\n".join(REPOND.get(v, []))], 1): pose(a, r, i, x, gras=i == 2)
    pose(a, r, 11, "Ouvrir la vidéo" if f["lien"] else "Sur votre page", f["lien"])
    if r % 2:
        for i in range(1, 12): a.cell(r, i).fill = PatternFill("solid", fgColor=LILAS)
a.auto_filter.ref = f"A1:K{len(F) + 1}"
b = w.create_sheet("Répondre aux familles"); tete(b, [("On vous écrit…", 46), ("Envoyez", 34), ("Ou bien", 34), ("Ou encore", 34)]); r = 2
for g in Q:
    c = b.cell(r, 1, g["groupe"]); c.font = Font(name=P, bold=True, size=13, color=ENCRE); b.row_dimensions[r].height = 30; c.alignment = Alignment(vertical="bottom"); r += 1
    for q in g["questions"]:
        pose(b, r, 1, "« " + q["q"] + " »", gras=True)
        for i, v in enumerate([v for v in q["v"] if v in F], 2): pose(b, r, i, f"{F[v]['n']}. {F[v]['titre']}", F[v]["lien"])
        r += 1
b.freeze_panes = "A2"; w.save(out + "/tableau.xlsx")
envoi.append({"title": "00 · Toutes les vidéos : dates, textes, mots-dièse", "parentId": D["racine"], "contentMimeType": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "fichier": out + "/tableau.xlsx"})
for x in envoi: x["base64Content"] = "sha256:" + hashlib.sha256(open(x["fichier"], "rb").read()).hexdigest() + ":" + os.path.abspath(x.pop("fichier"))
json.dump(envoi, open(out + "/envoi.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0); print(len(F), "vidéos ;", len(envoi), "fichiers à envoyer ; sans lien Drive :", " ".join(v for v in F if not F[v]["lien"]) or "aucune")
