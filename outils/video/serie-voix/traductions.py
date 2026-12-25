"""La traduction publiée d'une parole, lue à la source : jamais retapée, jamais raccourcie en silence.

Usage : python3 traductions.py c54_17 …                      un verset : lit deux éditions, les compare, écrit traductions.json (puis : python3 sources.py)
        python3 traductions.py c2_286 --fr "…" --en "…"      un extrait : il doit se trouver mot pour mot dans la traduction entière ; « … » dit qu'elle continue
        … --edition 2 --note "pourquoi"                      quand les deux éditions diffèrent (une coquille, une révision) : celle qu'on garde, et la raison
        python3 traductions.py louange --fr-de osoul:<adresse> --en-de hadeethenc:65099 --fr "…" --en "…"      un hadith : d'où vient chaque traduction
                                                             (hadeethenc:<numéro>, article (un article de l'académie), osoul:<adresse> (Centre Osoul))
Versets : Muhammad Hamidullah ; Saheeh International pour l'anglais. La référence vient de `sources_liste.py`. Un mot ajouté s'écrit entre crochets : « [Il] ».
Pourquoi (le pilote, 25/12/2026) : quand la voix se tait, la traduction se lit ; elle doit être exacte, publiée, nommée, et porter sa référence.
"""
import datetime, html, json, os, re, sys, unicodedata, urllib.request
import mushaf
ICI = os.path.dirname(os.path.abspath(__file__)); F = ICI + "/traductions.json"; SITE = ICI + "/../../../site-public/content/pages"
EDITIONS = {"fr": ("Muhammad Hamidullah", "fr.hamidullah", "french_hameedullah"), "en": ("Saheeh International", "en.sahih", "english_saheeh")}
brut = lambda u: urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (compatible; curl/8)"}), timeout=30).read().decode("utf-8", "replace")


def propre(s):
    """La même écriture que nos textes : apostrophe droite, une espace avant ? ! : ;, aucun appel de note."""
    s = re.sub(r"<sup.*?</sup>|\[\d+\]", "", html.unescape(s)); s = s.replace("’", "'").replace("‘", "'").replace("\u00a0", " ").replace("\u202f", " ")
    s = re.sub(r"^\s*\d+\s*[.:]\s*", "", s); return re.sub(r"\s+", " ", s).strip()


francais = lambda s: re.sub(r"\s*([?!:;])", r" \1", s)
sans = lambda s: "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))   # « Qur'ān » et « Qur'an » : le même mot
nu = lambda s: re.sub(r"[^\w]+", " ", re.sub("ﬆ", "st", s).lower()).split()


def edition(ref, langue):
    _, a, b = EDITIONS[langue]; s, v = ref.split(":"); mise = francais if langue == "fr" else (lambda x: x)
    return (mise(propre(json.loads(brut(f"https://api.alquran.cloud/v1/ayah/{s}:{v}/{a}"))["data"]["text"])), mise(propre(json.loads(brut(f"https://quranenc.com/api/v1/translation/aya/{b}/{s}/{v}"))["result"]["translation"])))


def ailleurs(de, langue):
    """Le texte entier d'une source nommée, et son nom."""
    quoi, _, x = de.partition(":")
    if quoi == "hadeethenc": return "HadeethEnc", propre(json.loads(brut(f"https://hadeethenc.com/api/v1/hadeeths/one/?language={langue}&id={x}"))["hadeeth"])
    if quoi == "article": return "Rewayah Academy", propre(open(SITE + ("" if langue == "fr" else "." + langue) + ".json", encoding="utf-8").read())
    if quoi == "osoul": return "Centre Osoul", propre(re.sub(r"<[^>]+>", " ", brut(x)))
    raise SystemExit("source inconnue : " + de)


def lire_une(c, S, o):
    """Rend la fiche d'une parole, ou None si quelque chose ne va pas (et le dit)."""
    ref = S[c]["ref"].removeprefix("Coran ").split(" · extrait")[0]; x = {"ref": ref}
    for l in ("fr", "en"):
        if o.get(l + "-de"): nom, garde = ailleurs(o[l + "-de"], l); x[l + "_source"] = o[l + "-de"]
        else:
            un, deux = edition(ref, l); nom, garde = EDITIONS[l][0], un if str(o.get("edition-" + l, o.get("edition", 1))) == "1" else deux; n = (lambda t: nu(sans(t))) if l == "en" else nu
            if n(un) != n(deux):
                print(f"{c} {l} : les deux éditions diffèrent\n   1 {un}\n   2 {deux}")
                if not {"edition", "edition-" + l} & set(o): print("   choisir : --edition 1 ou 2 (ou --edition-fr, --edition-en), et --note"); return None
                x["note"] = o.get("note", "")
            x[l + "_source"] = "alquran.cloud, quranenc.com"
        if l in o:
            dans = lambda t: f" {' '.join(nu(t))} " in f" {' '.join(nu(garde))} "
            if not dans(o[l]) and not dans(re.sub(r"\[[^\]]*\]", " ", o[l])): print(f"{c} {l} : l'extrait n'est pas mot pour mot dans la traduction publiée\n   {o[l]}\n   {garde[:600]}"); return None
            # Un extrait, c'est quand le texte arabe est coupé ; un verset entier dont la phrase continue au verset suivant finit seulement par « … ».
            if S[c]["ar"] != mushaf.verset(ref) if S[c].get("coran") else "…" in o[l]: x["extrait"] = True
            garde = o[l]
        elif o.get(l + "-de"): raise SystemExit(f"{c} : donner l'extrait --{l}")
        x[l] = garde; x[l + "_de"] = nom
    x["article"] = f" {' '.join(nu(x['fr']))} " in f" {' '.join(nu(propre(open(SITE + '.json', encoding='utf-8').read())))} "; x["lu_le"] = datetime.date.today().isoformat()
    print(f"{c} · {S[c]['ref']} · dans un article de l'académie : {'oui' if x['article'] else 'non'}\n   {x['fr']}  ({x['fr_de']})\n   {x['en']}  ({x['en_de']})")
    return x


if __name__ == "__main__":
    o, cles, k = {}, [], 1
    while k < len(sys.argv):
        if sys.argv[k].startswith("--"): o[sys.argv[k][2:]] = sys.argv[k + 1]; k += 2
        else: cles.append(sys.argv[k]); k += 1
    S = json.load(open(ICI + "/../studio/src/pubs/serie2/sources.json", encoding="utf-8")); T = json.load(open(F, encoding="utf-8")) if os.path.exists(F) else {}; faute = 0
    for c in cles:
        x = lire_une(c, S, o)
        if x: T[c] = x
        else: faute = 1
    json.dump(T, open(F, "w", encoding="utf-8"), ensure_ascii=False, indent=1); print("TRADUCTIONS_OK" if not faute else "À REPRENDRE", len(T)); sys.exit(faute)
