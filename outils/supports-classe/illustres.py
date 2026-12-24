#!/usr/bin/env python3
"""Les pages illustrees : les ablutions, la priere, les invocations de tous les jours. Une page, un geste, une parole.

Aucun texte arabe n'est ecrit ici : chaque parole est copiee, mot pour mot, de `docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md` et de
`docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md`. Si un de ces textes change, on relance ce programme ; s'il ne retrouve plus une parole, il s'arrete.
Les gestes suivent le livret du cheikh Ibn Baz, « La description de la priere du Prophete » (https://risala.prh.gov.sa/az/contents/106, relu le 23/12/2026) :
le point du livret est note a cote de chaque page de la priere.

Les phrases anglaises sont dans `anglais.py`, ecrites directement en anglais ; les pages, les dessins et les paroles sont les memes.
Une page est un dessin de 1000 sur 1700, le meme partout. Ce programme choisit, pour chaque age, la taille de la parole et la fin de chaque ligne.
Il lui faut Pillow avec raqm, pour mesurer l'arabe dans la police du Mushaf.

    python3 illustres.py ../.. illustres.json
"""
import json, os, re, sys
from itertools import combinations
from PIL import ImageFont

import anglais
import versets

NU = re.compile("[\u064b-\u065f\u0670\u0640\u06e1\u08f0\u200e\u200f،]")
nu = lambda t: NU.sub("", t).replace("أ", "ا").replace("إ", "ا").replace("آ", "ا").replace("ٱ", "ا").replace("ى", "ي").replace("ة", "ه")

# ───────── Les paroles de la priere et des ablutions ─────────
# nom : (premiers mots, sans voyelles ; morceaux a garder, comptes entre les virgules ; la lecture et le sens de ces morceaux, tels qu'ils sont dans le document)
PAROLES = {
    "bismillah": ("بسم الله", None),
    "attestation-1": ("اشهد ان لا اله الا الله وحده", [0], "Ash-hadu an lâ ilâha illa-llâhu wahdahu lâ sharîka lah", "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, seul, sans associé"),
    "attestation-2": ("اشهد ان لا اله الا الله وحده", [1], "wa ash-hadu anna Muhammadan 'abduhu wa rasûluh.", "et j'atteste que Muhammad est Son serviteur et Son messager."),
    "takbir": ("الله اكبر", None),
    "ouverture-1": ("سبحانك اللهم وبحمدك", [0, 1], "Subhânaka-llâhumma wa bihamdik, wa tabâraka-smuk", "Gloire à Toi, ô Allah, et louange à Toi. Béni soit Ton nom"),
    "ouverture-2": ("سبحانك اللهم وبحمدك", [2, 3], "wa ta'âlâ jadduk, wa lâ ilâha ghayruk.", "élevée soit Ta majesté, et il n'y a de divinité digne d'être adorée que Toi."),
    "refuge": ("اعوذ بالله من الشيطان الرجيم", None),
    "basmala": ("بسم الله الرحمن الرحيم", None),
    "amin": ("امين", None),
    "ruku": ("سبحان ربي العظيم", None),
    "leve": ("سمع الله لمن حمده", None),
    "louange": ("ربنا ولك الحمد", None),
    "sujud": ("سبحان ربي الاعلي", None),
    "pardon": ("رب اغفر لي", None),
    "tawwabin": ("اللهم اجعلني من التوابين", [0, 1], "Allâhumma-j'alnî mina-t-tawwâbîn, wa-j'alnî mina-l-mutatahhirîn.", "Ô Allah, fais de moi l'un de ceux qui se repentent souvent, et fais de moi l'un de ceux qui se purifient."),
    "tachahhoud-1": ("التحيات لله", [0, 1, 2], "At-tahiyyâtu lillâh, wa-s-salawâtu, wa-t-tayyibât.", "Les salutations sont à Allah, ainsi que les prières et les bonnes paroles."),
    "tachahhoud-2": ("التحيات لله", [3], "As-salâmu 'alayka ayyuha-n-nabiyyu wa rahmatu-llâhi wa barakâtuh.", "Que la paix soit sur toi, ô Prophète, ainsi que la miséricorde d'Allah et Ses bénédictions."),
    "tachahhoud-3": ("التحيات لله", [4], "As-salâmu 'alaynâ wa 'alâ 'ibâdi-llâhi-s-sâlihîn.", "Que la paix soit sur nous et sur les serviteurs vertueux d'Allah."),
    "tachahhoud-4": ("التحيات لله", [5, 6], "Ash-hadu an lâ ilâha illa-llâh, wa ash-hadu anna Muhammadan 'abduhu wa rasûluh.", "J'atteste qu'il n'y a de divinité digne d'être adorée qu'Allah, et j'atteste que Muhammad est Son serviteur et Son messager."),
    "salat-1": ("اللهم صل علي محمد", [0], "Allâhumma salli 'alâ Muhammadin wa 'alâ âli Muhammad", "Ô Allah, prie sur Muhammad et sur la famille de Muhammad"),
    "salat-2": ("اللهم صل علي محمد", [1, 2], "kamâ sallayta 'alâ Ibrâhîma wa 'alâ âli Ibrâhîm, innaka hamîdun majîd.", "comme Tu as prié sur Ibrâhîm et sur la famille d'Ibrâhîm ; Tu es digne de louange et de gloire."),
    "salat-3": ("اللهم صل علي محمد", [3], "Wa bârik 'alâ Muhammadin wa 'alâ âli Muhammad", "Et bénis Muhammad et la famille de Muhammad"),
    "salat-4": ("اللهم صل علي محمد", [4, 5], "kamâ bârakta 'alâ Ibrâhîma wa 'alâ âli Ibrâhîm, innaka hamîdun majîd.", "comme Tu as béni Ibrâhîm et la famille d'Ibrâhîm ; Tu es digne de louange et de gloire."),
    "salut": ("السلام عليكم ورحمه الله", None),
}
# Le livre suit l'ordre de la priere ; l'eleve, lui, apprend le plus court d'abord. Le groupe de chaque parole (CONTENU-PRIERE-ET-ABLUTIONS.md, partie 4) ; la seance de chaque groupe est dans PROGRAMME-SEANCE-PAR-SEANCE.md.
GROUPES = {"bismillah": 1, "takbir": 1, "amin": 1, "ruku": 2, "sujud": 2, "pardon": 2, "leve": 2, "louange": 2, "salut": 2, "refuge": 3, "basmala": 3, "attestation": 3, "tawwabin": 3, "ouverture": 3, "tachahhoud": 4, "salat": 5}
COUPEES = {"attestation": 2, "ouverture": 2, "tachahhoud": 4, "salat": 4}

