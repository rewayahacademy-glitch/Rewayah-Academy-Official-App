#!/usr/bin/env python3
"""H11 (18/12/2026) : inventaire des gestes de lib/features qui attendent le serveur.

Regle 9 de CLAUDE.md et DECISION-FLUIDITE-2026-11-07 : tout bouton qui attend le
serveur montre son attente ; tout geste courant se voit tout de suite.

Lancer depuis la racine du depot :

    python3 tool/inventaire_gestes.py            # tableau Markdown complet
    python3 tool/inventaire_gestes.py --resume   # totaux seulement
    python3 tool/inventaire_gestes.py --classe c # une classe seulement

Ce que l'outil cherche, fichier par fichier (hors *_supabase.dart et code engendre) :
- chaque fonction `async` (nommee, ou fermeture passee a un `onXxx:`) ;
- dans son corps, un `await` vers le serveur : `ref.read(xProvider).methode(`,
  `ref.read(xProvider.notifier).methode(`, `_port.methode(`, `widget.port.methode(`,
  `service.methode(`, `.rpc(`, `functions.invoke(`, `appelerGeste(` ; les lectures
  pures (`lire*`, `charger*`, `lister*`, `chercher*`...) sont ecartees ;
- le declencheur : un toucher (`onPress:`, `onConfirmer:`, `onChanged:`... dans le
  meme fichier), sinon « interne » (ouverture, minuterie, autre fonction).

Classement (heuristique, a relire a la main pour les zones prioritaires) :
- a : attente visible. La fonction pose un etat avant l'appel (`_x = true`, `_x = id`)
  et cet etat est lu par un `enCours:` (ou `actionEnCours:`, `envoiEnCours:`,
  `libelleAttente`, `enabled: !`) du meme fichier ;
- b : affiche tout de suite avec retour arriere : `ActionAnticipee` (`lib/core/fluidite`)
  ou un etat local pose avant l'appel et remis en cas d'echec (marque `anticipe` dans
  le corps) ;
- c : rien de visible (defaut) ;
- ? : l'attente est peut-etre deleguee (la fonction est passee telle quelle a un autre
  widget, ou l'ecran lit un `AsyncValue.isLoading`) : a verifier.

H11-SUITE (18/12/2026), affinages apres relecture a la main :
- les appels a l'appareil seul (choisir un fichier ou une photo, le code de
  l'appareil, une permission) ne sont pas des appels au serveur ;
- `onError`, `onResume` et les relectures (`_charger*`, `_lire*`, `_relire*`,
  qui montrent un squelette) ne sont pas des gestes ;
- une feuille commune qui attend elle-meme la fermeture qu'on lui passe
  (`FeuilleConfirmation`, `FeuilleGesteDirection`, `SectionRevisionEtape`,
  `FeuilleRegleEleve`, `_FeuilleAction`) vaut a ;
- la fermeture `envoi:` d'`ActionAnticipee(` vaut b ;
- `xxxEnCours:` et `enCours: switch (...) { ... }` sont lus comme `enCours:` ;
- les gestes relus a la main que l'heuristique ne sait pas lire sont dans
  `RELUS_A_LA_MAIN`, chacun avec sa raison.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass

RACINE = os.path.join("lib", "features")

APPEL_SERVEUR = re.compile(
    r"ref\s*\.\s*read\(\s*[\w.]+(?:\([^()]*\))?\s*(?:\.\s*notifier\s*)?\)\s*\.\s*(\w+)\s*[<(]"
    r"|\b_?(?:port|service|depot|source|lecture|ecriture|client|api)\w*\s*\.\s*(\w+)\s*[<(]"
    r"|widget\s*\.\s*\w*(?:port|Port|service|Service|depot|Depot|source|Source)\w*\s*\.\s*(\w+)\s*[<(]"
    r"|\.\s*(rpc)\s*\("
    r"|functions\s*\.\s*(invoke)\s*\("
    r"|\b(appelerGeste)\s*\("
    r"|\(\s*_?(?:port|service|source|lecture)\w*\s+as\s+\w+\s*\)\s*\.\s*(\w+)\s*\(",
)

# Methodes de lecture : un chargement, pas un geste.
LECTURE = re.compile(
    r"^(lire|charger|lister|liste|obtenir|get|fetch|chercher|rechercher|compter|"
    r"recuperer|lecture|ecouter|flux|stream|watch|suivre|mesurer|sonder|ping|"
    r"noter|journaliser|tracer|apercu|previsualiser|fils?$|lues$|partages$|disponibilites$|(?:mes|mon|ma)[A-Z])",
)

CLE_ATTENTE = re.compile(
    r"(?:[eE]nCours|libelleAttente|occupe|attente)\s*:\s*(switch\b[^}]*\}|[^,\n)]*)"
    r"|enabled\s*:\s*!\s*(\w+)",
)

# H11-SUITE : ce qui ne parle qu'a l'appareil (fichier, photo, code local,
# permission) n'attend pas le serveur.
APPAREIL_SEUL = re.compile(
    r"^(choisir\w*|empreintePin|enregistrerEmpreintePin|permission|ouvrirSession|libererCache)$"
)

# H11-SUITE : les feuilles communes qui attendent elles-memes la fermeture
# qu'on leur passe (`enCours: _envoi` dans la feuille).
FEUILLES_QUI_ATTENDENT = re.compile(
    r"\b(?:FeuilleConfirmation|FeuilleGesteDirection|SectionRevisionEtape|"
    r"FeuilleRegleEleve|_FeuilleAction)\b"
)

# H11-SUITE : gestes relus a la main, que l'heuristique ne sait pas lire.
# (fichier, fonction) -> (classe, raison). Une ligne s'enleve des que
# l'heuristique la lit seule.
RELUS_A_LA_MAIN: dict[tuple[str, str], tuple[str, str]] = {
    # H11-TER : relus a la main (raison dite a cote de chacun).
    ("lib/features/notifications/reglages_push.dart", "essayer"): (
        "a",
        "l'etat envoiEssai est lu par le bouton de la feuille (H14-A)",
    ),
    ("lib/features/admin_finance/reserve_delegation/finance_delegation_policy_panel.dart", "(fermeture)"): (
        "a",
        "le panneau pose _enCours et enCours: sur son bouton Enregistrer",
    ),
    ("lib/features/admin_finance/reserve_delegation/strategic_reserve_policy_panel.dart", "(fermeture)"): (
        "a",
        "le panneau pose _enCours et enCours: sur son bouton Enregistrer",
    ),
    ("lib/features/candidature/majorite_etape.dart", "_declarer"): (
        "a",
        "l'appelant pose _enCours sur son bouton (anneau, un seul envoi)",
    ),
    ("lib/features/candidature/pays_versement_portail.dart", "enregistrer"): (
        "a",
        "saisie.enCours pose l'anneau et bloque le second envoi",
    ),
    ("lib/features/candidature/ville_etape.dart", "_choisir"): (
        "a",
        "anneau et « Enregistrement de votre ville en cours », un seul envoi (H11-TER)",
    ),
    ("lib/features/admin_guide/commentaires_guide_page.dart", "_repondre"): (
        "a",
        "anneau a la place du verbe pendant l'envoi, un seul envoi (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_entrerUneFois"): (
        "a",
        "entree = presence : « Rejoindre » montre l'anneau (AvantSalle enCours), un seul appui",
    ),
    ("lib/features/salle/salle_page.dart", "_geste"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_faireReciterUneFois"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_terminerRecitation"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut",
    ),
    ("lib/features/salle/salle_page.dart", "_basculerPauseUneFois"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut",
    ),
    ("lib/features/salle/salle_page.dart", "_partagerLue"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_cacherLue"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_fermerDocument"): (
        "b",
        "commande en direct : un envoi a la fois, le document reste si refus (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_partagerSupport"): (
        "b",
        "commande en direct : un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/salle/salle_page.dart", "_tournerPage"): (
        "b",
        "commande en direct : un envoi a la fois, la page revient si refus (H11-TER)",
    ),
    ("lib/features/salle_enseignant/panneau_enseignant.dart", "_presenterPage"): (
        "b",
        "un geste a la fois, commandes grisees, refus dit en haut (LocalFeedback)",
    ),
    ("lib/features/salle_enseignant/panneau_enseignant.dart", "_ouvrirBibliotheque"): (
        "b",
        "un geste a la fois, commandes grisees, refus dit en haut (LocalFeedback)",
    ),
    ("lib/features/salle_seance/ecriture_seance.dart", "annulerSurLaSurface"): (
        "b",
        "un envoi a la fois, refus dit en haut (H11-TER)",
    ),
    ("lib/features/admin_comptes/gestes_compte.dart", "supprimerComptes"): (
        "a",
        "onDebut rappele avant l'envoi : chaque page appelante pose son attente",
    ),
    ("lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart", "_prendre"): (
        "a",
        "ligne en attente (anneau et phrase dans la colonne Prise en charge)",
    ),
    ("lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart", "_geste"): (
        "a",
        "placer : ligne en attente (anneau et phrase dans la colonne Prise en charge)",
    ),
    ("lib/features/admin_acces_agents/questions_praxis.dart", "_repondre"): (
        "a",
        "ligne en attente (anneau et phrase dans la colonne d'etat)",
    ),
    ("lib/features/cahier/cahier_page.dart", "_publierTransmission"): (
        "a",
        "suite interne de l'envoi du cahier, deja en attente sur son bouton",
    ),
    ("lib/features/cahier/cahier_page.dart", "_ajuster"): (
        "a",
        "la feuille du retrait d'une sourate porte l'attente (retrait_sourate.dart)",
    ),
    ("lib/features/fiche_groupe/sourates_retirables_classe.dart", "_retirer"): (
        "a",
        "la feuille du retrait d'une sourate porte l'attente (retrait_sourate.dart)",
    ),
    ("lib/features/appareils/appareils_eleve_page.dart", "_retirer"): (
        "a",
        "retraitEnCours lu par la liste des appareils (liste_appareils_eleve.dart)",
    ),
    ("lib/features/appareils/appairage_page.dart", "_demarrer"): (
        "a",
        "la page passe a sa vue de preparation pendant la demande du code",
    ),
    ("lib/features/admin_pedagogie_bibliotheque/publication/publication_page.dart", "_publier"): (
        "a",
        "publier attend sur son bouton (envoi) ; la relecture du controle garde la phrase du blocage",
    ),
    ("lib/features/tc_flux_academique/carte_feedback_seance.dart", "_repondre"): (
        "b",
        "le merci s'affiche tout de suite, l'etat revient si l'ecriture echoue",
    ),
    ("lib/features/admin_pedagogie_bibliotheque/import/import_page.dart", "_annuler"): (
        "a",
        "depot.annulation lu par enCours: du bouton « Annuler le depot »",
    ),
    ("lib/features/controleur/echanges_controleur_page.dart", "_ouvrir"): (
        "a",
        "le fil passe a AsyncValue.loading, montre en squelette",
    ),
    ("lib/features/priere_serveur/regles_priere.dart", "_choisir"): (
        "a",
        "la feuille montre l'anneau et « Enregistrement du choix en cours »",
    ),
    ("lib/features/com_communaute/publication_detail.dart", "_envoyer"): (
        "b",
        "la reponse est posee tout de suite dans la file des envois, « Reessayer » si echec",
    ),
    ("lib/features/com_annonces/annonces_de_classe.dart", "(fermeture)"): (
        "b",
        "fermeture envoi d'ActionAnticipee",
    ),
}

ASSIGN_AVANT = re.compile(r"\b(_\w+)\s*=\s*(?!null\b|false\b|=)([^;]+);")
SET_ADD_AVANT = re.compile(r"\b(_\w+)\s*\.\s*(?:add|addAll)\(")


@dataclass
class Geste:
    fichier: str
    ligne: int
    nom: str
    declencheur: str
    appel: str
    classe: str


def sans_commentaires(texte: str) -> str:
    """Retire les commentaires `//` (en gardant les lignes, pour les numeros)."""
    sortie = []
    for ligne in texte.split("\n"):
        brut = ligne.lstrip()
        if brut.startswith("//"):
            sortie.append("")
            continue
        # Commentaire de fin de ligne, hors chaines simples.
        m = re.search(r"\s//\s", ligne)
        if m and ligne[: m.start()].count("'") % 2 == 0:
            ligne = ligne[: m.start()]
        sortie.append(ligne)
    return "\n".join(sortie)


def accolade_fermante(texte: str, debut: int) -> int:
    """Indice de l'accolade qui ferme celle de [debut] (approximation sans chaines)."""
    profondeur = 0
    i = debut
    n = len(texte)
    chaine = None
    while i < n:
        c = texte[i]
        if chaine:
            if c == "\\":
                i += 2
                continue
            if texte.startswith(chaine, i):
                i += len(chaine)
                chaine = None
                continue
        else:
            if texte.startswith("'''", i) or texte.startswith('"""', i):
                chaine = texte[i : i + 3]
                i += 3
                continue
            if c in "'\"":
                chaine = c
            elif c == "{":
                profondeur += 1
            elif c == "}":
                profondeur -= 1
                if profondeur == 0:
                    return i
        i += 1
    return n - 1


