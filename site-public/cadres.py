"""Les images du site : de vrais ecrans de l'application, poses sur l'arche de la marque, et rien d'autre.

Directeur, 24/12/2026, devant le premier ecran : « Les personnages abstraits ici ne sont pas adaptes. » Le site n'a donc plus
aucun personnage ni aucun objet dessine. Une image, c'est une fenetre en arche d'un seul aplat et, dedans, ce que l'application
montre vraiment : un telephone, un ordinateur, ou un morceau d'ecran agrandi sur sa carte. Elle dit la meme chose que le texte
qu'elle accompagne ; la ou aucun ecran ne le dit, il n'y a pas d'image (content/direction.json). Les photos des fondateurs restent.

Une image = une fonction decoree par @scene(identifiant, largeur, hauteur). Elle ne trace que des cadres : la page pose la capture
par-dessus (content/images.json, « captures » ; fichiers assets/app-*.webp), dans la langue de la page. ecran="tel" donne la
composition d'un telephone, quand celle d'un ordinateur y serait trop petite pour etre lue. « relire » refuse tout le reste
(tests/test_cadres.py)."""
from __future__ import annotations

import json
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

ENCRE = "#110E20"
BLANC = "#FFFFFF"
VIOLET, LAVANDE, PROFOND = "#8652E6", "#DCCAFD", "#4E2983"
# L'ombre d'une carte est plate et suit l'aplat (jamais un degrade, jamais un flou).
OMBRES = {VIOLET: "#6538E4", LAVANDE: "#C9AEFF", PROFOND: "#3A1F63"}
FOND_APP = "#F1EFF4"   # le fond des ecrans de l'application (jeton « toile ») : la marge d'une carte
COULEURS = {ENCRE, BLANC, FOND_APP, VIOLET, LAVANDE, PROFOND, *OMBRES.values()}
PIECES = ("fenetre", "appareil", "carte", "ombre")

CAPTURES: dict[str, dict] = json.loads((Path(__file__).resolve().parent / "content" / "images.json").read_text(encoding="utf-8"))["captures"]


