"""Tarifs publics du site : lecture dans la base au build, validation, mise en forme.

Module charge par build_site.py. Aucune dependance hors bibliotheque standard.
"""

from __future__ import annotations

import html
import json
import os
import re
import urllib.error
import urllib.request
from datetime import date
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent


def esc(value: object) -> str:
    return html.escape(str(value), quote=True)


def _unique_object(pairs: list[tuple[str, object]]) -> dict[str, object]:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON key: {key}")
        result[key] = value
    return result


# ---------------------------------------------------------------------------
# Tarifs publics
#
# Les prix viennent de la base, lus AU MOMENT DU BUILD par la seule fonction
# publique `public.tarifs_publics()` (appel POST de PostgREST, clé publiable).
# Le navigateur ne parle jamais à la base : ni URL ni clé dans le HTML produit.
# Sans variables d'environnement, ou sur toute erreur, repli sur le fichier de
# la décision `docs/current/tarifs-2026-10-18.json`, avec un message clair.
# ---------------------------------------------------------------------------

TARIFS_DECISION = ROOT.parent / "docs" / "current" / "tarifs-2026-10-18.json"
TARIFS_COPIE = ROOT / "content" / "tarifs.json"  # copie de la decision, pour un build hors du depot complet
TARIFS_FALLBACK = TARIFS_DECISION if TARIFS_DECISION.exists() else TARIFS_COPIE
TARIFS_DELAI_SECONDES = 8
TARIFS_TAILLE_MAX = 64 * 1024
NBSP = " "
NNBSP = " "

_POLITIQUE_CLES = {
    "version", "dateEffet", "devise", "horsTaxes", "ageAdulte", "tarifEnfantMineur",
    "tarifAdulteMineur", "essaiActif", "essaisMax", "remisesFoyer", "prepaiement",
    "parrainageCreditMineur", "bourse", "cumulMaxPourMille", "classes",
}
# Servie depuis le 18/12/2026, sans usage ici : la refuser faisait garder au site le fichier de la decision, et un prix
# change dans l'application n'y serait jamais arrive.
_POLITIQUE_FACULTATIVES = {"remboursementDelaiJours"}


class TarifsInvalides(ValueError):
    """La réponse reçue n'a pas la forme attendue."""


def _cles_exactes(valeur: object, attendues: set[str], chemin: str, facultatives: set[str] = frozenset()) -> dict:
    if not isinstance(valeur, dict):
        raise TarifsInvalides(f"{chemin} doit être un objet")
    inconnues = set(valeur) - attendues
    if inconnues:
        raise TarifsInvalides(f"{chemin} : clés inconnues {sorted(inconnues)}")
    manquantes = attendues - set(valeur) - facultatives
    if manquantes:
        raise TarifsInvalides(f"{chemin} : clés manquantes {sorted(manquantes)}")
    return valeur


def _entier(valeur: object, chemin: str, bas: int, haut: int, nul_ok: bool = False) -> int | None:
    if valeur is None and nul_ok:
        return None
    if isinstance(valeur, bool) or not isinstance(valeur, int) or not bas <= valeur <= haut:
        raise TarifsInvalides(f"{chemin} : entier attendu entre {bas} et {haut}")
    return valeur


def _booleen(valeur: object, chemin: str) -> bool:
    if not isinstance(valeur, bool):
        raise TarifsInvalides(f"{chemin} : booléen attendu")
    return valeur


