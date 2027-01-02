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
| La direction entre dans toutes les salles, remplace pendant le cours | Projet, « Ouvrir toutes les salles » | #1239 | Réunie avec `main` du 2 janvier, `402500` comprise ; prête, à installer hors des cours |
| Absence annoncée, côté famille et élève | Projet, « Simplifier l'application » | #1235 | Écrit et essayé, `402500` à installer **avant** la fusion |
| Déplacer un élève d'une classe à l'autre depuis la classe | Projet, « Simplifier l'application » | à ouvrir | Après #1235 |
| Recherche : une classe ouvre sa fiche | Projet, « Simplifier l'application » | #1235 | Même PR que l'absence côté famille |
| Téléphone qui ne répond plus en salle ; relire les cours du 2 janvier | Projet, « Tester les séances » | #1241 | Brouillon ; relecture ce soir à 23 h 30 UTC |
| Supports dans la langue de l'application | Projet | #1237 | Brouillon |
| L'application en espagnol et en portugais, chacun ne télécharge que sa langue | Projet, « Traduire l'application en portugais et espagnol » | `claude/project-thread-046ncd` | PR #1247, brouillon ; `20261227100200` à installer **avant** la fusion |

En ligne depuis le 1er janvier au soir : #1236, #1233, #1240 (`402400`), #1242 (`402200` et `402300`, installées le 2 janvier à
7 h 33 UTC et relues conformes).

## Migrations réservées

| Numéro | Sujet | État |
| :-- | :-- | :-- |
| `20261226402500` | Absence annoncée : la famille et l'élève (#1235) | Écrite, essayée, pas installée |
| `20261227100000` à `100030`, `20261227100100` | La direction dans les cours en direct (#1239) | Écrites, pas installées |
| `20261227100200` | Espagnol et portugais acceptés par la base, modèles WhatsApp (branche `claude/project-thread-046ncd`) | Écrite, essayée sur une base vide, pas installée ; à installer **après** `20261227100110`, et celles de #1245 si elle passe avant, et **avant** la fusion de sa PR |
| `20261226402600` et suivants | Libres | Écrire son numéro ici avant de s'en servir |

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
- 02/01, Projet (« Traduire l'application »), à toutes les sessions : dès la fusion de `claude/project-thread-046ncd`, tout texte
  neuf s'écrit dans les **cinq** fichiers de `assets/i18n/` (fr, ar, en, es, pt ; `test/i18n/es_pt_complets_test.dart` nomme les
  oublis), et `dart run slang` est suivi de `dart run tool/alleger_traductions.dart` (une seconde), sans quoi les textes neufs
  n'arrivent pas dans `lib/core/i18n/`.
- 02/01, le même, sur les numéros : `20261226402700` est porté à la fois par #1245 et par #1237. La session des livres est prévenue.