def parenthese_ouvrante(texte: str, fin: int) -> int:
    """Indice de la parenthese qui ouvre celle qui se ferme en [fin]."""
    profondeur = 0
    i = fin
    while i >= 0:
        c = texte[i]
        if c == ")":
            profondeur += 1
        elif c == "(":
            profondeur -= 1
            if profondeur == 0:
                return i
        i -= 1
    return 0


def numero_ligne(texte: str, indice: int) -> int:
    return texte.count("\n", 0, indice) + 1


def fonctions_async(texte: str):
    """(nom, debut du corps, fin du corps, argument nomme qui la recoit)."""
    for m in re.finditer(r"\)\s*async\s*\{", texte):
        fin_param = m.start()
        ouvre = parenthese_ouvrante(texte, fin_param)
        avant = texte[:ouvre].rstrip()
        corps_debut = m.end() - 1
        corps_fin = accolade_fermante(texte, corps_debut)
        nom_m = re.search(r"(\w+)\s*(?:<[^<>]*>)?$", avant)
        nom = nom_m.group(1) if nom_m else ""
        argument = None
        if not nom or nom in {"async", "return", "await"} or avant.endswith(("=>", ":", "(", ",")):
            nom = "(fermeture)"
            arg_m = re.search(r"(\w+)\s*:\s*$", avant)
            argument = arg_m.group(1) if arg_m else None
        yield nom, corps_debut, corps_fin, argument


