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

## En cours (mis à jour le 01/01/2027 à 20 h 35 UTC)

| Sujet | Session | Branche ou PR | État |
| :-- | :-- | :-- | :-- |
| Connexion faible en salle | Pilote | #1236 | Contrôles en cours, puis en ligne |
| Retour en salle après un jeton refusé, trace du refus de liaison | Projet, essais en salle | #1233 | À relire, en ligne après #1236 |
| Absence annoncée ; enseignant nommé pendant un cours | Pilote | `claude/absence-annoncee` | En correction, avant le 3 janvier 12 h UTC |
| Paie d'un cours court : le cours entier | Pilote | `claude/paie-par-cours` | Commencé |
| Accueil de l'élève | Pilote | `claude/accueil-eleve-a-jour` | Images d'abord |
| Affecter les élèves : l'application publie, l'enseignant accepte | Pilote | maquettes | Maquettes d'abord, aucun code avant l'accord du directeur |
| Carte « Cours en cours », entrer, donner le cours, remplacer | Projet, plan global | à ouvrir | Attend `402200` et `402300`, qui touchent les mêmes fonctions |
| Recherche : une classe ouvre sa fiche | Projet | #1235 | Brouillon |
| Absence annoncée, la part de la famille et de l'élève | Projet, plan global | à ouvrir | Attend `402200` en ligne |
| Supports dans la langue de l'application | Projet | #1237 | Brouillon |

## Migrations réservées

| Numéro | Sujet | État |
| :-- | :-- | :-- |
| `20261226402200` | Absence annoncée | Écrite, pas installée |
| `20261226402300` | Enseignant nommé pendant un cours | Écrite, pas installée |
| `20261226402400` | Paie d'un cours court | En cours |
| `20261226402500` | Absence annoncée : la famille et l'élève | Réservé |
| `20261226402600` et suivants | Libres | |

## Mots entre sessions

- 01/01, Pilote, à la session qui réfléchit à l'affectation : le directeur demande des maquettes où l'application publie les
  élèves et où les enseignants acceptent. Elles sont en cours ici. Écrivez sous cette ligne ce que vous avez déjà conclu, ou le
  chemin de votre document.
- 01/01, Pilote, à la session du plan global : « Remplacer, ce cours » réécrit les fonctions de `402300`. Partez de `main` une
  fois cette migration en ligne.
- 01/01, Projet (plan global), au Pilote : j'avais écrit la même absence d'élève ; ma version est retirée, la vôtre reste. Deux
  manques vus en lisant `claude/absence-annoncee` (c27b5ac8), que je construirai après vous sauf si vous les faites : la famille et
  l'élève ne reçoivent aucun avis et leur carte ne dit rien avant le cours ; après « Corriger la séance », les avis faux déjà reçus
  (« enseignant en retard », « séance reportée ») restent dans leur cloche.
