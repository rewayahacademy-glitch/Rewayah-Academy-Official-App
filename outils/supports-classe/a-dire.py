"""La feuille « A dire » de l'enseignant, pour l'application.

La source est `docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md` : un titre `##` par partie d'un livre, un
titre en gras par endroit (« Lecon 3 », « Lecon 1 et revision 1 », « Regle 9 », « Sourate 109 », « Dans tout le livre »),
puis les remarques. Les codes viennent des fichiers du contenu : une remarque sur une lecon qui n'existe pas arrete tout.
Une partie pas encore ouverte n'est pas ecrite dans l'application (`--fermees`, aucune aujourd'hui).

    python3 -I a-dire.py <document> <copie de l'application> [--fermees voyelles,lecture] [--relu]

**Un verset change dans le livre oblige a relire sa phrase** (pilote, 25/12/2026 : la feuille disait encore « priez sur
lui » d'une ligne qui portait un autre verset). `a-dire-relu.json` garde l'empreinte de chaque ligne des lecons dont la
feuille parle, au jour ou ses phrases ont ete relues en face du livre. Une ligne a change : le programme la montre, avec
ce que la feuille en dit, et s'arrete. On relit, on corrige, puis `--relu` le note. L'application fait le meme controle.
"""
import hashlib
import json
import pathlib
import re
import sys

PARTIES = {
    "Les lettres et les voyelles brèves": "lettres",
    "De l'allongement à la chadda": "voyelles",
    "Les règles de récitation et l'écriture du Mushaf": "lecture",
    "Les sourates courtes": "sourates",
    "Juz 'Amma en grands mots": "coran",
}
# Pas encore dans l'application : l'adhan et les paroles d'apres la priere attendent la relecture du directeur, les lignes bord a bord la nouvelle mise en page.
IGNOREES = {"L'adhân, l'iqâma, la prosternation de récitation", "Après la prière"}
EN_ATTENTE = "pas encore dans l'application"

document, application = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
fermees = sys.argv[sys.argv.index("--fermees") + 1].split(",") if "--fermees" in sys.argv else []


def propre(texte):
    """Les espaces du francais : rien ne se coupe avant un signe double ni dans des guillemets."""
    texte = re.sub(r"\s+", " ", texte).strip()
    texte = re.sub(r" ([:;?!»])", "\u00a0\\1", texte)
    return texte.replace("« ", "«\u00a0")


def ou(titre):
    """Les endroits d'un titre : des codes de seance (`L3`, `R2`, `N9`), des numeros de sourate, ou `*`."""
    if titre.startswith("Dans tout le livre"):
        return ["*"]
    if titre == "Les dix-sept sourates":  # la premiere page des « Sourates courtes »
        return ["S"]
    codes = []
    for mot, lettre in (("Leçon", "L"), ("révision", "R"), ("Règle", "N"), ("Sourate", "")):
        for bloc in re.findall(rf"{mot}s?\s+(\d+(?:\s*(?:,|et)\s*\d+)*)", titre, flags=re.I):
            codes += [lettre + n for n in re.findall(r"\d+", bloc)]
    assert codes, f"endroit inconnu : {titre}"
    return codes


feuille, partie, bloc, attend = {}, None, None, False
paragraphe = []


def finir():
    """Range la remarque en cours dans son bloc."""
    global paragraphe
    texte = propre(" ".join(paragraphe))
    paragraphe = []
    if texte and bloc is not None:
        bloc["notes"].append(texte)


for ligne in document.read_text(encoding="utf-8").splitlines() + [""]:
    if ligne.startswith("## "):
        finir()
        nom = ligne[3:].strip()
        assert nom in PARTIES or nom in IGNOREES, nom
        partie, bloc = PARTIES.get(nom), None
        continue
    if partie is None:
        continue
    gras = re.match(r"\*\*(.+?)\*\*\s*(.*)", ligne)
    if gras:
        finir()
        titre = gras[1].rstrip(".").strip()
        attend = EN_ATTENTE in ligne
        if attend:
            bloc = None
            continue
        # « Dans tout le livre : qui parle ? » se titre « Qui parle ? ».
        court = re.sub(r"^Dans tout le livre\s*:\s*", "", titre)
        # La page dit « Regle » sans numero.
        court = re.sub(r"^Règle \d+, ", "Règle : ", court)
        bloc = {"ou": ou(titre), "titre": propre(court[0].upper() + court[1:]), "notes": []}
        feuille.setdefault(partie, []).append(bloc)
        paragraphe = [gras[2]] if gras[2] else []
        continue
    if ligne.startswith("- "):
        finir()
        assert bloc is not None or attend or partie in fermees, ligne
        paragraphe = [ligne[2:]]
    elif ligne.strip():
        paragraphe.append(ligne.strip())
    else:
        finir()

