# Vague 1 : cahier de chaque agent de construction

Chaque agent lit `RUNBOOK-COMMUN.md` (sa check-liste est obligatoire), puis la section de son lot dans
`../CONTRAT-V1.md`, qui fait foi pour les noms, paramètres, réponses, capacités et plages de migrations. Ce cahier
donne l'objectif, les sources propres au lot et la définition de fini. Un objectif non atteint se rend comme
« bloqué » avec sa cause, jamais comme « presque fait ».

## V1-S-COMPTES (serveur, Sonnet ; relecture Fable avant fusion)
Objectif : corrections K1 à K5 (`../DECISIONS-ARBITREES-2026-11-28.md` §K), réelles côté de la personne.
Sources : `rapports/V0-DIAG-COMPTES.md` (tables, ordre, pièges), précédent PE-A4
`supabase/migrations/20261130984000_pe_a4_comptes_egares.sql`, `20261012130001_rech_back_1_fresh_authz_claims.sql`.
Fini quand : chaque geste est une transaction unique, gardée par capacité, idempotente, motivée, journalisée
(`log_sensitive_access` + journal du contrat), notifie la personne et son foyer ; les scénarios prouvent pour chaque
geste le cas nominal, chaque refus nommé, l'idempotence, la double décision, le rejet de l'ancien jeton, les factures
futures annulées sans suppression, le matricule inchangé, la sortie de classe ; aucune donnée supprimée.

## V1-S-PERSONNES (serveur, Sonnet)
Objectif : phase et signaux de l'élève, état de la famille, listes Arrivées, Élèves, Familles à curseur, arbre d'une
famille, compteurs en un appel. Sources : `../ETUDE-DOMAINE.md` §3, `comptes_admin_page` (20261130969000),
`lister_demandes_admission` (20261130985000), `fiche_eleve_direction` (20261201010000).
Fini quand : les fonctions du contrat rendent les bonnes phases pour chaque cas du scénario (un élève par phase,
superpositions pause et suspension, parti avec facture, adulte qui apprend, famille d'une personne) ; pagination
stable ; recherche nom, courriel, matricule, référence ; temps mesuré sur 2 000 personnes simulées.

## V1-S-PLACEMENT (serveur, Sonnet ; relecture Fable avant fusion)
Objectif : accepter et placer, placer plusieurs (succès partiel ligne par ligne), fratrie au transfert et à la
fusion, mixité des enfants (réglage éteint par défaut), photo obligatoire pour placer un enfant, départ daté.
Sources : `ajouter_eleve_groupe` (20261031200000), `transferer_eleve` et `fusionner_classes` (20261016100100),
`fratrie_verifier` (20261201015000), `accepter_admission` (20261130989000), `photos_personnes`.
Fini quand : chaque règle a son scénario de refus et de réussite ; la fratrie est vérifiée sur les quatre portes ;
la mixité ne change rien tant que le réglage est éteint ; une seule version de chaque fonction reste.

## V1-S-MOTEURS (serveur, Sonnet)
Objectif : implémenter `../MOTEURS.md` à la lettre. Fini quand : tous les cas de référence de `MOTEURS.md` sont des
scénarios SQL qui passent (top 1 attendu), poids dans `app_config`, explications rendues, temps mesuré.

## V1-S-EQUIPE (serveur, Sonnet)
Objectif : catalogue des capacités par rubrique, donner et retirer, gestes d'inscription et de placement ouverts par
capacité (plus seulement le rôle direction), attribution d'un dossier, « mes dossiers », routage des notifications
(DÉCISIONS C8), catalogue des gestes pour l'agent IA. Sources : rapport et PR de `V0-DIAG-EQUIPE`,
`docs/current/BUREAU-EQUIPE/`. Fini quand : un collaborateur invité reçoit exactement les capacités données, et les
scénarios prouvent qu'il ne peut rien de plus ; le super administrateur garde tout.

## V1-S-ANTIFUITE (serveur, Sonnet)
Objectif : DÉCISIONS C1 et C1 bis. Fini quand : les scénarios prouvent le masquage des numéros, e-mails, liens et
pseudos dans les messages enseignant ou collaborateur vers famille ou élève, l'absence de filtre pour le super
administrateur, le signalement à la direction, la lecture tracée sur litige, et qu'un message normal n'est jamais
altéré (faux positifs testés : dates, heures, numéros de sourate et de verset, prix).

## V1-E-BARRE-INSCRIPTIONS (écran, Sonnet)
Objectif : barre latérale (DÉCISIONS C4, ETUDE §9 : Inscriptions, Élèves et familles, Classes avec compteurs ; un
clic ouvre la page, barre réduite comprise) et page Inscriptions (files par phase, dossier de la demande, gestes
accepter, accepter et placer, précisions, e-mail nommé « e-mail », WhatsApp, refuser, sélection groupée).
Fini quand : au moins 10 lignes visibles à 1440 x 900, mesures 1280, 1366, 1440 et 390 écrites dans la PR, cinq
états, arabe de droite à gauche, clair et sombre, une seule barre de défilement, aucune feuille du bas au-dessus de
840 px ; codé contre le port du contrat avec son faux.

## V1-E-ELEVES-FAMILLES (écran, Sonnet)
Objectif : pages Élèves et Familles (marque de famille sur chaque ligne, regroupement par famille, arbre de la
famille), dossier de l'élève fusionné dans `fiche_eleve_direction_page.dart` (pas de seconde fiche) avec classes
conseillées, placer, corrections de comptes K1 à K5, signalements, journal et notes, e-mail nommé.
Fini quand : mêmes critères que la page Inscriptions.

## V1-E-EQUIPE (écran, Sonnet)
Objectif : page Équipe : inviter un collaborateur, capacités par rubrique pour chacun (cases claires, valeur par
défaut visible), notifications reçues, dossiers attribués. Réutiliser `lib/core/equipe/` si possible.
Fini quand : mêmes critères d'écran ; aucune capacité affichée qui n'existe pas au serveur.

## V1-MENAGE (écran, Sonnet)
Objectif : supprimer les pages remplacées selon `rapports/V0-INVENTAIRE-PAGES.md`, garder une redirection par route
supprimée, re-pointer tous les liens, mettre à jour les tests. Fini quand : `verifier_branchement` passe, aucune
route morte, la liste des fichiers supprimés est dans la PR.
