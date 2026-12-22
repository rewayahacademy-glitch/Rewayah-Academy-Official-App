"""Les listes des vidéos : leur ordre, celles que le directeur doit regarder, celles qui attendent. Lu par `faire.py` et `publication/calendrier.py`."""
import json, os
# L'ordre de publication. VAL : une utile, le matin ; INS : une d'inscription, le soir. Le feuilleton (79 à 85) revient un matin sur deux, dans l'ordre. SUITE : l'ordre réel, à partir de ce qui n'est pas encore programmé.
VAL = "v36 v69 v02 v66 v65 v24 v18 v26 v15 v28 v14 v110 v79 v67 v80 v95 v81 v19 v82 v103 v83 v111 v84 v86 v85 v97 v07 v112 v91 v34 v87 v100 v16 v92 v102 v88 v13 v99 v89 v21 v94 v32 v105 v98 v90 v27 v107 v104 v101 v93 v31 v106 v37 v22 v20 v06d v12 v64 v73 v25 v29 v39 v38 v17 v35 v63 v68 v23 v01 v08 v30 v33 v03 v04 v05".split()
INS = "v75 v40 v71 v50 v74 v43 v55 v46 v42 v62 v109 v45 v56 v41 v108 v72 v49 v11 v51 v44 v96 v78 v53 v52 v61 v54 v09 v48 v70 v59 v57 v60 v58 v77 v47 v76 v10".split()
# Les nouvelles et les refaites, à regarder d'abord : un « Je garde » donné avant cette heure ne compte plus pour elles.
DEPUIS = "2026-12-22T14:00:00Z"
NEUVES = "v110 v79 v80 v81 v82 v83 v84 v85 v95 v103 v111 v89 v97 v107 v112 v98 v86 v100 v102 v104 v99 v91 v94 v87 v105 v92 v101 v93 v88 v106 v90 v96 v108 v109".split()
REFAITES = {"v07": "Elle parlait trop vite. Ils sont deux maintenant, avec des silences.", "v34": "Le hadith est maintenant celui que tout le monde connaît (al-Boukhari 5534, Muslim 2628).",
            "v56": "Elle décourageait. Elle finit maintenant sur ce que le parent peut faire ce soir, même avec un grand groupe.", "v02": "Le cœur et le chien sont maintenant dessinés."}
RELIRE = "Parole ajoutée aujourd'hui, copiée du recueil et vérifiée. Relisez-la avant qu'elle parte. "
AVANT = {"v01": "Les voyelles de la phrase d'al-Boukhari ont été ajoutées par nous. Relisez-les.",
         "v07": "Nous appliquons ce hadith à la Fatiha apprise à un enfant. Dites-nous si c'est juste.",
         "v94": RELIRE + "Nous disons : ce Coran avertit « celui qui est vivant » (36:70).",
         "v96": RELIRE + "Ce hadith a été dit à propos d'une roqya ; beaucoup de savants l'étendent à l'enseignement. Dites-nous si vous êtes d'accord. Elle parle aussi de la bourse, limitée à 5 élèves sur 100 : gardez-la si vous êtes prêt à recevoir des demandes.",
         "v98": RELIRE, "v106": RELIRE, "v107": RELIRE + "Ne sont dits que le début et « Mon serviteur M'a loué ».",
         "v104": "Est-ce bien ainsi que se passe une ijaza ? Corrigez-nous.",
         "v105": "Hafs : « Maître du Jour ». Warsh : « Roi du Jour ». Relisez, c'est votre domaine.",
         "v93": "Elle promet de lire un prénom des commentaires. Il faudra le faire : gardez-la seulement si vous êtes d'accord."}
# Ne partent pas encore : les nouvelles et les refaites, jusqu'à son « Je garde » (écrire alors leur nom dans gardees.json) ; et celles qui parlent du
# paiement, tant que le site en ligne ne dit pas la même chose que l'application (`calendrier.py --suite` va le vérifier sur le site).
SITE = "v09 v11 v52 v96 v108".split()
GARDEES = json.load(open(os.path.dirname(os.path.abspath(__file__)) + "/gardees.json", encoding="utf-8"))
ATTEND = [v for v in dict.fromkeys(NEUVES + list(REFAITES)) if v not in GARDEES]