@dataclass
class Cadre:
    """Une image en cours : ses cadres, et la place des captures."""
    largeur: int
    hauteur: int
    langue: str = "fr"
    miroir: bool = False   # page arabe : la composition se lit de droite a gauche, jamais la capture elle-meme
    fond: str = LAVANDE
    traces: list[str] = field(default_factory=list)
    captures: list[dict] = field(default_factory=list)

    def pose(self, piece: str, trace: str) -> "Cadre":
        self.traces.append(trace.replace("<path ", f'<path data-piece="{piece}" ').replace("<rect ", f'<rect data-piece="{piece}" '))
        return self

    def fenetre(self, couleur: str, x: float = 0, y: float = 0, l: float | None = None, h: float | None = None) -> "Cadre":
        """La fenetre en arche, le motif de la marque ; un aplat, un seul par image."""
        l, h = self.largeur - x if l is None else l, self.hauteur - y if h is None else h
        r = l / 2
        self.fond = couleur
        return self.pose("fenetre", f'<path d="M{_n(x)} {_n(y + h)} V{_n(y + r)} A{_n(r)} {_n(r)} 0 0 1 {_n(x + l)} {_n(y + r)} V{_n(y + h)} Z" fill="{couleur}"/>')

    def arcade(self, couleur: str, arches: int) -> "Cadre":
        """Des arches qui se suivent, d'un seul aplat : un ecran sous chacune."""
        l = self.largeur / arches
        r = l / 2
        self.fond = couleur
        tours = "".join(f"A{_n(r)} {_n(r)} 0 0 1 {_n(l * (i + 1))} {_n(r)} " for i in range(arches))
        return self.pose("fenetre", f'<path d="M0 {_n(self.hauteur)} V{_n(r)} {tours}V{_n(self.hauteur)} Z" fill="{couleur}"/>')

    def sur(self, couleur: str) -> "Cadre":
        """Aucune fenetre : l'image est posee sur un aplat que la page peint deja."""
        self.fond = couleur
        return self

    def proportion(self, nom: str) -> float:
        """Hauteur sur largeur d'une capture, dans la langue de la page : un texte arabe est souvent plus court."""
        l, h = CAPTURES[nom]["tailles"][self.langue]
        return h / l

    def haut(self, nom: str, l: float, marge: float = 20) -> float:
        """La hauteur d'une carte de largeur l."""
        return (l - 2 * marge) * self.proportion(nom) + 2 * marge

    def telephone(self, x: float, y: float, l: float, nom: str, bas: float | None = None, tour: int = 0) -> "Cadre":
        """Un telephone (bord 3,4 %, rayon 15 %, comme sur les affiches validees). bas : il sort du sol de l'arche, a cette hauteur.
        tour : quand plusieurs ecrans jouent dans une image, celui de cet ecran ; un seul geste a la fois."""
        b, r = l * .034, l * .15
        lh = l - 2 * b
        if bas is None:
            hh = lh * self.proportion(nom)
            self.pose("appareil", f'<rect x="{_n(x)}" y="{_n(y)}" width="{_n(l)}" height="{_n(hh + 2 * b)}" rx="{_n(r)}" fill="{ENCRE}"/>')
        else:
            hh = bas - y - b
            self.pose("appareil", f'<path d="M{_n(x)} {_n(bas)} V{_n(y + r)} A{_n(r)} {_n(r)} 0 0 1 {_n(x + r)} {_n(y)} H{_n(x + l - r)} '
                                  f'A{_n(r)} {_n(r)} 0 0 1 {_n(x + l)} {_n(y + r)} V{_n(bas)} Z" fill="{ENCRE}"/>')
        self.captures.append({"nom": nom, "x": x + b, "y": y + b, "l": lh, "h": hh, "rayon": r - b, "ile": True, "coupe": bas is not None, "tour": tour})
        return self

    def portable(self, cx: float, sol: float, l: float, nom: str) -> "Cadre":
        """Un ordinateur ouvert, vu de face ; sol = le bas du clavier."""
        k = l / 480
        b, le, socle = 13 * k, 400 * k, 15 * k
        he = le * self.proportion(nom)
        x, y = cx - le / 2, sol - socle - b - he
        r, c = 18 * k, 13 * k
        joint = sol - socle + 2 * k   # l'ecran entre dans le socle : bord a bord, un trait clair se verrait entre les deux
        self.pose("appareil", f'<path d="M{_n(x - b)} {_n(joint)} V{_n(y - b + r)} A{_n(r)} {_n(r)} 0 0 1 {_n(x - b + r)} {_n(y - b)} H{_n(x + le + b - r)} '
                              f'A{_n(r)} {_n(r)} 0 0 1 {_n(x + le + b)} {_n(y - b + r)} V{_n(joint)} Z" fill="{ENCRE}"/>'
                              f'<path d="M{_n(cx - l / 2)} {_n(sol - socle)} H{_n(cx + l / 2)} A{_n(c)} {_n(c)} 0 0 1 {_n(cx + l / 2 - c)} {_n(sol)} '
                              f'H{_n(cx - l / 2 + c)} A{_n(c)} {_n(c)} 0 0 1 {_n(cx - l / 2)} {_n(sol - socle)} Z" fill="{ENCRE}"/>')
        self.captures.append({"nom": nom, "x": x, "y": y, "l": le, "h": he, "rayon": 6 * k, "ile": False, "coupe": False, "tour": 0})
        return self

    def carte(self, nom: str, x: float, y: float, l: float, marge: float = 20, rayon: float = 34, ombre: float = 14, fond: str = FOND_APP,
              tour: int = 0) -> float:
        """Un morceau d'ecran agrandi, sur sa carte ; rend la hauteur de son bas. tour : voir telephone."""
        h = self.haut(nom, l, marge)
        self.pose("ombre", f'<rect x="{_n(x + ombre)}" y="{_n(y + ombre)}" width="{_n(l)}" height="{_n(h)}" rx="{_n(rayon)}" fill="{OMBRES[self.fond]}"/>')
        self.pose("carte", f'<rect x="{_n(x)}" y="{_n(y)}" width="{_n(l)}" height="{_n(h)}" rx="{_n(rayon)}" fill="{fond}"/>')
        self.captures.append({"nom": nom, "x": x + marge, "y": y + marge, "l": l - 2 * marge, "h": h - 2 * marge, "rayon": max(0, rayon - marge),
                              "ile": False, "coupe": False, "tour": tour})
        return y + h

    def svg(self) -> str:
        """Les cadres seuls : muets, c'est la capture qui porte le texte de remplacement."""
        corps = "".join(self.traces)
        if self.miroir:
            corps = f'<g transform="translate({self.largeur} 0) scale(-1 1)">{corps}</g>'
        return f'<svg aria-hidden="true" viewBox="0 0 {self.largeur} {self.hauteur}" width="{self.largeur}" height="{self.hauteur}">{corps}</svg>'


def _n(v: float) -> str:
    t = f"{float(v):.1f}"
    t = t[:-2] if t.endswith(".0") else t
    return "0" if t == "-0" else t