# ───────── Les pages : (moment, dessin, geste, parole, combien de fois, ce qu'on dit en changeant de position, une precision) ─────────
ABLUTIONS = [
    ("Au début", "coeur", "On fait l'intention dans son cœur, sans la dire. Puis on dit :", "bismillah", 0, None, "Avant, on enlève ce qui empêche l'eau de toucher la peau, comme le vernis à ongles ou la colle."),
    ("Les mains", "mains", "On se lave les mains, jusqu'aux poignets.", None, 3),
    ("La bouche et le nez", "bouche-nez", "On se rince la bouche, puis on aspire l'eau par le nez, avec la main droite. On la rejette du nez avec la main gauche.", None, 3),
    ("Le visage", "visage", "On se lave le visage : du haut du front au menton, d'une oreille à l'autre.", None, 3),
    ("Les bras", "bras-droit", "On se lave le bras droit, du bout des doigts au coude compris.", None, 3),
    ("Les bras", "bras-gauche", "Puis le bras gauche, de la même façon.", None, 3),
    ("La tête", "tete", "On passe les mains mouillées sur toute la tête : du front jusqu'au bas des cheveux, puis on revient au front.", None, 1),
    ("Les oreilles", "oreilles", "On passe les doigts mouillés dans les oreilles, et derrière.", None, 1),
    ("Les pieds", "pied-droit", "On se lave le pied droit, talon et cheville compris.", None, 3),
    ("Les pieds", "pied-gauche", "Puis le pied gauche, de la même façon.", None, 3),
    ("À la fin", "fini", "Quand on a fini, on dit :", "attestation-1", 0),
    ("À la fin", "fini", "Et on continue :", "attestation-2", 0),
    ("À la fin", "fini", "Puis :", "tawwabin", 0),  # « Oui, des le debut » (directeur, 23/12/2026)
    ("Dans l'ordre", "ordre", "Laver une fois suffit, si l'eau a touché toute la partie ; trois fois, c'est le plus complet. La tête et les oreilles : une seule fois. On garde cet ordre, sans longue pause.", None, 0),
]
L, S = "En levant les mains, on dit :", "Sans lever les mains, on dit :"
PRIERE = [
    ("Debout", "debout", "Debout, face à la Kaaba. On fait l'intention dans son cœur, sans la dire.", None, 0),  # 2
    ("Debout", "leve", "On lève les mains à la hauteur des épaules ou des oreilles, et on dit :", "takbir", 0),  # 3, 4
    ("Debout", "poitrine", "La main droite sur la main gauche, sur la poitrine. Tout bas, on dit :", "ouverture-1", 0),  # 5, 6
    ("Debout", "poitrine", "Et on continue :", "ouverture-2", 0),
    ("Debout", "poitrine", "Puis, tout bas :", "refuge", 0),
    ("Debout", "poitrine", "Puis, toujours tout bas :", "basmala", 0),
    ("Debout", "poitrine", "On récite Al-Fatiha, dans chaque unité (rak'a). Quand on l'a finie, on dit :", "amin", 0, None, "À voix haute si l'on récite à voix haute ; sinon, tout bas."),  # 6
    ("Debout", "poitrine", "Dans les deux premières unités, on récite ensuite une autre sourate.", None, 0),
    ("L'inclinaison", "incline", "On s'incline : le dos droit, la tête au niveau du dos, les mains sur les genoux, doigts écartés. On dit :", "ruku", 3, L),  # 7
    ("Le redressement", "leve", "On se relève en levant les mains. L'imam, et toute personne qui prie seule, disent :", "leve", 0),  # 8
    ("Le redressement", "poitrine", "Debout, les mains sur la poitrine, tous disent :", "louange", 0),  # 8
    ("La prosternation", "appuis", "On se prosterne sur sept parties du corps : le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds. On dit :", "sujud", 3, S),  # 9
    ("L'assise", "assise", "On s'assoit sur le pied gauche, le pied droit dressé, les mains sur les cuisses. On dit :", "pardon", 0, S),  # 10
    ("La prosternation", "prosterne", "On se prosterne une seconde fois. On dit :", "sujud", 3, S),  # 11
    ("La deuxième unité", "unite", "On se relève, et on refait les mêmes gestes, à partir d'Al-Fatiha.", None, 0, S),  # 12
    ("Le tachahhoud", "doigt", "Après la deuxième unité, on s'assoit. La main droite se ferme, sauf l'index, qui montre qu'Allah est unique. La gauche reste sur la cuisse. On dit :", "tachahhoud-1", 0, S),  # 13
    ("Le tachahhoud", "doigt", "Puis :", "tachahhoud-2", 0),
    ("Le tachahhoud", "doigt", "Puis :", "tachahhoud-3", 0),
    ("Le tachahhoud", "doigt", "Et l'on termine par l'attestation :", "tachahhoud-4", 0),
    ("S'il reste des unités", "leve", "Dans une prière de trois ou quatre unités, on se relève alors. En levant les mains, on dit :", "takbir", 0, None, "Dans les unités qui restent, on ne récite qu'Al-Fatiha ; les gestes ne changent pas."),  # 14
    ("La dernière assise", "doigt", "À la dernière assise, on dit le tachahhoud, puis on prie sur le Prophète ﷺ :", "salat-1", 0),  # 13, 14
    ("La dernière assise", "doigt", "Puis :", "salat-2", 0),
    ("La dernière assise", "doigt", "Puis :", "salat-3", 0),
    ("La dernière assise", "doigt", "Et l'on termine ainsi :", "salat-4", 0),
    ("Le salut", "droite", "On tourne la tête à droite, et on dit :", "salut", 0),  # 13
    ("Le salut", "gauche", "Puis à gauche, et on dit encore :", "salut", 0),
    ("Les cinq prières", "unites", "Chaque jour, cinq prières. Voici le nombre d'unités (rak'a) de chacune.", None, 0),
]
UNITES = [["L'aube", "al-fajr", 2], ["Le midi", "adh-dhuhr", 4], ["L'après-midi", "al-'asr", 4], ["Le coucher du soleil", "al-maghrib", 3], ["La nuit", "al-'ishâ", 4]]