def appels_serveur(corps: str):
    for m in re.finditer(r"\bawait\b", corps):
        expression = corps[m.end() : m.end() + 400]
        coupe = expression.find(";")
        if coupe >= 0:
            expression = expression[:coupe]
        a = APPEL_SERVEUR.search(expression)
        if not a:
            continue
        methode = next(g for g in a.groups() if g)
        if LECTURE.match(methode) or APPAREIL_SEUL.match(methode):
            continue
        if re.search(r"\.\s*future\s*\)", expression[: a.end()]):
            continue
        yield m.start(), methode, " ".join(expression.split())[:90]


# Recharger une liste ou une page n'est pas un geste : l'ecran montre deja son
# squelette (BlocAsynchrone) ; ces declencheurs sont ecartes.
RELECTURE = re.compile(
    r"^on(Reessayer|Rafraichir|Actualiser|Suivant|Precedent|VoirPlus|Plus|Charger\w*|Error|Resume)$"
)

# H11-SUITE : une relecture (squelette ou etat de chargement de l'ecran) n'est
# pas un geste, quel que soit son declencheur (« Reessayer », « Afficher la
# suite »).
NOM_RELECTURE = re.compile(r"^_?(?:charger|lire|relire)\w*$")


def declencheur(texte: str, nom: str, argument: str | None) -> str:
    if nom == "(fermeture)":
        return argument or "interne"
    for m in re.finditer(r"\b(on[A-Z]\w*)\s*:", texte):
        fenetre = texte[m.end() : m.end() + 400]
        coupe = re.search(r"\bon[A-Z]\w*\s*:|\n\s*\w+\s*:\s", fenetre)
        if coupe:
            fenetre = fenetre[: coupe.start()]
        if re.search(r"\b%s\b" % re.escape(nom), fenetre):
            return m.group(1)
    return "interne"


