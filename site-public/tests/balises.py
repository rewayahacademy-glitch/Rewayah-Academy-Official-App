"""Lire une balise d'une page construite avec l'analyseur HTML de Python, jamais avec une expression (24/12/2026).

Une expression comme « <script>(.*?)</script> » ne voit ni <SCRIPT>, ni « </script > », ni un attribut écrit dans un autre
ordre : le contrôle passerait au vert sans avoir rien lu. L'analyseur lit la balise comme un navigateur. Ces fonctions servent
aux éléments qui ne s'emboîtent pas (script, style)."""
from __future__ import annotations

from html.parser import HTMLParser


class _Elements(HTMLParser):
    """Chaque élément demandé, à sa place dans la page : ses attributs, son contenu brut, son début et sa fin."""

    def __init__(self, page: str, noms: tuple[str, ...]) -> None:
        super().__init__(convert_charrefs=False)
        self.page, self.noms = page, noms
        self.lignes = [0, *(i + 1 for i, c in enumerate(page) if c == "\n")]
        self.ouvert: tuple[str, dict[str, str | None], int, int] | None = None
        self.trouves: list[tuple[dict[str, str | None], str, int, int]] = []
        self.feed(page)
        self.close()

    def _ici(self) -> int:
        ligne, colonne = self.getpos()
        return self.lignes[ligne - 1] + colonne

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag in self.noms and self.ouvert is None:
            debut = self._ici()
            self.ouvert = (tag, dict(attrs), debut, debut + len(self.get_starttag_text() or ""))

    def handle_endtag(self, tag: str) -> None:
        if self.ouvert is not None and tag == self.ouvert[0]:
            _, attributs, debut, contenu = self.ouvert
            ici = self._ici()
            self.trouves.append((attributs, self.page[contenu:ici], debut, self.page.index(">", ici) + 1))
            self.ouvert = None


class _Texte(HTMLParser):
    """Le texte lu par une personne : ni script, ni style, ni commentaire ; chaque balise laisse le séparateur."""

    def __init__(self, page: str, separateur: str) -> None:
        super().__init__(convert_charrefs=True)
        self.separateur, self.muet = separateur, False
        self.morceaux: list[str] = []
        self.feed(page)
        self.close()

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.morceaux.append(self.separateur)
        self.muet = tag in ("script", "style")

    def handle_endtag(self, tag: str) -> None:
        self.morceaux.append(self.separateur)
        self.muet = False

    def handle_data(self, data: str) -> None:
        if not self.muet:
            self.morceaux.append(data)

    def handle_comment(self, data: str) -> None:
        self.morceaux.append(self.separateur)


def _choisis(page: str, noms: tuple[str, ...], voulus: dict[str, str]) -> list[tuple[dict[str, str | None], str, int, int]]:
    return [e for e in _Elements(page, noms).trouves if all(e[0].get(cle) == valeur for cle, valeur in voulus.items())]


def elements(page: str, nom: str, **voulus: str) -> list[tuple[dict[str, str | None], str]]:
    """Les attributs et le contenu brut de chaque <nom> qui porte ces attributs, dans l'ordre de la page."""
    return [(attributs, contenu) for attributs, contenu, _, _ in _choisis(page, (nom,), voulus)]


def contenus(page: str, nom: str, **voulus: str) -> list[str]:
    """Le contenu brut de chaque <nom> qui porte ces attributs, dans l'ordre de la page."""
    return [contenu for _, contenu in elements(page, nom, **voulus)]


def sans(page: str, *noms: str, **voulus: str) -> str:
    """La page telle quelle, où chacun de ces éléments est remplacé par une espace."""
    morceaux, suite = [], 0
    for _, _, debut, fin in _choisis(page, noms, voulus):
        morceaux.append(page[suite:debut])
        suite = fin
    return " ".join([*morceaux, page[suite:]])


def texte(page: str, separateur: str = " ") -> str:
    """Ce qu'une personne lit sur la page, caractères rendus (« &amp; » devient « & »)."""
    return "".join(_Texte(page, separateur).morceaux)
