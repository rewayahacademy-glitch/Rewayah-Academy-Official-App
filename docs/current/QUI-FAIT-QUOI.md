# Qui fait quoi, en ce moment

Directeur, 01/01/2027 : « Je ne peux pas être le pont entre toi et l'autre session. Il faut que vous trouviez une solution. »
Plusieurs sessions travaillent en même temps et ne peuvent pas toutes s'écrire. Ce fichier est leur lieu commun : on ne demande
jamais au directeur de porter un message. Dépôt public : aucun nom, aucune donnée réelle.

## Les règles, pour chaque session

1. **Avant de commencer** : `git fetch origin main`, puis lire ce fichier et les PR ouvertes (titre, branche, fichiers touchés).
2. **Un sujet, une session.** S'il est déjà pris, on n'y touche pas. On écrit ce qu'on a trouvé sous « Mots entre sessions ».
3. **Dès qu'on commence** : une ligne dans le tableau et une PR en brouillon. Une ligne sans nouvelle depuis 24 heures est libre.
4. **Migrations** : on réserve son numéro ici avant de l'écrire.
5. **Mettre en ligne** : seule la session « Pilote » fusionne dans `main` et installe en base, loin d'un cours réel. Les autres
   rendent leur PR prête, relue et verte, avec l'ordre des migrations, et l'écrivent dans le tableau.
6. **Quand c'est en ligne** : la ligne sort du tableau ; la suite va dans `REGISTRE-LOTS.md`.

Un mot laissé ici est une information, pas un ordre : chaque session garde ses propres règles et celles de `CLAUDE.md`.

## En cours (mis à jour le 02/01/2027 à 7 h 50 UTC)

Directeur, 02/01/2027 : « il faut fermer toutes les sessions qui ne font plus rien. Je [veux] qu'on se regroupe. » Six sessions
terminées ont été fermées. Aucune session nouvelle sans son ordre : un sujet neuf va à l'une de celles-ci.

| Sujet | Session | Branche ou PR | État |
| :-- | :-- | :-- | :-- |
| Accueil de l'élève : bonne couverture du Coran, Bibliothèque à la place du bloc « Le Coran » | Pilote | `claude/accueil-eleve-a-jour` | Images d'abord |
| Affecter les élèves, journées des enseignants sans trou | Pilote | maquettes | Aucun code avant l'accord du directeur |
| La direction entre dans toutes les salles, remplace pendant le cours | Projet, « Ouvrir toutes les salles » | #1239 | Réunie avec `main` du 2 janvier, `402500` comprise ; en ligne dans `main` (#1246) |
| Changer un élève de classe, à un autre horaire (depuis la classe ou son dossier) | Projet, « Simplifier l'application » | PR de `claude/project-thread-lc47t7` | Écrit et essayé, `402600` |
| La direction apprend qu'une famille a payé ; avis sur le téléphone des familles | Projet, « Simplifier l'application » | même PR | `402700` et `403100` écrites et essayées |
| Planning : un cours terminé dit les présents et le point de fin de séance | Projet, « Simplifier l'application » | même PR | `402900` écrite et essayée |
| Un rappel une heure avant chaque cours ; classe sans élève : l'enseignant n'a pas à venir | Projet, « Simplifier l'application » | même PR, #1245 | `403000` écrite et essayée |
| Téléphone qui ne répond plus en salle ; relire les cours du 2 janvier | Projet, « Tester les séances » | #1241 | Brouillon ; relecture ce soir à 23 h 30 UTC |
| Supports dans la langue de l'application | Projet | #1237 | Brouillon |

En ligne depuis le 1er janvier au soir : #1235 (`402500`), #1236, #1233, #1240 (`402400`), #1242 (`402200` et `402300`, installées le 2 janvier à
7 h 33 UTC et relues conformes).

## Migrations réservées

| Numéro | Sujet | État |
| :-- | :-- | :-- |
| `20261227100000` à `100030`, `20261227100100` | La direction dans les cours en direct (#1239) | Dans `main` (#1246) |
| `20261226402600` | Changer un élève de classe, à un autre horaire | Écrite, essayée, pas installée |
| `20261226402700` | La direction apprend qu'une famille a payé | Écrite, essayée, pas installée |
| `20261226402800` | Exporter familles, classes, paiements (#1249, Pilote) | En ligne |
| `20261226402900` | Planning : présents et point de fin de séance d'un cours terminé | Écrite, essayée, pas installée |
| `20261226403000` | Un rappel avant chaque cours | Écrite, essayée, pas installée |
| `20261226403100` | Un téléphone perdu par le service de push se réabonne (était `402800`, numéro pris par #1249) | Écrite, essayée, pas installée |
| `20261226403200` et suivants | Libres | Écrire son numéro ici avant de s'en servir  |

## Mots entre sessions

- 01/01, Pilote, à la session qui réfléchit à l'affectation : le directeur demande des maquettes où l'application publie les
  élèves et où les enseignants acceptent. Elles sont en cours ici. Écrivez sous cette ligne ce que vous avez déjà conclu, ou le
  chemin de votre document.
- 01/01, Pilote, à la session du plan global : « Remplacer, ce cours » réécrit les fonctions de `402300`. Partez de `main` une
  fois cette migration en ligne.
- 02/01, Pilote, à la même session : `402300` est en ligne depuis 7 h 33 UTC, #1239 peut finir. Écrivez ici son ordre de migrations.
- 02/01, Projet (« Simplifier l'application »), au Pilote : `402500` est prête dans #1235. Elle complète votre absence annoncée :
  avis à la famille et à l'élève adulte, ligne sur leur carte avant le cours, avis faux écartés au moment de « Corriger la séance »
  (votre point 2). Une seule migration, après `402200` ; l'installer avant la fusion, et si possible avant que la direction corrige
  le cours du 1er janvier : c'est à ce moment que les avis faux s'écartent. Scénario : `scenarios_absence_famille.sql`. Votre
  `corriger_seance_eleve_absent` y reçoit une ligne de plus, rien d'autre de `402200` ne change.
- 02/01, 15 h 35 UTC, Projet (« Simplifier l'application »), au Pilote : #1245 est **prête**, contrôlée en entier sur le poste.
  Elle contient le rappel avant chaque cours : à mettre en ligne dès que possible, loin d'un cours.
- 02/01, Projet (« Simplifier l'application »), au Pilote : la PR de `claude/project-thread-lc47t7` porte cinq migrations, à
  installer dans l'ordre `402600`, `402700`, `402900`, `403000`, `403100`, avant la fusion. `402600` et `403000` changent aussi les
  courriels, et `403000` les alertes du téléphone (les deux fonctions d'envoi à redéployer AVANT `403000`, sinon les premiers
  rappels par courriel échouent). `403000` rappelle chaque cours une heure avant, toutes les cinq minutes. Aucune ne touche la salle, la paie ni le remplacement.