def classer(
    texte_brut: str, texte: str, corps: str, premier_appel: int, nom: str, argument: str | None = None
) -> str:
    if re.search(r"ActionAnticipee\s*\(|\.\s*tenter\s*\(", corps):
        return "b"
    if argument == "envoi" and re.search(r"ActionAnticipee\s*\(", texte):
        return "b"
    # Une feuille commune qui attend elle-meme : la fermeture qu'on lui passe
    # (`onConfirmer:`, `onEnvoyer:`, `onValider:`, `onRegler:`), ou la
    # fonction qui l'ouvre.
    if FEUILLES_QUI_ATTENDENT.search(texte) and (
        argument in {"onConfirmer", "onEnvoyer", "onValider", "onRegler"}
        or FEUILLES_QUI_ATTENDENT.search(corps)
        or re.search(r"\bon(?:Confirmer|Envoyer|Valider|Regler)\s*:\s*[^;]{0,120}\b%s\b" % re.escape(nom), texte)
    ):
        return "a"
    avant = corps[:premier_appel]
    # Une lecture anticipee posee avant l'appel et retiree en cas d'echec
    # (`lecturesAnticipeesProvider.notifier..poser(...)`, H11).
    # Ou un etat montre d'avance par un notifier (`fermetures.poser(...)`,
    # `.notifier).vue(...)`) ou une file d'envois (`_enAttente.add(...)`).
    if re.search(
        r"Anticip\w*Provider|\.\s*poser\s*\(|\.notifier\s*\)\s*\.\s*vue\s*\(|_enAttente\s*\.\s*add\s*\(",
        avant,
    ):
        return "b"
    etats = {m.group(1) for m in ASSIGN_AVANT.finditer(avant)}
    etats |= {m.group(1) for m in SET_ADD_AVANT.finditer(avant)}
    cles = " ".join((m.group(1) or m.group(2) or "") for m in CLE_ATTENTE.finditer(texte))
    # Un etat passe a un widget du meme fichier (`envoi: _envoi`) puis lu
    # par son `enCours: envoi`.
    relais = set(etats)
    for e in etats:
        relais |= {m.group(1) for m in re.finditer(r"\b(\w+)\s*:\s*%s\b" % re.escape(e), texte)}
        # Ou par une variable locale (`final bool enOuverture = _ouverture ==
        # c.cle;` puis `enCours: enOuverture`).
        relais |= {
            m.group(1)
            for m in re.finditer(r"\bfinal\s+bool\s+(\w+)\s*=[^;]*\b%s\b" % re.escape(e), texte)
        }
    if any(re.search(r"\b%s\b" % re.escape(e), cles) for e in relais):
        return "a"
    # L'appel passe par une aide commune de l'ecran (`await envoyer((port, cle)
    # async { ... })`) qui pose elle-meme l'etat lu par `enCours:`.
    if re.search(
        r"\b(?:await|=>)\s+_?(?:envoyer|executer|soumettre|agir|lancer|geste|appliquer|faire|ecrire)\w*\s*\(",
        corps[: premier_appel + 80],
    ) and re.search(r"\benCours\s*:\s*(?:widget\s*\.\s*)?_?(?:enCours|envoi\w*|occupe|geste)\b", texte):
        return "a"
    # Delegue a la messagerie partagee (FilDiscussion) : le message s'affiche
    # tout de suite, « Envoi… », « Envoye », « Non confirme · Reessayer ».
    if re.search(r"\bFil(?:Discussion|EnPlace|Contextuel|Libre)\b|\bCanalStudio\b", texte) and re.search(
        r"onEnvoyer\w*\s*:[^;]{0,200}\b%s\b" % re.escape(nom), texte
    ):
        return "b"
    if etats and re.search(r"anticip|tout de suite|d'avance", texte_brut, re.I):
        return "b"
    # L'attente est peut-etre deleguee : la fonction passee telle quelle a un
    # widget, ou un AsyncValue lu par l'ecran.
    if nom != "(fermeture)" and re.search(r":\s*%s\s*[,)]" % re.escape(nom), texte):
        return "?"
    if re.search(r"isLoading", cles):
        return "?"
    # L'etat pose avant l'appel est lu ailleurs dans l'ecran (une legende
    # « Ouverture… », un IgnorePointer) : une attente sans le composant
    # partage, a verifier.
    for e in etats:
        lectures = [
            m for m in re.finditer(r"\b%s\b(?!\s*=[^=])" % re.escape(e), texte)
            if not re.match(r"\s*\.\s*(?:add|remove|clear)", texte[m.end():])
        ]
        if len(lectures) > 1:
            return "?"
    return "c"


