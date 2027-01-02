# Cours en direct : la direction rejoint toutes les salles et remplace l'enseignant (01/01/2027)

Demande du directeur, 01/01/2027 : « avoir un accès dans toutes les salles ouvertes en tant que super admin, et ma signature
dans la salle doit dire direction » ; « remplacer ou accéder ? pourquoi pas les deux ? […] un seul corps avec plusieurs
membres ». Ordre : « fais le nécessaire ».

## La règle, en une phrase

**Une seule vérité, « qui tient le cours »**, écrite par le serveur et lue par la carte, la salle, le planning, les avis, la
présence et la paie. Entrer ne la change jamais ; seuls « Remplacer l'enseignant », « Rendre le cours » et « Je donne ce
cours » la changent.

## Ce que voit la direction

| Endroit | Ce qu'on y lit et ce qu'on y fait |
| :-- | :-- |
| Accueil, page de la classe, planning | **La carte « Cours en direct »** : la classe, la phrase de vérité, qui est là, qui est resté dehors et pourquoi. « Rejoindre » et « Remplacer l'enseignant » ; « Rendre le cours », « Regarder sans être vu » et « Reporter le cours » en second. Une carte par cours, celui qui va mal d'abord ; aucun cours : rien. |
| La salle | La même phrase et les mêmes gestes, dans une barre en haut. Nom affiché : « Direction ». Micro et caméra fermés à l'arrivée. Elle peut couper le micro ou la caméra d'un élève, le faire sortir, le faire revenir. |
| La feuille « Remplacer l'enseignant » | Une seule feuille pour la carte, la salle, le planning et la classe : « Ce cours », « Les prochains », « Les deux ». |

## Les règles

1. L'entrée visible ouvre toutes les salles, dès vingt minutes avant l'heure. **« Regarder sans être vu » garde la règle A7** :
   chez une enseignante, seulement une femme.
   **La règle suit le cours (02/01/2027)** : quand le cours passe à une enseignante, un homme qui regardait sans être vu sort
   aussitôt et lit pourquoi. Il peut revenir, visible, sous le nom « Direction ». Une femme reste.
2. Une décision de la direction est ferme : le premier entré ne la défait plus.
3. L'enseignant remplacé sort, lit qui tient le cours et que sa classe reste la sienne. Son temps réel est payé.
4. Un enseignant nommé qui n'est pas entré après `remplacement.entree_attendue_minutes` (2) : la carte propose un autre nom.
5. « Je donne ce cours » s'offre seulement quand personne ne tient le cours. La recherche d'un remplaçant s'arrête, aucune
   ligne de paie ne s'écrit pour la direction, le point de fin de séance est à elle.
6. À T + 30, le cours n'est pas reporté si la direction est visible avec au moins un élève : elle le donne ou le reporte.
7. Les micros des élèves restent ouverts tant que la direction est visible dans la salle.

## Où c'est écrit

- Base : `supabase/migrations/20261227100000` à `100030` (`direction_cours_en_direct`, quatre morceaux qui se vérifient eux-mêmes) (journal `remplacements_seance`, colonnes
  `decision_direction` et `motif`) ; `20261227100100_guide_direction_visible.sql` (le guide de l'enseignant, partie 10).
- La visite sans être vu chez une enseignante : `20261227100110_visite_regle_femmes.sql` (le jeton, `visites_hors_regle`, la
  seconde entrée de la direction), `_shared/visites_hors_regle.ts`, rejoué chaque minute par `observation-coupure`. Scénario :
  `supabase/tests/scenarios_visite_regle_femmes.sql`.
- Serveur : `create-room-token` (place `admin_visible`, nom « Direction »), `salle-gestes`, `livekit-webhook`, `_shared/`.
- Application : `lib/core/cours_direct/`, `lib/features/cours_direct/`, la salle (`lib/features/salle/salle_page.dart`).
- Supprimés : `feuille_remplacant.dart`, `feuille_reaffectation.dart`, `options_entree_observation.dart` (la feuille et la
  carte les remplacent).

## Mise en ligne, dans cet ordre

1. `20261226402200` à `402500` sont en production (lu le 02/01/2027) ; les 29 fonctions, la vue et la partie 10 du guide
   que ce lot retouche y sont identiques à la base d'essai. **Jamais pendant un cours.**
2. Les six fichiers `20261227100000`, `100010`, `100020`, `100030`, `100100`, `100110`, dans cet ordre, puis les fonctions Edge, puis l'application. L'application d'avant marche avec la base d'après.
3. `supabase/tests/scenarios_cours_en_direct.sql` est rejoué par la CI (`scenarios_rattrapes.txt`, seul sur une copie).

## Les preuves (pile locale, 01/01/2027)

`tool/salle/direction_en_direct.mjs` joue les douze situations du plan avec l'application construite et un vrai serveur vidéo.
Base : `supabase/tests/scenarios_cours_en_direct.sql` (47 contrôles). Écrans : `captures/E2E/COURS-EN-DIRECT/`.

| Situation | Ce qui est vérifié |
| :-- | :-- |
| 1 | Cours normal : la direction entre d'un appui et sort ; l'enseignant et l'élève la voient sous « Direction » |
| 2 | Enseignant absent : l'élève parle à la direction, Bara est désigné, entre ; la direction sort |
| 3 et 4 | Alpha est remplacé pendant son cours, lit que sa classe reste la sienne ; le cours lui est rendu |
| 5 | Personne : la direction donne le cours, aucun report à T + 33, aucune ligne de paie, le point s'ouvre depuis la cloche |
| 6 | « Les prochains » : la classe change de main, le cours en direct ne bouge pas |
| 7 | Cours d'une enseignante : l'entrée visible est admise ; « Regarder sans être vu » n'est pas offert à un homme |
| 8 | Deux comptes de la direction dans la même salle |
| 9 | Élève au mois non réglé : il reste dehors, la carte dit pourquoi, il entre une fois le mois réglé |
| 10 | Le remplaçant ne vient pas : après deux minutes, la carte propose un autre nom |
| 11 | Deux cours à la fois : deux cartes, le plus en difficulté d'abord |
| 12 | Six personnes connectées ; le son d'un élève sur téléphone à chaque arrivée et départ |

Non prouvé : la production, et le son sur un vrai téléphone (le « téléphone » du banc est un écran de téléphone dans Chromium).
