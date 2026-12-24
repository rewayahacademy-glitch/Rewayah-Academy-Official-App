"""La mise en forme de chaque page, ecrite dans la page.

site.css pese 59 Ko une fois compressee et le navigateur l'attendait en entier avant de montrer quoi que ce soit, alors qu'une
page n'en emploie que le cinquieme (mesure du 23/12/2026). La construction n'ecrit donc dans chaque page que les regles qui
peuvent y jouer.

Rien a declarer a la main. Une regle reste des que ses classes, ses identifiants, ses balises et ses attributs existent dans la
page, ou dans un script que la page charge : une classe posee plus tard par un script compte, parce que son nom est ecrit dans ce
script. Dans le doute, la regle reste. site.css demeure la source, publiee entiere : la page de choix de langue, les pages d'etat
et le controle du deploiement la lisent."""

from __future__ import annotations

import re
from functools import lru_cache
from html.parser import HTMLParser

LIEN = re.compile(r'<link rel="stylesheet" href="([^"]*/)site\.css">')
_CHAINES = re.compile(r"""("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')""")
_COMMENTAIRE = re.compile(_CHAINES.pattern + r"|/\*.*?\*/", re.S)
_NOM = re.compile(r"-{0,2}[A-Za-z_][\w-]*")
# Poses par le navigateur lui-meme, sans script : un volet ou une boite de dialogue que la personne ouvre.
_ATTRIBUTS_DU_NAVIGATEUR = {"open"}
_RACINE = {"lang", "dir", "data-ambiance", "data-teinte"}


# --- Lire la feuille -------------------------------------------------------------------------------------------------------

def _serrer(texte: str) -> str:
    """Espaces inutiles retires, chaines entre guillemets intactes."""
    morceaux = _CHAINES.split(texte)
    for i in range(0, len(morceaux), 2):
        morceaux[i] = re.sub(r"\s+", " ", morceaux[i])
    return "".join(morceaux).strip()


def _corps(texte: str) -> str:
    """Les declarations sans espace inutile ; une chaine (un texte, une image ecrite dans la feuille) ne change jamais."""
    morceaux = _CHAINES.split(texte.strip().rstrip("; \n\t"))
    for i in range(0, len(morceaux), 2):
        m = re.sub(r"\s*([;{}])\s*", r"\1", re.sub(r"\s+", " ", morceaux[i]))
        morceaux[i] = re.sub(r";(?=})", "", re.sub(r"((?:^|[;{])[\w-]+):\s+", r"\1:", m))
    return "".join(morceaux)


def _jusqu_a(css: str, i: int, arrets: str) -> int:
    """Le premier caractere d'arret hors d'une chaine et hors de parentheses, a partir de i."""
    profondeur = 0
    while i < len(css):
        c = css[i]
        if c in "\"'":
            i = _CHAINES.match(css, i).end()
            continue
        if c == "(":
            profondeur += 1
        elif c == ")":
            profondeur -= 1
        elif profondeur == 0 and c in arrets:
            return i
        i += 1
    return i


def _fermante(css: str, i: int) -> int:
    """L'accolade qui ferme celle ouverte en i."""
    profondeur = 0
    while True:
        i = _jusqu_a(css, i, "{}")
        if i >= len(css):
            raise ValueError("site.css : une accolade n'est pas fermee")
        profondeur += 1 if css[i] == "{" else -1
        if profondeur == 0:
            return i
        i += 1


def _separer(texte: str) -> list[str]:
    """Coupe a la virgule, au premier niveau seulement : « a, :is(b, c) » donne deux morceaux."""
    morceaux, i = [], 0
    while True:
        j = _jusqu_a_virgule(texte, i)
        morceaux.append(texte[i:j].strip())
        if j >= len(texte):
            return [m for m in morceaux if m]
        i = j + 1


def _jusqu_a_virgule(texte: str, i: int) -> int:
    crochets = 0
    while i < len(texte):
        j = _jusqu_a(texte, i, ",[]")
        if j >= len(texte) or (texte[j] == "," and crochets == 0):
            return j
        crochets += {"[": 1, "]": -1}.get(texte[j], 0)
        i = j + 1
    return i


