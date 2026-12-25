"""Les listes des vidéos : leur ordre, celles que le directeur doit regarder, celles qui attendent. Lu par `faire.py` et `publication/calendrier.py`."""
import json, os
# L'ordre de publication. VAL : une utile, le matin ; INS : une d'inscription, le soir. Le feuilleton (79 à 85) revient un matin sur deux, dans l'ordre. SUITE : l'ordre réel, à partir de ce qui n'est pas encore programmé.
VAL = "v36 v69 v02 v66 v65 v24 v18 v26 v15 v28 v14 v110 v79 v67 v80 v95 v81 v19 v82 v103 v83 v111 v84 v86 v85 v97 v07 v112 v91 v34 v87 v100 v16 v92 v102 v88 v13 v99 v89 v21 v94 v32 v105 v98 v90 v27 v107 v104 v101 v93 v31 v106 v37 v22 v20 v06d v12 v64 v73 v25 v29 v39 v38 v17 v35 v63 v68 v23 v01 v08 v30 v33 v03 v04 v05 v113 v115 v116".split()
INS = "v75 v40 v71 v50 v74 v43 v55 v46 v42 v62 v109 v45 v56 v41 v108 v72 v49 v11 v51 v44 v96 v78 v53 v52 v61 v54 v09 v48 v70 v59 v57 v60 v58 v77 v47 v76 v10 v114".split()
# L'ordre réel des publications à partir du 1er janvier 2027, au soir (demande du directeur, 22/12/2026 : dire comment on exploite TOUTES les vidéos).
# Le soir, quand les familles sont là : une vidéo utile, puis une d'inscription. Le matin : une vidéo utile. Quand une des deux listes est finie, l'autre continue.
# v76 parle de « dans un an » : le soir du 1er janvier. v54 et v39 parlent du Ramadan (vers le 8 février) : juste avant. (la 54 demande de commencer avant la première nuit : deux semaines avant ; la 39 compte les pages du mois : une semaine avant.)
# Les vidéos mises de côté (`RETENUES`) n'y sont plus depuis le 23/12/2026 : chacune a été remplacée à sa place par une vidéo déjà gardée, pour que les autres gardent leur date.
SOIRS = ("v76 v17 v11 v12 v62 v27 v108 v31 v45 v73 v52 v01 v72 v20 v05 v49 v78 v09 v61 v51 v54 v114 v63 v41 v44 v59 v56 v70 v53 v60 v48 v58 v77 v47 v57 v10").split()
MATINS = ("v110 v67 v103 v95 v102 v19 v93 v04 v86 v64 v111 v97 v37 v115 v08 v16 v113 v101 v91 v34 v99 v68 v13 v100 v38 v89 v33 v21 v112 v25 v92 v98 v107 v32 "
          "v06d v90 v22 v07 v23 v35 v03 v29 v39 v30").split()
FEUILLETON = "v79 v80 v81 v82 v84 v85".split()      # jamais un épisode avant le précédent
# Mises de côté le 23/12/2026 : sans date, jamais programmées, jamais présentées. Décidé par la session « Coordination de toutes les sessions », à qui le directeur a confié
# le suivi et les décisions ce jour-là. « serie » : elles parlent de maman, comme la mini-série (la 83 en dévoile la fin : elle sera l'épilogue ; la 109 en est l'idée même) ;
# « promesse » : une bourse ou une offre avancée que l'académie doit pouvoir tenir ; « reprendre » : un texte ou un dessin à refaire (la raison, pour le directeur, dans RAISONS).
# « silence », 25/12/2026 : la voix de synthèse y dit la traduction d'un verset, ou le nom d'Allah (règle du directeur, 24/12 : « ne sont jamais dits par une voix de synthèse »). Le pilote, 9 h 05 :
# « le plan ne promet que ce qui peut sortir ». Elles gardent leur place dans MATINS et SOIRS ; une fois corrigée (la voix se tait, le texte reste) et vue par lui, on ôte son nom d'ici.
SILENCE = "v67 v12 v19 v93 v31 v86 v97 v20 v08 v100 v33 v25 v92 v98 v107 v32 v23 v03 v30".split()
RETENUES = ({v: "serie" for v in FEUILLETON + ["v83", "v109"]} | {v: "promesse" for v in ("v96", "v104", "v105", "v106")} | {v: "reprendre" for v in ("v87", "v88", "v94", "v116")} | {v: "silence" for v in SILENCE})
RAISONS = {"v116": "Vous avez écrit « Rien compris ». Elle joue sur les deux sens du mot « encore » : trop difficile. À réécrire plus simplement.",
           "v87": "Il faut déjà connaître la sourate Quraysh pour comprendre la première phrase. À réécrire.",
           "v88": "On dit « un aigle », et on voit un petit oiseau. À redessiner.",
           "v94": "On voit des Corans empilés, comme posés par terre. À redessiner. Et le sujet peut ouvrir un débat.",
           "v109": "Elle ressemble trop à la mini-série : elle sortira avec elle."}
