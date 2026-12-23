"""Les dessins du site, un par emplacement (content/images.json dit ce que chacun montre, dans les cinq langues).

Composition (style Silhouette) : un aplat, trois pieces au plus (des personnes, un objet ou un lieu, Bab), de l'air entre elles, et
un geste de Bab different d'une image a la suivante dans la meme page. Bab est toujours celui qui apprend, jamais l'enseignant."""
from __future__ import annotations

from silhouettes import LAVANDE, PROFOND, VIOLET, Dessin, scene

SOL = 940   # le sol des fenetres de 800 x 1000


# --- Accueil -------------------------------------------------------------------------------------------------------------
@scene("accueil-porte", 1000, 1180)
def _accueil_porte(d: Dessin) -> None:
    """Une mere et son enfant ouvrent l'application : la salle de l'enfant vient d'ouvrir."""
    d.fenetre(VIOLET, 40, 60, 920, 1120)
    d.arche(200, 1116, 230, 610, rot=3, femme=True, bras=("M98 -370 Q196 -420 222 -500",))
    d.arche(438, 1116, 136, 286, rot=3, bras=("M56 -178 Q84 -206 80 -266",))
    d.telephone(562, 242, 386, "accueil")
    d.bab(755, 242, 84, "deux-bras")


@scene("accueil-classe", 1240, 600)
def _accueil_classe(d: Dessin) -> None:
    """La petite classe : un enseignant, cinq eleves, chacun devant son pupitre."""
    d.sur(LAVANDE)
    d.arche(110, 560, 104, 200, rot=3)
    d.pupitre(214, 560, .62)
    d.arche(338, 560, 122, 250, rot=3)
    d.pupitre(456, 560, .7)
    d.arche(640, 560, 200, 470, rot=-3, bras=("M-90 -285 Q-168 -300 -196 -372",))
    d.pupitre(822, 560, .7, rot=6)
    d.arche(938, 560, 118, 236, rot=-3)
    d.pupitre(1044, 560, .58, rot=6)
    d.bab(1144, 560, 78, "bras-leve", sens=-1)


@scene("foyer", 800, 1000)
def _foyer(d: Dessin) -> None:
    """Toute la famille au meme endroit : les profils des enfants, tels que l'application les montre."""
    d.fenetre(VIOLET)
    d.carte("profils", 96, 228, 608, 329)
    d.arche(140, SOL, 140, 320, rot=1, bras=("M-60 -200 Q-88 -222 -90 -268",))
    d.arche(314, SOL, 126, 282, rot=1, femme=True, bras=("M53 -172 Q84 -194 84 -238",))
    d.arche(490, SOL, 94, 190)
    d.arche(608, SOL, 82, 162)
    d.bab(728, SOL, 60, "saut", saut=56)


@scene("ecoute", 800, 1000)
def _ecoute(d: Dessin) -> None:
    """L'eleve recite, le doigt sur la ligne ; l'enseignant ecoute, penche vers le livre, et corrige."""
    d.fenetre(LAVANDE)
    d.arche(600, SOL, 250, 610, rot=-8, bras=("M-110 -330 Q-184 -330 -196 -246",))
    d.pupitre(372, SOL, 1.1)
    d.bab(122, SOL, 122, "montre")
    d.ondes(206, 640, 30)


@scene("suivi", 800, 1000)
def _suivi(d: Dessin) -> None:
    """Le compte rendu de l'enseignant arrive entre les mains de la famille."""
    d.fenetre(PROFOND)
    d.arche(262, 950, 176, 300, rot=-3, femme=True, groupe="porte-la-carte", bras=("M78 -186 Q134 -240 126 -322",))
    d.bab(566, 950, 96, "deux-bras", saut=78, groupe="porte-la-carte")
    d.carte("compte-rendu", 130, 142, 540, 493)


@scene("horaire", 800, 1000)
def _horaire(d: Dessin) -> None:
    """Un horaire fixe : dix-huit heures, toujours. Bab se tient suspendu a l'horloge."""
    d.fenetre(LAVANDE)
    d.horloge(400, 440, 250, heure=6, minute=0)
    d.bab(410, 924, 112, "suspendu")


