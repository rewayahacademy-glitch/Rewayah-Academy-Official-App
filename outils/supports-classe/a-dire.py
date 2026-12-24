"""La feuille « A dire » de l'enseignant, pour l'application.

La source est `docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md` : un titre `##` par partie d'un livre, un
titre en gras par endroit (« Lecon 3 », « Lecon 1 et revision 1 », « Regle 9 », « Sourate 109 », « Dans tout le livre »),
puis les remarques. Une partie pas encore ouverte n'est pas ecrite dans l'application.

    python3 -I a-dire.py <document> <copie de l'application> [--fermees voyelles]
"""
import hashlib
import json
import pathlib
import re
import sys

PARTIES = {
    "Les lettres": "lettres",
    "Les voyelles": "voyelles",
    "Lire dans le Coran": "lecture",
    "Deux règles, à la fin de « Lire dans le Coran »": "lecture",
    "Juz 'Amma en grands mots": "coran",
}
# Pas encore dans l'application : l'adhan attend la relecture du directeur, les lignes bord a bord la nouvelle mise en page.
IGNOREES = {"L'adhân, l'iqâma, la prosternation de récitation"}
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

for p in fermees:
    feuille.pop(p, None)
for blocs in feuille.values():
    assert all(b["notes"] for b in blocs), [b["titre"] for b in blocs if not b["notes"]]

octets = json.dumps({"format": 1, "parties": feuille}, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
empreinte = hashlib.sha256(octets).hexdigest()
sortie = application / "web/livres"
for vieux in sortie.glob("a-dire-*.json"):
    vieux.unlink()
fichier = f"livres/a-dire-{empreinte[:8]}.json"
(application / "web" / fichier).write_bytes(octets)
(application / "lib/core/livres_classe/feuille_enseignant_donnees.g.dart").write_text(
    f"""// Fichier ecrit par outils/supports-classe/a-dire.py (branche
// claude/supports-vivants), depuis
// docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md. Ne pas le
// modifier a la main.

import '../livres/ressource_livre.dart';

/// La feuille « A dire » de l'enseignant, pour tous les livres de classe.
const RessourceLivre feuilleEnseignantClasse = RessourceLivre(
  id: 'classe/a-dire',
  nature: NatureRessource.donnees,
  source: SourceWeb('{fichier}'),
  empreinte:
      '{empreinte}',
  taille: {len(octets)},
);
""",
    encoding="utf-8",
)
for p, blocs in feuille.items():
    print(p, [(b["ou"], b["titre"], len(b["notes"])) for b in blocs])
print(len(octets), "octets")
