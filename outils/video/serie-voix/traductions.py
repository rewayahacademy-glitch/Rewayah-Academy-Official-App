"""La traduction publiée d'un verset, lue à la source : jamais retapée, jamais raccourcie en silence.

Usage : python3 traductions.py c54_17 …                      lit deux éditions, les compare, écrit traductions.json (puis : python3 sources.py)
        python3 traductions.py c2_286 --fr "…" --en "…"      un extrait : il doit se trouver mot pour mot dans la traduction entière
        … --edition 1 --note "pourquoi"                      quand les deux éditions diffèrent (une coquille en ligne) : celle qu'on garde, et la raison
Français : Muhammad Hamidullah. Anglais : Saheeh International. La référence vient de `sources_liste.py`.
Pourquoi (le pilote, 25/12/2026) : quand la voix se tait, la traduction se lit ; elle doit être exacte et porter sa référence.
"""
import datetime, html, json, os, re, sys, unicodedata, urllib.request
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/traductions.json"
EDITIONS = {"fr": ("Muhammad Hamidullah", "fr.hamidullah", "french_hameedullah"), "en": ("Saheeh International", "en.sahih", "english_saheeh")}
lire = lambda u: json.loads(urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "curl/8"}), timeout=30).read())


def propre(s):
    """La même écriture que nos textes : apostrophe droite, une espace avant ? ! : ;, aucun appel de note."""
    s = re.sub(r"<sup.*?</sup>|\[\d+\]", "", html.unescape(s)); s = s.replace("’", "'").replace("‘", "'").replace("\u00a0", " ").replace("\u202f", " ")
    s = re.sub(r"^\s*\d+\s*[.:]\s*", "", s); return re.sub(r"\s+", " ", s).strip()


francais = lambda s: re.sub(r"\s*([?!:;])", r" \1", s)
nu = lambda s: re.sub(r"[^\w]+", " ", s.lower()).split()


def edition(ref, langue):
    _, a, b = EDITIONS[langue]; s, v = ref.split(":"); mise = francais if langue == "fr" else (lambda x: x)
    return (mise(propre(lire(f"https://api.alquran.cloud/v1/ayah/{s}:{v}/{a}")["data"]["text"])), mise(propre(lire(f"https://quranenc.com/api/v1/translation/aya/{b}/{s}/{v}")["result"]["translation"])))


if __name__ == "__main__":
    o, cles, k = {}, [], 1
    while k < len(sys.argv):
        if sys.argv[k].startswith("--"): o[sys.argv[k][2:]] = sys.argv[k + 1]; k += 2
        else: cles.append(sys.argv[k]); k += 1
    S = json.load(open(ICI + "/../studio/src/pubs/serie2/sources.json", encoding="utf-8")); T = json.load(open(F, encoding="utf-8")) if os.path.exists(F) else {}; faute = 0
    articles = " ".join(nu(propre(open(ICI + "/../../../site-public/content/pages.json", encoding="utf-8").read())))
    for c in cles:
        ref = S[c]["ref"].removeprefix("Coran "); x = {"ref": ref}
        for l in ("fr", "en"):
            un, deux = edition(ref, l); garde = un if o.get("edition", "1") == "1" else deux
            sans = (lambda t: "".join(c for c in unicodedata.normalize("NFD", t) if not unicodedata.combining(c))) if l == "en" else (lambda t: t)   # « Qur'ān » et « Qur'an » : le même mot
            if nu(sans(un)) != nu(sans(deux)):
                print(f"{c} {l} : LES DEUX ÉDITIONS DIFFÈRENT\n   1 {un}\n   2 {deux}")
                if "edition" not in o: faute = 1; continue
                x["note"] = o.get("note", "")
            if l in o:
                if " ".join(nu(o[l])) not in " ".join(nu(garde)): print(f"{c} {l} : l'extrait n'est pas dans la traduction entière\n   {garde}"); faute = 1; continue
                x["extrait"] = True; garde = o[l]
            x[l] = garde; x[l + "_de"] = EDITIONS[l][0]
        if "fr" in x and "en" in x:
            x["article"] = " ".join(nu(x["fr"])) in articles; x["lu"] = ["api.alquran.cloud", "quranenc.com", datetime.date.today().isoformat()]; T[c] = x
            print(f"{c} · Coran {ref} · dans un article de l'académie : {'oui' if x['article'] else 'non'}\n   {x['fr']}\n   {x['en']}")
    if not faute: json.dump(T, open(F, "w", encoding="utf-8"), ensure_ascii=False, indent=1); print("TRADUCTIONS_OK", len(T))
    sys.exit(faute)
