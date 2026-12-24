"""Combien de temps durent les bases : la durée prévue et la date limite par âge, lues dans content/programme.json.

Une seule source pour le site (page Cours, accueil, aide), la même que l'application : docs/current/pedagogie/REGLAGES.md,
partie 1 bis (totaux décidés par le directeur le 14/10/2026). Une durée prévue n'est jamais écrite comme une promesse."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FICHIER = ROOT / "content" / "programme.json"


class ProgrammeInvalide(ValueError):
    """Le fichier des durées ne tient pas debout."""


def tranches(chemin: Path = FICHIER) -> list[dict]:
    """Les tranches d'âge dans l'ordre, sans trou ni recouvrement ; la dernière est celle des adultes (sans âge de fin)."""
    liste = json.loads(chemin.read_text(encoding="utf-8"))["tranches"]
    for i, t in enumerate(liste):
        if set(t) != {"de", "a", "prevues", "limite"}:
            raise ProgrammeInvalide(f"tranche {i} : clés inattendues")
        if not 0 < t["prevues"] < t["limite"]:
            raise ProgrammeInvalide(f"tranche {i} : la durée prévue est plus courte que la date limite")
        if (t["a"] is None) != (i == len(liste) - 1) or (i and t["de"] != liste[i - 1]["a"] + 1):
            raise ProgrammeInvalide(f"tranche {i} : les âges se suivent, et seule la dernière n'a pas d'âge de fin")
    return liste


# Ce que l'application dit avant l'inscription : « un point de départ probable, jamais une promesse ».
PRUDENCE = "C’est une durée prévue, jamais une promesse : elle dépend de la régularité de chacun."
FERMETURES = "Les semaines où l’académie ferme s’ajoutent."


def bornes() -> tuple[int, int]:
    """La plus courte et la plus longue durée prévue (des adultes aux plus jeunes)."""
    prevues = [t["prevues"] for t in tranches()]
    return min(prevues), max(prevues)


def nom_tranche(t: dict) -> str:
    return f"De {t['de']} à {t['a']} ans" if t["a"] is not None else f"{t['de']} ans et plus"


def phrase_durees() -> str:
    """Les quatre durées en une phrase, pour une réponse de l'aide ou de l'accueil."""
    t = tranches()
    return (f"Avec trois séances par semaine, nous prévoyons {t[0]['prevues']} semaines de {t[0]['de']} à {t[0]['a']} ans, "
            f"{t[1]['prevues']} de {t[1]['de']} à {t[1]['a']} ans, {t[2]['prevues']} de {t[2]['de']} à {t[2]['a']} ans "
            f"et {t[3]['prevues']} pour un adulte.")


def rendre_durees(texte, lie) -> str:
    """Une ligne par tranche d'âge : l'âge, la durée prévue en grand, une barre (prévu, puis ce qui reste jusqu'à la date
    limite) à la même échelle pour les quatre, et la date limite. Tout est écrit : la barre n'est qu'un repère pour l'œil.
    `texte` traduit et échappe une phrase, `lie` pose les espaces insécables."""
    toutes = tranches()
    echelle = max(t["limite"] for t in toutes)
    lignes = "".join(
        f'<li class="duree" style="--prevues: {t["prevues"]}; --limite: {t["limite"]}">'
        f'<p class="duree__age">{texte(lie(nom_tranche(t)))}</p>'
        f'<p class="duree__prevues">{texte(lie(str(t["prevues"]) + " semaines"))}</p>'
        f'<div class="duree__barre" aria-hidden="true"><span></span></div>'
        f'<p class="duree__limite">{texte(lie("Date limite : " + str(t["limite"]) + " semaines."))}</p></li>'
        for t in toutes)
    return (f'<ul class="durees" style="--echelle: {echelle}">{lignes}</ul>'
            f'<p class="price-note">{texte(lie(PRUDENCE))} {texte(lie(FERMETURES))}</p>')
