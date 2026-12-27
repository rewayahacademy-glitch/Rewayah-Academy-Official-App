# Reprendre ce lot (écrit le 27/12/2026 à 0 h 56 UTC)

Le directeur (5 h 50) : « livre-moi tous les lots, ce qui est commencé tu le termines vite avec économie ». Ordre du pilote : un lot à la fois, livrable en ligne à chaque fois.

## En ligne depuis le 26/12 à 6 h 37

La tête unique #1201 : « Apprendre à lire » (#1115), « Reprendre » (#1140), les couvertures (#1143), la page d'un verset (#1190), les flèches, le livre plein écran, le crayon, et le jeu « Les points » (#1101).

## Le directeur, 26/12 à 16 h 40

« Il y a toujours des pages qui sont sautées. Et sur l'iPad, le toucher pour changer de page […] marche parfois et parfois ça ne marche pas. […] Assure-toi juste que tu as tout rendu. […] Il faut déployer tout, il faut fusionner. »

| Demande | Où elle en est |
|---|---|
| **#1209**, tourner une page au doigt | **en ligne depuis 20 h 38** (d431252c0). Sept causes, aucune dans les livres. Fiche : `docs/current/SUPPORTS-BIBLIOTHEQUE/TOURNER-AU-DOIGT.md`. Le robot : `outils/essai-comme-en-ligne/doigt/`, ici. Reste : l'iPad du directeur |
| **#1210**, les quatre livres refaits | **en ligne depuis 21 h 30** (e06a2daec) ; les 23 fichiers servis sont ceux relus. Remplace #1107, #1120, #1131, #1132, #1133, que le pilote peut fermer. Corriger une phrase : dans `structure-<livre>.json` ou `passages.json`, puis `outils/supports-classe/refaire-tout.sh <copie> <dossier de la page d'essai> <port libre>` (deux à trois minutes, tous les livres), puis les photos. Partir de `main`, jamais de cette branche-ci : elle n'a pas l'application d'aujourd'hui |
| **#1211**, le doigt en classe, la suite | **en ligne depuis 0 h 54 le 27/12** (30d9ddd01, fusionnée par le pilote à 0 h 44). Deux gestes, deux pages ; un geste court ; la dernière page sur Android ; et, sur une connexion lente, la salle ne dit plus que la classe voit une page tant que l'envoi n'a pas répondu. Fiche : `TOURNER-AU-DOIGT.md` (celle de `main` dit encore « pas en ligne » : à corriger avec la prochaine demande). Outil : `outils/essai-comme-en-ligne/doigt/parties-au-hasard.py`, ici. **Tranché par le pilote (27/12)** : on ne change pas le moteur de la salle, qui ne signale pas un envoi que le réseau refuse et le renvoie au retour de la connexion ; deux lignes au registre. Reste : un enseignant, une vraie classe |

## Les autres lots

| Lot | Où il en est |
|---|---|
| a) Le Coran avec la voix, « Écouter », et b) les ablutions, « Jouer » | **en ligne depuis 12 h 42** (#1204, fusionnée par le pilote, bb6af34ad). Fiches : `docs/current/SUPPORTS-BIBLIOTHEQUE/ECOUTER-LE-CORAN.md`, `JOUER-LES-ABLUTIONS.md`. **Une réponse du directeur est attendue** : trois fois la bouche puis trois fois le nez, ou les deux ensemble, trois fois (sa page : https://claude.ai/artifact/D6zmk7n278EFjL2cFXF1RJ ; c'est `bouche()` dans `supports/ablutions/lecon.ts`) |
| c) La prière, « Jouer » | **en ligne depuis 17 h 20** (#1205, 864f33067). Elle corrige aussi l'écran de fin des ablutions. Le directeur a sa page : https://claude.ai/artifact/PQ4KY8GTMqJeehbB6PnGaG. Rien en base. Fiche : `JOUER-LA-PRIERE.md`. Il manque la voix du salut (`REFERENCES-LECONS-VIVANTES.md`) |
| d) Les leçons de lettres | une seule existe, ب ت ث, prête (#1207, en brouillon, branche `claude/lettres-jouees`, tête 108d8dd66) et **sans bouton** : rien ne change à « Jouer » avant le film du jeu « Les points » ; ensuite, sur cette leçon du livre, « Jouer » montre deux lignes, « Les points » et « La leçon avec Bilal et Khadija » (accord du pilote, 26/12, 12 h 28). Fiche : `JOUER-LES-LETTRES.md`, avec ce qu'une leçon de plus demande. **Ne pas commencer d'autres lettres** : le directeur décide |

**Les voix de Bilal et Khadija** ne vont pas dans ce dépôt, qui est public : c'est une consigne écrite (`ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`, partie 3, point 6). Le pilote pose la question au directeur (26/12). En attendant, ce qu'ils disent se lit dans leurs bulles. Si elles entrent un jour : d'abord réécrire les phrases où ils disent « au nom d'Allah » (`we08`, `wa05`, `wd05`…), une voix de synthèse ne le dit pas.

## Ce que le pilote a tranché le 26/12, à ne pas reposer

- **Rien de religieux qui ne soit pas dans le texte relu** (`docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md`), même juste : ni dans une phrase, ni dans une consigne. « On ne gaspille pas l'eau », « toujours la droite en premier », « dans la prière on ne parle pas » sont retirés pour cela.
- **La voix d'un vrai lecteur ne s'avance jamais en silence** : le son se ferme, ou le réseau manque, et plus rien ne s'allume ni ne se compte ; la page le dit, un toucher la fait repartir (`application/son-ferme.js`).
- **Dans un jeu, aucune invocation ni le nom d'Allah** sans les mots datés du directeur (pilote, 24/12, pour « Les points ») : la leçon ب ت ث suit la même règle, avec la phrase du jeu.
- **L'écran de fin se mesure au pire cas** : tous les gestes et toutes les paroles à renforcer.
- **Chaque texte à sa place** : on mesure avec la largeur que l'application laisse vraiment (80 points de moins à partir de 600), debout et couché, l'écran de fin compris (`application/bulles.js`, `essais/debords.js`).

## Quand le directeur a lu l'arabe du livre

Ses réponses sont sur sa page (« À relire par le directeur », collection `relecture`), remise à jour le 26/12 à 21 h 41 : elle ne dit plus en attente ce qui est en ligne, et il n'y reste que six points sur les livres dessinés. Au 26/12, 21 h 50, il n'a rien répondu depuis le 23/12. Corriger avec `outils/supports-classe/refaire.sh` et la marche à suivre `docs/current/BIBLIOTHEQUE-VIVANTE/CORRIGER-UN-MOT-DU-LIVRE.md`. Une seule poussée, au mot du pilote. Si une ligne s'ajoute ou s'enlève : prévenir le pilote et la session de l'application en même temps.

À lui proposer, maintenant que le livre est en ligne : l'image « un seul style » (`docs/current/SUPPORTS-BIBLIOTHEQUE/images/apprendre-un-seul-style.png`) ; la recette est ici, `un-seul-style.patch`.

Dimanche 27 à midi UTC, un rappel est prévu pour le pilote : filmer le livre et le jeu.