# La page d'une sourate est la meme dans « Juz 'Amma en grands mots » et dans « Les sourates courtes » : ses remarques aussi. Elles
# s'ecrivent une seule fois, sous la sourate ; ici, elles vont aussi a sa lecon.
ici, unites = pathlib.Path(__file__).parent, {}
for p in ("lettres", "voyelles", "lecture", "sourates"):
    unites[p] = json.loads((ici / f"{p}.json").read_text(encoding="utf-8"))["unites"]
lecons = {}
for u in unites["sourates"]:
    if "sourate" in u:
        lecons.setdefault(str(u["sourate"]), []).append(u["code"])
for b in feuille["coran"]:
    codes = [c for s in b["ou"] for c in lecons.get(s, [])]
    if b["ou"] == ["*"]:
        next(x for x in feuille["sourates"] if x["ou"] == ["*"])["notes"] += b["notes"]
    elif codes:
        titre = f"Leçon{'s' if len(codes) > 1 else ''} {' et '.join(c[1:] for c in codes)} : {b['titre'].split(', ', 1)[1]}"
        feuille["sourates"].append({"ou": codes, "titre": propre(titre), "notes": b["notes"]})


def relues():
    """Refuse une lecon dont une ligne a change depuis que ses phrases ont ete relues."""
    livre = {u["code"]: u["lignes"] for p in unites for u in unites[p] if re.match(r"[LRN]\d", u["code"])}
    dites = {}
    for p in unites:
        for b in feuille[p]:
            for note in b["notes"]:
                nommees = re.findall(r"(leçon|révision)\s+(\d+),\s+lignes?\s", note, flags=re.I)
                for c in {*b["ou"], *(("L" if mot.lower() == "leçon" else "R") + n for mot, n in nommees)} & livre.keys():
                    dites.setdefault(c, []).append(note)
    signe = {c: [hashlib.sha256(x.encode("utf-8")).hexdigest()[:8] for x in livre[c]] for c in sorted(dites, key=lambda c: (c[0], int(c[1:])))}
    garde = ici / "a-dire-relu.json"
    if "--relu" in sys.argv:
        quoi = "L'empreinte de chaque ligne des lecons dont « A dire » parle, au jour ou ses phrases ont ete relues en face du livre. Ecrit par a-dire.py --relu, apres relecture."
        lecons_relues = ",\n".join(f'  "{c}": {json.dumps(s)}' for c, s in signe.items())
        garde.write_text(f'{{\n "quoi": {json.dumps(quoi, ensure_ascii=False)},\n "lecons": {{\n{lecons_relues}\n }}\n}}\n', encoding="utf-8")
        return
    avant, fautes = json.loads(garde.read_text(encoding="utf-8"))["lecons"], []
    for c, s in signe.items():
        a = avant.get(c, [])
        changees = [i for i in range(max(len(a), len(s))) if a[i:i + 1] != s[i:i + 1]]
        if changees:
            fautes += [f"{c}, ligne {i + 1} : {livre[c][i] if i < len(s) else 'enlevee'}" for i in changees]
            fautes += [f"      la feuille en dit : {n}" for n in dites[c]]
    if fautes:
        sys.exit("\n".join(["« A dire » est a relire en face du livre, puis relancer avec --relu :", *fautes]))


relues()
for p, blocs in feuille.items():
    connus = {"S", *(u["code"] for u in unites[p])} if p in unites else {str(n) for n in (1, *range(78, 115))}
    inconnus = [o for b in blocs for o in b["ou"] if o != "*" and o not in connus]
    assert not inconnus, f"{p} : pas de {', '.join(inconnus)} dans ce livre"

for p in fermees:
    feuille.pop(p, None)