# Les invocations : le numero dans la liste, le dessin, et le geste dit en une phrase. Le reste vient de la liste.
INVOCATIONS = {
    1: ("table", "Avant de manger ou de boire, on dit :"), 2: ("table-oubli", "Si on a oublié de dire « Bismillâh » au début, on dit :"), 3: ("table-finie", "Après avoir mangé ou bu, on dit :"),
    4: ("saluer", "Quand on rencontre quelqu'un, on dit :"), 5: ("eternuer", "Quand on éternue, on dit :"), 6: ("entendre", "Quand quelqu'un éternue et dit « Al-hamdu lillâh », on lui répond :"), 7: ("repondre", "Celui qui a éternué répond alors :"), 8: ("cadeau", "Pour remercier quelqu'un, on dit :"),
    9: ("reveil", "Au réveil, on dit :"), 10: ("nuit", "Avant de dormir, on dit :"),
    11: ("porte-fermee", "Avant d'entrer aux toilettes, on dit :"), 12: ("porte-ouverte", "En sortant des toilettes, on dit :"), 13: ("maison-sortie", "En sortant de la maison, on dit :"), 14: ("maison-entree", "En rentrant à la maison, on dit :"),
    15: ("mosquee-entree", "En entrant à la mosquée, on dit :"), 16: ("mosquee-sortie", "En sortant de la mosquée, on dit :"),
    17: ("colere", "Quand la colère monte, on dit :"), 18: ("parents", "Pour ses parents, on dit :"), 19: ("livre", "Pour demander le savoir, on dit :"),
}
# Trois lectures portent une precision, a dire a part. Aux deux premieres, la forme dite a une femme : son arabe est dans la liste, sous l'autre (« <br>À une femme : »).
FEMME = "À une femme, on dit :"
NOTES = {6: (" (à une femme : yarhamuki-llâh)", FEMME), 8: (" (à une femme : jazâki-llâhu khayran)", FEMME), 14: (", puis on salue ceux qui sont là", "Puis on salue ceux qui sont là.")}

