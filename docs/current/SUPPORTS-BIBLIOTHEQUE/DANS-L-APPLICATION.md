# Les supports de classe dans l'application : ce qui existe, ce qui manque, ce qui bouge

Une page, demandée par le pilote le 23/12/2026, **avant tout code**. Corrigée le même jour, après essai : **la salle sait déjà faire presque tout**. Lu dans `main` du 23/12 (`1a0cddfc1`) et essayé sur
une copie à part, avec le vrai livre à grands mots, sur 390 et 1280. **Rien n'est codé dans l'application.**

## Ce qui existe et qu'on réutilise

| Déjà là | Où | Ce qu'on en fait |
|---|---|---|
| **Partager n'importe quel document à pages** : l'ouvrir depuis la Bibliothèque de la salle, la classe suit, tourner la page, le pointeur, l'écriture, agrandir | `SupportDeSalle`, `features/salle_seance/lecteur_support.dart` | Chaque support devient un document de cette liste. **Essayé** : le livre à grands mots s'ouvre, l'élève suit, et la page s'arrête au-dessus des boutons du téléphone. Rien à changer dans la salle |
| **La place exacte de la classe, document par document** | table `classe_position_support`, installée en production (vérifié le 23/12) ; `features/salle/reprise_support.dart` | L'enseignant rouvre à la page exacte. **Essayé** : la classe s'était arrêtée page 27, le livre s'ouvre page 27. La page du grand mushaf n'est pas touchée |
| Un lecteur de pages en images | `SupportDeSalle.images` | Les ablutions, la prière et les invocations illustrées |
| Le dessin d'une page du mushaf : cadre, cartouche, numéros de versets | `features/tc_mushaf/page_madina_15.dart` | Il dessine déjà une page de quatre à huit lignes. On lui donne d'autres pages, pas un autre lecteur |
| Le moteur des livres : fichiers gardés sur l'appareil | `core/livres/`, `web/livres/` | Trois livres de plus, de 53 à 60 Ko chacun, prêts : `outils/supports-classe/livres/` |
| L'âge de la classe | la catégorie de la classe | Il choisit la taille au départ |

## Ce qui manque

1. **Le dessin d'une page à grands mots** : la largeur de ligne fixée par le livre ; en haut, la sourate et ses versets (« An-Naba' 38 - 40 ») ; les petits repères qui gardent leur taille. L'essai tient en une cinquantaine de
   lignes (`outils/supports-classe/essai-application/`) ; c'est un essai, pas le code à livrer.
2. **Mettre les livres dans la liste de la salle**, vide aujourd'hui en production, selon l'âge de la classe. L'enseignant peut changer de taille : on garde le verset, pas le numéro de page.
3. **La phrase de la Bibliothèque** : « La classe voit la page 27 » ne dit rien à personne. Dire la sourate et le verset.
4. **Le point de fin de séance** retient une page du grand mushaf : l'application la remplit seule, d'après le verset à l'écran. L'enseignant n'a rien à chercher.
5. **La page de lettres** : des lettres seules à points ronds, des lignes numérotées, le titre dans la langue de l'élève.
6. Une couverture par livre, et les textes dans les cinq langues.

**Si la classe vient du grand mushaf** et ouvre les grands mots pour la première fois : le livre s'ouvre à la première page d'enfant de cette page-là (décision du pilote, 23/12). Ensuite, à la page exacte.

## Ce qui bouge pour l'utilisateur

| Écran | Aujourd'hui | Proposé | La demande |
|---|---|---|---|
| Bibliothèque de la salle | Le Coran, et les documents déposés | S'ajoute « Coran aux grands mots », puis les lettres, la prière et les invocations | « que l'enseignant puisse les partager en classe comme le Moussaf actuel » (23/12) |
| Salle, classe d'enfants | Quinze lignes pour tous | Dans Al-Fatiha et le juz 'Amma, les grands mots sont proposés d'abord ; le mushaf reste à côté | « des caractères adaptés aux différents âges » (23/12) |
| Lecteur du Coran, « Lecture agrandie » | Un texte qui défile, à agrandir soi-même | Pour ces mêmes sourates : des pages à grands mots, qu'on tourne. Ailleurs : rien ne change | « comme un Coran normal, mais hyper agrandi » (22/12) |

**Ne bougent pas** : la page de quinze lignes, son cadre, ses numéros de page, les marque-pages, la barre de navigation, les boutons de la salle, « Focus ».

## À part : ce qu'il faudrait changer en base (un lot de la session de l'application)

**Pour la classe : rien.** Pour l'élève, chez lui, il manque deux choses. Seuls l'enseignant et la direction peuvent lire la place exacte ; et le point de fin de séance ne connaît que les pages 1 à 604 du mushaf.

1. **Le point de fin de séance retient l'arrêt exact** : dans `point_seance` et `point_seance_journal`, le document, sa page et sa ligne ; pour le Coran, la sourate (1 à 114) et le verset. Tout peut être vide ; la page
   du mushaf (`page_arret`) reste remplie comme aujourd'hui, pour ne rien casser.
2. **L'envoi et la lecture les portent** : `point_seance_envoyer`, l'état du point, et ce que lisent l'élève et sa famille. Attention : ajouter une valeur à une fonction en crée une deuxième du même nom ; prévoir
   l'ancienne et la nouvelle ensemble, le temps que les téléphones se mettent à jour.
3. **L'élève lit où sa classe s'est arrêtée** : une lecture gardée (élève de la classe, son parent), sans jamais écrire. C'est elle qui ouvrira « Réviser » et « Rattraper ce cours » au bon verset.

## L'ordre proposé, un petit lot à la fois

1. Le Coran aux grands mots dans la salle, en document. 2. Le même dans le lecteur personnel. 3. Le livre des lettres, quand ses leçons sont écrites et relues. 4. Les pages illustrées. 5. L'arrêt exact pour l'élève (base).

Chaque lot part d'une branche neuve tirée de `main`. Mêmes fichiers que la session de l'application (salle, lecteur) : c'est le pilote qui dit qui passe, et quand.
