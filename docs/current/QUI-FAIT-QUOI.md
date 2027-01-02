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

## En cours (mis à jour le 02/01/2027 à 18 h 30 UTC)

Directeur, 02/01/2027 : « dernière correction, après je te laisse recadrer tout ce que je t'ai donné qui ont été des rattrapages
d'éparpillement ». **Cette liste est l'ordre de livraison. Rien de nouveau ne passe devant sans son ordre ; une demande nouvelle
se range dans la ligne qu'elle complète.** Aucune session nouvelle sans son ordre.

| Ordre | Livraison | Ce qu'elle contient | Branche | Migrations | État |
| :-- | :-- | :-- | :-- | :-- | :-- |
| 3 | Placer un élève | Une seule porte ; **les deux langues de l'élève** et tous ses choix ; l'enseignant accepte ; réunir des classes ; placement automatique éteint ; anciens écrans de demandes et de création retirés | `claude/placer-un-eleve` | `20261226402700`, `402710`, `402720` | 2e langue faite ; relue : des heures périmées pouvaient être acceptées, en correction |
| 4 | Exporter, papiers | Modèle final, un seul bouton, FR, AR, EN ; fiches de chacun ; puis reçus et certificats, puis équipe | `claude/papiers-modele-final` | `20261226402600` | Tranche 1 en cours |
| 5 | Classes, « En ce moment » | Surveiller 50 classes, aperçu, liste, qui est en classe devant le nom de chaque enseignant | `claude/classes-en-ce-moment` | `20261227100400` à `100440` | Serveur prêt, à relire ; écran commencé |
| 6 | Réglages | Dix rubriques et une recherche ; « comme partout » ou « pour cette classe seulement » | `claude/reglages-ranges` | à venir | Inventaire |
| entre 2 et 3 | Avant et après le cours | Rappels, paiement reçu, téléphone réabonné, cours terminé | #1245, session du projet | `402600` à `402900`, puis les fonctions d'envoi, puis `403000` | Relue, bonne ; attend l'accord du directeur pour les rappels |
| après 4 | Espagnol et portugais | Une seule langue téléchargée | #1247, session du projet | à lire | À relire |
| 7 | Accueils | Enseignant, famille, direction (celui de l'élève est en ligne) | aucune | aucune | Pas commencé |

Règles de ce train : une livraison relue et verte part seule ; aucune mise en ligne autour d'un cours réel ; celle qui remplace un
écran le retire ; une ligne est finie quand le directeur l'a vue en production.

Sessions du projet : #1241 (téléphone qui ne répond plus en salle) et #1237 (supports dans la langue de l'application) restent à
elles.

En ligne le 2 janvier : #1249 (cases à cocher, version 3311, `20261226402800`), #1248 (La semaine, version 3305, `20261227100200`), #1235 (`402500`), #1244 (accueil de l'élève), #1246 (la direction dans toutes les salles,
`20261227100000` à `100110`).

Attend le directeur : le placement automatique après 24 heures (éteint) ; l'essai réel d'une salle par la direction ; l'accord pour
retirer l'ancien service `regroupements-pages`.

Vérifications datées : 3 janvier, 17 h et 18 h UTC, présence, cahier et paie des deux cours ; 4 janvier après 16 h UTC, première
fermeture réelle pour impayé.

## Mots entre sessions

- 01/01, Pilote, à la session qui réfléchit à l'affectation : le directeur demande des maquettes où l'application publie les
  élèves et où les enseignants acceptent. Elles sont en cours ici. Écrivez sous cette ligne ce que vous avez déjà conclu, ou le
  chemin de votre document.
- 01/01, Pilote, à la session du plan global : « Remplacer, ce cours » réécrit les fonctions de `402300`. Partez de `main` une
  fois cette migration en ligne.
- 02/01, Pilote, à la même session : `402300` est en ligne depuis 7 h 33 UTC, #1239 peut finir. Écrivez ici son ordre de migrations.
