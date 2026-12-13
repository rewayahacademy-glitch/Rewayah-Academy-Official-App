# Plan maître : gestion des élèves, placement, fluidité de la direction (13/12/2026)

Ordre du directeur (13/12/2026) : « Où sont les plans que tu vas suivre ? Où sont les runbooks que tu vas confier à tes
agents ? Les objectifs que chacun d'eux doit atteindre. Comment tu vas faire pour ne pas déraper, pour harmoniser
tout ? » ; « L'application est un environnement, est un seul corps connecté. Chaque changement, minime soit-il, a un
impact sur une autre chose. » Aucune donnée d'élève dans ce fichier : le dépôt est public.

## 0. Ce qui est faux, d'abord

1. Le pilote a commencé par une petite correction (le message violet), parce que c'était la dernière plainte, au lieu
   de suivre un plan et des priorités. Cette correction (PR #942) contredisait une règle de la salle : elle est
   suspendue et sera refondue dans le lot 4 ci-dessous, à sa place.
2. Les maquettes du 13/12 ont été faites vite : elles n'ont pas repris le système de Claude Design (« Rewayah Academy
   Design System »), ni le pied de page à médaillon, ni la grammaire des affiches. Les fiches imprimables sont faites
   pour cliquer, pas pour imprimer. Elles sont à refaire (lot 7), après le document de comportement.
3. Sept familles ont reçu le 12/12 un courriel qui annonçait « dès deux élèves » : faux (règle : le réglage `groupe.minimum_lancement`, 4 au 13/12).

## 1. La méthode : un seul corps

Chaque lot commence par **sa carte des conséquences** avant toute ligne de code : pour chaque geste qu'il touche, la
chaîne complète de ce qui change, visible ou invisible. Modèle (le geste « placer un élève dans une classe ») :

| Maillon | Ce qui change | Où on le vérifie |
| :--- | :--- | :--- |
| Le bouton | Forme « en cours », puis état final ; jamais figé (§7 de CONTRAT-NAVIGATION) | Test du widget |
| Le serveur | Une écriture, une seule ligne de vie, un journal | Scénario SQL |
| L'objet | La phrase d'état de l'élève : « En classe : <classe>, <jours>, avec <enseignant> » | Dossier, ligne, volet |
| Les listes | L'élève quitte « À placer », entre dans « En classe » ; la demande de créneau se ferme | Les deux listes |
| Les compteurs | Barre latérale, tableau de bord, famille, classe (effectif, places restantes) | Chaque compteur nommé |
| Les autres personnes | La famille (accueil, notification, courriel), l'enseignant (sa classe), l'équipe | Leur écran, leur message |
| Ce qui en découle | Seuil atteint ou non, paiement attendu, salle et emploi du temps, présence | La règle qui le pose |
| Le retour | Où l'on reste, ce qui arrive ensuite (dossier suivant), « Annuler » si réversible | Capture |

Règle : un maillon sans vérification nommée est un maillon qui sera oublié. La carte est dans la PR du lot ; elle est
lue par le vérificateur d'harmonisation (§4).

Gestes du domaine à cartographier (un par ligne dans la carte d'ensemble, `GESTION-ELEVES/CARTE-CONSEQUENCES.md`,
écrite au lot 0) : choisir un créneau (famille), prendre en charge une demande, regrouper, créer une classe depuis des
demandes, placer, changer de classe, suspendre ou mettre en pause, reprendre, faire partir, demander le numéro
WhatsApp, ajouter le numéro, corriger une donnée ou la photo, définir le niveau, confier un geste à un collaborateur,
imprimer ou partager une fiche.

## 2. Priorités et lots, dans l'ordre

La liste exhaustive des 91 actions, chacune rattachée à un lot : `INVENTAIRE-ACTIONS-2026-12-13.md`. Un lot n'est fini
que quand toutes ses lignes sont prouvées.

L'ordre suit une seule question : **qu'est-ce qui empêche aujourd'hui un humain de mettre un élève inscrit dans une
classe ?** D'abord la vérité des données (tout écran juste repose sur elles), puis le socle commun (comportement,
fluidité) que chaque écran réutilise, puis les écrans, puis ce qui en sort (fiches, délégation).

