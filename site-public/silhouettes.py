"""Les images du site, dans le style Silhouette de Rewayah Academy (valide par le directeur le 04/11/2026 pour les publications ;
regles : competence « style-silhouette-rewayah » et chapitre « Publications » du design system).

Chaque image est un dessin vectoriel produit a la construction et pose dans la page : aucun rendu, aucune photo, aucun visage,
aucune requete de plus. Les pieces sont celles de la bibliotheque officielle (memes traces, memes proportions), posees par les
memes primitives : une personne est une arche a l'encre, un bras un trait arrondi, une femme porte deux bracelets, le livre est
toujours sur un pupitre ou tenu, et Bab (« la porte », la petite arche a fente blanche) est toujours la plus petite arche de
l'image, une seule fois.

Un dessin = une fonction decoree par @scene(identifiant, largeur, hauteur). « controler » relit chaque dessin et refuse ce que le
style interdit (tests/test_silhouettes.py) : c'est le controle outille de la section H de la competence.

Une vraie capture de l'application se pose dans un dessin par « capture » : le dessin n'en trace que le cadre et rend sa place ;
le fichier (content/images.json, « captures ») existe dans les trois langues de l'application. Jamais d'ecran invente.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass, field
from typing import Callable

ENCRE = "#110E20"
BLANC = "#FFFFFF"
VIOLET, LAVANDE, PROFOND = "#8652E6", "#DCCAFD", "#4E2983"
ECRAN = "#6538E4"
# L'ombre au sol est plate et suit l'aplat (jamais un degrade, jamais un flou).
OMBRES = {VIOLET: "#6538E4", LAVANDE: "#C9AEFF", PROFOND: "#3A1F63"}
# Tout ce qu'une image a le droit d'employer (le controle refuse le reste).
COULEURS = {ENCRE, BLANC, VIOLET, LAVANDE, PROFOND, *OMBRES.values()}
ECART = 28   # deux pieces collees font penser a une tache d'encre (regle du style : 35 px sur une image de 1080)


@dataclass
class Dessin:
    """Un dessin en cours : ses traces, et la liste de ce qui y est pose, pour le controle."""
    largeur: int
    hauteur: int
    fond: str = LAVANDE
    traces: list[str] = field(default_factory=list)
    arches: list[dict] = field(default_factory=list)
    livres: list[dict] = field(default_factory=list)
    captures: list[dict] = field(default_factory=list)
    miroir: bool = False   # page arabe : le dessin se lit de droite a gauche (dessiner)

    # --- Primitives (section G de la competence) -------------------------------------------------------------------
    def ajoute(self, trace: str) -> "Dessin":
        self.traces.append(trace)
        return self

    def fenetre(self, couleur: str, x: float = 0, y: float = 0, l: float | None = None, h: float | None = None) -> "Dessin":
        """La fenetre en arche, le motif de la marque ; un aplat, un seul par image."""
        l, h = self.largeur - x if l is None else l, self.hauteur - y if h is None else h
        r = l / 2
        self.fond = couleur
        return self.ajoute(f'<path data-fenetre="1" d="M{_n(x)} {_n(y + h)} V{_n(y + r)} A{_n(r)} {_n(r)} 0 0 1 {_n(x + l)} {_n(y + r)} V{_n(y + h)} Z" '
                           f'fill="{couleur}"/>')

    def cercle(self, couleur: str) -> "Dessin":
        """La fenetre ronde, reservee a la halqa."""
        r = min(self.largeur, self.hauteur) / 2
        self.fond = couleur
        return self.ajoute(f'<circle data-fenetre="1" cx="{_n(self.largeur / 2)}" cy="{_n(self.hauteur / 2)}" r="{_n(r)}" fill="{couleur}"/>')

    def aplat(self, couleur: str) -> "Dessin":
        """Un fond plein, que la page decoupe elle-meme en arche (haut de page qui deborde de l'ecran)."""
        self.fond = couleur
        return self.ajoute(f'<rect data-fenetre="1" width="{self.largeur}" height="{self.hauteur}" fill="{couleur}"/>')

    def arcade(self, couleur: str, arches: int, haut: float = 0) -> "Dessin":
        """Des arches qui se suivent, d'un seul trait et d'un seul aplat : une personne sous chacune."""
        l = self.largeur / arches
        r = l / 2
        self.fond = couleur
        tours = "".join(f"A{_n(r)} {_n(r)} 0 0 1 {_n(l * (i + 1))} {_n(haut + r)} " for i in range(arches))
        return self.ajoute(f'<path data-fenetre="1" d="M0 {_n(self.hauteur)} V{_n(haut + r)} {tours}V{_n(self.hauteur)} Z" fill="{couleur}"/>')

    def sur(self, couleur: str) -> "Dessin":
        """Aucune fenetre : le dessin est pose sur un aplat que la page peint deja."""
        self.fond = couleur
        return self

    def trait(self, d: str, epaisseur: float, couleur: str = ENCRE, pointille: str = "", extra: str = "") -> "Dessin":
        dash = f' stroke-dasharray="{pointille}"' if pointille else ""
        return self.ajoute(f'<path d="{d}" fill="none" stroke="{couleur}" stroke-width="{_n(epaisseur)}" stroke-linecap="round" '
                           f'stroke-linejoin="round"{dash}{extra}/>')

    def arche(self, cx: float, sol: float, l: float, h: float, rot: float = 0, bras: tuple[str, ...] = (), femme: bool = False,
              bab: bool = False, saut: float = 0, ecrase: tuple[float, float] = (1, 1), groupe: str = "", geste: str = "") -> "Dessin":
        """Une personne. bras : des chemins dans le repere de l'arche (origine au milieu de sa base, y vers le haut negatif).
        groupe : deux arches du meme groupe ont le droit de se toucher (une main posee, un livre qui passe)."""
        corps = f'<path d="{chemin_arche(l, h)}" fill="{ENCRE}"/>'
        if bab:   # la fente est la porte du logo : elle ne se retourne jamais, meme quand le dessin se retourne
            corps += f'<path d="{fente(l, h)}" fill="{BLANC}"{RETOURNE if self.miroir else ""}/>'
        epaisseur = l * .13
        if femme and not bras:   # une femme a toujours un bras visible : c'est la que se lisent ses bracelets
            bras = (f"M{_n(l * .46)} {_n(-h * .56)} Q{_n(l * .74)} {_n(-h * .46)} {_n(l * .62)} {_n(-h * .30)}",)
        for i, b in enumerate(bras):
            trace = (f'<path d="{b}" fill="none" stroke="{ENCRE}" stroke-width="{_n(epaisseur)}" stroke-linecap="round" '
                     'stroke-linejoin="round"/>')
            if femme and i == 0:
                trace += bracelets(b, epaisseur)
            corps += f'<g class="bras">{trace}</g>' if bab else trace
        ombre = ""
        if saut:
            ombre = (f'<ellipse data-ombre="1" cx="{_n(cx)}" cy="{_n(sol + 4)}" rx="{_n(l * .38)}" ry="{_n(l * .08)}" '
                     f'fill="{OMBRES[self.fond]}"/>')
        echelle = "" if ecrase == (1, 1) else f" scale({ecrase[0]} {ecrase[1]})"
        rotation = f" rotate({_n(rot)})" if rot else ""
        self.arches.append({"cx": cx, "sol": sol - saut, "l": l * ecrase[0], "h": h * ecrase[1], "rot": rot, "bab": bab, "ecrase": ecrase,
                            "femme": femme, "bras": bras, "groupe": groupe, "l0": l, "h0": h, "epaisseur": epaisseur, "geste": geste})
        # « piece » et son rang : a l'entree, les silhouettes se levent l'une apres l'autre (styles/site.css).
        rang = min(len(self.arches) - 1, 5)
        rang = f' style="--i:{rang}"' if rang else ""
        classe = ' class="bab"' if bab else ""
        return self.ajoute(f'<g class="piece"{rang}>{ombre}<g{classe} '
                           f'transform="translate({_n(cx)} {_n(sol - saut)}){rotation}{echelle}">{corps}</g></g>')

    def bab(self, cx: float, sol: float, l: float, geste: str = "bras-leve", sens: int = 1, saut: float = 0, groupe: str = "") -> "Dessin":
        """Bab, proportion 4 x 7, toujours en mouvement. sens = -1 : il se tourne de l'autre cote (la fente reste a droite)."""
        h, k = l * 7 / 4, l / 120
        c = lambda *pts: " ".join(f"{_n(p * k)}" for p in pts)
        bras: tuple[str, ...] = ()
        rot, ecrase = 0.0, (1.0, 1.0)
        if geste == "bras-leve":
            rot, bras = -6 * sens, (f"M{c(50 * sens, -140)} Q{c(100 * sens, -228, 84 * sens, -296)}",)
        elif geste == "deux-bras":
            rot, bras = 3 * sens, (f"M{c(50, -140)} Q{c(100, -228, 84, -296)}", f"M{c(-50, -140)} Q{c(-100, -228, -84, -296)}")
        elif geste == "montre":
            rot, bras = -4 * sens, (f"M{c(52 * sens, -134)} Q{c(140 * sens, -150, 196 * sens, -152)}",)
        elif geste == "applaudit":
            rot, bras = -4 * sens, (f"M{c(52 * sens, -124)} Q{c(96 * sens, -140, 126 * sens, -118)}", f"M{c(52 * sens, -90)} Q{c(96 * sens, -78, 126 * sens, -110)}")
        elif geste == "tient":
            rot, bras = -4 * sens, (f"M{c(52 * sens, -120)} Q{c(120 * sens, -116, 180 * sens, -134)}",)
            x, y = _tourne(200 * k * sens, -160 * k, rot)
            self.arche(cx, sol, l, h, rot, bras, bab=True, saut=saut, ecrase=ecrase, groupe=groupe, geste=geste)
            return self.livre_tenu(cx + x, sol - saut + y, .75 * k, -10 * sens)
        elif geste == "ecoute":
            rot, bras = 14 * sens, (f"M{c(52 * sens, -138)} Q{c(96 * sens, -160, 104 * sens, -128)}",)
        elif geste == "saut":
            rot = -14 * sens
        elif geste == "suspendu":
            rot, bras = 6 * sens, (f"M{c(-8, -200)} Q{c(-6, -226, -10, -240)}",)
        elif geste == "elan":
            rot, ecrase, bras = 20 * sens, (1.132, .78), (f"M{c(-55 * sens, -70)} Q{c(-110 * sens, -52, -132 * sens, -16)}",)
            for dy, dx in ((120, 170), (90, 152), (60, 134)):
                self.trait(f"M{_n(cx - sens * 80 * k)} {_n(sol - dy * k)} L{_n(cx - sens * dx * k)} {_n(sol - dy * k)}", 9 * k)
        elif geste == "dort":
            rot, ecrase = -24 * sens, (1.147, .76)
        elif geste == "assis":
            ecrase = (1.043, .92)
        else:
            raise ValueError(f"Bab : geste inconnu « {geste} »")
        return self.arche(cx, sol, l, h, rot, bras, bab=True, saut=saut, ecrase=ecrase, groupe=groupe, geste=geste)

    def trace_de_saut(self, x0: float, y0: float, cx: float, cy: float, x1: float, y1: float, e: float = 9) -> "Dessin":
        return self.trait(f"M{_n(x0)} {_n(y0)} Q{_n(cx)} {_n(cy)} {_n(x1)} {_n(y1)}", e, pointille=f"0.1 {_n(e * 2.7)}")

    def pupitre(self, cx: float, sol: float, s: float = .9, rot: float = -6, ferme: bool = False) -> "Dessin":
        """Le Coran, toujours sur son pupitre."""
        self.trait(f"M{_n(cx - 47 * s)} {_n(sol)} L{_n(cx + 47 * s)} {_n(sol - 142 * s)} M{_n(cx + 47 * s)} {_n(sol)} "
                   f"L{_n(cx - 47 * s)} {_n(sol - 142 * s)}", 14 * s)
        self.livres.append({"cx": cx, "cy": sol - 124 * s, "s": s, "porte": True})
        if ferme:
            return self.ajoute(f'<rect x="{_n(cx - 52 * s)}" y="{_n(sol - 164 * s)}" width="{_n(104 * s)}" height="{_n(26 * s)}" '
                               f'rx="{_n(5 * s)}" fill="{BLANC}" transform="rotate({_n(rot)} {_n(cx)} {_n(sol - 142 * s)})"/>')
        return self.ajoute(livre(cx, sol - 124 * s, s, rot))

    def livre_tenu(self, cx: float, cy: float, s: float, rot: float = -6) -> "Dessin":
        """Le livre passe d'une main a l'autre : il touche un bras (le controle le verifie), jamais par terre."""
        self.livres.append({"cx": cx, "cy": cy, "s": s, "porte": False})
        return self.ajoute(livre(cx, cy, s, rot))

    def ondes(self, x: float, y: float, r: float = 38, sens: int = 1, n: int = 3) -> "Dessin":
        for i in range(n):
            rr = r + i * r * .58
            xx = x + sens * i * r * .58
            self.trait(f"M{_n(xx)} {_n(y - rr * .92)} A{_n(rr)} {_n(rr)} 0 0 {1 if sens > 0 else 0} {_n(xx)} {_n(y + rr * .92)}", r * .21)
        return self

    def eclats(self, cx: float, cy: float, r: float = 40, vers: float = -90) -> "Dessin":
        for a in (-40, 0, 40):
            a = math.radians(a + vers)
            self.trait(f"M{_n(cx + r * .55 * math.cos(a))} {_n(cy + r * .55 * math.sin(a))} "
                       f"L{_n(cx + r * 1.25 * math.cos(a))} {_n(cy + r * 1.25 * math.sin(a))}", r * .22)
        return self

    def sommeil(self, x: float, y: float, c: float = 30) -> "Dessin":
        for dx, dy, k in ((0, 0, 1), (c * 1.4, c * 1.4, .68)):
            a, b, l = x - dx, y - dy, c * k
            if self.miroir:   # un « z » retourne n'est plus une lettre
                a, l = a + l, -l
            self.trait(f"M{_n(a)} {_n(b)} H{_n(a + l)} L{_n(a)} {_n(b + abs(l))} H{_n(a + l)}", c * .24 * (k + .15))
        return self

    def place_libre(self, cx: float, sol: float, l: float, h: float) -> "Dessin":
        """Une arche en pointilles : la place qui attend quelqu'un."""
        return self.ajoute(f'<g transform="translate({_n(cx)} {_n(sol)})"><path d="{chemin_arche(l, h)}" fill="none" stroke="{ENCRE}" '
                           f'stroke-width="{_n(max(8, l * .06))}" stroke-linecap="round" stroke-dasharray="0.1 {_n(max(19, l * .14))}"/></g>')

    def porte(self, cx: float, sol: float, l: float, h: float, ouverte: bool = True) -> "Dessin":
        """La grande porte, et la lumiere qui en sort."""
        r = l / 2
        self.ajoute(f'<path d="M{_n(cx - r)} {_n(sol)} V{_n(sol - h + r)} A{_n(r)} {_n(r)} 0 0 1 {_n(cx + r)} {_n(sol - h + r)} '
                    f'V{_n(sol)} Z" fill="{ENCRE}"/>')
        if ouverte:
            g, d, haut = cx - l * .227, cx + l * .364, sol - h + r
            self.ajoute(f'<path d="M{_n(g)} {_n(haut)} H{_n(d)} V{_n(sol - h * .042)} L{_n(d + l * .455)} {_n(sol + h * .158)} '
                        f'H{_n(g - l * .364)} L{_n(g)} {_n(sol - h * .042)} Z" fill="{BLANC}"/>')
        else:
            self.ajoute(f'<rect x="{_n(cx + l * .236)}" y="{_n(sol - h + r)}" width="{_n(l * .127)}" height="{_n((h - r) * .94)}" fill="{BLANC}"/>')
        return self

    # --- Les appareils, et la vraie application dedans --------------------------------------------------------------
    def capture(self, nom: str, x: float, y: float, l: float, h: float, rayon: float = 0, ile: bool = False) -> "Dessin":
        """La place d'une vraie capture de l'application : la page la pose par-dessus le dessin."""
        self.captures.append({"nom": nom, "x": x, "y": y, "l": l, "h": h, "rayon": rayon, "ile": ile})
        return self

    def telephone(self, x: float, y: float, l: float, nom: str = "", ratio: float = 844 / 390) -> tuple[float, float, float, float]:
        """Un telephone dont l'ecran montre une vraie capture (bord 3,4 %, rayon 15 %, comme sur les affiches validees)."""
        b = l * .034
        lh, hh = l - 2 * b, (l - 2 * b) * ratio
        self.ajoute(f'<rect x="{_n(x)}" y="{_n(y)}" width="{_n(l)}" height="{_n(hh + 2 * b)}" rx="{_n(l * .15)}" fill="{ENCRE}"/>')
        if nom:
            self.capture(nom, x + b, y + b, lh, hh, l * .15 - b, ile=True)
        else:
            self.ajoute(f'<rect x="{_n(x + b)}" y="{_n(y + b)}" width="{_n(lh)}" height="{_n(hh)}" rx="{_n(l * .15 - b)}" fill="{ECRAN}"/>')
        return x + b, y + b, x + b + lh, y + b + hh

    def portable(self, cx: float, sol: float, l: float, nom: str = "", ratio: float = 800 / 1280) -> tuple[float, float, float, float]:
        """L'ordinateur ouvert de la bibliotheque, a l'ecran assez grand pour une vraie capture ; sol = le bas du clavier."""
        k = l / 480
        b = 14 * k
        le, he = 400 * k, 400 * k * ratio
        x, y = cx - le / 2, sol - 40 * k - he - b
        self.ajoute(f'<rect x="{_n(x - b)}" y="{_n(y - b)}" width="{_n(le + 2 * b)}" height="{_n(he + 2 * b)}" rx="{_n(18 * k)}" fill="{ENCRE}"/>'
                    f'<path d="M{_n(cx - 210 * k)} {_n(sol - 26 * k)} H{_n(cx + 210 * k)} L{_n(cx + 240 * k)} {_n(sol)} H{_n(cx - 240 * k)} Z" fill="{ENCRE}"/>')
        if nom:
            self.capture(nom, x, y, le, he, 6 * k)
        else:
            self.ajoute(f'<rect x="{_n(x)}" y="{_n(y)}" width="{_n(le)}" height="{_n(he)}" rx="{_n(6 * k)}" fill="{ECRAN}"/>')
        return x, y, x + le, y + he

    def carte(self, nom: str, x: float, y: float, l: float, h: float, marge: float = 20, rayon: float = 30, ombre: float = 14) -> "Dessin":
        """Un morceau de capture agrandi, sur sa carte (affiches validees : coins 30, ombre plate 14)."""
        self.ajoute(f'<rect data-ombre="1" x="{_n(x + ombre)}" y="{_n(y + ombre)}" width="{_n(l)}" height="{_n(h)}" rx="{_n(rayon)}" fill="{OMBRES[self.fond]}"/>'
                    f'<rect data-carte="1" x="{_n(x)}" y="{_n(y)}" width="{_n(l)}" height="{_n(h)}" rx="{_n(rayon)}" fill="{FOND_APP}"/>')
        return self.capture(nom, x + marge, y + marge, l - 2 * marge, h - 2 * marge, max(0, rayon - marge))

    # --- Lieux et objets de la bibliotheque -------------------------------------------------------------------------
    def maison(self, cx: float, sol: float, l: float, h: float, e: float = 18) -> "Dessin":
        return self.trait(f"M{_n(cx - l / 2)} {_n(sol)} V{_n(sol - h * .632)} L{_n(cx)} {_n(sol - h)} L{_n(cx + l / 2)} {_n(sol - h * .632)} V{_n(sol)}", e)

    def escalier(self, x: float, sol: float, marches: int, l: float, h: float) -> list[tuple[float, float]]:
        """L'escalier du programme ; rend le milieu de chaque marche."""
        d = f"M{_n(x)} {_n(sol)}"
        points = []
        for i in range(marches):
            y = sol - h * (i + 1)
            d += f" V{_n(y)} H{_n(x + l * (i + 1))}"
            points.append((x + l * (i + .5), y))
        self.ajoute(f'<path d="{d} V{_n(sol)} Z" fill="{ENCRE}"/>')
        return points

    def horloge(self, cx: float, cy: float, r: float, heure: float = 4, minute: float = 0) -> "Dessin":
        k = r / 220
        self.ajoute(f'<circle cx="{_n(cx)}" cy="{_n(cy)}" r="{_n(r)}" fill="none" stroke="{ENCRE}" stroke-width="{_n(20 * k)}"/>')
        for i in range(12):
            a = math.radians(i * 30)
            self.ajoute(f'<circle cx="{_n(cx + 186 * k * math.cos(a))}" cy="{_n(cy + 186 * k * math.sin(a))}" r="{_n(9 * k)}" fill="{ENCRE}"/>')
        for longueur, angle in ((150 * k, minute * 6), (125 * k, heure * 30)):
            a = math.radians(angle - 90)
            self.trait(f"M{_n(cx)} {_n(cy)} L{_n(cx + longueur * math.cos(a))} {_n(cy + longueur * math.sin(a))}", 18 * k)
        return self.ajoute(f'<circle cx="{_n(cx)}" cy="{_n(cy)}" r="{_n(18 * k)}" fill="{ENCRE}"/>')

    def semaine(self, x: float, y: float, pas: float, r: float, pleins: tuple[int, ...] = (0, 2, 5)) -> "Dessin":
        for i in range(7):
            cx = x + i * pas
            self.ajoute(f'<circle cx="{_n(cx)}" cy="{_n(y)}" r="{_n(r)}" fill="{ENCRE}"/>' if i in pleins else
                        f'<circle cx="{_n(cx)}" cy="{_n(y)}" r="{_n(r)}" fill="none" stroke="{ENCRE}" stroke-width="{_n(r * .24)}"/>')
        return self

    def bulle(self, x: float, y: float, l: float, h: float, points: bool = True, cote: int = 1) -> "Dessin":
        """La bulle de la bibliotheque : une question, une reponse."""
        e, r = l * .05, l * .13
        px = x + l * .2 if cote > 0 else x + l * .8
        self.trait(f"M{_n(x + r)} {_n(y)} H{_n(x + l - r)} Q{_n(x + l)} {_n(y)} {_n(x + l)} {_n(y + r)} V{_n(y + h - r)} "
                   f"Q{_n(x + l)} {_n(y + h)} {_n(x + l - r)} {_n(y + h)} "
                   + (f"H{_n(px + l * .16)} L{_n(px - l * .02)} {_n(y + h + l * .2)} L{_n(px)} {_n(y + h)} H{_n(x + r)} " if cote > 0 else
                      f"H{_n(px)} L{_n(px + l * .02)} {_n(y + h + l * .2)} L{_n(px - l * .16)} {_n(y + h)} H{_n(x + r)} ")
                   + f"Q{_n(x)} {_n(y + h)} {_n(x)} {_n(y + h - r)} V{_n(y + r)} Q{_n(x)} {_n(y)} {_n(x + r)} {_n(y)} Z", e)
        if points:
            for i in (-1, 0, 1):
                self.ajoute(f'<circle cx="{_n(x + l / 2 + i * l * .19)}" cy="{_n(y + h / 2)}" r="{_n(l * .045)}" fill="{ENCRE}"/>')
        return self

    def enveloppe(self, cx: float, cy: float, l: float, rot: float = 0) -> "Dessin":
        h, e = l * .68, l * .05
        t = f' transform="rotate({_n(rot)} {_n(cx)} {_n(cy)})"' if rot else ""
        return self.ajoute(f'<g{t}><rect x="{_n(cx - l / 2)}" y="{_n(cy - h / 2)}" width="{_n(l)}" height="{_n(h)}" rx="{_n(l * .06)}" '
                           f'fill="none" stroke="{ENCRE}" stroke-width="{_n(e)}"/><path d="M{_n(cx - l * .46)} {_n(cy - h * .42)} L{_n(cx)} {_n(cy + h * .1)} '
                           f'L{_n(cx + l * .46)} {_n(cy - h * .42)}" fill="none" stroke="{ENCRE}" stroke-width="{_n(e)}" stroke-linecap="round" stroke-linejoin="round"/></g>')

    def calendrier(self, cx: float, cy: float, l: float, pleins: tuple[int, ...] = (6,)) -> "Dessin":
        k = l / 340
        x, y = cx - 170 * k, cy - 175 * k
        self.ajoute(f'<rect x="{_n(x)}" y="{_n(y + 40 * k)}" width="{_n(340 * k)}" height="{_n(310 * k)}" rx="{_n(26 * k)}" fill="none" stroke="{ENCRE}" stroke-width="{_n(18 * k)}"/>'
                    f'<path d="M{_n(x)} {_n(y + 66 * k)} Q{_n(x)} {_n(y + 40 * k)} {_n(x + 26 * k)} {_n(y + 40 * k)} H{_n(x + 314 * k)} Q{_n(x + 340 * k)} {_n(y + 40 * k)} '
                    f'{_n(x + 340 * k)} {_n(y + 66 * k)} V{_n(y + 110 * k)} H{_n(x)} Z" fill="{ENCRE}"/>')
        self.trait(f"M{_n(x + 80 * k)} {_n(y)} V{_n(y + 66 * k)} M{_n(x + 260 * k)} {_n(y)} V{_n(y + 66 * k)}", 18 * k)
        for i in range(12):
            px, py = x + (74 + 64 * (i % 4)) * k, y + (170 + 58 * (i // 4)) * k
            self.ajoute(f'<rect x="{_n(px - 26 * k)}" y="{_n(py - 20 * k)}" width="{_n(52 * k)}" height="{_n(40 * k)}" rx="{_n(6 * k)}" fill="{ENCRE}"/>'
                        if i in pleins else f'<circle cx="{_n(px)}" cy="{_n(py)}" r="{_n(7 * k)}" fill="{ENCRE}"/>')
        return self

    def coche(self, x: float, y: float, l: float) -> "Dessin":
        return self.trait(f"M{_n(x)} {_n(y)} L{_n(x + l * .34)} {_n(y + l * .34)} L{_n(x + l)} {_n(y - l * .44)}", l * .17)

    def anneau(self, cx: float, cy: float, r: float, e: float) -> "Dessin":
        """Le rond d'un profil, comme dans l'application."""
        return self.ajoute(f'<circle cx="{_n(cx)}" cy="{_n(cy)}" r="{_n(r)}" fill="none" stroke="{ENCRE}" stroke-width="{_n(e)}"/>')

    def halqa(self, cx: float, cy: float, r: float) -> "Dessin":
        """La halqa vue du ciel : sept personnes et Bab autour du Coran, posees sur le cercle, tournees vers le centre."""
        k = r / 300
        for i in range(7):
            a = 180 + 45 * (i - 3)
            x, y = cx + r * math.sin(math.radians(a)) * 1.0, cy - r * math.cos(math.radians(a)) * 1.0
            self.arche(x, y, 96 * k, 150 * k, rot=a + 180)
        self.bab(cx, cy - r, 64 * k, "assis")
        self.arches[-1]["rot"] = 180
        self.traces[-1] = self.traces[-1].replace(") scale(", ") rotate(180) scale(")
        self.trait(f"M{_n(cx - 92 * k)} {_n(cy + 50 * k)} L{_n(cx + 92 * k)} {_n(cy - 50 * k)} M{_n(cx - 92 * k)} {_n(cy - 50 * k)} L{_n(cx + 92 * k)} {_n(cy + 50 * k)}", 15 * k)
        self.livres.append({"cx": cx, "cy": cy, "s": 1.05 * k, "porte": True, "vu_du_ciel": True})
        return self.ajoute(livre(cx, cy, 1.05 * k, 0))

    def livres_empiles(self, cx: float, sol: float, k: float, n: int = 6) -> float:
        """Une pile d'ouvrages ; rend la hauteur de son sommet (le Coran s'y pose sur un pupitre, tout en haut)."""
        for i in range(n):
            x = cx - 115 * k + (7 * k if i % 2 else -7 * k)
            self.ajoute(f'<rect x="{_n(x)}" y="{_n(sol - (34 + 40 * i) * k)}" width="{_n(230 * k)}" height="{_n(34 * k)}" rx="{_n(6 * k)}" fill="{ENCRE}"/>')
        return sol - (40 * n - 6) * k

    def mosquee(self, cx: float, sol: float, k: float = 1.0) -> "Dessin":
        x, y = cx - 310 * k, sol - 520 * k
        return self.ajoute(f'<g transform="translate({_n(x)} {_n(y)}) scale({_n(k)})">{MOSQUEE}</g>')

    def lune(self, cx: float, cy: float, r: float) -> "Dessin":
        """Le croissant : une lumiere, donc blanche."""
        return self.ajoute(f'<path d="M{_n(cx + r * .35)} {_n(cy - r * .94)} A{_n(r)} {_n(r)} 0 1 0 {_n(cx + r * .94)} {_n(cy + r * .35)} '
                           f'A{_n(r * .78)} {_n(r * .78)} 0 0 1 {_n(cx + r * .35)} {_n(cy - r * .94)} Z" fill="{BLANC}"/>')

    def guillemets(self, x: float, y: float, h: float, ferme: bool = False) -> "Dessin":
        """Les guillemets francais : une parole de parent, vraie et signee."""
        s = -1 if ferme else 1
        for i in (0, 1):
            a = x + i * h * .62 * s
            self.trait(f"M{_n(a + h * .46 * s)} {_n(y)} L{_n(a)} {_n(y + h / 2)} L{_n(a + h * .46 * s)} {_n(y + h)}", h * .15)
        return self

    # --- Sortie --------------------------------------------------------------------------------------------------------
    def svg(self, attributs: str = "") -> str:
        corps = "".join(self.traces)
        if self.miroir:
            corps = f'<g transform="translate({self.largeur} 0) scale(-1 1)">{corps}</g>'
        return f'<svg{attributs} viewBox="0 0 {self.largeur} {self.hauteur}" width="{self.largeur}" height="{self.hauteur}">{corps}</svg>'


RETOURNE = ' transform="scale(-1 1)"'

# Le fond des ecrans de l'application (jeton « toile » du theme clair) : la marge d'une carte de capture, et rien d'autre.
FOND_APP = "#F1EFF4"

# La mosquee de la bibliotheque officielle (mosquee.svg, version publiee), telle quelle.
MOSQUEE = (f'<path d="M140 520 L140 380 L400 380 L400 520 Z" fill="{ENCRE}"/><path d="M168 382 Q168 262 270 252 Q372 262 372 382 Z" fill="{ENCRE}"/>'
           f'<path d="M270 254 L270 214" fill="none" stroke="{ENCRE}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
           f'<circle cx="270" cy="206" r="10" fill="{ENCRE}"/><path d="M440 520 L440 230 L480 230 L480 520 Z" fill="{ENCRE}"/>'
           f'<path d="M432 232 L460 162 L488 232 Z" fill="{ENCRE}"/><path d="M428 300 L492 300 L492 316 L428 316 Z" fill="{ENCRE}"/>'
           f'<path d="M244 520 L244 462 Q270 430 296 462 L296 520 Z" fill="{BLANC}"/>')


def _n(v: float) -> str:
    t = f"{float(v):.1f}"
    t = t[:-2] if t.endswith(".0") else t
    return "0" if t == "-0" else t


def _tourne(x: float, y: float, degres: float) -> tuple[float, float]:
    a = math.radians(degres)
    return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)


def chemin_arche(l: float, h: float) -> str:
    r, t = l / 2, -(h - l / 2)
    return (f"M{_n(-r)} 0 C{_n(-r * 1.04)} {_n(t * .45)} {_n(-r)} {_n(t * .8)} {_n(-r)} {_n(t)} A{_n(r)} {_n(r)} 0 0 1 {_n(r)} {_n(t)} "
            f"C{_n(r)} {_n(t * .8)} {_n(r * 1.04)} {_n(t * .45)} {_n(r)} 0 Z")


def fente(l: float, h: float) -> str:
    """La porte entrouverte du logo : c'est elle qui fait Bab."""
    haut = (h - l / 2) * .92
    return (f"M{_n(l * .04)} {_n(-h * .07)} L{_n(l * .21)} {_n(-h * .10)} L{_n(l * .28)} {_n(-haut - h * .02)} L{_n(l * .11)} {_n(-haut)} Z")


def _courbe(bras: str) -> tuple[float, float, float, float, float, float]:
    x0, y0, cx, cy, x1, y1 = (float(v) for v in re.findall(r"-?\d+(?:\.\d+)?", bras)[:6])
    return x0, y0, cx, cy, x1, y1


def bracelets(bras: str, epaisseur: float) -> str:
    """Deux traits en travers du bras, lavande puis violet : le seul signe qui dit une femme."""
    x0, y0, cx, cy, x1, y1 = _courbe(bras)
    traits = ""
    for t, couleur in ((.70, LAVANDE), (.82, VIOLET)):
        x = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1
        y = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1
        dx, dy = 2 * (1 - t) * (cx - x0) + 2 * t * (x1 - cx), 2 * (1 - t) * (cy - y0) + 2 * t * (y1 - cy)
        n = math.hypot(dx, dy) or 1
        ux, uy, d = -dy / n, dx / n, epaisseur * .34
        traits += (f'<path d="M{_n(x + ux * d)} {_n(y + uy * d)} L{_n(x - ux * d)} {_n(y - uy * d)}" stroke="{couleur}" '
                   f'stroke-width="{_n(max(4, epaisseur * .40))}" stroke-linecap="butt" data-bracelet="1"/>')
    return traits


def livre(cx: float, cy: float, s: float, rot: float = -6) -> str:
    return (f'<g data-livre="1" transform="translate({_n(cx)} {_n(cy)}) rotate({_n(rot)}) scale({s:.3g})"><path d="M-74 -24 L-3 -10 L-3 26 L-74 12 Z" fill="{BLANC}"/>'
            f'<path d="M3 -10 L74 -24 L74 12 L3 26 Z" fill="{BLANC}"/></g>')


SCENES: dict[str, dict] = {}


def scene(ident: str, largeur: int, hauteur: int) -> Callable:
    def poser(fonction: Callable[[Dessin], None]) -> Callable:
        if ident in SCENES:
            raise ValueError(f"Deux dessins « {ident} »")
        SCENES[ident] = {"largeur": largeur, "hauteur": hauteur, "fonction": fonction}
        return fonction
    return poser


def dessiner(ident: str, miroir: bool = False) -> Dessin:
    """Le dessin ; miroir : pour une page arabe, ou l'on avance vers la gauche (la transmission, l'escalier, la semaine, le
    calendrier, un chemin). Les captures de l'application, deja en arabe, changent de place mais ne se retournent pas."""
    s = SCENES[ident]
    d = Dessin(s["largeur"], s["hauteur"], miroir=miroir)
    s["fonction"](d)
    if miroir:
        for c in d.captures:
            c["x"] = d.largeur - c["x"] - c["l"]
    return d


# --- Le controle outille (section H de la competence) -------------------------------------------------------------------
def _contour(a: dict) -> list[tuple[float, float]]:
    """Le bord d'une arche, dans le repere de l'image."""
    l, h, r = a["l0"], a["h0"], a["l0"] / 2
    pts = [(-r, -t * (h - r)) for t in (0, .25, .5, .75, 1)] + [(r, -t * (h - r)) for t in (0, .25, .5, .75, 1)]
    pts += [(-r + 2 * r * t / 8, 0) for t in range(9)]
    pts += [(r * math.cos(math.radians(d)), -(h - r) - r * math.sin(math.radians(d))) for d in range(0, 181, 12)]
    return [_place(a, x, y) for x, y in pts]


def _place(a: dict, x: float, y: float) -> tuple[float, float]:
    x, y = _tourne(x * a["ecrase"][0], y * a["ecrase"][1], a["rot"])
    return a["cx"] + x, a["sol"] + y


def _points_des_bras(a: dict) -> list[tuple[float, float]]:
    pts = []
    for b in a["bras"]:
        x0, y0, cx, cy, x1, y1 = _courbe(b)
        for i in range(3, 13):
            t = i / 12
            pts.append(_place(a, (1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1, (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1))
    return pts


def _ecart(a: dict, b: dict) -> float:
    """L'air entre deux personnes, bras compris."""
    corps = min(math.dist(p, q) for p in _contour(a) for q in _contour(b))
    for x, y in ((a, b), (b, a)):
        for p in _points_des_bras(x):
            corps = min(corps, min(math.dist(p, q) for q in _contour(y)) - x["epaisseur"] / 2)
    for p in _points_des_bras(a):
        for q in _points_des_bras(b):
            corps = min(corps, math.dist(p, q) - (a["epaisseur"] + b["epaisseur"]) / 2)
    return corps


def controler(ident: str) -> list[str]:
    return relire(dessiner(ident))


def relire(d: Dessin) -> list[str]:
    """Ce que le style interdit, relu sur le dessin lui-meme. Une liste vide : le dessin peut etre montre."""
    fautes: list[str] = []
    babs = [a for a in d.arches if a["bab"]]
    gens = [a for a in d.arches if not a["bab"]]
    if len(babs) != 1:
        fautes.append(f"{len(babs)} Bab au lieu d'un seul")
    for b in babs:
        if abs(b["h0"] / b["l0"] - 7 / 4) > .01:
            fautes.append("Bab n'est plus de proportion 4 x 7")
        for a in gens:
            if a["h0"] <= b["h0"] or a["l0"] <= b["l0"]:
                fautes.append(f"Bab ({b['l0']:.0f} x {b['h0']:.0f}) n'est pas la plus petite arche ({a['l0']:.0f} x {a['h0']:.0f})")
    for i, a in enumerate(d.arches):
        for b in d.arches[i + 1:]:
            if a["groupe"] and a["groupe"] == b["groupe"]:
                continue
            e = _ecart(a, b)
            if e < ECART:
                fautes.append(f"deux personnes trop proches ({e:.0f}) : x {a['cx']:.0f} et x {b['cx']:.0f}")
    for c in d.captures:   # rien ne passe devant une capture : ni devant un texte de l'application, ni devant une page du Coran
        for a in d.arches:
            for x, y in _contour(a) + (_points_des_bras(a) if not a["groupe"] == "porte-la-carte" else []):
                if c["x"] + 2 < x < c["x"] + c["l"] - 2 and c["y"] + 2 < y < c["y"] + c["h"] - 2:
                    fautes.append(f"une personne (x {a['cx']:.0f}) couvre la capture {c['nom']}")
                    break
    for livre_ in d.livres:
        demi = 74 * livre_["s"]
        if not livre_["porte"] and not any(math.hypot(max(0, abs(x - livre_["cx"]) - demi), y - livre_["cy"]) < 34 * livre_["s"] + a["epaisseur"]
                                           for a in d.arches for x, y in _points_des_bras(a)):
            fautes.append("un livre n'est ni sur un pupitre ni tenu")
        for b in babs:   # Bab n'est jamais sur le livre, ni au-dessus, ni devant
            if not livre_.get("vu_du_ciel") and abs(b["cx"] - livre_["cx"]) < demi * .8 and b["sol"] <= livre_["cy"] + 40 * livre_["s"]:
                fautes.append("Bab est au-dessus du livre")
    svg = d.svg()
    inconnues = set(re.findall(r"#[0-9A-Fa-f]{6}", svg)) - COULEURS - {FOND_APP}
    if inconnues:
        fautes.append(f"couleurs hors de la palette : {sorted(inconnues)}")
    if re.search(r"Gradient|filter|<image|<text", svg):
        fautes.append("degrade, filtre, image ou texte dans le dessin")
    if svg.count("data-bracelet") != 2 * sum(1 for a in d.arches if a["femme"]):
        fautes.append("une femme sans ses deux bracelets")
    if len({c for c in re.findall(r'data-fenetre="1"[^>]*fill="(#[0-9A-F]{6})"', svg)}) > 1:
        fautes.append("plus d'un aplat")
    return fautes
