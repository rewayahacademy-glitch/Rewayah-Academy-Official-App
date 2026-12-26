"""Nomme les fonctions que le defaut dart-lang/sdk 64706 touche, d'apres le travail interne de dart2js (`--dump-ssa`).

    python3 lire.py <fichier .cfg ou tube> [dossier lib]

Le signe est exact, il ne se devine pas : apres la phase « codegen », une valeur constante partagee (`LateValue`) est posee dans le bloc qui finit par
un `Try`. L'outil n'ecrit jamais ce bloc. Au succes, la variable n'est donc pas declaree (la page plante), n'est jamais posee (`undefined`), ou garde
un ancien objet. Pour chaque fonction touchee : son endroit dans `lib/`, et le code que l'outil a ecrit pour elle, a lire.

Lancer plutot `chercher.sh`. Rien n'est garde sur le disque : l'application entiere fait plus de vingt gigaoctets de travail interne.
"""

import re
import sys
from pathlib import Path

FIN = "FIN_LECTURE_SSA"
# Une instruction s'ecrit « 0 2 u175 LateValue: ... » ; le mot « Try » d'un message d'erreur ne compte pas.
VALEUR = re.compile(r"\d+ \d+ \S+ LateValue: ")
ESSAI = re.compile(r"\d+ \d+ \S+ Try: ")
NOM_INTERNE = re.compile(r'(?:ModularName|Holder|TypeReference|ModularExpression|DeferredHolderExpression)"(?:\w+:)?([^"]*)"')


def lire(lignes):
    """Rend (fonctions lues, blocs `try` lus, [(fonction touchee, code construit)])."""
    fonctions, essais, touchees = 0, 0, []
    nom = phase = attend = bloc = code = None
    touchee = False
    for ligne in lignes:
        x = ligne.strip()
        if x == FIN:
            break
        if x == "begin_compilation":
            attend, touchee = "fonction", False
        elif x == "begin_cfg":
            attend, code = "phase", None
        elif attend and x.startswith('name "'):
            if attend == "fonction":
                nom, fonctions = x[6:-1], fonctions + 1
            else:
                phase = x[6:-1]
                if phase == "JavaScript" and touchee:
                    code = touchees[-1][1]
            attend = None
        elif x == "begin_block":
            bloc = [] if phase == "codegen" else None
        elif x == "end_block":
            if bloc and any(ESSAI.match(b) for b in bloc):
                essais += 1
                if any(VALEUR.match(b) for b in bloc) and not touchee:
                    touchee = True
                    touchees.append((nom, []))
            bloc = None
        elif bloc is not None:
            bloc.append(x)
        elif code is not None and " js | " in ligne:
            code.append(NOM_INTERNE.sub(r"\1", ligne.rstrip().split(" js | ", 1)[1].removesuffix("<|@")))
    return fonctions, essais, touchees


def situer(nom, lib):
    """Les endroits de `lib/` ou cette fonction peut etre : `Classe.methode`, ou la fermeture `Classe_methode_closure.call`."""
    tete = nom.split(".call")[0]
    tete = re.sub(r"(?:_closure\d*)+$", "", tete)
    if tete == nom and "." in nom:
        couples = [tuple(nom.split(".", 1))]
    else:
        couples = [(tete[:i], tete[i + 1 :]) for i, c in enumerate(tete) if c == "_" and 0 < i < len(tete) - 1] + [("", tete)]
    trouves = []
    for fichier, texte in lib.items():
        for classe, methode in couples:
            # Le code est mis en forme : un membre est a deux espaces, une fonction sans classe au bord ; un appel est toujours plus loin.
            debut, bord = 0, "" if classe == "" else "  "
            if classe:
                m = re.search(r"\b(?:class|mixin|enum|extension)\s+" + re.escape(classe) + r"\b", texte)
                if not m:
                    continue
                debut = m.start()
            m = re.search("^" + bord + r"(?=\S)[^=;\n]*\b" + re.escape(methode) + r"\s*(?:<[^(]*>)?\(", texte[debut:], re.M)
            if m:
                trouves.append(f"{fichier}:{texte.count(chr(10), 0, debut + m.start()) + 1}")
    return sorted(set(trouves))


def main():
    source = sys.stdin if sys.argv[1] == "-" else open(sys.argv[1], encoding="utf8", errors="replace")
    racine = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    lib = {str(f): f.read_text(encoding="utf8") for f in sorted(racine.rglob("*.dart"))} if racine else {}
    fonctions, essais, touchees = lire(source)
    print(f"{fonctions} fonctions lues, {essais} avec un try, {len(touchees)} touchees")
    for nom, code in sorted(touchees, key=lambda t: t[0]):
        print(f"\nTOUCHEE {nom}  {' ou '.join(situer(nom, lib)) or '(hors de lib)' if racine else ''}")
        for ligne in code:
            print("   |", ligne)


if __name__ == "__main__":
    main()