SCENES: dict[str, dict[str, dict]] = {}


def scene(ident: str, largeur: int, hauteur: int, ecran: str = "large") -> Callable:
    def poser(fonction: Callable[[Cadre], None]) -> Callable:
        variantes = SCENES.setdefault(ident, {})
        if ecran in variantes or ecran not in ("large", "tel"):
            raise ValueError(f"Image « {ident} » : composition « {ecran} » inconnue ou posee deux fois")
        variantes[ecran] = {"largeur": largeur, "hauteur": hauteur, "fonction": fonction}
        return fonction
    return poser


def dessiner(ident: str, langue: str = "fr", miroir: bool = False, ecran: str = "large") -> Cadre:
    s = SCENES[ident][ecran]
    d = Cadre(s["largeur"], s["hauteur"], langue=langue, miroir=miroir)
    s["fonction"](d)
    if miroir:
        for c in d.captures:
            c["x"] = d.largeur - c["x"] - c["l"]
    return d


def controler(ident: str, langue: str = "fr") -> list[str]:
    return [f"{ecran} : {faute}" for ecran in SCENES[ident] for faute in relire(dessiner(ident, langue, ecran=ecran))]


def relire(d: Cadre) -> list[str]:
    """Ce qu'une image du site n'a pas le droit d'etre, relu sur l'image elle-meme. Une liste vide : elle peut etre montree."""
    fautes: list[str] = []
    svg = d.svg()
    balises = re.findall(r"<(?!/|svg|g )[a-z]+[^>]*>", svg)
    if [b for b in balises if not re.match(r'<(path|rect) data-piece="(' + "|".join(PIECES) + ')"', b)]:
        fautes.append("un trace qui n'est ni une fenetre, ni un appareil, ni une carte : le site ne dessine ni personnage ni objet")
    if not d.captures:
        fautes.append("aucun ecran de l'application")
    if svg.count('data-piece="fenetre"') > 1:
        fautes.append("plus d'un aplat")
    inconnues = set(re.findall(r"#[0-9A-Fa-f]{3,8}", svg)) - COULEURS
    if inconnues:
        fautes.append(f"couleurs hors de la palette : {sorted(inconnues)}")
    if re.search(r"Gradient|filter|opacity|stroke", svg):
        fautes.append("degrade, flou, transparence ou trait")
    for i, c in enumerate(d.captures):
        if c["x"] < 0 or c["y"] < 0 or c["x"] + c["l"] > d.largeur or c["y"] + c["h"] > d.hauteur + .5:
            fautes.append(f"l'ecran {c['nom']} sort de l'image")
        manque = d.proportion(c["nom"]) - c["h"] / c["l"]
        if manque < -.01 or (manque > .01 and not c["coupe"]):   # plus haut que l'ecran, la page en couperait les cotes
            fautes.append(f"l'ecran {c['nom']} est deforme ou coupe")
        for autre in d.captures[i + 1:]:
            if min(c["x"] + c["l"], autre["x"] + autre["l"]) > max(c["x"], autre["x"]) and min(c["y"] + c["h"], autre["y"] + autre["h"]) > max(c["y"], autre["y"]):
                fautes.append(f"l'ecran {autre['nom']} couvre l'ecran {c['nom']}")
    return fautes


# --- Accueil -------------------------------------------------------------------------------------------------------------
@scene("accueil-telephone", 1000, 1180)
def _accueil_telephone(d: Cadre) -> None:
    """Le premier ecran : le telephone d'un parent, seul sous l'arche. La prochaine seance, la classe, l'enseignant, et le bouton."""
    d.fenetre(VIOLET, 40, 60, 920, 1120)
    d.telephone(217, 161, 566, "accueil", bas=1180)   # il sort du sol juste sous le bouton « Rejoindre »


@scene("accueil-telephone", 1000, 1655, ecran="tel")
def _accueil_telephone_tel(d: Cadre) -> None:
    d.fenetre(VIOLET, 0, 60, 1000, 1595)
    d.telephone(100, 215, 800, "accueil", bas=1655)


@scene("accueil-classe", 1240, 600)
def _accueil_classe(d: Cadre) -> None:
    """La petite classe : l'enseignant et trois eleves, a l'ecran d'un ordinateur."""
    d.sur(LAVANDE).portable(620, 594, 890, "salle")


@scene("accueil-classe", 800, 760, ecran="tel")
def _accueil_classe_tel(d: Cadre) -> None:
    d.sur(LAVANDE).carte("salle-telephone", 14, 10, 760)