# ───────── En attente : l'adhan, l'iqama, la prosternation de recitation ; apres la priere ─────────
# Demandes par le directeur le 23/12/2026, ecrits dans `docs/current/SUPPORTS-BIBLIOTHEQUE/APPEL-ET-PROSTERNATION.md`, avec la source de chaque page. RIEN N'ENTRE DANS UN LIVRE AVANT SA RELECTURE :
# ces pages sont a part (`attente` dans le fichier), et seule sa page de relecture les montre. Relues, elles iront a la fin du livre « La priere », et les pages deja ouvertes garderont leur numero.
# Les femmes et les filles ne font ni l'adhan ni l'iqama (cheikh Ibn Baz, reponse 3933) ; elles repondent au muezzin : le dernier element d'une page dit ce qui change pour elles.
DIT = dict(dessin="minaret")
APPEL = [
    ("L'adhân", "appel", "L'adhân annonce l'heure de la prière. Debout, face à la qibla, un doigt dans chaque oreille, on appelle à voix haute. On s'arrête après chaque phrase.", None, 0, "Loin d'une mosquée, on le fait chez soi, même seul.", dict(dessin="minaret", geste="L'adhân annonce l'heure de la prière. Ce sont les hommes qui le font. Quand on l'entend, on s'arrête, et on répète chaque phrase.", note="")),
    ("L'adhân", "appel", "On dit :", "takbir", 4, None, dict(dessin="minaret", geste="Le muezzin dit, et l'on répète :")),
    ("L'adhân", "appel", "Puis :", "chahada-1", 2, None, DIT),
    ("L'adhân", "appel", "Puis :", "chahada-2", 2, None, DIT),
    ("L'adhân", "appel-droite", "On tourne la tête à droite, sans bouger le corps, et on dit :", "hayya-1", 2, None, dict(dessin="minaret", geste="Puis il dit :")),
    ("L'adhân", "appel-gauche", "Puis la tête à gauche, et on dit :", "hayya-2", 2, None, dict(dessin="minaret", geste="Puis :")),
    ("L'adhân", "appel", "À l'aube seulement, on ajoute :", "aube", 2, None, dict(dessin="minaret", geste="À l'aube seulement, il ajoute, et l'on répète :")),
    ("L'adhân", "appel", "De nouveau :", "takbir", 2, None, DIT),
    ("L'adhân", "appel", "Et l'on termine :", "tahlil", 1, None, dict(dessin="minaret", geste="Et il termine :")),
    ("Quand on l'entend", "ecoute", "On s'arrête, et on répète chaque phrase après le muezzin. Mais après « Hayya 'ala-s-salâh » et « Hayya 'ala-l-falâh », on dit :", "hawla", 0),
    ("Quand il est fini", "ecoute", "On prie sur le Prophète ﷺ, comme à la dernière assise de la prière. Puis on dit :", "apres-1", 0),
    ("Quand il est fini", "ecoute", "Et l'on continue :", "apres-2", 0, "Al-wasîla et al-fadîla : un très haut degré, au Paradis."),
    ("L'iqâma", "debout", "L'iqâma annonce que la prière va commencer. On la dit debout, plus vite que l'adhân, en s'arrêtant après chaque phrase.", None, 0, None, dict(geste="L'iqâma annonce que la prière va commencer. Ce sont les hommes qui la font. Une femme, une fille, commence sa prière sans adhân ni iqâma.")),
    ("L'iqâma", "debout", "Une seule phrase est nouvelle :", "iqama", 2, "Quand on l'entend, on la répète."),
]
PROSTERNATION = [
    ("La prosternation de récitation", "lecteur", "Dans quinze versets du Coran, on se prosterne. Dans le Mushaf, ce signe les montre : ۩. Quand on lit un de ces versets, on se prosterne. Quand on écoute quelqu'un le lire, on se prosterne avec lui.", None, 0),
    ("La prosternation de récitation", "prosterne", "Là où l'on est, assis ou debout, on dit :", "takbir", 0, "Et l'on se prosterne, une seule fois."),
    ("La prosternation de récitation", "prosterne", "En prosternation, on dit :", "sujud", 3, "Une fois suffit."),
    ("La prosternation de récitation", "lecteur", "On se relève sans rien dire, et on continue sa lecture.", None, 0, "Pendant la prière, on dit « Allâhu akbar » en se prosternant et en se relevant."),
    ("La prosternation de récitation", "lecteur", "C'est une sunna : on est récompensé si on la fait, et ne pas la faire n'est pas un péché. C'est mieux avec ses ablutions, et face à la qibla.", None, 0, None, dict(geste="C'est une sunna : on est récompensée si on la fait, et ne pas la faire n'est pas un péché. C'est mieux avec ses ablutions, face à la qibla, et avec son voile.")),
]
# Apres la priere : demande par le pilote le 24/12/2026, ecrit dans `docs/current/SUPPORTS-BIBLIOTHEQUE/APRES-LA-PRIERE.md`. Les paroles les plus courtes de la liste du cheikh Ibn Baz, dans son ordre ; les memes pages pour tous.
APRES = [
    ("Après la prière", "assis", "Après le salut de chacune des cinq prières, il est mieux de rester assis, face à la Kaaba. On dit :", "astaghfir", 3, "C'est recommandé, pas obligatoire. La prière est valable sans ces paroles ; avec elles, elle est plus complète."),
    ("Après la prière", "assis", "Puis :", "paix-1", 0, "« La Paix », As-Salâm, est un nom d'Allah : Il donne la paix, et Il n'a aucun défaut."),
    ("Après la prière", "assis", "Et l'on continue :", "paix-2", 0),
    ("Après la prière", "compte", "On compte sur ses doigts, de préférence ceux de la main droite. On dit :", "trente-trois", 33, "Trois paroles, dites 33 fois : cela fait 99."),
    ("Après la prière", "assis", "Et une fois, pour faire 100 :", "cent-1", 0),
    ("Après la prière", "assis", "Et l'on continue :", "cent-2", 0),
    ("Après la prière", "assis", "On récite Al-Ikhlâs, Al-Falaq et An-Nâs, une fois chacune. Après la prière de l'aube et celle du coucher du soleil, trois fois : c'est mieux.", None, 0),
]
# L'adhan et l'iqama en entier, dans l'ordre : (la parole, combien de fois). Quinze phrases, onze phrases (reponses 12155 et 13687).
ADHAN_ENTIER = [("takbir", 4), ("chahada-1", 2), ("chahada-2", 2), ("hayya-1", 2), ("hayya-2", 2), ("takbir", 2), ("tahlil", 1)]
IQAMA_ENTIERE = [("takbir", 2), ("chahada-1", 1), ("chahada-2", 1), ("hayya-1", 1), ("hayya-2", 1), ("iqama", 2), ("takbir", 2), ("tahlil", 1)]
# Les quinze versets : leur place vient du Mushaf de l'application (le signe), comparee ici a la liste de la reponse 19855.
SOURATES_19855 = [7, 13, 16, 17, 19, 22, 22, 25, 27, 32, 38, 41, 53, 84, 96]
PAROLES_ATTENTE = {
    "chahada-1": ("اشهد ان لا اله الا الله", None), "chahada-2": ("اشهد ان محمدا رسول الله", None), "hayya-1": ("حي علي الصلاه", None), "hayya-2": ("حي علي الفلاح", None), "aube": ("الصلاه خير من النوم", None), "tahlil": ("لا اله الا الله", None),
    "hawla": ("لا حول ولا قوه الا بالله", None), "iqama": ("قد قامت الصلاه", None),
    "apres-1": ("اللهم رب هذه الدعوه التامه", [0], "Allâhumma rabba hâdhihi-d-da'wati-t-tâmmah, wa-s-salâti-l-qâ'imah", "Ô Allah, Seigneur de cet appel parfait et de la prière qui va s'accomplir"),
    "apres-2": ("اللهم رب هذه الدعوه التامه", [1], "âti Muhammadani-l-wasîlata wa-l-fadîlah, wa-b'ath-hu maqâman mahmûdani-lladhî wa'adtah.", "donne à Muhammad al-wasîla et al-fadîla, et ressuscite-le au rang digne de louange que Tu lui as promis."),
}
PAROLES_APRES = {
    "astaghfir": ("استغفر الله", None),
    "paix-1": ("اللهم انت السلام", [0, 1], "Allâhumma anta-s-salâm, wa minka-s-salâm", "Ô Allah, Tu es la Paix, et la paix vient de Toi."),
    "paix-2": ("اللهم انت السلام", [2], "tabârakta yâ dha-l-jalâli wa-l-ikrâm.", "Béni sois-Tu, ô Toi plein de majesté et de générosité."),
    "trente-trois": ("سبحان الله والحمد لله والله اكبر", None),
    "cent-1": ("لا اله الا الله وحده", [0], "Lâ ilâha illa-llâhu wahdahu lâ sharîka lah", "Il n'y a de divinité digne d'être adorée qu'Allah, seul, sans associé."),
    "cent-2": ("لا اله الا الله وحده", [1, 2], "lahu-l-mulku wa lahu-l-hamd, wa huwa 'alâ kulli shay'in qadîr.", "À Lui la royauté, à Lui la louange, et Il est capable de toute chose."),
}