@lru_cache(maxsize=4)
def lire(css: str) -> tuple:
    """La feuille en arbre : ("regle", selecteurs, corps), ("groupe", entete, enfants) pour @media et @supports, ("a", entete,
    corps) pour @font-face, @keyframes, @property, et ("brut", texte)."""
    css = _COMMENTAIRE.sub(lambda m: m.group(1) or "", css)

    def bloc(i: int, fin: int) -> tuple:
        noeuds = []
        while i < fin:
            if css[i].isspace():
                i += 1
                continue
            j = _jusqu_a(css, i, "{;")
            tete = _serrer(css[i:j])
            if j >= fin:
                raise ValueError(f"site.css : regle sans corps, « {tete[:60]} »")
            if css[j] == ";":
                noeuds.append(("brut", tete + ";"))
                i = j + 1
                continue
            k = _fermante(css, j)
            if re.match(r"@(?:media|supports|layer|container)\b", tete):
                noeuds.append(("groupe", tete, bloc(j + 1, k)))
            elif tete.startswith("@"):
                noeuds.append(("a", tete, _corps(css[j + 1:k])))
            else:
                noeuds.append(("regle", tuple(_separer(tete)), _corps(css[j + 1:k])))
            i = k + 1
        return tuple(noeuds)

    return bloc(0, len(css))


# --- Lire la page ------------------------------------------------------------------------------------------------------------

class Page(HTMLParser):
    """Ce qu'une page contient, et les noms que ses scripts peuvent poser."""

    def __init__(self, page_html: str, script) -> None:
        super().__init__(convert_charrefs=True)
        self.balises: set[str] = set()
        self.classes: set[str] = set()
        self.ids: set[str] = set()
        self.attributs: dict[str, set[str]] = {}
        self.racine: dict[str, str] = {}
        self.mots: set[str] = set()
        self.variables = set(re.findall(r"--[\w-]+", page_html))
        self._dans_script = False
        self._script = script
        self.feed(page_html)
        self.debuts = tuple(m for m in self.mots if m.endswith(("-", "_")) and len(m) > 3)
        self._reponses: dict[tuple, bool] = {}

    def handle_starttag(self, tag, attrs) -> None:
        self.balises.add(tag)
        valeurs = {nom: valeur or "" for nom, valeur in attrs}
        if tag == "html":
            self.racine = valeurs
        for nom, valeur in valeurs.items():
            self.attributs.setdefault(nom, set()).add(valeur)
        self.classes |= set(valeurs.get("class", "").split())
        self.ids |= {valeurs["id"]} if "id" in valeurs else set()
        if tag == "script":
            self._dans_script = "json" not in valeurs.get("type", "")
            if valeurs.get("src"):
                self._mots(self._script(valeurs["src"]))

    handle_startendtag = handle_starttag

    def handle_endtag(self, tag) -> None:
        self._dans_script = self._dans_script and tag != "script"

    def handle_data(self, data) -> None:
        if self._dans_script:
            self._mots(data)

    def _mots(self, js: str) -> None:
        self.variables |= set(re.findall(r"--[\w-]+", js))
        self.mots |= set(re.findall(r"[A-Za-z_][\w-]*", js))
        self.mots |= {"data-" + re.sub(r"[A-Z]", lambda m: "-" + m.group(0).lower(), nom) for nom in re.findall(r"\.dataset\.(\w+)", js)}

    def satisfait(self, exigence: tuple) -> bool:
        """`exigence` : ("classe", nom), ("identifiant", nom), ("balise", nom), ("attribut", texte, sur la racine), ou
        ("un de", selecteurs) pour :is, :where et :has."""
        reponse = self._reponses.get(exigence)
        if reponse is None:
            sorte, valeur = exigence[:2]
            if sorte == "un de":
                reponse = any(peut_jouer(s, self) for s in valeur)
            elif sorte == "attribut":
                reponse = self._attribut(valeur, exigence[2])
            else:
                presents = {"classe": self.classes, "identifiant": self.ids, "balise": self.balises}[sorte]
                reponse = valeur in presents or valeur in self.mots or valeur.startswith(self.debuts)
            self._reponses[exigence] = reponse
        return reponse

    def _attribut(self, texte: str, sur_la_racine: bool) -> bool:
        m = re.fullmatch(r"\s*([\w-]+)\s*(?:([~|^$*]?=)\s*(\"[^\"]*\"|'[^']*'|[^\s\"']+)\s*[is]?\s*)?", texte)
        if not m:
            return True
        nom, signe, valeur = m.group(1), m.group(2), (m.group(3) or "").strip("\"'")
        if sur_la_racine and nom in _RACINE and signe == "=":   # la langue et l'ambiance d'une page ne changent jamais en route
            return self.racine.get(nom) == valeur
        if nom in self.mots or nom in _ATTRIBUTS_DU_NAVIGATEUR:
            return True
        return nom in self.attributs and (signe != "=" or valeur in self.attributs[nom])