@scene("accueil-famille", 800, 1000)
def _accueil_famille(d: Cadre) -> None:
    """Toute la famille dans un seul compte : les profils des enfants, et le chemin de l'un d'eux."""
    d.fenetre(VIOLET)
    bas = d.carte("profils-maryam", 140, 142, 520)
    d.carte("chemin", 40, bas + 44, 720, marge=36, fond=BLANC)


@scene("accueil-recitation", 800, 1000)
def _accueil_recitation(d: Cadre) -> None:
    """L'enseignant donne la parole a un eleve : « C'est a vous de reciter »."""
    d.fenetre(LAVANDE)
    d.carte("recitation", 40, 238, 720)


@scene("accueil-suivi", 800, 1000)
def _accueil_suivi(d: Cadre) -> None:
    """Le compte rendu de l'enseignant, apres la seance."""
    d.fenetre(PROFOND)
    d.carte("compte-rendu", 40, 254, 720)


# Les trois etapes : trois arches de plus en plus hautes, posees sur la meme ligne ; l'ordre se lit a leur taille.
@scene("accueil-horaire", 800, 860)
def _accueil_horaire(d: Cadre) -> None:
    d.fenetre(LAVANDE)
    d.carte("place", 100, 812 - d.haut("place", 600), 600)


@scene("accueil-demande", 800, 960)
def _accueil_demande(d: Cadre) -> None:
    d.fenetre(VIOLET)
    d.carte("demande", 60, 886 - d.haut("demande", 680, 28), 680, marge=28, fond=BLANC)


@scene("accueil-rejoindre", 800, 1060)
def _accueil_rejoindre(d: Cadre) -> None:
    d.fenetre(LAVANDE)
    d.carte("rejoindre", 100, 1000 - d.haut("rejoindre", 600), 600)


# --- Cours ----------------------------------------------------------------------------------------------------------------
@scene("cours-revision", 800, 1000)
def _cours_revision(d: Cadre) -> None:
    """Ce que l'eleve apprend : la Bibliotheque et les livres de sa classe. Le telephone sort du sol juste avant la barre du bas."""
    d.fenetre(VIOLET)
    d.telephone(160, 128, 480, "bibliotheque", bas=1000)


@scene("cours-revision", 800, 1224, ecran="tel")
def _cours_revision_tel(d: Cadre) -> None:
    d.fenetre(VIOLET)
    d.telephone(80, 62, 640, "bibliotheque", bas=1224)


@scene("cours-niveau", 800, 1000)
def _cours_niveau(d: Cadre) -> None:
    """Chacun commence la ou il en est : la question de l'inscription."""
    d.fenetre(LAVANDE)
    d.carte("question-niveau", 80, 940 - d.haut("question-niveau", 640), 640)


@scene("cours-salle", 1200, 700)
def _cours_salle(d: Cadre) -> None:
    """Une seance a l'ordinateur : l'enseignant donne la parole a un eleve."""
    d.fenetre(LAVANDE, 0, 40, 1200, 660)
    d.portable(600, 672, 760, "salle-parole")


@scene("cours-salle", 800, 1000, ecran="tel")
def _cours_salle_tel(d: Cadre) -> None:
    d.fenetre(LAVANDE)
    d.carte("recitation", 40, 238, 720)


@scene("cours-semaine", 1200, 760)
def _cours_semaine(d: Cadre) -> None:
    """Trois jours, puis une heure : les deux ecrans du choix."""
    d.arcade(VIOLET, 2)
    d.carte("jours", 50, 420 - d.haut("jours", 500) / 2, 500)
    d.carte("place", 650, 420 - d.haut("place", 500) / 2, 500, tour=1)


@scene("cours-semaine", 800, 1000, ecran="tel")
def _cours_semaine_tel(d: Cadre) -> None:
    d.fenetre(VIOLET)
    d.carte("jours", 50, 950 - d.haut("jours", 700), 700)


# --- Familles -------------------------------------------------------------------------------------------------------------
@scene("familles-telephones", 1000, 1000)
def _familles_telephones(d: Cadre) -> None:
    """Depuis son telephone, un parent suit la prochaine seance, puis lit le compte rendu."""
    d.sur(VIOLET)
    d.telephone(40, 100, 500, "accueil", bas=1000)
    d.telephone(566, 272, 412, "compte-rendu-page", bas=1000, tour=1)


@scene("familles-telephones", 1000, 1492, ecran="tel")
def _familles_telephones_tel(d: Cadre) -> None:
    d.sur(VIOLET)
    d.telephone(130, 160, 740, "accueil", bas=1492)