# ───────── La taille de la parole et la fin des lignes ─────────
LARGEUR, INTERLIGNE = 868, 1.66
# age : (la plus grande taille, la hauteur que la parole peut prendre)
AGES = {"enfants": (150, 640), "adolescents": (126, 520), "adultes": (106, 440)}
# On ne finit pas une ligne sur ces mots : ils tiennent au suivant.
COLLES = set("لا الا ان من علي وعلي ال في رحمه ورحمه عباد بسم باسمك ربي ايها اني يا لمن بعد ما كما رب ولا الذي سمع انك وبارك صل اشهد واشهد وان توكلت ذا".split())
# Une parole sans virgule, où l'on reprend pourtant son souffle : apres ces mots-la (comptes depuis le debut).
PAUSES = {"inv-13": (2, 5)}
# Une parole faite de deux ou trois phrases : une ligne pour chacune, a tout age, meme si le caractere est un peu plus petit.
MOITIES = {"tawwabin": (4,), "trente-trois": (2, 4)}


def sans_virgules(ligne):
    """La virgule n'est pas de la parole, et la police du Mushaf la dessine comme un autre signe : a la fin d'une ligne on l'enleve, au milieu on laisse un blanc plus large."""
    return ligne.rstrip("،").replace("،", " ")


def composer(t, police, pauses=(), moities=()):
    """Les lignes de chaque age : le plus grand caractere qui tient, puis des lignes de longueurs proches, coupees de preference a une virgule."""
    M = t.split(" "); w = lambda x: police.getlength(sans_virgules(x), direction="rtl", language="ar") / 100
    pause = lambda b: M[b - 1].endswith("،") or b in pauses
    W = {(i, j): w(" ".join(M[i:j])) for i in range(len(M)) for j in range(i + 1, len(M) + 1)}
    def cout(B):
        l = [W[a, b] for a, b in zip(B, B[1:])]; m = max(l)
        return sum((m - x) ** 2 for x in l) + sum(40 for b in B[1:-1] if nu(M[b - 1]) in COLLES) - sum(6 for b in B[1:-1] if pause(b))
    R = {}
    for age, (haut, place) in AGES.items():
        meilleur = None
        for n in [len(moities) + 1] if moities else range(1, min(6, len(M)) + 1):
            for c in [moities] if moities else combinations(range(1, len(M)), n - 1):
                B = (0, *c, len(M)); m = max(W[a, b] for a, b in zip(B, B[1:])); taille = int(min(haut, LARGEUR / m, place / (n * INTERLIGNE)))
                k = (cout(B) >= 40, -(taille // 8), -sum(pause(b) for b in B[1:-1]), n, cout(B))  # ne rien separer, puis la taille, puis les pauses en fin de ligne, puis peu de lignes, puis l'equilibre
                if meilleur is None or k < meilleur[0]:
                    meilleur = (k, taille, [sans_virgules(" ".join(M[a:b])) for a, b in zip(B, B[1:])])
        R[age] = [meilleur[1], meilleur[2]]
    return R


def blocs(texte):
    """Les paroles du document : trois lignes citees, l'arabe, la lecture, le sens."""
    B, X = [], texte.split("\n")
    for i, l in enumerate(X[:-2]):
        if l.startswith("> ") and re.search("[\u0621-\u064a]", l) and X[i + 1].startswith("> *"):
            B.append((l[2:].strip(), X[i + 1][2:].strip().strip("*"), X[i + 2][2:].strip()))
    return B


def paroles(depot, document="docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md", liste=None, coupees=None):
    B, R = blocs(open(os.path.join(depot, document), encoding="utf8").read()), {}
    plat = lambda x: re.sub(r"\s+", " ", x).lower()
    trouver = lambda debut, court: next((b for b in B if nu(b[0]).startswith(debut) and (not court or len(b[0].split()) == len(debut.split()))), None)
    for nom, (debut, morceaux, *sens) in (liste or PAROLES).items():
        c = trouver(debut, not morceaux)
        if not c:
            raise SystemExit(f"parole introuvable dans le document : {nom}")
        ar, lit, fr = c
        if morceaux:
            P = [x.strip() for x in ar.split("،")]; ar = "، ".join(P[i] for i in morceaux)
            for x, ou in zip(sens, (lit, fr)):
                if plat(x) not in plat(ou):
                    raise SystemExit(f"{nom} : « {x} » n'est pas dans le document")
            lit, fr = sens
        maj = lambda x: x[0].upper() + x[1:]
        R[nom] = dict(ar=ar, lit=maj(lit.rstrip(".")), fr=maj(fr.rstrip(".")))
    for base, n in (COUPEES if coupees is None else coupees).items():  # rien d'oublie : les morceaux, mis bout a bout, refont la parole entiere
        if "، ".join(R[f"{base}-{i}"]["ar"] for i in range(1, n + 1)) != trouver((liste or PAROLES)[base + "-1"][0], False)[0]:
            raise SystemExit(f"{base} : il manque un morceau")
    return R


def invocations(depot):
    t = open(os.path.join(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/INVOCATIONS-QUOTIDIENNES.md"), encoding="utf8").read()
    P, R, moment, V = [], {}, "", versets.mushaf()
    for l in t.split("\n"):
        if l.startswith("### "):
            moment = l[4:].strip()
        m = re.match(r"\| (\d+) \| ", l)
        if not m:
            continue
        n, (_, quand, ar, lit, fr, source) = int(m[1]), [x.strip() for x in l.strip().strip("|").split(" | ")]
        ar, _, femme = ar.partition("<br>À une femme : "); (dessin, geste), plus = INVOCATIONS[n], {}
        if n in NOTES:
            entre, note = NOTES[n]
            if entre not in lit or (note == FEMME) != bool(femme):
                raise SystemExit(f"invocation {n} : la precision a change")
            lit, plus = lit.replace(entre, ""), dict(note=note)
            if femme:  # la meme parole, a une voyelle pres : le ka devient ki
                dit = entre[len(" (à une femme : "):-1]
                if femme.replace("\u0650", "").replace("\u064e", "") != ar.replace("\u0650", "").replace("\u064e", "") or femme == ar:
                    raise SystemExit(f"invocation {n} : la forme dite a une femme n'est pas la meme parole")
                plus |= dict(noteAr=femme, noteLit=dit[0].upper() + dit[1:])
        if "<br>" in ar or femme and n not in NOTES or "à confirmer" in quand:
            raise SystemExit(f"invocation {n} : une forme de plus, ou un point a confirmer")
        R[f"inv-{n}"] = dict(ar=ar, lit=lit, fr=fr.rstrip("."))
        if v := re.match(r"Coran (\d+):(\d+)", source):  # du Coran : l'ecriture du Mushaf, au signe pres. Seule la premiere lettre perd la chadda de sa liaison avec le mot d'avant, qu'on ne dit pas
            W, M, seul = [[versets.rang(m) for m in X] for X in (V[int(v[1]), int(v[2])], ar.split(" "))] + [lambda m: m[0] + m[1:3].replace("\u0651", "") + m[3:]]
            if not any(seul(W[i]) == seul(M[0]) and W[i + 1:i + len(M)] == M[1:] for i in range(len(W))):
                raise SystemExit(f"invocation {n} : ces mots ne sont plus ceux du verset {v[1]}:{v[2]}")
            R[f"inv-{n}"]["coran"] = f"{v[1]}:{v[2]}"
        P.append(dict(moment=moment, dessin=dessin, geste=geste, parole=f"inv-{n}", **plus))
    if [p["parole"] for p in P] != [f"inv-{n}" for n in range(1, 20)]:
        raise SystemExit("la liste des invocations n'a pas ses dix-neuf paroles, dans l'ordre")
    return R, P


def versets_du_signe(depot):
    """Les versets qui portent le signe de la prosternation, lus dans le Mushaf de l'application."""
    import glob
    for f in sorted(glob.glob(os.path.join(depot, "web/livres/madina15-p*.json"))):
        for page in json.load(open(f, encoding="utf8"))["donnees"]:
            for ligne in page.split("\n"):
                if ligne.startswith("T;"):
                    for m in ligne.split(";", 2)[2].split("¦"):
                        s, a, _, mots = m.split(":", 3)
                        if "\u06e9" in mots:
                            yield [int(s), int(a)]


def main(depot, sortie):
    police = ImageFont.truetype(os.path.join(depot, "assets/fonts/UthmanicHafs-v-3.0.ttf"), 100, layout_engine=ImageFont.Layout.RAQM)
    R = paroles(depot); I, P = invocations(depot); R.update(I)
    for nom, r in R.items():
        r["lignes"] = composer(r["ar"], police, PAUSES.get(nom, ()), MOITIES.get(nom, ()))
        for age, (_, X) in r["lignes"].items():
            assert " ".join(" ".join(X).split()) == r["ar"].replace("،", ""), (age, r["ar"])
    page = lambda T: [dict(moment=m, dessin=d, geste=g, groupe=GROUPES[p.split("-")[0]] if p else 1, **({"parole": p} if p else {}), **({"fois": f} if f else {}), **({"passage": x[0]} if x and x[0] else {}), **({"note": x[1]} if len(x) > 1 else {})) for m, d, g, p, f, *x in T]
    livres = dict(ablutions=dict(titre="Les ablutions", pages=page(ABLUTIONS)), priere=dict(titre="La prière", pages=page(PRIERE)), invocations=dict(titre="Les invocations", pages=P))
    for L_ in livres.values():
        for x in L_["pages"]:
            assert "parole" not in x or x["parole"] in R, x
    # En attente de sa relecture : a part, jamais dans un livre.
    RA = paroles(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/APPEL-ET-PROSTERNATION.md", PAROLES_ATTENTE, {"apres": 2})
    RB = paroles(depot, "docs/current/SUPPORTS-BIBLIOTHEQUE/APRES-LA-PRIERE.md", PAROLES_APRES, {"paix": 2, "cent": 2}); assert not RB.keys() & (RA.keys() | R.keys()); RA |= RB
    for nom, r in RA.items():
        r["lignes"] = composer(r["ar"], police, PAUSES.get(nom, ()), MOITIES.get(nom, ()))
    pages = lambda T: [dict(moment=m, dessin=d, geste=g, **({"parole": p} if p else {}), **({"fois": f} if f else {}), **({"note": x[0]} if x and x[0] else {}), **({"femme": x[1]} if len(x) > 1 else {})) for m, d, g, p, f, *x in T]
    P_, PB = pages(APPEL + PROSTERNATION), pages(APRES)
    for x in P_ + PB:
        assert "parole" not in x or x["parole"] in RA or x["parole"] in R, x
    signes = [s for s in versets_du_signe(depot)]
    if [s for s, _ in signes] != SOURATES_19855:
        raise SystemExit("les versets de prosternation ne sont plus ceux de la reponse 19855")
    attente = dict(paroles=RA, pages=P_, adhan=ADHAN_ENTIER, iqama=IQAMA_ENTIERE, versets=signes, apres=PB)
    # En francais, un signe double ne passe jamais seul a la ligne.
    colle = lambda x: re.sub(r" ([:;?!»%])", "\u00a0\\1", x).replace("« ", "«\u00a0")
    for r in R.values():
        r["fr"] = colle(r["fr"])
    for L_ in livres.values():
        for x in L_["pages"]:
            x["geste"] = colle(x["geste"])
            if "passage" in x:
                x["passage"] = colle(x["passage"])
            if "note" in x:
                x["note"] = colle(x["note"])
    for r in RA.values():
        r["fr"] = colle(r["fr"])
    for x in P_ + PB:
        for z in (x, x.get("femme", {})):
            for k in ("geste", "note"):
                if z.get(k):
                    z[k] = colle(z[k])
    json.dump(dict(quoi="Les pages illustrees, ecrites par illustres.py : ne pas modifier a la main. Rien n'est juste avant la relecture d'un enseignant.", paroles=R, livres=livres, attente=attente, unites=UNITES, en=anglais.ecrire(livres, R, UNITES)), open(sortie, "w", encoding="utf8"), ensure_ascii=False, indent=1)
    print(len(R), "paroles ;", " ; ".join(f"{L_['titre']} : {len(L_['pages'])} pages" for L_ in livres.values()), f"; en attente de sa relecture : {len(P_)} et {len(PB)} pages")
    if "--voir" in sys.argv:
        for n, r in R.items():
            print(n, *[f"\n   {a} {t} : " + " / ".join(X) for a, (t, X) in r["lignes"].items()])


if __name__ == "__main__":
    main(*[a for a in sys.argv[1:] if not a.startswith("--")][:2])