for blocs in feuille.values():
    assert all(b["notes"] for b in blocs), [b["titre"] for b in blocs if not b["notes"]]



ARABE = "\u0600-\u060b\u060d-\u061a\u061c-\u061e\u0620-\u06ff\u08a0-\u08ff"


def encadrer(francais, arabe):
    """Dans une phrase arabe, ce qui vient du livre (un mot, une lettre, un signe) se met entre U+2068 et U+2069 : l'application
    l'ecrit dans la police du livre, et le reste dans celle de ses phrases. Ce sont les mots arabes de la phrase francaise ; un « و » colle devant reste a la phrase."""
    mots = {m.strip() for m in re.findall(f"[{ARABE}][{ARABE} ]*", francais)}
    if not mots:
        return arabe
    un = "|".join(re.escape(m) for m in sorted(mots, key=len, reverse=True))
    return re.sub(f"(?<![{ARABE}])(و?)({un})(?![{ARABE}])", lambda m: f"{m[1]}\u2068{m[2]}\u2069", arabe)


def traduite(langue):
    """La meme feuille dans une autre langue (`a-dire-langues.json`) : les memes endroits, les memes remarques. Il n'en manque aucune."""
    mots = json.loads((ici / "a-dire-langues.json").read_text(encoding="utf-8"))[langue]
    dites = {t.replace("\u00a0", " ") for blocs in feuille.values() for b in blocs for t in [b["titre"], *b["notes"]]}
    if dites != mots.keys():
        sys.exit("\n".join([f"« A dire » n'est plus le meme en « {langue} » (a-dire-langues.json) :", *(f"  a ecrire : {t}" for t in sorted(dites - mots.keys())), *(f"  a enlever : {t}" for t in sorted(mots.keys() - dites))]))
    d = lambda t: encadrer(t, mots[t.replace("\u00a0", " ")]) if langue == "ar" else mots[t.replace("\u00a0", " ")]
    return {p: [{"ou": b["ou"], "titre": d(b["titre"]), "notes": [d(n) for n in b["notes"]]} for b in blocs] for p, blocs in feuille.items()}


textes = {"fr": feuille, "en": traduite("en"), "ar": traduite("ar")}
sortie = application / "web/livres"
# L'application restee ouverte lit encore la feuille d'avant (anciens.json).
anciens = json.loads((ici / "anciens.json").read_text(encoding="utf-8"))["fichiers"]
for vieux in sortie.glob("a-dire-*.json"):
    if vieux.name not in anciens:
        vieux.unlink()


def ressource(langue, marge):
    """Ecrit la feuille d'une langue, et rend sa ligne dans l'application. Le francais garde son nom."""
    suffixe = "" if langue == "fr" else f"-{langue}"
    octets = json.dumps({"format": 1, "parties": textes[langue]}, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    empreinte = hashlib.sha256(octets).hexdigest()
    fichier = f"livres/a-dire{suffixe}-{empreinte[:8]}.json"
    (application / "web" / fichier).write_bytes(octets)
    print(langue, len(octets), "octets")
    lignes = [f"id: 'classe/a-dire{suffixe}',", "nature: NatureRessource.donnees,", f"source: SourceWeb('{fichier}'),", "empreinte:", f"    '{empreinte}',", f"taille: {len(octets)},"]
    return "RessourceLivre(\n" + "".join(f"{marge}  {x}\n" for x in lignes) + f"{marge})"


(application / "lib/core/livres_classe/feuille_enseignant_donnees.g.dart").write_text(
    f"""// Fichier ecrit par outils/supports-classe/a-dire.py (branche
// claude/supports-vivants), depuis
// docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md. Ne pas le
// modifier a la main.

import '../livres/ressource_livre.dart';

/// La feuille « A dire » de l'enseignant, pour tous les livres de classe.
const RessourceLivre feuilleEnseignantClasse = {ressource("fr", "")};

/// La meme feuille, en anglais et en arabe (`a-dire-langues.json`).
const Map<String, RessourceLivre> feuilleEnseignantAutresLangues =
    <String, RessourceLivre>{{
      'en': {ressource("en", "      ")},
      'ar': {ressource("ar", "      ")},
    }};
""",
    encoding="utf-8",
)
for p, blocs in feuille.items():
    print(p, [(b["ou"], b["titre"], len(b["notes"])) for b in blocs])
