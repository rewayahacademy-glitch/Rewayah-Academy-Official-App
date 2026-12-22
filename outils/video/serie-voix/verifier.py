"""Relit les textes des vidéos décrites dans un seul fichier, avant d'enregistrer ou de rendre.

Usage : python verifier.py [v01 a12 …]      (sans nom : tous)
Vérifie : phrases, repères d'images et de visages (le mot existe dans la phrase), paroles de la banque, mots interdits,
sous-titres anglais, longueur, dernière phrase, plans qui se suivent. Sort 1 s'il y a une faute.
"""
import glob, json, os, re, sys, unicodedata
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../studio/src/pubs/serie2/")
SRC = json.load(open(D + "sources.json")); EXPR = set(re.findall(r"^  (\w+): \{ sourcils", open(D + "../../composants/Ustadh.tsx").read(), re.M))
GESTES = {"presente", "menton", "haussement", "index", "ouvertes", "coeur", "livre", "salut", "rien"}
ICONES = set(re.findall(r'"([a-z0-9-]+)":\["M', open(D + "icones.ts", encoding="utf-8").read()))   # les petites illustrations (réglage `i`)
FIG = {os.path.basename(f)[:-4] for f in glob.glob(D + "../../../public/silhouette/*.svg")}
TYPES = {"citation", "liste", "duel", "nombre", "lettre", "semaine", "mois", "scene", "classe", "chemin", "mot", "pierres", "telephone", "tete", "chaine", "silence", "part", "route", "nage", "ecranClasse"}
nu = lambda m: re.sub("[^a-z0-9ﷺ]", "", "".join(c for c in unicodedata.normalize("NFD", m) if not "\u0300" <= c <= "\u036f").lower())
jetons = lambda t: re.sub(r"« ", "«\u00a0", re.sub(r" ([?!:;»…])", "\u00a0\\1", t)).split(" ")
INTERDITS = [r"\bgaranti", r"\bcertifi", r"\bgratuit", r"100 %", r"\bl'école\b", r"notre école", r"\bessentiel", r"petit coran", r"\bpalier", r"\béchec", r"mode enfant", r"\bprix\b", r"\$", r"\beuros?\b", "—", "–", r"\bfrance\b", r"\bafrique", r"\beurope", r"\bmaroc", r"\bsénégal", r"\bguinée", r"\bcanada", r"meilleure? académie", r"\bfacile\b.*garanti", r"en trois mois,"]


def cherche(l, mot, n=0):
    c = nu(jetons(mot)[0]); ms = [nu(x) for x in jetons(l["texte"])]
    k = sum(x == c for x in ms)
    if k <= n: k = sum(x.startswith(c) or x.endswith(c) for x in ms)
    return k > n


