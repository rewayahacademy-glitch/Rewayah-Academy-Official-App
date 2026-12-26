"""Ce que le site montre est-il ce que la mise en ligne vient de construire ? (pilote, 25/12/2026)

    python3 site-public/controle_servi.py build/web

Six petites lectures, une seule par adresse : le numéro de la mise en ligne (version.json, qui change à chaque fois), puis cinq pages, une par
langue, qui changent avec ce numéro. Le numéro d'abord : une page que personne n'a retouchée est identique même si le site montre encore
l'ancienne version.

Le site est déjà en ligne quand ce contrôle passe : il AVERTIT, il ne fait jamais échouer. Un refus de l'hébergeur (403) se dit « non vérifié »,
jamais « bon », et il arrête la lecture : on n'insiste pas devant une barrière, et on ne se fait pas passer pour un navigateur."""
from __future__ import annotations

import contextlib
import http.client
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

SITE, APPLICATION = "https://rewayahacademy.com", "https://app.rewayahacademy.com"  # deux noms, une seule mise en ligne
LANGUES = ("fr", "ar", "en", "es", "pt")
VERSION = "version.json"
REFUS = (401, 403, 429)
PAUSE = 2  # secondes entre deux lectures
IDENTIQUE, A_REGARDER, NON_VERIFIE = "identique", "à regarder", "non vérifié"
NON_LUE = "non lue, après un refus"
Lecture = tuple[str, str, str]  # l'adresse, ce qu'on en sait, pourquoi


class _SansDetour(urllib.request.HTTPRedirectHandler):
    """Une adresse qui renvoie ailleurs ne montre pas la page construite : on le dit, on ne suit pas."""

    def redirect_request(self, *args, **kwargs) -> None:
        return None


def lire(adresse: str) -> tuple[int, bytes]:
    """Une lecture, jamais deux : la réponse et ce qui est venu ; 0 si rien ne répond. La barrière de l'hébergeur signe ses réponses, quel
    que soit leur numéro (x-vercel-mitigated) : c'est toujours un refus."""
    demande = urllib.request.Request(adresse, headers={"User-Agent": "controle-de-mise-en-ligne"})
    try:
        with urllib.request.build_opener(_SansDetour).open(demande, timeout=15) as reponse:
            return (403, b"") if reponse.headers.get("x-vercel-mitigated") else (reponse.status, reponse.read())
    except urllib.error.HTTPError as erreur:
        return 403 if erreur.headers.get("x-vercel-mitigated") else erreur.code, b""
    except (OSError, http.client.HTTPException):
        return 0, b""


def adresse(fichier: str) -> str:
    """« fr/index.html » se lit à /fr/, « ar/cours.html » à /ar/cours : l'adresse que la page donne d'elle-même."""
    return "/" + fichier.removesuffix("index.html").removesuffix(".html")


def numero(version: bytes) -> int:
    """Le numéro de la mise en ligne, écrit par la construction de l'application ; 0 s'il ne se lit pas."""
    try:
        return int(json.loads(version)["build_number"])
    except (ValueError, KeyError, TypeError):
        return 0


def pages(construit: Path, rang: int) -> list[str]:
    """Une page par langue, choisies par le numéro de la mise en ligne : d'une fois à l'autre, ce ne sont pas les mêmes."""
    choisies = []
    for n, langue in enumerate(LANGUES):
        toutes = sorted(p.relative_to(construit).as_posix() for p in (construit / langue).rglob("*.html"))
        if not toutes:
            raise ValueError(f"aucune page construite en « {langue} »")
        choisies.append(toutes[(rang + 5 * n) % len(toutes)])
    return choisies


