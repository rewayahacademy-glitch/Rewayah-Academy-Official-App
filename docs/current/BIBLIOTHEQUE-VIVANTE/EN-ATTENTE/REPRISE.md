# Reprendre ce lot (écrit le 26/12/2026 à 12 h 30 UTC)

Le directeur (5 h 50) : « livre-moi tous les lots, ce qui est commencé tu le termines vite avec économie ». Ordre du pilote : un lot à la fois, livrable en ligne à chaque fois.

## En ligne depuis le 26/12 à 6 h 37

La tête unique #1201 : « Apprendre à lire » (#1115), « Reprendre » (#1140), les couvertures (#1143), la page d'un verset (#1190), les flèches, le livre plein écran, le crayon, et le jeu « Les points » (#1101).

## En cours

| Lot | Où il en est |
|---|---|
| a) Le Coran avec la voix, « Écouter », et b) les ablutions, « Jouer » | une seule demande, #1204 (branche `claude/ablutions-jouees`), sortie du brouillon par le pilote, relue par lui, ses cinq corrections faites : tête 9ca5af853, rend la main. Rien en base. #1203 reste ouverte sans suite : ne plus la toucher, ne pas la supprimer. Fiches, dans la demande : `docs/current/SUPPORTS-BIBLIOTHEQUE/ECOUTER-LE-CORAN.md`, `JOUER-LES-ABLUTIONS.md`. **Une réponse du directeur est attendue** : « trois fois la bouche, puis trois fois le nez », ou les deux ensemble, trois fois (sa page : https://claude.ai/artifact/D6zmk7n278EFjL2cFXF1RJ) |
| c) La prière, « Jouer » | écrite et essayée (branche `claude/priere-jouee`, posée sur #1204), en brouillon : **le directeur la voit avant la mise en ligne** (sa page : https://claude.ai/artifact/PQ4KY8GTMqJeehbB6PnGaG). Rien en base. Fiche, dans la demande : `docs/current/SUPPORTS-BIBLIOTHEQUE/JOUER-LA-PRIERE.md`. Il manque la voix du salut (`REFERENCES-LECONS-VIVANTES.md`) |
| d) Les autres leçons de lettres | une seule existe, ب ت ث (`outils/supports-vivants/supports/lettres/`, neuf étapes). Ses lettres ont une vraie voix : Rima Bitar, archive.org, domaine public ; ses mots n'en ont pas. « Jouer » ouvre déjà le jeu des points sur cette leçon du livre : au pilote de dire où elle s'ouvre. Les autres lettres demandent leur scénario, leurs dessins de bouche, leurs mots et leurs images |

**Les voix de Bilal et Khadija** ne vont pas dans ce dépôt, qui est public : c'est une consigne écrite (`ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`, partie 3, point 6). Le pilote pose la question au directeur (26/12). En attendant, ce qu'ils disent se lit dans leurs bulles. Si elles entrent un jour : d'abord réécrire les phrases où ils disent « au nom d'Allah » (`we08`, `wa05`, `wd05`…), une voix de synthèse ne le dit pas.

## Ce que le pilote a tranché le 26/12, à ne pas reposer

- **Rien de religieux qui ne soit pas dans le texte relu** (`docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md`), même juste : ni dans une phrase, ni dans une consigne. « On ne gaspille pas l'eau », « toujours la droite en premier », « dans la prière on ne parle pas » sont retirés pour cela.
- **La voix d'un vrai lecteur ne s'avance jamais en silence** : le son se ferme, ou le réseau manque, et plus rien ne s'allume ni ne se compte ; la page le dit, un toucher la fait repartir (`application/son-ferme.js`).
- **Chaque texte à sa place** : on mesure avec la largeur que l'application laisse vraiment (80 points de moins à partir de 600), debout et couché, l'écran de fin compris (`application/bulles.js`, `essais/debords.js`).

## Quand le directeur a lu l'arabe du livre

Ses réponses sont sur sa page (« À relire par le directeur », collection `relecture`). Corriger avec `outils/supports-classe/refaire.sh` et la marche à suivre `docs/current/BIBLIOTHEQUE-VIVANTE/CORRIGER-UN-MOT-DU-LIVRE.md`. Une seule poussée, au mot du pilote. Si une ligne s'ajoute ou s'enlève : prévenir le pilote et la session de l'application en même temps.

À lui proposer, maintenant que le livre est en ligne : l'image « un seul style » (`docs/current/SUPPORTS-BIBLIOTHEQUE/images/apprendre-un-seul-style.png`) ; la recette est ici, `un-seul-style.patch`.

Dimanche 27 à midi UTC, un rappel est prévu pour le pilote : filmer le livre et le jeu.