@scene("composer", 800, 1000)
def _composer(d: Dessin) -> None:
    """La classe se compose : l'enseignant, des eleves, et Bab qui saute dans la place qui l'attendait."""
    d.fenetre(VIOLET)
    d.arche(660, SOL, 196, 540, rot=-4, bras=("M-86 -330 Q-140 -350 -154 -424",))
    d.arche(86, SOL, 108, 220)
    d.arche(230, SOL, 118, 250)
    d.place_libre(396, SOL, 112, 220)
    d.trace_de_saut(120, 560, 210, 330, 344, 470)
    d.bab(396, 650, 78, "saut")


@scene("commence", 800, 1000)
def _commence(d: Dessin) -> None:
    """La classe commence : l'enseignant et les eleves sont a l'ecran, Bab leve la main."""
    d.fenetre(LAVANDE)
    _, _, _, bas = d.portable(400, 740, 680)
    d.arche(214, bas, 124, 268)
    d.arche(350, bas, 84, 164)
    d.arche(466, bas, 86, 176)
    d.arche(582, bas, 84, 158)
    d.bab(400, 948, 76, "bras-leve")


@scene("bienvenue", 1000, 700)
def _bienvenue(d: Dessin) -> None:
    """La porte est ouverte : un parent, un enfant, et Bab qui court devant."""
    d.sur(LAVANDE)
    d.porte(716, 600, 300, 530)
    d.arche(140, 640, 158, 370, rot=3, bras=("M68 -232 Q110 -260 112 -318",))
    d.arche(300, 640, 98, 196, rot=3)
    d.bab(478, 640, 66, "elan")


# --- Cours ----------------------------------------------------------------------------------------------------------------
@scene("cours-livre", 800, 1000)
def _cours_livre(d: Dessin) -> None:
    """Le Coran ouvert sur son pupitre, et Bab qui leve la main."""
    d.fenetre(VIOLET)
    d.pupitre(440, 930, 3.7, rot=-5)
    d.bab(150, 930, 108, "bras-leve")


@scene("cours-ages", 800, 1000)
def _cours_ages(d: Dessin) -> None:
    """Un enfant et une adulte : chacun commence la ou il en est."""
    d.fenetre(LAVANDE)
    d.arche(628, SOL, 210, 540, rot=-4, femme=True, bras=("M-92 -300 Q-166 -300 -182 -224",))
    d.pupitre(420, SOL, 1.05)
    d.pupitre(222, SOL, .72)
    d.bab(92, SOL, 96, "assis")


@scene("cours-seance", 1200, 760)
def _cours_seance(d: Dessin) -> None:
    """Une seance : la page du Coran a l'ecran, et l'eleve a qui l'on donne la parole."""
    d.fenetre(LAVANDE, 0, 60, 1200, 700)
    d.portable(610, 704, 810, "salle")
    d.arche(100, 716, 122, 246, rot=3, bras=("M50 -154 Q82 -184 78 -244",))
    d.bab(1116, 716, 80, "ecoute", sens=-1)


@scene("cours-semaine", 1200, 640)
def _cours_semaine(d: Dessin) -> None:
    """Trois seances par semaine : Bab rebondit d'un jour de classe a l'autre."""
    d.fenetre(VIOLET, 0, 0, 1200, 640)
    d.semaine(150, 520, 150, 50)
    d.trace_de_saut(150, 440, 300, 200, 442, 436)
    d.trace_de_saut(466, 430, 640, 60, 828, 250)
    d.bab(904, 432, 104, "saut")


# --- Familles -------------------------------------------------------------------------------------------------------------
@scene("familles-maison", 1000, 1080)
def _familles_maison(d: Dessin) -> None:
    """A la maison : l'enfant suit sa classe a l'ecran, sa mere ecoute a cote."""
    d.aplat(VIOLET)
    d.maison(500, 1010, 850, 800, 22)
    d.arche(222, 1010, 196, 450, rot=6, femme=True, bras=("M86 -280 Q132 -292 136 -240",))
    d.arche(480, 1010, 122, 250, rot=3, bras=("M50 -156 Q80 -184 78 -240",))
    _, _, _, bas = d.portable(738, 1010, 300)
    d.arche(738, bas, 72, 122)
    d.bab(500, 196, 66, "bras-leve")