def juger(statut: int, recu: bytes, attendu: bytes) -> tuple[str, str]:
    if statut in REFUS:
        return NON_VERIFIE, f"l’hébergeur a refusé la lecture ({statut})"
    if statut == 0:
        return NON_VERIFIE, "le site n’a pas répondu"
    if statut != 200:
        return A_REGARDER, f"le site répond {statut} au lieu de la page"
    return (IDENTIQUE, "") if recu == attendu else (A_REGARDER, "le site montre autre chose que ce qui vient d’être construit")


def controler(construit: Path) -> list[Lecture]:
    """Les six lectures, dans l'ordre. Après un refus, plus aucune."""
    version = (construit / VERSION).read_bytes()
    attendues = [(f"{APPLICATION}/{VERSION}", version)]
    attendues += [(SITE + adresse(page), (construit / page).read_bytes()) for page in pages(construit, numero(version))]
    lectures: list[Lecture] = []
    refuse = False
    for ou, attendu in attendues:
        if refuse:
            lectures.append((ou, NON_VERIFIE, NON_LUE))
            continue
        if lectures:
            time.sleep(PAUSE)
        statut, recu = lire(ou)
        etat, pourquoi = juger(statut, recu, attendu)
        if ou.endswith(VERSION) and etat == A_REGARDER and numero(recu):
            pourquoi = f"le site montre encore la mise en ligne n° {numero(recu)}, pas la n° {numero(attendu)}"
        lectures.append((ou, etat, pourquoi))
        refuse = statut in REFUS
    return lectures


def conclure(lectures: list[Lecture]) -> tuple[str, str, str]:
    """Le niveau de l'annotation, son titre et sa phrase. Un seul doute, et ce n'est plus « bon »."""
    doutes = [(ou, etat, pourquoi) for ou, etat, pourquoi in lectures if etat != IDENTIQUE]
    bonnes = len(lectures) - len(doutes)
    compte = f"{bonnes} {'lectures identiques' if bonnes > 1 else 'lecture identique'} sur {len(lectures)}"
    if not doutes:
        return "notice", "Site en ligne : bon", f"{compte}. Le site montre bien ce qui vient d’être construit."
    pire = A_REGARDER if any(etat == A_REGARDER for _, etat, _ in doutes) else NON_VERIFIE
    phrase = f"{compte}. " + " ; ".join(f"{ou} : {pourquoi}" for ou, _, pourquoi in doutes if pourquoi != NON_LUE) + "."
    if non_lues := [ou for ou, _, pourquoi in doutes if pourquoi == NON_LUE]:
        phrase += f" Non lues ensuite : {', '.join(non_lues)}."
    return "warning", f"Site en ligne : {pire.upper()}", f"{phrase} Une personne peut ouvrir ces adresses sur son téléphone."


def annoncer(niveau: str, titre: str, phrase: str, lectures: list[Lecture]) -> None:
    """Le détail dans le journal, la conclusion en annotation, et les deux dans le résumé de la mise en ligne."""
    for ou, etat, pourquoi in lectures:
        print(f"  {etat:<12} {ou}" + (f" ({pourquoi})" if pourquoi else ""))
    protege = [t.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A") for t in (titre, phrase)]
    print(f"::{niveau} title={protege[0].replace(':', '%3A').replace(',', '%2C')}::{protege[1]}")
    if resume := os.environ.get("GITHUB_STEP_SUMMARY"):
        lignes = [f"## {titre}", "", phrase, "", *(f"- {etat} : {ou}" for ou, etat, _ in lectures), ""]
        with contextlib.suppress(OSError), open(resume, "a", encoding="utf-8") as fichier:
            fichier.write("\n".join(lignes))


def main(arguments: list[str]) -> int:
    try:
        lectures = controler(Path(arguments[0]))
        annoncer(*conclure(lectures), lectures)
    except Exception as erreur:  # Un contrôle cassé avertit, lui aussi : la mise en ligne est faite, rien ne doit la dire ratée.
        annoncer("warning", "Site en ligne : NON VÉRIFIÉ", f"le contrôle lui-même n’a pas marché ({type(erreur).__name__} : {erreur})", [])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