# Les nouvelles et les refaites, à regarder d'abord : un « Je garde » donné avant cette heure ne compte plus pour elles.
DEPUIS = "2026-12-22T14:00:00Z"
NEUVES = "v116 v115 v113 v114 v110 v79 v80 v81 v82 v83 v84 v85 v95 v103 v111 v89 v97 v107 v112 v98 v86 v100 v102 v104 v99 v91 v94 v87 v105 v92 v101 v93 v88 v106 v90 v96 v108 v109".split()
CORRIGEES = {"v15": "« paix et salut sur lui » se dit maintenant d'un seul trait (25 décembre)."}   # une petite correction demandée par lui : dite à côté de la vidéo, sans lui redemander son « Je garde »
REFAITES = {"v07": "Elle parlait trop vite. Ils sont deux maintenant, avec des silences.", "v34": "Le hadith est maintenant celui que tout le monde connaît (al-Boukhari 5534, Muslim 2628).",
            "v56": "Elle décourageait. Elle finit maintenant sur ce que le parent peut faire ce soir, même avec un grand groupe.", "v02": "Le cœur et le chien sont maintenant dessinés."}
# Une vidéo déjà gardée, corrigée depuis : l'ancienne et la neuve côte à côte, et sa réponse dans `avis/<id>` (« corrigee » ou « ancienne »). Rien n'est remplacé avant. Le film
# corrigé est dans <sortie de faire.py>/attente/<v>-fini.mp4 ; `ancienne` et `corrigee` : le début et la fin de la phrase dans chaque film, en secondes. À vider après sa réponse.
COMPARER = [{"id": "v35-corrigee", "v": "v35", "ligne": "Dans « Une seule sourate », le dernier mot du hadith était dit « l'enseignant ». Il est corrigé. Gardez-vous cette version ?",
             "ancienne": [11.24, 17.61], "corrigee": [11.24, 16.98]}]
# En tête de la page, par paquets de cinq, les meilleures d'abord, avec « Je garde » et un avis franc d'une ligne (demande de la coordination, 23/12/2026, 14 h 05).
# Le paquet suivant attend que le premier ait toutes ses réponses. À remplacer à chaque fournée.
PAQUETS = ["v92 v112 v99 v97 v91".split(), "v98 v86 v107 v100 v90".split(), "v34 v07".split()]
FRANC = {"v92": "ma préférée. On lit le mot « Allah » pour la première fois. Calme, sans blague.",
         "v112": "la plus drôle. Faite pour les groupes de famille. Ceux qui envoient des versets peuvent se vexer.",
         "v99": "la plus forte pour les parents. Elle crie, puis elle demande pardon. Rien de drôle, c'est voulu.",
         "v97": "beaucoup vont se reconnaître : on a dit à Khadija qu'elle ne prononcerait jamais bien. Triste au début.",
         "v91": "lire « Salam » en trente secondes, comme la 36 que vous avez adorée. Un peu moins surprenante.",
         "v98": "les parents qui filment leur enfant. On rit, puis ça pique : certains n'aimeront pas.",
         "v86": "une seule lettre, et « dis » devient « mange ». Très bon début. Elle peut inquiéter ceux qui prononcent mal.",
         "v107": "Allah répond à celui qui récite la Fatiha. Très belle. Elle tient sur un hadith : relisez-le bien.",
         "v100": "pour celui qui n'a plus envie. Sincère et calme. Pas la plus vivante des dix.",
         "v90": "la lettre la plus difficile de l'arabe. Utile, mais elle ressemble à une leçon.",
         "v34": "refaite. Le hadith est maintenant celui que tout le monde connaît.",
         "v07": "refaite. Elle allait trop vite : ils sont deux maintenant, avec des silences."}
