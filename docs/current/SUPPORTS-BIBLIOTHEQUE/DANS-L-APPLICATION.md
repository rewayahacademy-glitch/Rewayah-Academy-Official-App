# Les supports de classe dans l'application : ce qui existe, ce qui manque, ce qui bouge

Une page, demandée par le pilote le 23/12/2026, **avant tout code**. Lu dans `main` du 23/12 (`1a0cddfc1`), et essayé sur une copie à part : la vraie salle a ouvert les trois tailles du Coran et la page de
lettres, côté élève et côté enseignant, sur 390 et 1280. **Rien n'est codé dans l'application.**

## Ce qui existe et qu'on réutilise

| Déjà là | Où | Ce qu'on en fait |
|---|---|---|
| Le dessin d'une page du mushaf : cadre, cartouche, numéros de versets | `features/tc_mushaf/page_madina_15.dart` | **Il sait déjà dessiner une page de 4, 6 ou 8 lignes.** On lui donne d'autres pages, pas un autre lecteur |
| Le moteur des livres : fichiers par tranches, gardés sur l'appareil | `core/livres/`, `web/livres/` | Trois livres de plus, 53 à 60 Ko chacun. Ils sont prêts, au même format : `outils/supports-classe/livres/` |
| Le partage en salle par le code, pas par la vidéo | `ContenuPresente` (`core/video/video_session_provider.dart`) | Il porte déjà le document, sa version, la page et le nombre de pages. L'élève suit l'enseignant sans rien ajouter |
| La Bibliothèque de la salle : couverture, « En cours », page où la classe s'est arrêtée | `salle_enseignant/etagere_supports.dart` | Le livre des lettres, la prière et les invocations y prennent leur place |
| Le pointeur, les traits, l'agrandissement local, tourner la page du doigt | la salle | Ils marchent sur la page du Coran, donc sur ces pages |
| L'âge de la classe | la catégorie de la classe | Il choisit la taille au départ |

## Ce qui manque

1. **Le livre à grands mots dans le lecteur** : la largeur de ligne fixée par le livre, et les petits repères du haut et du bas qui gardent leur taille. L'essai tient en une cinquantaine de lignes
   (`outils/supports-classe/essai-application/lecteur-et-salle.diff.txt`) ; c'est un essai, pas le code à livrer.
2. **Choisir la taille** : au départ selon l'âge de la classe ; l'enseignant peut en changer, et toute la classe suit.
3. **Retenir la place par le verset.** Aujourd'hui, le point de fin de séance retient une page du Mushaf de Médine, de 1 à 604. Le numéro d'une page à grands mots n'y a pas de sens. Sans toucher à la base :
   on note la page de Médine du verset lu ; c'est juste, mais large (une page de Médine fait une quinzaine de pages d'enfant). Mieux, plus tard : ajouter la sourate et le verset. **À trancher.**
4. **Sur un téléphone, la page doit s'arrêter au-dessus des boutons.** Aujourd'hui ils couvrent déjà la dernière ligne du mushaf ; avec quatre lignes, on perdrait un quart de la page.
5. **La page de lettres** : des lettres seules à points ronds, des lignes numérotées, le titre dans la langue de l'élève. Le même cadre, un contenu de ligne nouveau.
6. **La page illustrée** (ablutions, prière, invocations) : un dessin, une parole. Elle n'existe pas du tout.
7. Une couverture par livre, et les textes dans les cinq langues.

## Ce qui bouge pour l'utilisateur

| Écran | Aujourd'hui | Proposé | La demande |
|---|---|---|---|
| Lecteur du Coran, « Lecture agrandie » | Un texte qui défile, à agrandir soi-même | Pour Al-Fatiha et le juz 'Amma : des pages à grands mots, qu'on tourne. Ailleurs : rien ne change | « comme un Coran normal, mais hyper agrandi » (22/12) |
| Salle, page du Coran | Quinze lignes pour tous | Dans ces mêmes sourates, une classe d'enfants s'ouvre en grands mots ; un bouton revient au mushaf | « des caractères adaptés aux différents âges » (23/12) |
| Bibliothèque de la salle | Le Coran, et les documents déposés | S'ajoutent le livre des lettres, puis la prière et les invocations | « que l'enseignant puisse les partager en classe comme le Moussaf actuel » (23/12) |

**Ne bougent pas** : la page de quinze lignes, son cadre, ses numéros de page, les marque-pages, la barre de navigation, les boutons de la salle, « Focus ».

## L'ordre proposé, un petit lot à la fois

1. Le Coran à grands mots dans le lecteur personnel. 2. Dans la salle, avec la taille selon l'âge et la page au-dessus des boutons. 3. La place retenue par le verset. 4. Le livre des lettres, quand ses
leçons sont écrites et relues. 5. La page illustrée.

Chaque lot part d'une branche neuve tirée de `main`. Mêmes fichiers que la session de l'application (salle, lecteur) : c'est le pilote qui dit qui passe, et quand.