@scene("familles-seance", 800, 1000)
def _familles_seance(d: Cadre) -> None:
    """Le profil d'un enfant : sa classe, son enseignant, sa prochaine seance."""
    d.fenetre(LAVANDE)
    d.carte("rejoindre", 110, 948 - d.haut("rejoindre", 580), 580)


@scene("familles-suivi", 800, 1000)
def _familles_suivi(d: Cadre) -> None:
    d.fenetre(PROFOND)
    d.carte("compte-rendu", 40, 254, 720)


# --- Adultes et poular -------------------------------------------------------------------------------------------------------
@scene("adultes-telephones", 1000, 1000)
def _adultes_telephones(d: Cadre) -> None:
    """L'accueil d'un eleve adulte, et sa classe : d'autres adultes, cameras eteintes."""
    d.sur(VIOLET)
    d.telephone(22, 252, 412, "salle-adultes", bas=1000, tour=1)
    d.telephone(460, 78, 500, "accueil-adulte", bas=1000)   # assez haut pour que « Rejoindre », que le film touche, se voie en entier


@scene("adultes-telephones", 1000, 1525, ecran="tel")
def _adultes_telephones_tel(d: Cadre) -> None:
    d.sur(VIOLET)
    d.telephone(130, 160, 740, "accueil-adulte", bas=1525)


@scene("adultes-niveau", 800, 1000)
def _adultes_niveau(d: Cadre) -> None:
    """La question du niveau, posee a celui qui s'inscrit lui-meme."""
    d.fenetre(VIOLET)
    d.carte("question-niveau-moi", 80, 940 - d.haut("question-niveau-moi", 640), 640)


@scene("poular-langue", 1000, 1000)
def _poular_langue(d: Cadre) -> None:
    """La langue des explications : le poular est choisi."""
    d.sur(VIOLET)
    d.carte("langue-poular", 170, 90, 660)


@scene("poular-langue", 800, 1040, ecran="tel")
def _poular_langue_tel(d: Cadre) -> None:
    d.sur(VIOLET)
    d.carte("langue-poular", 80, 150, 640)


# --- Comment ca marche ---------------------------------------------------------------------------------------------------
@scene("etape-qui", 800, 1000)
def _etape_qui(d: Cadre) -> None:
    """La premiere question : pour soi, pour un enfant, pour plusieurs."""
    d.fenetre(LAVANDE)
    d.carte("pour-qui", 40, 590 - d.haut("pour-qui", 720) / 2, 720)


@scene("etape-reponse", 800, 1000)
def _etape_reponse(d: Cadre) -> None:
    """La direction lit la demande : la famille n'a rien a envoyer. Puis le compte s'ouvre : l'ecran entier, pas seulement sa carte."""
    d.fenetre(VIOLET)
    d.carte("attente", 60, 582 - d.haut("attente", 680) / 2, 680)


@scene("etape-places", 800, 1000)
def _etape_places(d: Cadre) -> None:
    """Les places publiees : on en choisit une."""
    d.fenetre(VIOLET)
    d.telephone(120, 130, 560, "places", bas=1000)


@scene("etape-classe", 800, 1000)
def _etape_classe(d: Cadre) -> None:
    """La classe est annoncee : l'enseignant, le jour, l'heure."""
    d.fenetre(LAVANDE)
    d.carte("classe", 40, 590 - d.haut("classe", 720) / 2, 720)


# --- Academie et recrutement ------------------------------------------------------------------------------------------------
@scene("academie-famille", 1200, 760)
def _academie_famille(d: Cadre) -> None:
    """L'espace familial : les profils et le travail d'un cote, le compte rendu de l'autre."""
    d.arcade(VIOLET, 2)
    bas = d.carte("profils", 100, 104, 400)
    d.carte("travail", 45, bas + 32, 510, fond=BLANC)
    d.carte("compte-rendu", 640, 166, 520, tour=1)


@scene("academie-famille", 800, 1000, ecran="tel")
def _academie_famille_tel(d: Cadre) -> None:
    d.fenetre(VIOLET)
    bas = d.carte("profils", 140, 142, 520)
    d.carte("travail", 40, bas + 44, 720, fond=BLANC)


@scene("recrutement-question", 800, 1000)
def _recrutement_question(d: Cadre) -> None:
    """La premiere question de l'application : apprendre, ou enseigner."""
    d.fenetre(LAVANDE)
    d.carte("apprendre-enseigner", 60, 930 - d.haut("apprendre-enseigner", 680), 680)