| Lot | Objectif mesurable | Dépend de | Agent |
| :--- | :--- | :--- | :--- |
| **0. Socle de cohérence** | `CONTRAT-COMPORTEMENT` relu ; carte des conséquences des 16 gestes écrite ; liste des composants communs à utiliser (aucun écran n'en compose un autre) | rien | pilote |
| **1. Vérité serveur** | Seuil `groupe.minimum_lancement` (seul réglage) lu partout, doublon supprimé ; langue de secours prise en réserve ; aucune classe de test proposée ; enseignants candidats proposés ; journal sans faux « refusé » ; compteur « en classe » juste. Chaque point a un scénario SQL | 0 | opus, `supabase/` seulement |
| **2. Fluidité de la direction** | Retour sur une page déjà vue < 200 ms ; défilement sans saccade à 90 Hz ; première donnée < 1 s ; p95 des fonctions < 150 ms. Mesuré avant et après | 0 | un spécialiste (cache, coquille, base), zones séparées |
| **3. Page Élèves (style A)** | Une liste par situation (à placer, bloqués, demandes, en classe, en pause, partis) ; comprendre un élève en 5 s par sa phrase d'état ; recherche par nom, téléphone, e-mail, matricule | 1, 2 | opus |
| **4. Demandes et placement (style B)** | Prise en charge par un bouton ; placer en 3 gestes ; chaque créneau montre ses élèves, ses enseignants possibles, ce qui manque (4/5) ; les retours suivent CONTRAT-COMPORTEMENT §2 (refonte de la PR #942) | 1, 3 | opus |
| **5. Famille (style C) et WhatsApp** | Un seul composant WhatsApp ; « Demander le numéro » et « Ajouter le numéro » ; correction de toute donnée et de la photo ; niveau défini à la main, relié au programme | 3 | sonnet |
| **6. Délégation** | Chaque geste s'active par mission ; un geste non activé devient « Proposer à la direction » ; le collaborateur voit les mêmes écrans, moins ce qui ne lui est pas confié | 3, 4, 5 | sonnet |
| **7. Fiches imprimables et story** | Style de Claude Design et des affiches (pied de page à médaillon, palette, polices) ; tableaux simples lisibles sur papier ; signature par code QR qui relie la fiche à l'académie ; aucune donnée sensible | 1, décisions §5 | opus |

Quatre agents au plus en même temps, zones de fichiers séparées. Les lots 1 et 2 tournent ensemble ; 3 attend 1 et 2.

## 3. Le cahier de chaque agent (runbook commun)

Le runbook des agents existe déjà : `LIGNE/RUNBOOK-COMMUN.md` (on ne le recrée pas). Chaque agent le reçoit, plus ce
cahier rempli pour son lot, et rien d'autre à deviner. Les lignes de `INVENTAIRE-ACTIONS-2026-12-13.md` que son lot
porte (table « Correspondance lots vers lignes ») sont ses critères ; aucune n'est laissée de côté :

1. **Objectif** : la ligne du tableau §2, mot pour mot, et les critères numérotés qui en découlent.
2. **À lire avant d'écrire** : CLAUDE.md, `CONTRAT-COMPORTEMENT-2026-12-13.md`, `CONTRAT-NAVIGATION.md`, la carte des
   conséquences de ses gestes, l'inventaire de l'existant (`INVENTAIRE-NON-BRANCHE`, l'inventaire des maquettes), les
   lots du REGISTRE qui touchent sa zone. Il cherche ce qui fait déjà la chose avant d'écrire une ligne.
3. **Zone** : les fichiers qu'il peut toucher, et ceux qu'il ne touche pas (ceux des autres agents).
4. **Interdits** : recréer un composant qui existe ; une page à côté d'une ancienne ; un message hors de l'avis en
   haut ; une action déclenchée par une ouverture ; une valeur, une durée ou une couleur hors des jetons.
5. **Preuve** : chaque critère devient un test ; captures 390, 1280 et 1440 avec les vraies polices ; la carte des
   conséquences cochée maillon par maillon ; les cinq questions de CONTRAT-COMPORTEMENT §5.
6. **Compte rendu unique** : d'abord ce qui n'est pas fait ou pas prouvé, puis la PR.

## 4. Comment rien ne dérape : l'harmonisation

1. **Une source par chose** : un comportement (CONTRAT-COMPORTEMENT), une navigation (CONTRAT-NAVIGATION), un style
   (Claude Design et `lib/core/theme`), une phrase d'état par objet (calculée par le serveur, la même partout).
2. **Avant le lot** : le pilote relit la carte des conséquences de l'agent ; un maillon manquant renvoie le cahier.
3. **Après chaque lot** : un vérificateur indépendant (un agent qui n'a pas écrit le lot) suit chaque geste du lot sur
   tous les écrans de la carte, et confronte les captures du lot à celles des lots voisins côte à côte : même phrase
   d'état, même avis, mêmes compteurs, mêmes composants. Une différence non justifiée bloque la fusion.
4. **À la fin des lots 3 à 6** : une passe d'harmonisation sur le parcours entier (une demande de créneau, de la
   famille à la classe ouverte), écran par écran, avec un tableau « attendu / vu » ; c'est ce parcours que le directeur
   refait en production pour la preuve.

## 5. Décisions : déjà prises, à lire et non à redemander

Le directeur (13/12/2026) : « ça a été traité je pense 59 fois […] ça a déjà été fait comme configurations que je
change comme je veux ». Le pilote ne repose aucune de ces questions :

1. **Seuil d'ouverture** : le réglage `groupe.minimum_lancement` (4, `20261017110800_af_l2_08_reglages_decisions_1410.sql`),
   que le directeur change dans ses réglages. Le `seuil_ouverture` à 2 posé le 10/12 est un doublon (directeur, 13/12/2026 :
   « Pour le seuil c'est un faux débat, le vrai existe il faut juste supprimer le doublon ») : le lot 1 fait lire partout
   ce seul réglage, sans valeur en dur, et supprime le doublon. Aucun réglage adulte.
2. **Élève suspendu** : accès coupé, place gardée jusqu'au paiement ou à la levée (`ETUDE-DOMAINE.md:78`).
3. **Premier paiement** : déclenché à l'entrée en classe (`private.fac_premier_paiement_a_l_entree`).
4. **Fiches à partager** : le prénom, l'âge et l'horaire d'un enfant peuvent y figurer (directeur, 13/12/2026 : « Oui,
   on peut les montrer »).
5. **Courriel « dès deux élèves »** : pas de nouvelle question au directeur ; aucun courriel de correction n'est envoyé
   sans son ordre.
6. **Prise en charge d'une demande** : par un bouton, jamais à l'ouverture (directeur, 13/12/2026) ; la règle
   « ouvrir la demande suffit » de `CYCLE-DEMANDE-CRENEAU.md` est caduque (`CONTRAT-COMPORTEMENT` §1).
7. **PR #840** : fusionnée (la session du 09-13/12 l'a dite « en attente » : c'était faux).