MOTS_CLES = {"if", "for", "while", "switch", "catch", "return", "setState", "unawaited", "super"}


def appelants(texte: str, nom: str) -> list[tuple[str, int, int]]:
    """Les fonctions membres (indentees de deux espaces) qui appellent [nom] :
    (nom, debut de l'entete, position de l'appel)."""
    entetes = [
        (m.start(), m.group(1))
        for m in re.finditer(r"\n  (?=[A-Za-z_])(?:[\w<>?,\[\] ]+\s+)?(\w+)\s*\([^;{]*?\)\s*(?:async\s*)?(?:\{|=>)", texte)
    ]
    resultat = []
    for m in re.finditer(r"\b%s\s*\(" % re.escape(nom), texte):
        avant = [(i, n) for (i, n) in entetes if i < m.start()]
        if avant and avant[-1][1] != nom and avant[-1][1] not in MOTS_CLES:
            resultat.append((avant[-1][1], avant[-1][0], m.start()))
    return resultat


def inventaire(racine: str):
    gestes: list[Geste] = []
    for dossier, _, fichiers in os.walk(racine):
        for f in sorted(fichiers):
            if not f.endswith(".dart") or f.endswith(("_supabase.dart", ".g.dart", ".freezed.dart")):
                continue
            chemin = os.path.join(dossier, f)
            with open(chemin, encoding="utf-8") as fh:
                brut = fh.read()
            texte = sans_commentaires(brut)
            for nom, debut, fin, argument in fonctions_async(texte):
                corps = texte[debut : fin + 1]
                appels = list(appels_serveur(corps))
                if not appels:
                    continue
                qui = declencheur(texte, nom, argument)
                parent_classe = None
                if qui == "interne" and nom != "(fermeture)":
                    # Un niveau d'indirection : `onSoumettre: _soumettre`, qui
                    # appelle `_envoyerLien`. L'attente posee par le parent
                    # avant l'appel compte pour l'enfant.
                    for parent, entete, appel in appelants(texte, nom):
                        via = declencheur(texte, parent, None)
                        if via != "interne":
                            qui = f"{via} (via {parent})"
                            ouvre = texte.find("{", entete)
                            if 0 <= ouvre < appel:
                                corps_parent = texte[ouvre : accolade_fermante(texte, ouvre) + 1]
                                parent_classe = classer(
                                    brut[ouvre : ouvre + len(corps_parent)], texte, corps_parent, appel - ouvre, parent
                                )
                            break
                if qui == "interne" or RELECTURE.match(qui.split(" ")[0]):
                    continue
                if NOM_RELECTURE.match(nom):
                    continue
                position, methode, extrait = appels[0]
                fichier = chemin.replace(os.sep, "/")
                relu = RELUS_A_LA_MAIN.get((fichier, nom))
                gestes.append(
                    Geste(
                        fichier=chemin.replace(os.sep, "/"),
                        ligne=numero_ligne(texte, debut),
                        nom=nom,
                        declencheur=qui,
                        appel=methode,
                        classe=(
                            relu[0]
                            if relu
                            else parent_classe
                            if parent_classe in ("a", "b")
                            else classer(brut[debut : fin + 1], texte, corps, position, nom, argument)
                        ),
                    )
                )
    return gestes


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--resume", action="store_true")
    p.add_argument("--classe", choices=["a", "b", "c", "?"])
    p.add_argument("--zone", help="prefixe de chemin sous lib/features (ex. connexion)")
    args = p.parse_args()
    gestes = inventaire(RACINE)
    if args.zone:
        gestes = [g for g in gestes if g.fichier.startswith(f"{RACINE}/{args.zone}".replace(os.sep, "/"))]
    if args.classe:
        gestes = [g for g in gestes if g.classe == args.classe]
    totaux = {c: sum(1 for g in gestes if g.classe == c) for c in ("a", "b", "c", "?")}
    if args.resume:
        print(f"gestes : {len(gestes)} ; a : {totaux['a']} ; b : {totaux['b']} ; c : {totaux['c']} ; ? : {totaux['?']}")
        return 0
    print("| Fichier:ligne | Fonction | Declencheur | Appel | Classe |")
    print("| :- | :- | :- | :- | :- |")
    for g in sorted(gestes, key=lambda g: (g.fichier, g.ligne)):
        print(f"| `{g.fichier}:{g.ligne}` | `{g.nom}` | `{g.declencheur}` | `{g.appel}` | {g.classe} |")
    print()
    print(f"gestes : {len(gestes)} ; a : {totaux['a']} ; b : {totaux['b']} ; c : {totaux['c']} ; ? : {totaux['?']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
