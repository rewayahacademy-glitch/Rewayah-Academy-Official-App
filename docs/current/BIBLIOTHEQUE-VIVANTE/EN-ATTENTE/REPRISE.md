# Reprendre ce lot (écrit le 26/12/2026 à 5 h 50 UTC)

Le directeur veut finir et économiser. Cette session se repose, sans ronde. Le pilote la réveille quand le directeur a lu l'arabe du livre, ou répondu sur le jeu.

## Les têtes prêtes, à ne plus toucher

| Demande | Tête | Ce qui manque |
|---|---|---|
| #1190, la page d'un verset | 5e85fbf8a | la fusion |
| #1140, « Reprendre » | 4a4dc2722 | la fusion, puis ses deux fonctions en base, installées par le pilote dans les minutes qui suivent |
| #1143, les couvertures | 46d2a4990 | la fusion, juste après #1140 ; elle n'a pas besoin de #1115 ; 30 601 essais, aucun échec |
| #1156, la taille en salle | 9858073e9 | la fusion |
| #1115, « Apprendre à lire » | 0deb5828f | la lecture de l'arabe par le directeur |
| #1101, le jeu | 2d13bfec2 | le « Oui » du directeur ; sa suite entière, laissée aux contrôles de GitHub |
| #1200, le détecteur du défaut web | 87a3a2128 | la fusion |

## Au réveil

1. **Le directeur a lu l'arabe** : ses réponses sont sur sa page (« À relire par le directeur », collection `relecture`). Corriger avec `outils/supports-classe/refaire.sh` et la marche à suivre `docs/current/SUPPORTS-BIBLIOTHEQUE/CORRIGER-UN-MOT-DU-LIVRE.md`. Une seule poussée, au mot du pilote. Si une ligne s'ajoute ou s'enlève : prévenir le pilote et la session de l'application en même temps.
2. **#1115 après #1140 et #1143** : la réunion est déjà écrite. `ea9b5523d` réunit #1115, #1140 et #1190 (il est dans la branche `claude/jeu-des-points`). Avec #1143 en plus, un seul fichier se croise, l'étagère de la Bibliothèque : sa version réunie est dans `claude/reunion-essai` (95d21f7cb), avec toutes les autres demandes.
3. **Les flèches, le livre plein écran et le crayon** : prêts, `845c386a7` (dans la branche `claude/jeu-des-points`). La demande s'ouvre après #1115 ; son texte est ici, `demande-fleches.md`.
4. **#1192**, de la session de l'application : un défaut bloquant lui a été donné le 26/12 à 5 h 33 (« Le Coran » à la fin d'un cours, l'écran se vide). À revoir dans sa prochaine tête.
5. **Après la mise en ligne du livre** : proposer au directeur l'image « un seul style » (`docs/current/SUPPORTS-BIBLIOTHEQUE/images/apprendre-un-seul-style.png`) ; la recette est ici, `un-seul-style.patch`.
6. **Jouer l'ensemble comme en ligne** : `outils/essai-comme-en-ligne/`.

Dimanche 27 à midi UTC, un rappel est prévu pour le pilote : si le livre n'est pas en ligne, il décide de l'aperçu pour filmer le jeu.