@scene("familles-profils", 800, 1000)
def _familles_profils(d: Dessin) -> None:
    """Un profil pour chaque eleve."""
    d.fenetre(LAVANDE)
    d.anneau(270, 390, 186, 28)
    d.arche(270, 516, 176, 250)
    d.anneau(596, 610, 140, 20)
    d.arche(596, 706, 128, 184)
    d.bab(240, SOL, 96, "montre")


@scene("familles-suivi", 800, 1000)
def _familles_suivi(d: Dessin) -> None:
    """Apres la seance, le parent lit le compte rendu sur son telephone."""
    d.fenetre(PROFOND)
    d.arche(186, 950, 214, 520, rot=4, bras=("M94 -320 Q150 -330 158 -270",))
    d.telephone(404, 200, 344, "compte-rendu-page")
    d.bab(580, 200, 74, "ecoute", sens=-1)


@scene("familles-enseignante", 800, 1000)
def _familles_enseignante(d: Dessin) -> None:
    """Une enseignante accueille ses eleves : l'academie a des enseignants et des enseignantes."""
    d.fenetre(VIOLET)
    d.arche(616, SOL, 214, 540, rot=-5, femme=True, bras=("M-94 -330 Q-170 -346 -196 -424",))
    d.arche(74, SOL, 96, 200, rot=3)
    d.arche(206, SOL, 104, 228, rot=3)
    d.bab(386, SOL, 72, "saut", saut=60)


@scene("familles-inscrire", 800, 1000)
def _familles_inscrire(d: Dessin) -> None:
    """La porte s'entrouvre : c'est le moment d'inscrire son enfant."""
    d.fenetre(VIOLET)
    d.porte(570, 900, 290, 560, ouverte=False)
    d.arche(116, SOL, 140, 300, rot=4, bras=("M60 -186 Q92 -210 86 -266",))
    d.bab(330, SOL, 78, "elan")


# --- Comment ca marche ---------------------------------------------------------------------------------------------------
@scene("etape-application", 800, 1000)
def _etape_application(d: Dessin) -> None:
    """Le premier ecran de l'application, et Praxis qui accueille."""
    d.fenetre(LAVANDE)
    d.arche(162, 950, 190, 460, rot=4, femme=True, bras=("M84 -290 Q132 -304 140 -250",))
    d.telephone(336, 176, 344, "arrivee")
    d.bab(738, 950, 60, "bras-leve", sens=1)


@scene("etape-horaire", 800, 1000)
def _etape_horaire(d: Dessin) -> None:
    """Les horaires publies : on en choisit un."""
    d.fenetre(VIOLET)
    d.telephone(116, 176, 344, "places")
    d.horloge(626, 560, 122, heure=6, minute=0)
    d.bab(626, 890, 88, "deux-bras")


@scene("etape-reponse", 800, 1000)
def _etape_reponse(d: Dessin) -> None:
    """La reponse de la direction arrive : une mere tend la main vers l'enveloppe, son enfant pres d'elle, et Bab saute de joie."""
    d.fenetre(VIOLET)
    d.enveloppe(450, 300, 380, 6)
    d.arche(196, SOL, 164, 372, rot=3, femme=True, bras=("M72 -230 Q120 -252 124 -318",))
    d.arche(396, SOL, 100, 206, rot=3)
    d.bab(596, SOL, 78, "saut", saut=84)


@scene("etape-recevoir", 800, 1000)
def _etape_recevoir(d: Dessin) -> None:
    """La classe est annoncee : l'enseignant, le jour, l'heure."""
    d.fenetre(LAVANDE)
    d.carte("classe", 92, 176, 430, 571)
    d.arche(650, SOL, 160, 400, rot=-5, bras=("M-70 -250 Q-112 -262 -106 -330",))
    d.bab(290, SOL, 88, "applaudit")