def verifier(n):
    v = json.load(open(D + f"textes/{n}.json")); L = {l["id"]: l for l in v["lignes"]}; ids = list(L); F = []; A = []
    if len(ids) != len(v["lignes"]): F.append("deux phrases ont le même identifiant")

    def rep(q, ou):
        p = q.split(":")
        if p[0] not in L: return F.append(f"{ou} : phrase {p[0]} inconnue")
        if len(p) > 1 and p[1] != "fin" and not cherche(L[p[0]], p[1], int(p[2]) if len(p) > 2 else 0): F.append(f"{ou} : « {p[1]} » absent de {p[0]} ({L[p[0]]['texte'][:50]}…)")

    def fouille(o, ou):
        if isinstance(o, dict):
            for k, x in o.items():
                if k in ("q", "qFin", "qJeu", "qTombe", "qTimide", "qTitre", "qTexte", "qPart", "qVous", "qt", "lettre"): [rep(y, ou) for y in (x if isinstance(x, list) else [x])]
                elif k == "qPierres": [rep(y, ou) for y in x]
                elif k == "f" and x not in FIG: F.append(f"{ou} : figurine {x} inconnue")
                elif k == "i" and x not in ICONES: F.append(f"{ou} : dessin « {x} » absent de icones.ts")
                else: fouille(x, ou)
        elif isinstance(o, list): [fouille(x, ou) for x in o]
    pris = {}
    for s in v.get("images", []):
        ou = f"image {s['type']} ({s['de']})"
        if s["type"] not in TYPES: F.append(ou + " : type inconnu")
        a, b = ids.index(s["de"]) if s["de"] in ids else -1, ids.index(s.get("a", s["de"])) if s.get("a", s["de"]) in ids else -1
        if a < 0 or b < a: F.append(ou + " : mal placée"); continue
        for i in range(a, b + 1):
            if i in pris: F.append(f"{ou} : {ids[i]} a déjà une image")
            pris[i] = s["type"]
        if s["type"] == "chemin":   # une marche fait 1080 / n pixels : au-delà, le mot sort de l'écran
            for x in s["etapes"]:
                if len(x["t"]) > 54 // len(s["etapes"]): F.append(f"{ou} : « {x['t']} » trop long pour une marche ({54 // len(s['etapes'])} signes au plus)")
        if s["type"] == "chaine" and not all(isinstance(s.get(c), str) for c in ("q", "qFin", "qVous")): F.append(f"{ou} : il faut q (la lumière part), qFin (elle arrive), qVous (la dernière place)")
        if s["type"] == "citation" and s.get("source") not in SRC: F.append(f"{ou} : source {s.get('source')} absente de la banque")
        fouille({k: x for k, x in s.items() if k not in ("type", "de", "a")}, ou)
    for l in v["lignes"]:
        if not l.get("en"): F.append(l["id"] + " : pas d'anglais")
        if re.search(r"\w\.\w", (l.get("en") or "").replace("rewayahacademy.com", "")): F.append(l["id"] + " : un point au milieu d'un mot anglais coupe le sous-titre (écrire « 6 pm »)")
        if "rewayahacademy.com" in l["texte"] and "Rewayah academy point com" not in (l.get("dit") or ""): F.append(l["id"] + " : l'adresse n'a pas de « dit »")
        if "ﷺ" in l["texte"] and "paix et salut sur lui" not in (l.get("dit") or ""): F.append(l["id"] + " : ﷺ sans « dit »")
        if re.search("[ء-ي]", l.get("dit") or l["texte"].replace("ﷺ", "")): F.append(l["id"] + " : de l'arabe dans la voix")
        for m in INTERDITS:
            if re.search(m, l["texte"].lower()): F.append(f"{l['id']} : mot interdit ({m})")
        for c in ("s", "e"):
            for x in (l.get(c) or "").split():
                w, _, e = x.rpartition(":")
                if e not in EXPR: F.append(f"{l['id']} : visage « {e} » inconnu")
                if w and not cherche(l, w.replace("_", " ")): F.append(f"{l['id']} : « {w} » absent (visage)")
        for c in ("g", "ge"):
            for x in (l.get(c) or "").split():
                w, _, e = x.rpartition(":")
                if e not in GESTES: F.append(f"{l['id']} : geste « {e} » inconnu")
                if w and not cherche(l, w.replace("_", " ")): F.append(f"{l['id']} : « {w} » absent (geste)")
        for w in l.get("accent") or []:
            if not any(x.lower().startswith(w.lower()) for x in jetons(l["texte"])): F.append(f"{l['id']} : accent « {w} » absent")
    mots = sum(len(l["texte"].split()) for l in v["lignes"]); duree = mots / 2.75 + 2
    if duree > 56: A.append(f"long : environ {duree:.0f} s")
    if "rewayahacademy.com" not in v["lignes"][-1]["texte"]: A.append("ne finit pas sur l'adresse")
    suite, k = 0, 0
    for i in range(len(ids)):
        k = k + 1 if i not in pris else 0; suite = max(suite, k)
    if suite > 5: A.append(f"{suite} phrases de suite sans image")
    return F, A, duree, len(pris)


faute = 0
for n in sys.argv[1:] or sorted(os.path.basename(f)[:-5] for f in glob.glob(D + "textes/*.json")):
    if n in ("v06d", "v06s", "v11"): continue
    F, A, d, k = verifier(n); faute += len(F)
    print(("NON " if F else "ok  ") + n, f"{d:.0f} s, {k} phrases en image", *(["· " + " · ".join(A)] if A else []))
    for f in F: print("      ", f)
sys.exit(1 if faute else 0)