def peut_jouer(selecteur: str, page: Page) -> bool:
    """Vrai si ce selecteur peut viser quelque chose dans la page, maintenant ou apres un geste."""
    return all(page.satisfait(e) for e in exigences(selecteur))


@lru_cache(maxsize=None)
def exigences(selecteur: str) -> tuple:
    """Tout ce que la page doit contenir pour que ce selecteur puisse viser quelque chose."""
    demandes: list[tuple] = []
    i, racine = 0, False
    while i < len(selecteur):
        c = selecteur[i]
        if c in ".#":
            nom = _NOM.match(selecteur, i + 1)
            demandes.append(("classe" if c == "." else "identifiant", nom.group(0)))
            i = nom.end()
        elif c == "[":
            j = selecteur.index("]", i)
            demandes.append(("attribut", selecteur[i + 1:j], racine))
            i = j + 1
        elif c == ":":
            element = selecteur.startswith("::", i)
            nom = _NOM.match(selecteur, i + (2 if element else 1))
            i, racine = nom.end(), racine or nom.group(0) == "root"
            if i < len(selecteur) and selecteur[i] == "(":
                j = _parenthese(selecteur, i)
                if nom.group(0) in ("is", "where", "has"):
                    demandes.append(("un de", tuple(_separer(selecteur[i + 1:j]))))
                i = j + 1
        elif c.isalpha():
            nom = _NOM.match(selecteur, i)
            demandes.append(("balise", nom.group(0).lower()))
            i, racine = nom.end(), nom.group(0) == "html"
        else:   # un espace, « > », « + », « ~ », « * » : le compose suivant commence
            racine = False
            i += 1
    return tuple(demandes)


def _parenthese(texte: str, i: int) -> int:
    profondeur = 0
    while True:
        if texte[i] in "\"'":
            i = _CHAINES.match(texte, i).end()
            continue
        profondeur += {"(": 1, ")": -1}.get(texte[i], 0)
        if profondeur == 0:
            return i
        i += 1


# --- Ecrire la feuille de la page -----------------------------------------------------------------------------------------------

def reduire(css: str, page: Page) -> str:
    """Les regles de la feuille qui peuvent jouer dans la page, dans leur ordre."""
    def garder(noeuds: tuple) -> list[tuple]:
        gardes = []
        for sorte, *reste in noeuds:
            if sorte == "regle":
                selecteurs = [s for s in reste[0] if peut_jouer(s, page)]
                if selecteurs:
                    gardes.append((sorte, ",".join(selecteurs), reste[1]))
            elif sorte == "groupe":
                dedans = garder(reste[1])
                if dedans:
                    gardes.append((sorte, reste[0], dedans))
            else:
                gardes.append((sorte, *reste))
        return gardes

    def ecrire(noeuds: list[tuple], a_part) -> str:
        """`a_part(entete, corps)` dit si une police, une animation ou une propriete reste."""
        texte = []
        for sorte, tete, *corps in noeuds:
            if sorte == "brut":
                texte.append(tete)
            elif sorte == "groupe":
                dedans = ecrire(corps[0], a_part)
                texte.append(f"{tete}{{{dedans}}}" if dedans else "")
            elif sorte == "regle" or a_part(tete, corps[0]):
                texte.append(f"{tete}{{{corps[0]}}}")
        return "".join(texte)

    gardees = _sans_variables_mortes(garder(lire(css)), page.variables)
    regles = ecrire(gardees, lambda tete, corps: False)

    def nommee(tete: str, corps: str) -> bool:
        """Une police, une animation ou une propriete n'a de sens que si une regle gardee la nomme."""
        if tete.startswith("@font-face"):
            return re.search(r"font-family:\s*([^;]+)", corps).group(1).strip("\"' ") in regles
        nom = re.match(r"@(?:-webkit-)?(?:keyframes|property)\s+([\w-]+)", tete)
        return nom is None or nom.group(1) in regles

    return ecrire(gardees, nommee)