# --- Tarifs --------------------------------------------------------------------------------------------------------------
@scene("tarifs-famille", 800, 1000)
def _tarifs_famille(d: Dessin) -> None:
    """Un prix par mois, pour tout le foyer : le calendrier au-dessus de la famille, le premier du mois marque."""
    d.fenetre(VIOLET)
    d.calendrier(400, 270, 300, pleins=(0,))
    d.arche(136, SOL, 150, 416, rot=1, bras=("M-64 -260 Q-98 -288 -92 -350",))
    d.arche(308, SOL, 130, 370, femme=True, bras=("M55 -230 Q106 -256 112 -318",))
    d.arche(466, SOL, 100, 250)
    d.arche(590, SOL, 84, 180)
    d.bab(704, SOL, 62, "deux-bras")


# --- Academie ------------------------------------------------------------------------------------------------------------
@scene("academie-transmission", 1624, 660)
def _academie_transmission(d: Dessin) -> None:
    """La transmission : le Coran passe d'une generation a l'autre, du plus ancien au plus jeune, chacun sous son arche."""
    d.arcade(VIOLET, 7)
    d.arche(116, 616, 162, 490, rot=2, bras=("M71 -300 Q112 -326 158 -318",), groupe="chaine")
    d.arche(348, 616, 154, 452, rot=2, femme=True, bras=("M66 -278 Q112 -304 160 -292",), groupe="chaine")
    d.arche(580, 616, 146, 416, rot=2, bras=("M63 -250 Q112 -286 160 -282",), groupe="chaine")
    d.livre_tenu(812, 322, 1.05, -6)
    d.arche(1044, 616, 138, 360, rot=-2, femme=True, bras=("M-60 -226 Q-102 -266 -150 -278",), groupe="chaine")
    d.arche(1276, 616, 110, 250, rot=-3, bras=("M-48 -158 Q-84 -180 -94 -226",))
    d.bab(1508, 616, 84, "deux-bras")


@scene("academie-programme", 1200, 720)
def _academie_programme(d: Dessin) -> None:
    """Le programme : une marche par etape, et le Coran ouvert tout en haut ; l'eleve saute d'une marche a la suivante."""
    d.fenetre(LAVANDE)
    marches = d.escalier(200, 664, 5, 160, 68)
    x, y = marches[-1]
    d.pupitre(x + 4, y, .98)
    x0, y0 = marches[1]
    x1, y1 = marches[2]
    d.trace_de_saut(x0, y0 - 24, x0 + 16, y0 - 236, x1 - 34, y1 - 176, 10)
    d.bab(x1 + 6, y1 - 34, 78, "saut")


@scene("academie-famille", 1200, 720)
def _academie_famille(d: Dessin) -> None:
    """La famille fait partie du parcours : on recite aussi a la maison."""
    d.fenetre(VIOLET)
    d.maison(600, 664, 820, 560, 20)
    d.arche(370, 664, 156, 350, rot=6, femme=True, bras=("M68 -216 Q112 -226 118 -180",))
    d.pupitre(566, 664, .92)
    d.arche(716, 664, 106, 214, rot=-5)
    d.bab(870, 664, 74, "bras-leve", sens=-1)


# --- Articles ------------------------------------------------------------------------------------------------------------
@scene("articles", 800, 1000)
def _articles(d: Dessin) -> None:
    """Une pile d'ouvrages, et le Coran tout en haut."""
    d.fenetre(VIOLET)
    haut = d.livres_empiles(470, SOL, 1.55, 5)
    d.pupitre(470, haut, 1.15)
    d.bab(156, SOL, 104, "bras-leve")


@scene("articles-reponse", 800, 1000)
def _articles_reponse(d: Dessin) -> None:
    """Une question, une reponse : Bab la montre."""
    d.fenetre(LAVANDE)
    d.bulle(110, 260, 330, 230)
    d.bulle(376, 560, 310, 210, points=False, cote=-1)
    d.trait("M440 628 H624 M440 694 H560", 17)
    d.bab(150, SOL, 116, "montre")