def _politique_valide(brute: object, chemin: str) -> dict:
    p = _cles_exactes(brute, _POLITIQUE_CLES | _POLITIQUE_FACULTATIVES, chemin, _POLITIQUE_FACULTATIVES)
    if not isinstance(p["version"], str) or not re.fullmatch(r"[A-Za-z0-9._-]{1,32}", p["version"]):
        raise TarifsInvalides(f"{chemin}.version invalide")
    if not isinstance(p["dateEffet"], str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", p["dateEffet"]):
        raise TarifsInvalides(f"{chemin}.dateEffet invalide")
    try:
        date.fromisoformat(p["dateEffet"])
    except ValueError as erreur:
        raise TarifsInvalides(f"{chemin}.dateEffet invalide") from erreur
    if not isinstance(p["devise"], str) or not re.fullmatch(r"[A-Z]{3}", p["devise"]):
        raise TarifsInvalides(f"{chemin}.devise invalide")
    _booleen(p["horsTaxes"], f"{chemin}.horsTaxes")
    _entier(p["ageAdulte"], f"{chemin}.ageAdulte", 10, 30)
    _entier(p["tarifEnfantMineur"], f"{chemin}.tarifEnfantMineur", 1, 10_000_000)
    _entier(p["tarifAdulteMineur"], f"{chemin}.tarifAdulteMineur", 1, 10_000_000)
    _booleen(p["essaiActif"], f"{chemin}.essaiActif")
    _entier(p["essaisMax"], f"{chemin}.essaisMax", 0, 10)
    remises = p["remisesFoyer"]
    if not isinstance(remises, list) or len(remises) > 10:
        raise TarifsInvalides(f"{chemin}.remisesFoyer : liste de 10 éléments au plus")
    rangs = []
    for i, r in enumerate(remises):
        nom = f"{chemin}.remisesFoyer[{i}]"
        if not isinstance(r, dict) or "aPartirDuRang" not in r:
            raise TarifsInvalides(f"{nom} invalide")
        if set(r) == {"aPartirDuRang", "pourMille"}:
            _entier(r["pourMille"], f"{nom}.pourMille", 0, 1000)
        elif set(r) == {"aPartirDuRang", "montantMineur"}:
            _entier(r["montantMineur"], f"{nom}.montantMineur", -10_000_000, 0)
        else:
            raise TarifsInvalides(f"{nom} : clés inattendues {sorted(r)}")
        rangs.append(_entier(r["aPartirDuRang"], f"{nom}.aPartirDuRang", 2, 20))
    if rangs != sorted(set(rangs)):
        raise TarifsInvalides(f"{chemin}.remisesFoyer : rangs à ranger du plus petit au plus grand, sans doublon")
    if p["prepaiement"] is not None:
        pre = _cles_exactes(p["prepaiement"], {"trimestrielPourMille", "annuelPourMille"}, f"{chemin}.prepaiement")
        for cle in pre:
            _entier(pre[cle], f"{chemin}.prepaiement.{cle}", 0, 1000, nul_ok=True)
    _entier(p["parrainageCreditMineur"], f"{chemin}.parrainageCreditMineur", 0, 10_000_000, nul_ok=True)
    if p["bourse"] is not None:
        b = _cles_exactes(p["bourse"], {"pourMille", "dureeMois"}, f"{chemin}.bourse")
        _entier(b["pourMille"], f"{chemin}.bourse.pourMille", 0, 1000)
        _entier(b["dureeMois"], f"{chemin}.bourse.dureeMois", 1, 24, nul_ok=True)
    _entier(p["cumulMaxPourMille"], f"{chemin}.cumulMaxPourMille", 0, 1000, nul_ok=True)
    c = _cles_exactes(p["classes"], {"tailleEnfant", "tailleAdulte", "ouvertureMinimum"}, f"{chemin}.classes")
    for cle in c:
        _entier(c[cle], f"{chemin}.classes.{cle}", 1, 50)
    return p


def _individuel_valide(brut: object) -> dict | None:
    """L'offre du cours individuel telle que la base la donne (centimes, hors taxes), ou rien."""
    bornes = {"prixEnfantMineur": (100, 10_000_000), "prixAdulteMineur": (100, 10_000_000),
              "dureeMinutes": (10, 180), "seancesParSemaine": (1, 7)}
    try:
        offre = _cles_exactes(brut, set(bornes), "individuel")
        return {cle: _entier(offre[cle], f"individuel.{cle}", *bornes[cle]) for cle in bornes}
    except TarifsInvalides:
        return None


def offre_individuelle(tarifs: dict) -> dict | None:
    """L'offre du cours individuel, si la base la donne. Le dépôt n'en porte aucune : jamais un prix écrit à la main."""
    return tarifs.get("individuel")


# Les visites d'un parent pendant une séance, quand la base n'en donne pas la règle : décision du directeur (31/10/2026). Le
# seul endroit du site où ces nombres sont écrits ; les phrases viennent de bloc_visites.clause.
VISITES_DECISION = {"visitesParSeance": 2, "secondesParVisite": 120, "secondesParSeance": 240}


def _observation_valide(racine: dict) -> dict | None:
    """La règle des visites (réglages observation.* de l'application) : celle de la base, celle de la décision si la base ne
    la donne pas, ou rien. Rien, quand l'observation est fermée ou la réponse illisible : le site ne dit alors aucun nombre."""
    if "observation" not in racine:
        return VISITES_DECISION
    bornes = {"visitesParSeance": (1, 50), "secondesParVisite": (10, 7200), "secondesParSeance": (10, 7200)}
    try:
        regle = _cles_exactes(racine["observation"], set(bornes), "observation")
        return {cle: _entier(regle[cle], f"observation.{cle}", *bornes[cle], nul_ok=cle == "secondesParVisite") for cle in bornes}
    except TarifsInvalides:
        return None


def regle_visites(tarifs: dict) -> dict | None:
    """Combien de visites d'un parent par séance, et de combien de temps ; rien si le site ne doit donner aucun nombre."""
    return tarifs.get("observation", VISITES_DECISION)


def valider_tarifs(brut: object) -> dict:
    """Vérifie la réponse de `tarifs_publics()` : types, bornes, clés exactes.
    L'offre du cours individuel et la règle des visites sont facultatives : absentes ou illisibles, elles ne font jamais
    refuser le reste (le site ne suivrait plus aucun réglage de la direction)."""
    racine = _cles_exactes(brut, {"courante", "suivante", "individuel", "observation"}, "réponse", {"individuel", "observation"})
    if racine["courante"] is None:
        raise TarifsInvalides("aucune politique en vigueur")
    resultat = {"courante": _politique_valide(racine["courante"], "courante"), "suivante": None}
    if racine["suivante"] is not None:
        resultat["suivante"] = _politique_valide(racine["suivante"], "suivante")
        if resultat["suivante"]["dateEffet"] <= resultat["courante"]["dateEffet"]:
            raise TarifsInvalides("la politique suivante doit prendre effet après la courante")
    resultat["individuel"] = _individuel_valide(racine.get("individuel"))
    resultat["observation"] = _observation_valide(racine)
    return resultat


def _ouvrir_sans_redirection() -> "urllib.request.OpenerDirector":
    class SansRedirection(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args, **kwargs):  # noqa: D401
            return None
    return urllib.request.build_opener(SansRedirection)


def tarifs_depuis_base(env: dict[str, str] | None = None, ouvrir=None) -> dict:
    """Appelle `public.tarifs_publics()` avec la clé publiable. Lève en cas d'échec."""
    env = os.environ if env is None else env
    url = (env.get("SUPABASE_URL") or "").strip().rstrip("/")
    cle = (env.get("SUPABASE_PUBLISHABLE_KEY") or env.get("SUPABASE_ANON_KEY") or "").strip()
    if not url or not cle:
        raise LookupError("variables SUPABASE_URL et SUPABASE_PUBLISHABLE_KEY (ou SUPABASE_ANON_KEY) absentes")
    analyse = urlparse(url)
    local = analyse.hostname in ("localhost", "127.0.0.1")
    if not analyse.netloc or analyse.scheme not in ("https", "http") or (analyse.scheme == "http" and not local):
        raise ValueError("SUPABASE_URL doit être une adresse https")
    demande = urllib.request.Request(
        f"{url}/rest/v1/rpc/tarifs_publics", data=b"{}", method="POST",
        headers={"apikey": cle, "Content-Type": "application/json", "Accept": "application/json"})
    ouvrir = ouvrir or _ouvrir_sans_redirection().open
    try:
        with ouvrir(demande, timeout=TARIFS_DELAI_SECONDES) as reponse:
            if getattr(reponse, "status", 200) != 200:
                raise ValueError(f"réponse HTTP {reponse.status}")
            corps = reponse.read(TARIFS_TAILLE_MAX + 1)
    except urllib.error.HTTPError as erreur:
        raise ValueError(f"réponse HTTP {erreur.code}") from None
    except urllib.error.URLError as erreur:
        raise ValueError(f"base injoignable ({type(erreur.reason).__name__})") from None
    if len(corps) > TARIFS_TAILLE_MAX:
        raise TarifsInvalides("réponse trop volumineuse")
    try:
        brut = json.loads(corps.decode("utf-8"), object_pairs_hook=_unique_object)
    except (UnicodeDecodeError, ValueError) as erreur:
        raise TarifsInvalides("réponse qui n'est pas du JSON valide") from erreur
    return valider_tarifs(brut)


def prepaiement_permis(prepaiement: dict, mois_max: int) -> dict | None:
    """H22 (directeur, 18/12/2026 : « par défaut, il ne peut payer qu'un seul mois ») : la remise du trimestre n'est
    dite que si 3 mois peuvent se payer en une fois, celle de l'année que si 12 le peuvent ; la même règle que la base
    (`private.pub_tarifs_politique`, réglage `paiement.mois_max`). Le fichier de la décision porte ce nombre
    (`regles_publiques.mois_payables_en_une_fois`, 1) : la direction ouvre plusieurs mois, le pilote change ce nombre."""
    if type(mois_max) is not int or not 1 <= mois_max <= 12:
        raise TarifsInvalides("regles_publiques.mois_payables_en_une_fois : un entier de 1 à 12")
    trimestre = prepaiement["trimestriel_pour_mille"] if mois_max >= 3 else None
    annee = prepaiement["annuel_pour_mille"] if mois_max >= 12 else None
    if trimestre is None and annee is None:
        return None
    return {"trimestrielPourMille": trimestre, "annuelPourMille": annee}


def tarifs_depuis_fichier(chemin: Path = TARIFS_FALLBACK) -> dict:
    """Le fichier de la décision, mis dans la même forme que la réponse de la base."""
    f = json.loads(chemin.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
    remises = f["remises"]
    politique = {
        "version": f["version"],
        "dateEffet": f.get("date_effet", f["version"]),
        "devise": f["devise"],
        "horsTaxes": f["prix_hors_taxes"],
        "ageAdulte": f["formules"]["adulte"]["age_min"],
        "tarifEnfantMineur": f["formules"]["enfant"]["prix_mensuel_mineur"],
        "tarifAdulteMineur": f["formules"]["adulte"]["prix_mensuel_mineur"],
        "essaiActif": f["essai_gratuit"],
        "essaisMax": 0,
        "remisesFoyer": [{"aPartirDuRang": r["a_partir_du_rang"], "pourMille": r["pour_mille"]}
                         for r in remises["foyer"]],
        "prepaiement": prepaiement_permis(remises["prepaiement"], f["regles_publiques"]["mois_payables_en_une_fois"]),
        "parrainageCreditMineur": remises["parrainage_credit_mineur"],
        "bourse": {"pourMille": remises["bourse"]["pour_mille"], "dureeMois": remises["bourse"]["revue_mois"]},
        "cumulMaxPourMille": remises["cumul_max_pour_mille"],
        "classes": {"tailleEnfant": f["formules"]["enfant"]["groupe_max"],
                    "tailleAdulte": f["formules"]["adulte"]["groupe_max"],
                    "ouvertureMinimum": f["regles_publiques"]["groupe_ouvre_a_partir_de"]},
    }
    return valider_tarifs({"courante": politique, "suivante": None})


def formules_editoriales(chemin: Path = TARIFS_FALLBACK) -> dict:
    """Ce que la base ne porte pas : séances par semaine, durées, pauses, âge de départ."""
    f = json.loads(chemin.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
    return {nom: {cle: f["formules"][nom][cle]
                  for cle in ("age_min", "seances_par_semaine", "duree_minutes", "pause_minutes")}
            for nom in ("enfant", "adulte")}


def seances_par_mois(par_semaine: int | None = None) -> int:
    """Trois seances par semaine sur cinquante-deux semaines : treize par mois, en moyenne (decision du 18/10). Le nombre de seances
    par semaine se lit dans la decision des tarifs, jamais ici."""
    if par_semaine is None:
        par_semaine = formules_editoriales()["enfant"]["seances_par_semaine"]
    return 52 * par_semaine // 12


def prix_par_seance(mensuel_mineur: int, seances_par_semaine: int | None = None) -> int:
    """Le prix d'une seance tire du prix du mois affiche (la grille de la decision du 18/10 : 4,23 $ et 5 $). Il suit donc la
    base quand elle publie un autre prix."""
    return round(mensuel_mineur / seances_par_mois(seances_par_semaine))


def phrase_seance() -> str:
    """Sur quoi ce prix est calcule : sans cela, un mois de douze ou de quatorze seances le ferait paraitre faux."""
    return f"Le prix d’une séance est calculé sur {seances_par_mois()} séances par mois, en moyenne."


def places_fiche(phrases: list[str]) -> dict[int, str]:
    """Au bureau, la place de chaque phrase d'un encart dans une grille de six colonnes : le prix, puis sa phrase juste
    dessous ; les phrases longues en tuiles de même largeur sur une rangée, les courtes en tuiles de même largeur sur la
    suivante (trois de deux colonnes, deux de trois) : les bords extérieurs des deux rangées tombent sur les mêmes lignes."""
    places = {1: "--c: 1 / -1; --r: 1", 0: "--c: 1 / -1; --r: 2"}
    autres = list(range(2, len(phrases)))
    rang = 3
    for groupe in ([k for k in autres if len(phrases[k]) > 60], [k for k in autres if len(phrases[k]) <= 60]):
        if not groupe:
            continue
        # Au plus trois tuiles par rangée, réparties au plus égal (5 tuiles : 3 puis 2) : chaque rangée remplit les six
        # colonnes avec des tuiles de même largeur.
        nb_rangees = (len(groupe) + 2) // 3
        debut = 0
        for r in range(nb_rangees):
            taille = len(groupe) // nb_rangees + (1 if r < len(groupe) % nb_rangees else 0)
            largeur = 6 // taille
            for i, k in enumerate(groupe[debut:debut + taille]):
                places[k] = f"--c: {1 + i * largeur} / span {largeur}; --r: {rang}"
            debut += taille
            rang += 1
    return places


def calendrier_paiement(chemin: Path = TARIFS_FALLBACK) -> dict:
    """Le calendrier du paiement de la décision du 18/10 (renouvellement, rappels, délai de grâce, suspension, place
    gardée puis libérée) et le délai de remboursement (`remboursement_delai_jours`, compté depuis le paiement ; décision
    du 02/11/2026). La base les garde hors de tarifs_publics().
    La place est gardée `place_gardee_jours` jours comptés depuis le renouvellement, comme la base les compte
    (jusqu'au 15 inclus), et libérée le lendemain (décision du 23/10/2026)."""
    f = json.loads(chemin.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
    if "remboursement_delai_jours" not in f:
        raise ValueError(f"{chemin} : « remboursement_delai_jours » manque (décision du 02/11/2026) ; la décision et sa "
                         "copie site-public/content/tarifs.json doivent être identiques")
    c = dict(f["calendrier_paiement"], remboursement_jours=f["remboursement_delai_jours"])
    if c["grace_jours"] != list(range(c["renouvellement_jour"], c["suspension_jour"])) \
            or c["place_liberee_jour"] != c["renouvellement_jour"] + c["place_gardee_jours"] + 1 \
            or c["place_liberee_jour"] <= c["suspension_jour"] \
            or type(c["remboursement_jours"]) is not int or c["remboursement_jours"] < 1:
        raise ValueError("Calendrier du paiement incohérent dans la décision des tarifs")
    return c


CLAUSES_VISITES = ("", "")   # la règle des visites telle que la décision l'écrit, puis telle qu'elle est réglée (build_site.poser_valeurs)


def encarts_publics(chemin: Path = TARIFS_FALLBACK) -> dict:
    """Les textes que la décision du 18/10 (consigne 3) fait publier tels quels sur les cours, les familles et le recrutement.
    Changent seulement : une espace insécable avant « $ » et « % », pour qu'un montant ne se coupe pas, le mot « classe »
    (mot_classe), deux points que le contrat des familles a précisés depuis (selon_contrat), et la règle des visites, celle
    des réglages."""
    f = json.loads(chemin.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
    return {cle: selon_contrat(mot_classe(re.sub(r"(\d) ([$%])", "\\1\u00a0\\2", texte))).replace(*CLAUSES_VISITES)
            for cle, texte in f["site_public"].items()}


def selon_contrat(texte: str) -> str:
    """Contrat des familles du 24/12/2026 : les 14 jours partent du premier paiement (article 7) ; aucune taxe n'est ajoutée
    aujourd'hui, le prix affiché est le prix payé (article 5), ce que dit la note sous les prix."""
    return texte.replace(" par mois, hors taxes.", " par mois.").replace("jours qui suivent le paiement", "jours qui suivent votre premier paiement")


def mot_classe(texte: str) -> str:
    """« dans un groupe de 4 à 5 élèves » se dit « dans une classe de 4 à 5 élèves » (mots-rewayah : classe, jamais groupe)."""
    return texte.replace("dans un groupe de ", "dans une classe de ")


def encarts_suivis(politique: dict) -> dict:
    """Les encarts tels quels quand la politique affichée est celle de la décision. Si la base publie d'autres
    valeurs (prix, âge adulte, tailles de classe), les mêmes phrases reprennent celles de la base : le site ne montre
    jamais deux prix pour la même formule. La paie des enseignants n'est pas publiée sur le site (directeur, 06/11/2026) :
    elle reste dans l'application."""
    textes = encarts_publics()
    fichier = politique_affichee(tarifs_depuis_fichier())
    cles = ("tarifEnfantMineur", "tarifAdulteMineur", "ageAdulte", "devise")
    if all(politique[k] == fichier[k] for k in cles) and politique["classes"] == fichier["classes"]:
        return textes
    def valeurs(q: dict) -> list[str]:
        c, age = q["classes"], q["ageAdulte"]
        return [fmt_montant(q["tarifEnfantMineur"], q["devise"]), fmt_montant(q["tarifAdulteMineur"], q["devise"]),
                f"{AGE_ENFANT_MIN} à {age - 1} ans", f"à partir de {age} ans",
                f"de {c['ouvertureMinimum']} à {c['tailleEnfant']} élèves",
                f"de {c['ouvertureMinimum']} à {c['tailleAdulte']} personnes",
                f"classes de {c['ouvertureMinimum']} à {c['tailleAdulte']} élèves"]

    anciennes, nouvelles = valeurs(fichier), valeurs(politique)
    suivis = {}
    for cle, texte in textes.items():
        # En deux temps, par des jetons, pour qu'une nouvelle valeur ne soit jamais remplacée à son tour.
        for i, ancienne in enumerate(anciennes):
            texte = re.sub(rf"(?<![\d,]){re.escape(ancienne)}", f"\x00{i}\x00", texte)
        for i, nouvelle in enumerate(nouvelles):
            texte = texte.replace(f"\x00{i}\x00", nouvelle)
        suivis[cle] = texte
    return suivis


def charger_tarifs(env: dict[str, str] | None = None, ouvrir=None, journal=print) -> tuple[dict, str]:
    """Base d'abord, fichier de la décision sinon. Rend (tarifs, origine)."""
    try:
        tarifs = tarifs_depuis_base(env, ouvrir)
        journal("Tarifs : lus dans la base (public.tarifs_publics), version "
                f"{tarifs['courante']['version']}.")
        journal("Cours individuel : " + ("affiché." if offre_individuelle(tarifs) else "non affiché (la base n'en donne pas l'offre)."))
        regle = regle_visites(tarifs)
        journal("Visites d'un parent : " + ("règle de la décision du 31/10/2026 (la base ne la donne pas)." if regle is VISITES_DECISION
                                            else "règle lue dans la base." if regle else "aucun nombre affiché (observation fermée, ou réponse illisible)."))
        return tarifs, "base"
    except LookupError as erreur:
        raison = f"{erreur}"
    except (TarifsInvalides, ValueError, OSError) as erreur:
        raison = f"{erreur}"
    journal(f"Tarifs : repli sur le fichier de la décision, {TARIFS_FALLBACK.name} ({raison}).")
    return tarifs_depuis_fichier(), "fichier"


# --- Mise en forme -------------------------------------------------------

SYMBOLES = {"USD": "$", "EUR": "€", "GBP": "£"}
NOMS_DEVISES = {"USD": "dollars américains", "EUR": "euros", "GBP": "livres sterling"}
MOIS = ("janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
        "septembre", "octobre", "novembre", "décembre")


LANGUE = "fr"   # langue des pages en cours de construction (build_site) : l'anglais ecrit « $55 » et « 12.5% », l'arabe « 4.23 $ »
MOIS_LANGUES = {"fr": MOIS}   # build_site y pose les mois de chaque langue, les memes que pour les dates des avis

# Une phrase qui porte une date ne se traduit pas mot pour mot : chaque langue a la sienne. Avant le 23/12/2026, ces phrases
# restaient en francais sur les pages Tarifs des autres langues des que la base annoncait un prix a venir.
PHRASES_DATE = {
    "fr": {"tarifs": "Ces tarifs s’appliquent à partir du {date}.", "dates": "Ces dates s’appliquent à partir du {date}.",
           "jusque_la": "Jusqu’à cette date : {enfant} par mois pour un enfant et {adulte} pour un adulte."},
    "ar": {"tarifs": "تسري هذه الأسعار ابتداءً من {date}.", "dates": "تسري هذه المواعيد ابتداءً من {date}.",
           "jusque_la": "وحتى ذلك التاريخ: {enfant} شهريًا للطفل، و{adulte} شهريًا للكبير."},
    "en": {"tarifs": "These prices apply from {date}.", "dates": "These dates apply from {date}.",
           "jusque_la": "Until then: {enfant} a month for a child and {adulte} for an adult."},
    "es": {"tarifs": "Estos precios se aplican a partir del {date}.", "dates": "Estas fechas se aplican a partir del {date}.",
           "jusque_la": "Hasta esa fecha: {enfant} al mes por un niño y {adulte} por un adulto."},
    "pt": {"tarifs": "Estes preços aplicam-se a partir de {date}.", "dates": "Estas datas aplicam-se a partir de {date}.",
           "jusque_la": "Até essa data: {enfant} por mês para uma criança e {adulte} para um adulto."},
}


def phrase_date(nom: str, **valeurs: str) -> str:
    return PHRASES_DATE.get(LANGUE, PHRASES_DATE["fr"])[nom].format(**valeurs)


def fmt_montant(mineur: int, devise: str) -> str:
    dollars, cents = divmod(abs(mineur), 100)
    if LANGUE == "en":
        return f"{'-' if mineur < 0 else ''}{SYMBOLES.get(devise, devise + NBSP)}{dollars:,}" + (f".{cents:02d}" if cents else "")
    if LANGUE == "ar":   # chiffres latins : le point pour les centimes, comme la note des avis et le simulateur (site.js)
        texte = f"{dollars:,}" + (f".{cents:02d}" if cents else "")
    else:
        texte = f"{dollars:,}".replace(",", NNBSP) + (f",{cents:02d}" if cents else "")
    return f"{'-' if mineur < 0 else ''}{texte}{NBSP}{SYMBOLES.get(devise, devise)}"


def fmt_pour_mille(pour_mille: int) -> str:
    entier, reste = divmod(pour_mille, 10)
    if LANGUE == "en":
        return f"{entier}{'.' + str(reste) if reste else ''}%"
    return f"{entier}{('.' if LANGUE == 'ar' else ',') + str(reste) if reste else ''}{NBSP}%"


def fmt_date(iso: str) -> str:
    d = date.fromisoformat(iso)
    mois = MOIS_LANGUES.get(LANGUE, MOIS)[d.month - 1]
    if LANGUE in ("es", "pt"):
        return f"{d.day} de {mois} de {d.year}"
    return f"{'1er' if d.day == 1 and LANGUE == 'fr' else d.day} {mois} {d.year}"


def fmt_rang(n: int) -> str:
    return "1er" if n == 1 else f"{n}e"


def prix_apres_remise(prix: int, rang: int, remises: list[dict]) -> int:
    """Prix d'une place au rang donné dans le foyer (arrondi au centime, demi vers le haut)."""
    applicable = None
    for r in remises:
        if rang >= r["aPartirDuRang"]:
            applicable = r
    if applicable is None:
        return prix
    if "pourMille" in applicable:
        return (prix * (1000 - applicable["pourMille"]) + 500) // 1000
    return max(0, prix + applicable["montantMineur"])


def lignes_remises_foyer(politique: dict) -> list[tuple[str, str]]:
    """Les remises du foyer dites en phrase (« Le 2e membre inscrit du foyer, sur sa place. », « 8 % »), une par rang de depart."""
    remises = politique["remisesFoyer"]
    lignes = []
    for i, r in enumerate(remises):
        rang = r["aPartirDuRang"]
        suivant = remises[i + 1]["aPartirDuRang"] if i + 1 < len(remises) else None
        if suivant is None:
            objet = f"Le {fmt_rang(rang)} membre inscrit du foyer et les suivants, sur leur place."
        elif suivant == rang + 1:
            objet = f"Le {fmt_rang(rang)} membre inscrit du foyer, sur sa place."
        else:
            objet = f"Du {fmt_rang(rang)} au {fmt_rang(suivant - 1)} membre inscrit du foyer, sur leur place."
        if "pourMille" in r:
            valeur = fmt_pour_mille(r["pourMille"])
        else:
            # Le grand chiffre reste un montant ; « en moins » passe dans la phrase.
            valeur = fmt_montant(-r["montantMineur"], politique["devise"])
            objet = "En moins pour " + objet[0].lower() + objet[1:]
        lignes.append((objet, valeur))
    return lignes


def famille_enfants(politique: dict) -> list[tuple[int, int]]:
    """Total mensuel pour 1, 2, 3... enfants (jusqu'au palier le plus haut, plus un)."""
    remises = politique["remisesFoyer"]
    haut = max(3, (remises[-1]["aPartirDuRang"] + 1) if remises else 3)
    total, lignes = 0, []
    for n in range(1, haut + 1):
        total += prix_apres_remise(politique["tarifEnfantMineur"], n, remises)
        lignes.append((n, total))
    return lignes


def politique_affichee(tarifs: dict) -> dict:
    """La politique que le site met en avant : la suivante si elle est déjà publiée."""
    return tarifs["suivante"] or tarifs["courante"]


def phrase_monnaie(politique: dict) -> str:
    """A cote des prix en grand : de quels dollars il s'agit (« 55 $ » se lit en dollars canadiens au Canada), et les taxes. La
    phrase est celle du contrat des familles, article 5 (24/12/2026) : « hors taxes » laissait croire qu'un montant s'ajoute.
    Le jour ou le reglage `paiement.taxe_stripe_active` s'allume, elle change ici et dans les Conditions."""
    monnaie = NOMS_DEVISES.get(politique["devise"], politique["devise"])
    return (f"Prix en {monnaie}. Aujourd’hui, aucune taxe n’est ajoutée : le prix affiché est le prix que vous payez."
            if politique["horsTaxes"] else f"Prix en {monnaie}, taxes comprises.")


def choix_de_paiement(tarifs: dict) -> bool:
    """Vrai si l'on peut payer plusieurs mois en une fois (H22 : un seul par defaut). Sinon le simulateur ne montre pas un
    menu « Paiement » qui n'aurait qu'une reponse."""
    pre = politique_affichee(tarifs)["prepaiement"] or {}
    return bool(pre.get("trimestrielPourMille") or pre.get("annuelPourMille"))


def notes_prix(tarifs: dict, aujourdhui: date) -> list[str]:
    """Les mentions qui accompagnent les prix : date d'effet s'il y a lieu, puis monnaies et taxes du paiement.
    Les monnaies sont celles de la décision (mentions_sous_la_grille), pas « votre monnaie »."""
    p = politique_affichee(tarifs)
    # PAIEMENT-UNIFIE (directeur, 23/11/2026) : une seule devise, les dollars americains. Harmonisation du 17/12/2026 :
    # la phrase sur la conversion par la banque et sur les taxes calculees a l'achat disparait (aucune taxe n'est
    # ajoutee aujourd'hui, l'application ne calcule rien de tel).
    notes = [phrase_monnaie(p)]
    date_note = note_date_effet(tarifs, aujourdhui)
    return [date_note] + notes if date_note else notes


def changement_annonce(tarifs: dict, aujourdhui: date) -> bool:
    """Vrai si ce que la page montre ne vaut pas encore. Une politique à venir qui ne change rien pour les familles (celle du
    1er janvier 2027 change la paie des enseignants) ne s'annonce pas : la page disait que les prix valent « à partir du
    1er janvier », puis redonnait les mêmes « jusqu'à cette date »."""
    p, c = politique_affichee(tarifs), tarifs["courante"]
    if date.fromisoformat(p["dateEffet"]) <= aujourdhui:
        return False
    pour_les_familles = lambda x: {cle: v for cle, v in x.items() if cle not in ("version", "dateEffet")}
    return date.fromisoformat(c["dateEffet"]) > aujourdhui or pour_les_familles(p) != pour_les_familles(c)


def note_date_effet(tarifs: dict, aujourdhui: date) -> str:
    """Phrase sur la date d'effet quand la politique affichée n'est pas encore en vigueur."""
    p = politique_affichee(tarifs)
    if not changement_annonce(tarifs, aujourdhui):
        return ""
    texte = phrase_date("tarifs", date=fmt_date(p["dateEffet"]))
    if tarifs["suivante"] is not None:
        c = tarifs["courante"]
        texte += " " + phrase_date("jusque_la", enfant=fmt_montant(c["tarifEnfantMineur"], c["devise"]),
                                   adulte=fmt_montant(c["tarifAdulteMineur"], c["devise"]))
    return texte


def lie(phrase: str) -> str:
    """Fourchettes, durees, pourcentages et nombres restent avec leur unite (« 6 à 17 ans », « 5 min », « 5 % de remise ») ;
    une preposition reste avec le nombre qui la suit (« de 3 à 5 élèves ») ; espace insecable avant « : ; ? ! » ; le dernier
    mot ne reste pas seul."""
    e = "[ \u00a0]"
    phrase = re.sub(r" ([:;?!])", "\u00a0\\1", phrase)
    phrase = re.sub(rf"(\d+){e}à{e}(\d+)", "\\1\u00a0à\u00a0\\2", phrase)
    phrase = re.sub(rf"(\d+){e}h{e}(\d+)", "\\1\u00a0h\u00a0\\2", phrase)
    phrase = re.sub(rf"(\d+(?:,\d+)?){e}(%|\$){e}(de|d’)(?:{e})?", lambda m: f"{m[1]}\u00a0{m[2]}\u00a0{m[3]}" + ("\u00a0" if m[3] == "de" else ""), phrase)
    phrase = re.sub(rf"(\d+(?:,\d+)?){e}(%|\$)", "\\1\u00a0\\2", phrase)
    phrase = re.sub(rf"(\d+){e}(élèves|ans|personnes|séances|minutes|min|h|enfants|adultes|mois|semaines|jours?)\b", "\\1\u00a0\\2", phrase)
    phrase = re.sub(rf"(?<![\w’'])(de|à|dès|par|sur){e}(?=\d)", "\\1\u00a0", phrase)
    phrase = re.sub(rf"(?<![\w’'])(le|la|de|du|à|au|en|et|ou|un|ne|ce|se|sa|y|a) (?=\S)", "\\1\u00a0", phrase)
    tete, espace, dernier = phrase.rpartition(" ")
    precedent = tete.rsplit(" ", 1)[-1]
    if espace and len(dernier) <= 12 and len(precedent) + 1 + len(dernier) <= 14 and len(tete.split()) >= 3:
        phrase = f"{tete}\u00a0{dernier}"
    return phrase


def _tableau(legende: str, colonnes: tuple[str, str], lignes: list[tuple[str, str]], css: str = "") -> str:
    # Les rôles ARIA gardent la lecture en tableau quand l'affichage change (le coût d'une famille posé en tuiles).
    corps = "".join(f'<tr role="row"><th scope="row" role="rowheader">{esc(lie(a))}</th><td role="cell">{esc(lie(b))}</td></tr>'
                    for a, b in lignes)
    classe = f"price-table {css}".strip()
    return (f'<table class="{classe}" role="table"><caption>{esc(legende)}</caption><thead role="rowgroup"><tr role="row">'
            f'<th scope="col" role="columnheader">{esc(colonnes[0])}</th><th scope="col" role="columnheader">{esc(colonnes[1])}</th></tr></thead>'
            f'<tbody role="rowgroup">{corps}</tbody></table>')


def lignes_grille(politique: dict) -> list[tuple[str, str]]:
    age = politique["ageAdulte"]
    return [(f"Enfants et adolescents, {AGE_ENFANT_MIN} à {age - 1} ans",
             fmt_montant(politique["tarifEnfantMineur"], politique["devise"])),
            (f"Adultes, {age} ans et plus", fmt_montant(politique["tarifAdulteMineur"], politique["devise"]))]


AGE_ENFANT_MIN = formules_editoriales()["enfant"]["age_min"]


def rendre_tarifs_section(nom: str, tarifs: dict, aujourdhui: date) -> str:
    """Le corps d'une section de la page /fr/tarifs construite à partir des données."""
    p = politique_affichee(tarifs)
    devise = p["devise"]
    if nom == "grille":
        html_ = _tableau("Par élève et par mois", ("Formule", "Prix par mois"), lignes_grille(p))
        return html_ + "".join(f'<p class="price-note">{esc(n)}</p>' for n in notes_prix(tarifs, aujourdhui))
    if nom == "remises":
        # Chaque remise en grand chiffre, avec ce a quoi elle s'applique dessous : une liste ouverte, sans tableau ni cartes.
        remises = [(valeur, objet) for objet, valeur in lignes_remises_foyer(p)]
        pre = p["prepaiement"]
        if pre and pre["trimestrielPourMille"]:
            remises.append((fmt_pour_mille(pre["trimestrielPourMille"]), "Paiement au trimestre."))
        if pre and pre["annuelPourMille"]:
            remises.append((fmt_pour_mille(pre["annuelPourMille"]), "Paiement à l'année."))
        if p["parrainageCreditMineur"]:
            remises.append((fmt_montant(p["parrainageCreditMineur"], devise),
                            "Parrainage : un crédit pour vous et pour la famille parrainée, après son premier mois."))
        if p["bourse"] and p["bourse"]["pourMille"]:
            # Les mots de encart_remises ; le non-cumul est dit une fois, dans la phrase de la section.
            remises.append((fmt_pour_mille(p["bourse"]["pourMille"]),
                            "Bourse, pour les familles en difficulté et les personnes récemment converties, sur demande"
                            " écrite. Les places sont limitées."))
        liste = ('<ul class="remises">' + "".join(
            f'<li class="remise"><span class="remise__valeur">{esc(v)}</span><span class="remise__objet">{esc(lie(o))}</span></li>'
            for v, o in remises) + "</ul>") if remises else ""
        # H22 : le paiement d'avance n'est nommé que si sa remise peut s'appliquer.
        qui = "du foyer, du prépaiement et du parrainage" if pre else "du foyer et du parrainage"
        cumul = (f'<p class="price-note">{esc(lie("Les remises " + qui + " ne dépassent jamais " + fmt_pour_mille(p["cumulMaxPourMille"]) + " du prix."))}</p>'
                 if p["cumulMaxPourMille"] else "")
        return liste + cumul
    if nom == "echeances":
        # Les dates que la page Annulation renvoie à cette page (« les dates exactes sont celles de la politique
        # tarifaire en vigueur »), lues dans la décision du 18/10 : la base ne les publie pas (tarifs_publics).
        c = calendrier_paiement()
        jour = lambda n: "1er" if n == 1 else str(n)
        rappels = [f"{n} jour{'s' if n > 1 else ''}" for n in c["relances_jours_avant"]]
        rappels = ", ".join(rappels[:-1]) + " et " + rappels[-1] if len(rappels) > 1 else rappels[0]
        grace = c["grace_jours"]
        etapes = [
            (f"{c['remboursement_jours']} jours",
             "Après votre premier paiement, pour arrêter si le cours ne vous convient pas : nous vous remboursons ce que vous avez"
             " payé, moins les séances déjà suivies."),
            (f"Le {jour(c['renouvellement_jour'])}",
             f"Le début du mois à payer. Si le paiement n’est pas passé, des rappels {rappels} avant."),
            (f"Du {jour(grace[0])} au {jour(grace[-1])}",
             "Sans paiement, l’élève suit ses cours ; l’impayé s’affiche dans le compte."),
            (f"À partir du {jour(c['suspension_jour'])}",
             f"Sans paiement, l’accès aux séances est suspendu. La place est gardée jusqu’au {jour(c['place_liberee_jour'] - 1)}."),
            (f"Le {jour(c['place_liberee_jour'])}",
             "La place est libérée pour la liste d’attente. Le retour reste possible, sans frais."),
        ]
        # Les dates sont celles de la politique affichée : si elle n'est pas encore en vigueur, la page le dit.
        effet = politique_affichee(tarifs)["dateEffet"]
        note = (f'<p class="price-note">{esc(lie(phrase_date("dates", date=fmt_date(effet))))}</p>'
                if changement_annonce(tarifs, aujourdhui) else "")
        return ('<ul class="remises remises--echeances">' + "".join(
            f'<li class="remise"><span class="remise__valeur">{esc(lie(v))}</span><span class="remise__objet">{esc(lie(o))}</span></li>'
            for v, o in etapes) + "</ul>" + note)
    if nom == "famille":
        lignes = [(f"{n} enfant{'s' if n > 1 else ''}", fmt_montant(total, devise))
                  for n, total in famille_enfants(p)]
        # Le tableau de la decision du 18/10, pose sans cases ni bandes : le total en grand sur chaque ligne.
        return (_tableau("Total par mois pour une famille d’enfants", ("Inscrits", "Total par mois"), lignes, "price-table--famille")
                + '<p class="price-note">Le rang suit l’ordre d’inscription dans le foyer.</p>')
    if nom in ("fiches-eleves", "fiche-adulte"):
        e = encarts_suivis(p)

        # Les phrases de l'encart, sans en changer un mot, posees une par ligne pour se lire d'un coup d'oeil.
        # Une fourchette (« 3 à 5 ») et un nombre suivi de son unite ne se coupent pas.
        # Le prix (« 55 $ par mois. ») garde ses mots ; son montant seul se pose en grand.
        def ligne(ph: str) -> str:
            m = re.match(r"(\d+(?:,\d+)?[ \u00a0]\$) (.+)$", ph)
            if not m:
                return f"<li>{esc(lie(ph))}</li>"
            # Le montant s'ecrit comme partout ailleurs dans la langue de la page : « 55 $ », « $55 » en anglais.
            entier, _, centimes = re.sub(r"[^\d,]", "", m[1]).partition(",")
            montant = fmt_montant(int(entier) * 100 + int((centimes + "00")[:2]), p["devise"])
            # Juste sous le prix, la phrase de la page Tarifs : de quels dollars il s'agit, et les taxes (pilote, 25/12/2026).
            return (f'<li class="fiche__prix"><span class="fiche__montant">{esc(montant)}</span> {esc(lie(m[2]))}'
                    f'<span class="fiche__monnaie">{esc(phrase_monnaie(p))}</span></li>')

        def lignes(texte: str) -> str:
            phrases = re.split(r"(?<=\.) (?=[A-ZÀ-Ý0-9])", texte)
            places = places_fiche(phrases)
            return '<ul class="fiche__lignes">' + "".join(
                (ligne(ph) if k < 2 or len(ph) > 60 else ligne(ph).replace("<li", '<li class="fiche__court"', 1))
                .replace(">", f' style="{places[k]}">', 1) if k in places else ligne(ph)
                for k, ph in enumerate(phrases)) + "</ul>"
        if nom == "fiche-adulte":
            return ('<div class="fiches-bloc"><div class="fiches">'
                    f'<article class="fiche"><h3>Adultes</h3>{lignes(e["encart_adulte"])}</article></div></div>')
        # Un choix Enfants / Adultes montre une fiche a la fois ; les deux restent publiees telles quelles.
        return ('<div class="fiches-bloc"><div class="fiches__choix" role="group" aria-label="Afficher la fiche">'
                '<input type="radio" name="fiche-public" id="fiche-enfants" checked><label for="fiche-enfants">Enfants</label>'
                '<input type="radio" name="fiche-public" id="fiche-adultes"><label for="fiche-adultes">Adultes</label></div>'
                '<div class="fiches">'
                f'<article class="fiche"><h3>Enfants et\u00a0adolescents</h3>{lignes(e["encart_enfant"])}</article>'
                f'<article class="fiche"><h3>Adultes</h3>{lignes(e["encart_adulte"])}</article></div></div>')
    if nom == "fiche-enseignant":
        return f'<div class="fiches"><article class="fiche"><p>{esc(encarts_suivis(p)["encart_enseignant"])}</p></article></div>'
    raise ValueError(f"Section générée inconnue : {nom}")


# --- Simulateur ------------------------------------------------------------
# Les seules valeurs que le navigateur connait viennent d'ici. Le calcul de
# reference est en JavaScript (styles/site.js) ; calcul_reference() en Python
# sert aux tests, qui comparent les deux sur les memes cas.

MOIS_TRIMESTRE = 3   # un trimestre paye d'avance
MOIS_ANNEE = 12      # une annee payee d'avance
UNITE_MINEURE = 100  # centimes dans une unite de la devise
ECHELLE = 1000       # les pourcentages sont en pour mille
POURCENT = 100       # un pourcentage entier
ELEVES_MAX = 10      # nombre d'eleves propose au simulateur


def donnees_simulateur_dict(tarifs: dict) -> dict:
    p = politique_affichee(tarifs)
    pre = p["prepaiement"] or {}
    return {
        "devise": p["devise"],
        "symbole": SYMBOLES.get(p["devise"], p["devise"]),
        "horsTaxes": p["horsTaxes"],
        "essaiActif": p["essaiActif"],
        "remboursementJours": calendrier_paiement()["remboursement_jours"],
        "ageEnfantMin": AGE_ENFANT_MIN,
        "ageAdulte": p["ageAdulte"],
        "enfant": p["tarifEnfantMineur"],
        "adulte": p["tarifAdulteMineur"],
        "remises": p["remisesFoyer"],
        "prepaiement": {
            "trimestre": {"pourMille": pre.get("trimestrielPourMille"), "mois": MOIS_TRIMESTRE},
            "annee": {"pourMille": pre.get("annuelPourMille"), "mois": MOIS_ANNEE},
        },
        "parrainageCredit": p["parrainageCreditMineur"],
        "bourse": ({"pourMille": p["bourse"]["pourMille"]} if p["bourse"] and p["bourse"]["pourMille"] else None),
        "cumulMax": p["cumulMaxPourMille"],
        "echelle": ECHELLE,
        "pourcent": POURCENT,
        "unite": UNITE_MINEURE,
        "elevesMax": ELEVES_MAX,
    }


def donnees_simulateur(tarifs: dict) -> str:
    """JSON a poser dans la page. Le « < » est echappe pour ne jamais fermer la balise."""
    texte = json.dumps(donnees_simulateur_dict(tarifs), ensure_ascii=False, separators=(",", ":"))
    return texte.replace("<", "\\u003c").replace(">", "\\u003e").replace("&", "\\u0026")


def _prix_rang(prix: int, rang: int, remises: list[dict], echelle: int) -> int:
    applicable = None
    for r in remises:
        if rang >= r["aPartirDuRang"]:
            applicable = r
    if applicable is None:
        return prix
    if "pourMille" in applicable:
        return (prix * (echelle - applicable["pourMille"]) + echelle // 2) // echelle
    return max(0, prix + applicable["montantMineur"])


def calcul_reference(d: dict, eleves: list[dict], paiement: str = "mensuel", parrainage: bool = False) -> dict:
    """Calcul de reference en entiers (unite mineure), meme regle que le JavaScript.

    eleves : liste ordonnee (ordre d'inscription) de {"age": int, "bourse": bool}.
    paiement : "mensuel", "trimestre" ou "annee".
    """
    e = d["echelle"]
    pre = d["prepaiement"].get(paiement) if paiement != "mensuel" else None
    n = pre["mois"] if pre else 1
    lignes, marge, total = [], 0, 0
    for rang, el in enumerate(eleves, 1):
        tarif = d["enfant"] if el["age"] < d["ageAdulte"] else d["adulte"]
        base = tarif * n
        if el["bourse"] and d["bourse"]:
            remise = ((tarif * d["bourse"]["pourMille"] + e // 2) // e) * n
            lignes.append({"base": base, "foyer": 0, "prepaiement": 0, "bourse": remise, "plafond": 0,
                           "total": base - remise})
            total += base - remise
            continue
        foyer = (tarif - _prix_rang(tarif, rang, d["remises"], e)) * n
        prep = (base * pre["pourMille"] + e // 2) // e if pre and pre["pourMille"] else 0
        remise = foyer + prep
        plafond_max = base * d["cumulMax"] // e if d["cumulMax"] is not None else None
        ajust = 0
        if plafond_max is not None and remise > plafond_max:
            ajust = remise - plafond_max
            remise = plafond_max
        du = base - remise
        if n > 1:
            du = ((du + d["unite"] // 2) // d["unite"]) * d["unite"]
        lignes.append({"base": base, "foyer": foyer, "prepaiement": prep, "bourse": 0, "plafond": ajust,
                       "total": du})
        total += du
        if plafond_max is not None:
            marge += max(0, plafond_max - remise)
    credit = 0
    if parrainage and d["parrainageCredit"] and any(not (x["bourse"] and d["bourse"]) for x in eleves):
        credit = d["parrainageCredit"] if d["cumulMax"] is None else min(d["parrainageCredit"], marge)
    premier = total - credit
    return {"mois": n, "lignes": lignes, "credit": credit, "totalPeriode": premier,
            "totalSansCredit": total}
