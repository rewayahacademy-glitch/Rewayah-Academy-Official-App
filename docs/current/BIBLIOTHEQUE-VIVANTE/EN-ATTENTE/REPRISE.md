# Reprendre ce lot (écrit le 26/12/2026 à 8 h 45 UTC)

Le directeur (5 h 50) : « livre-moi tous les lots, ce qui est commencé tu le termines vite avec économie ». Ordre du pilote : un lot à la fois, livrable en ligne à chaque fois.

## En ligne depuis le 26/12 à 6 h 37

La tête unique #1201 : « Apprendre à lire » (#1115), « Reprendre » (#1140), les couvertures (#1143), la page d'un verset (#1190), les flèches, le livre plein écran, le crayon, et le jeu « Les points » (#1101).

## En cours

| Lot | Où il en est |
|---|---|
| a) Le Coran avec la voix, « Écouter » | #1203, tête e3997484d, en relecture chez le pilote depuis 7 h 09 : ne rien y pousser sans son mot. Rien en base. Fiche : `docs/current/SUPPORTS-BIBLIOTHEQUE/ECOUTER-LE-CORAN.md` (dans la demande) |
| b) Les ablutions, « Jouer » | écrite et essayée : branche `claude/ablutions-jouees`, posée sur #1203. Rien en base. Fiche : `docs/current/SUPPORTS-BIBLIOTHEQUE/JOUER-LES-ABLUTIONS.md` (dans la demande) |
| c) La prière | commencée : la même mécanique (`outils/supports-vivants/application/`, « Ajouter une leçon » dans `LISEZ-MOI.md`). Six paroles sur sept ont leur vrai lecteur chez archive.org ; il manque un « salut » au droit clair |
| d) Les autres leçons de lettres | après c) |

**Les voix de Bilal et Khadija** ne vont pas dans ce dépôt, qui est public : c'est une consigne écrite (`ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`, partie 3, point 6). Le pilote pose la question au directeur (26/12). En attendant, ce qu'ils disent se lit dans leurs bulles. Si elles entrent un jour : d'abord réécrire les phrases où ils disent « au nom d'Allah » (`we08`, `wa05`, `wd05`…), une voix de synthèse ne le dit pas.

## Ce qui attend le pilote

| Demande | Tête | Ce qui manque |
|---|---|---|
| #1156, la taille en salle | 9858073e9 | la fusion |
| #1200, le détecteur du défaut web | 87a3a2128 | la fusion |
| #1192, de la session de l'application | sa prochaine tête | revoir « Le Coran » à la fin d'un cours : l'écran se vidait (dit le 26/12 à 5 h 33) |

## Quand le directeur a lu l'arabe du livre

Ses réponses sont sur sa page (« À relire par le directeur », collection `relecture`). Corriger avec `outils/supports-classe/refaire.sh` et la marche à suivre `docs/current/BIBLIOTHEQUE-VIVANTE/CORRIGER-UN-MOT-DU-LIVRE.md`. Une seule poussée, au mot du pilote. Si une ligne s'ajoute ou s'enlève : prévenir le pilote et la session de l'application en même temps.

À lui proposer, maintenant que le livre est en ligne : l'image « un seul style » (`docs/current/SUPPORTS-BIBLIOTHEQUE/images/apprendre-un-seul-style.png`) ; la recette est ici, `un-seul-style.patch`.

Dimanche 27 à midi UTC, un rappel est prévu pour le pilote : filmer le livre et le jeu.