@lru_cache(maxsize=None)
def _declarations(corps: str) -> tuple:
    """Chaque declaration d'une regle : son texte, la variable qu'elle definit (ou rien), les variables qu'elle lit."""
    morceaux, i = [], 0
    while i < len(corps):
        j = _jusqu_a(corps, i, ";")
        if j > i:
            morceaux.append(_variables(corps[i:j]))
        i = j + 1
    return tuple(morceaux)


@lru_cache(maxsize=None)
def _variables(texte: str) -> tuple[str, str, frozenset[str]]:
    definie = re.match(r"\s*(--[\w-]+)\s*:", texte)
    return texte, definie.group(1) if definie else "", frozenset(re.findall(r"var\(\s*(--[\w-]+)", texte))


def _sans_variables_mortes(noeuds: list[tuple], posees: set[str]) -> list[tuple]:
    """Une variable que plus rien ne lit (ni une regle gardee, ni la page, ni un script) s'en va, et les polices qu'elle
    seule nommait avec elle."""
    lues, vues = set(posees), set()
    definitions: dict[str, set[str]] = {}

    def reunir(ns: list[tuple]) -> None:
        for sorte, _, *reste in ns:
            if sorte == "groupe":
                reunir(reste[0])
            elif reste and "--" in reste[0]:
                for _, definie, noms in _declarations(reste[0]) if sorte == "regle" else (_variables(reste[0]),):
                    if definie:
                        definitions.setdefault(definie, set()).update(noms)
                    else:
                        lues.update(noms)

    reunir(noeuds)
    while lues - vues:   # une variable lue en lit parfois une autre
        nom = (lues - vues).pop()
        vues.add(nom)
        lues |= definitions.get(nom, set())

    def filtrer(ns: list[tuple]) -> list[tuple]:
        gardes = []
        for sorte, tete, *reste in ns:
            if sorte == "groupe":
                dedans = filtrer(reste[0])
                if dedans:
                    gardes.append((sorte, tete, dedans))
            elif sorte == "regle" and "--" in reste[0]:
                vivantes = [texte for texte, definie, _ in _declarations(reste[0]) if not definie or definie in lues]
                if vivantes:
                    gardes.append((sorte, tete, ";".join(vivantes)))
            else:
                gardes.append((sorte, tete, *reste))
        return gardes

    return filtrer(noeuds)


def poser(page_html: str, css: str, script) -> str:
    """Remplace l'appel a site.css par les regles de la page. `script(src)` rend le texte d'un script du site."""
    lien = LIEN.search(page_html)
    if not lien:
        return page_html
    feuille = reduire(css, Page(page_html, script))
    dossier = lien.group(1)

    def adresse(m: re.Match) -> str:
        """Dans la page, une image de la feuille se cherche depuis le dossier des fichiers du site."""
        cible = m.group(1).strip("\"'")
        return m.group(0) if re.match(r"data:|/|#|https?:", cible) else f"url({dossier}{cible.removeprefix('../assets/')})"

    feuille = re.sub(r"url\(\s*(\"(?:[^\"\\]|\\.)*\"|'(?:[^'\\]|\\.)*'|[^)\"']*)\s*\)", adresse, feuille)
    return page_html[:lien.start()] + "<style>" + feuille.replace("</", "<\\/") + "</style>" + page_html[lien.end():]