@scene("article-enfant", 800, 1000)
def _article_enfant(d: Dessin) -> None:
    """Un pere et son enfant devant le Coran ouvert."""
    d.fenetre(LAVANDE)
    d.arche(170, SOL, 184, 460, rot=3, bras=("M80 -290 Q142 -300 158 -236",), groupe="main")
    d.arche(342, SOL, 108, 216, rot=3, groupe="main")
    d.pupitre(540, SOL, 1.1)
    d.bab(712, SOL, 78, "bras-leve", sens=-1)


@scene("article-fatigue", 800, 1000)
def _article_fatigue(d: Dessin) -> None:
    """Le soir : Bab dort, le livre est ferme sur son pupitre, sa mere veille."""
    d.fenetre(PROFOND)
    d.lune(520, 250, 88)
    d.arche(626, SOL, 186, 440, rot=-5, femme=True, bras=("M-82 -276 Q-132 -276 -134 -222",))
    d.pupitre(418, SOL, .8, ferme=True)
    d.bab(196, SOL, 122, "dort")
    d.sommeil(150, 640, 34)


@scene("article-seul", 800, 1000)
def _article_seul(d: Dessin) -> None:
    """Un eleve lit seul : en face, la place de l'enseignant est vide."""
    d.fenetre(VIOLET)
    d.place_libre(616, SOL, 214, 540)
    d.pupitre(414, SOL, 1.02)
    d.arche(250, SOL, 138, 300, rot=4, bras=("M60 -180 Q98 -184 104 -146",))
    d.bab(80, SOL, 64, "ecoute")


@scene("article-groupe", 800, 1000)
def _article_groupe(d: Dessin) -> None:
    """Une classe de femmes : ensemble, elles portent Bab plus haut."""
    d.fenetre(LAVANDE)
    for i, (cx, h) in enumerate(((126, 330), (292, 360), (458, 346), (624, 320))):
        s = -1 if i < 2 else 1
        d.arche(cx, SOL, 118, h, rot=s, femme=True, bras=(f"M{50 * s} {-h * .62:.0f} Q{78 * s} {-h * .74:.0f} {70 * s} {-h * .98:.0f}",))
    d.bab(400, 440, 96, "deux-bras")
    d.eclats(400, 170, 40)


# --- Aide, avis, contact ---------------------------------------------------------------------------------------------------
@scene("aide", 800, 1000)
def _aide(d: Dessin) -> None:
    """Une question : Bab leve la main."""
    d.fenetre(VIOLET)
    d.bulle(170, 200, 480, 360)
    d.bab(250, SOL, 128, "bras-leve")


@scene("avis", 800, 1000)
def _avis(d: Dessin) -> None:
    """La parole d'une mere, entre guillemets."""
    d.fenetre(VIOLET)
    d.bulle(170, 150, 460, 330, points=False)
    d.trait("M250 246 H550 M250 316 H550 M250 386 H430", 20)
    d.arche(272, SOL, 180, 340, rot=-3, femme=True, bras=("M-80 -210 Q-128 -236 -126 -296",))
    d.bab(560, SOL, 104, "applaudit", sens=-1)


@scene("avis-lien", 800, 1000)
def _avis_lien(d: Dessin) -> None:
    """Le lien personnel, envoye par la direction."""
    d.fenetre(LAVANDE)
    d.enveloppe(400, 440, 470, -5)
    d.bab(400, SOL, 112, "deux-bras")


@scene("avis-halqa", 800, 800)
def _avis_halqa(d: Dessin) -> None:
    """La halqa vue du ciel, le Coran au centre."""
    d.cercle(VIOLET)
    d.halqa(400, 400, 300)


@scene("contact", 800, 1000)
def _contact(d: Dessin) -> None:
    """Un message part, Bab court derriere."""
    d.fenetre(LAVANDE)
    d.enveloppe(430, 420, 440, -8)
    d.trait("M150 330 H96 M130 420 H60 M150 510 H96", 20)
    d.bab(420, SOL, 120, "elan")