TETE = [v for p in PAQUETS for v in p]
RELIRE = "Parole ajoutée aujourd'hui, copiée du recueil et vérifiée. Relisez-la avant qu'elle parte. "
AVANT = {"v01": "Les voyelles de la phrase d'al-Boukhari ont été ajoutées par nous. Relisez-les.",
         "v07": "Nous appliquons ce hadith à la Fatiha apprise à un enfant. Dites-nous si c'est juste.",
         "v94": RELIRE + "Nous disons : ce Coran avertit « celui qui est vivant » (36:70).",
         "v96": RELIRE + "Ce hadith a été dit à propos d'une roqya ; beaucoup de savants l'étendent à l'enseignement. Dites-nous si vous êtes d'accord. Elle parle aussi de la bourse, limitée à 5 élèves sur 100 : gardez-la si vous êtes prêt à recevoir des demandes.",
         "v98": RELIRE, "v106": RELIRE,
         "v107": RELIRE + "Ne sont dits que le début et « Mon serviteur M'a loué ». Nous disons « à chaque verset » : dans le hadith, la dernière réponse couvre les deux derniers versets.",
         "v86": "Elle cite le début d'Al-Ikhlas : « Dis : Il est Allah, Unique. » Relisez-la avant qu'elle parte.",
         "v104": "Est-ce bien ainsi que se passe une ijaza ? Corrigez-nous.",
         "v105": "Hafs : « Maître du Jour ». Warsh : « Roi du Jour ». Relisez, c'est votre domaine.",
         "v93": "Elle promet de lire un prénom des commentaires. Il faudra le faire : gardez-la seulement si vous êtes d'accord."}
# Ne partent pas encore : les nouvelles et les refaites, jusqu'à son « Je garde » (écrire alors leur nom dans gardees.json) ; et celles qui parlent du
# paiement, tant que le site en ligne ne dit pas la même chose que l'application (`calendrier.py --suite` va le vérifier sur le site).
SITE = "v09 v11 v52 v96 v108".split()
GARDEES = json.load(open(os.path.dirname(os.path.abspath(__file__)) + "/gardees.json", encoding="utf-8"))
ATTEND = [v for v in dict.fromkeys(NEUVES + list(REFAITES)) if v not in GARDEES]


def suite(pris, bloque, apres, n):
    """Les n prochains créneaux de TikTok et Facebook après `apres` (9 h et 18 h 30) : [(date, vidéo ou None)]. Un épisode du feuilleton bloqué retient les suivants."""
    from datetime import timedelta
    trou = next((i for i, v in enumerate(FEUILLETON) if v in bloque and v not in pris), None); bloque = set(bloque) | set(FEUILLETON[trou:] if trou is not None else [])
    libre = lambda L: [v for v in L if v not in pris and v not in bloque]
    matin, soir, t, R = libre(MATINS), libre(SOIRS), apres, []
    for _ in range(n):
        t = t.replace(hour=18, minute=30) if t.hour == 9 else (t + timedelta(days=1)).replace(hour=9, minute=0)
        a, b = (matin, soir) if t.hour == 9 else (soir, matin); L = a or b
        R.append((t, L.pop(0) if L else None))
    return R


YOUTUBE_A_DATE = {"2027-01-25": "v54", "2027-02-05": "v39"}      # YouTube va deux fois moins vite : ces deux-là doivent quand même sortir avant le Ramadan


def suite_youtube(candidats, apres, n):
    """YouTube, une vidéo par jour à 18 h 30, dans l'ordre des autres réseaux : [(date, vidéo)]. Jamais moins de 24 heures après la précédente : Buffer refuserait l'envoi."""
    from datetime import timedelta
    fixes = {j: v for j, v in YOUTUBE_A_DATE.items() if v in candidats and j > apres.isoformat()[:10]}; reste = [v for v in candidats if v not in fixes.values()]; t, R = apres, []
    while len(R) < n and (reste or fixes):
        t += timedelta(days=1); t = max(t, t.replace(hour=18, minute=30)); j = t.isoformat()[:10]
        if j in fixes: R.append((t, fixes.pop(j)))
        elif reste: R.append((t, reste.pop(0)))
    return R
