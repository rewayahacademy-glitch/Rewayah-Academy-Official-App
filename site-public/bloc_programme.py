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


def seances_par_semaine(chemin: Path = FICHIER) -> int:
    return json.loads(chemin.read_text(encoding="utf-8"))["seances_par_semaine"]


def etapes(chemin: Path = FICHIER) -> list[dict]:
    """Les quatre étapes des bases et leur durée prévue, dans l'ordre des tranches d'âge. Leur somme est le total décidé."""
    liste, toutes = json.loads(chemin.read_text(encoding="utf-8"))["etapes"], tranches(chemin)
    for e in liste:
        if set(e) != {"nom", "prevues"} or len(e["prevues"]) != len(toutes) or min(e["prevues"]) < 1:
            raise ProgrammeInvalide(f"étape {e.get('nom')} : un nom, et une durée par tranche d'âge")
    for i, t in enumerate(toutes):
        if sum(e["prevues"][i] for e in liste) != t["prevues"]:
            raise ProgrammeInvalide(f"la somme des étapes n'est pas la durée prévue des bases (tranche {i})")
    return liste


def semaines_par_etape(age: int) -> list[int]:
    """La durée prévue de chaque étape pour une tranche, dans l'ordre des étapes : une page écrite dans une autre langue nomme
    les étapes à sa façon, mais dans le même ordre."""
    i = [t["de"] for t in tranches()].index(age)
    return [e["prevues"][i] for e in etapes()]


def heures(prevues: int, minutes: int, langue: str = "fr") -> str:
    """Des semaines de cours comptées en heures. En français « 72 h », « 67 h 30 » ; ailleurs un nombre seul (« 67,5 », « 67.5 »),
    parce que la ligne du tableau s'appelle déjà « heures de cours »."""
    total = prevues * seances_par_semaine() * minutes
    if langue == "fr":
        h, m = divmod(total, 60)
        return f"{h} h {m:02d}" if m else f"{h} h"
    nombre = f"{total / 60:.2f}".rstrip("0").rstrip(".")
    return nombre.replace(".", ",") if langue in ("es", "pt") else nombre


def valeurs() -> dict[str, str]:
    """Les jetons des textes : {prevues_18}, {limite_18}, {seances_18}, par l'âge où commence la tranche."""
    rendues = {}
    for t in tranches():
        rendues.update({f"prevues_{t['de']}": str(t["prevues"]), f"limite_{t['de']}": str(t["limite"]),
                        f"seances_{t['de']}": str(t["prevues"] * seances_par_semaine())})
    return rendues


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


def age_court(t: dict) -> str:
    """L'âge en tête d'une colonne étroite."""
    return f"{t['de']}-{t['a']} ans" if t["a"] is not None else "Adultes"


def rendre_etapes(texte, lie, minutes: tuple[int, int], langue: str = "fr") -> str:
    """Le tableau des semaines prévues : une ligne par étape, une colonne par tranche d'âge, puis le total, la date limite et les
    heures de cours (minutes : la durée d'une séance d'enfant, puis d'adulte). Les rôles gardent la lecture en tableau au téléphone."""
    toutes = tranches()

    def ligne(nom: str, cases: list[str], css: str = "") -> str:
        return (f'<tr role="row"{f" class={chr(34)}{css}{chr(34)}" if css else ""}><th scope="row" role="rowheader">{texte(lie(nom))}</th>'
                + "".join(f'<td role="cell">{texte(lie(c))}</td>' for c in cases) + "</tr>")
    corps = "".join(ligne(e["nom"], [str(n) for n in e["prevues"]]) for e in etapes())
    corps += ligne("Les quatre étapes", [str(t["prevues"]) for t in toutes], "etapes__total")
    corps += ligne("Date limite", [str(t["limite"]) for t in toutes], "etapes__note")
    corps += ligne("Heures de cours", [heures(t["prevues"], minutes[t["a"] is None], langue) for t in toutes], "etapes__note")
    # Sans espace insecable avant « ans » : au telephone, l'age se lit sur deux lignes au lieu de deborder sur la colonne voisine.
    tete = "".join(f'<th scope="col" role="columnheader">{texte(age_court(t))}</th>' for t in toutes)
    return (f'<table class="etapes-table" role="table"><caption>{texte("Semaines prévues, avec trois séances par semaine")}</caption>'
            f'<thead role="rowgroup"><tr role="row"><th scope="col" role="columnheader">{texte("Étape")}</th>{tete}</tr></thead>'
            f'<tbody role="rowgroup">{corps}</tbody></table>'
            f'<p class="price-note">{texte(lie(PRUDENCE))} {texte(lie(FERMETURES))}</p>')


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