# --- Recrutement, protection, ailleurs --------------------------------------------------------------------------------------
@scene("recrutement", 800, 1000)
def _recrutement(d: Dessin) -> None:
    """Une enseignante, et une place libre a cote d'elle."""
    d.fenetre(VIOLET)
    d.arche(180, SOL, 206, 520, rot=2, femme=True, bras=("M90 -320 Q142 -340 150 -414",))
    d.place_libre(500, SOL, 200, 500)
    d.bab(704, SOL, 78, "saut", saut=60)


@scene("recrutement-enseigner", 800, 1000)
def _recrutement_enseigner(d: Dessin) -> None:
    """Enseigner depuis chez soi : l'enseignant devant sa classe a l'ecran."""
    d.fenetre(LAVANDE)
    d.arche(176, SOL, 200, 500, rot=5, bras=("M88 -300 Q142 -310 152 -254",))
    _, _, _, bas = d.portable(548, 880, 430)
    d.arche(436, bas, 72, 126)
    d.arche(660, bas, 74, 138)
    d.bab(548, bas, 60, "bras-leve")


@scene("recrutement-langues", 1200, 720)
def _recrutement_langues(d: Dessin) -> None:
    """Trois enseignants, trois langues d'explication ; Bab ecoute."""
    d.fenetre(LAVANDE)
    d.arche(256, 664, 160, 316, bras=("M-70 -204 Q-104 -220 -100 -262",))
    d.bulle(216, 176, 156, 112)
    d.arche(606, 664, 164, 392, femme=True, bras=("M72 -220 Q118 -232 120 -284",))
    d.bulle(562, 100, 156, 112)
    d.arche(936, 664, 160, 316, bras=("M70 -204 Q104 -220 100 -262",))
    d.bulle(820, 176, 156, 112, cote=-1)
    d.bab(414, 664, 68, "ecoute")


@scene("recrutement-candidature", 800, 1000)
def _recrutement_candidature(d: Dessin) -> None:
    """Une candidature part par ecrit."""
    d.fenetre(VIOLET)
    d.enveloppe(430, 380, 430, 6)
    d.arche(220, SOL, 170, 360, rot=3, bras=("M74 -224 Q122 -250 128 -312",))
    d.bab(540, SOL, 100, "elan")


@scene("protection", 800, 1000)
def _protection(d: Dessin) -> None:
    """Un bras au-dessus des enfants : on veille sur eux."""
    d.fenetre(LAVANDE)
    d.arche(176, SOL, 220, 600, rot=2, femme=True, bras=("M96 -410 Q330 -500 520 -404",))
    d.arche(392, SOL, 116, 240)
    d.arche(540, SOL, 104, 206)
    d.bab(676, SOL, 78, "deux-bras")


@scene("autres-chemins", 800, 1000)
def _autres_chemins(d: Dessin) -> None:
    """La mosquee pres de chez soi, et un parent en chemin avec son enfant."""
    d.fenetre(LAVANDE)
    d.mosquee(480, 690, 1.3)
    d.arche(136, SOL, 122, 290, rot=3, bras=("M52 -180 Q92 -190 98 -148",), groupe="main")
    d.arche(248, SOL, 82, 164, rot=3, groupe="main")
    d.trace_de_saut(560, 890, 640, 800, 470, 730)
    d.bab(368, SOL, 60, "montre")


@scene("introuvable", 800, 1000)
def _introuvable(d: Dessin) -> None:
    """La porte est fermee : Bab tend l'oreille."""
    d.fenetre(LAVANDE)
    d.porte(500, 900, 330, 640, ouverte=False)
    d.bab(200, SOL, 112, "ecoute")


@scene("desinscription", 800, 1000)
def _desinscription(d: Dessin) -> None:
    """Plus de courriels : Bab se repose."""
    d.fenetre(LAVANDE)
    d.enveloppe(400, 420, 400, 0)
    d.bab(420, SOL, 124, "dort")
    d.sommeil(330, 690, 32)