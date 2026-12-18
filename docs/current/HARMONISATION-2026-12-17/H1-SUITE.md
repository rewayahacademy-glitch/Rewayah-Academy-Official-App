# H1-SUITE : être payé, récupérer son argent (18/12/2026)

Ordre du directeur (17/12) : « Celui qui doit payer puisse payer. Celui qui doit être payé puisse
être payé. Celui qui doit récupérer l'argent puisse le récupérer […] On ne veut pas que quelqu'un
essaie de payer, de se faire payer, et qu'il se bloque pour un problème logique ou bug. »
« Payer » : lot H1 (PR #986). Ce lot : **E2** (l'enseignant payé), **R2** (la famille rembourse),
**A1** (l'académie compte juste). Source des scénarios : `H1-ETUDE-SCENARIOS.md` §3 à §6.

Statut : **non prouvé en production** tant que le directeur n'a pas fait les gestes du §5.

## 1. E2 : ce que la production montrait le 18/12 (lecture seule)

20 lignes ouvertes dans `tresorerie_a_reprendre` depuis le 24/10 = **12 séances** (8 séances ont
les deux motifs). Aucun écran n'appelait `decider_tresorerie_duree`, `decider_tresorerie_montant`
ni `reprendre_alimentation_tresorerie`.

| Séances | Motifs | Cause prouvée | Avant ce lot |
| :--- | :--- | :--- | :--- |
| 10, du 24 au 30/10 | « règle absente » (10), « durée indéterminée » (8) | la politique en vigueur à leur date est `v1.0.0`, **sans taux par élève** ; l'ancien calcul horaire demande une règle `regles_remuneration_enseignant` (0 ligne) et un débit par séance dans le portefeuille (jamais écrit depuis la facture mensuelle) | aucun geste ne pouvait les payer : un montant décidé tombait sur « débit absent » ; `decider_tresorerie_montant` refusait les lignes « règle absente » |
| 2, le 14/11 et le 26/11 | « durée indéterminée » | **personne n'est mesuré** : l'enseignant ne l'est pas dans la fenêtre payable (0 et moins d'une minute), aucun élève n'est compté présent (14/11 : aucun inscrit ; 26/11 : 3 inscrits, aucun événement d'élève) ; sous la politique `v2.1.0` (par élève présent), rien n'est dû si personne n'est venu, mais une panne de mesure de toute la séance a exactement la même forme | la file attendait une durée qui ne pouvait rien changer ; une durée décidée recalculait 0 et `reprendre` ne fermait jamais une ligne sans mouvement |

Lien vers l'enseignant : `mes_revenus_enseignant` rendait `regle: null` pour un mois dont la
politique n'a pas de taux (octobre) ; l'écran des revenus levait alors « indisponible ».

## 2. E2 : la chaîne de chaque geste (écrite avant le code)

### Geste A : « Payer cette séance » (octobre, montant fixé par la direction)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Finance > Paie, bloc « Séances à décider » (en tête, avant les réglages, seulement quand la file n'est pas vide) ; lien « Décider des séances en attente » qui ouvre la liste (panneau de côté sur ordinateur, feuille au téléphone) ; sur la séance, « Fixer le montant de cette séance » |
| Feuille | la phrase vraie (« Séance du 24/10, ancienne politique sans taux par élève : la direction fixe le montant ») ; à titre d'information, **« au tarif de paie en vigueur aujourd'hui (politique …) »** le montant calculé par le serveur avec la règle de paie de ce jour (`pai_politique_au`, taux par élève présent et par heure lu dans la politique, jamais en dur), **la version employée nommée**, jamais prérempli ni appliqué ; champ du montant (saisi : aucune règle n'existe pour cette date), dont l'aide dit le plafond (« Au plus 100 $ par séance, plafond fixé dans les réglages de la direction ») ; champ du motif (saisi : c'est la trace de la décision) ; un seul bouton plein « Payer 1,20 $ pour cette séance » (le montant saisi) |
| Attente | action sensible (argent) : le bouton attend le serveur avec l'animation d'attente (`ActionPrincipale.enCours`, DECISION-FLUIDITE) ; double vérification demandée si la session n'est pas en `aal2` (`avecDoubleVerification`) |
| Serveur | `paie_seance_fixer_montant(séance, montant, motif)` : garde direction + compte valide + `aal2` ; refuse (22023, rien n'est écrit) un montant absent, nul ou négatif, un montant au-dessus du plafond (« montant_au_dessus_du_plafond : … depasse le plafond d'une seance, … »), et tout montant si le plafond n'est pas réglé (« plafond_absent ») ; appelle le geste existant `decider_tresorerie_montant` (corrigé : il accepte aussi la ligne « règle absente », refuse un montant absent, applique le même plafond, et refuse une séance déjà payée) ; écrit le motif ; recalcule la séance (`remuneration_due_seance`, qui passe par `pai_due_seance` dès qu'un montant décidé existe) ; ferme les lignes ouvertes de la séance si la paie est écrite |
| Plafond | réglage de la direction `paie.seance_montant_max_mineur` (unité mineure), créé à l'installation à 10000 (100 $) s'il n'existe pas (`ON CONFLICT DO NOTHING`), gardé par un déclencheur (entier de 100 à 100000) ; lu par le serveur à chaque geste, jamais une constante ; réglable dans Configuration > Règles, rubrique « Paie des enseignants » (« Plafond d'un montant fixé pour une séance ») ; au-dessus, l'écran dit « Ce montant dépasse le plafond d'une séance, 100,00 $, fixé dans les réglages de la direction. Rien n'est écrit … » |
| Objet | `tresorerie_a_reprendre` : `decision_montant_minor`, `decision_motif`, `decide_par`, `decide_le`, `traite_le`, `traite_par` ; `tresorerie_mouvements` : `session_debit` (sortie, fonds clients) et `remuneration_due` (entrée, paie à décaisser) ; `paie_seances_motifs` : `decidee_direction` |
| Ligne | devient « Payée 1,20 $ : montant fixé par (nom de la personne) le (date). Motif : … » ; le message en haut n'est qu'un écho |
| Compteurs | la file perd la séance ; le bloc disparaît au prochain chargement quand la file est vide |
| Autres rôles | l'enseignant voit la séance dans ses revenus d'octobre (« Montant fixé par la direction. »), plus jamais « indisponible » ; le relevé de la direction (Paie) la compte dans octobre |
| Ce qui en découle | le montant entre dans « à décaisser » du mois d'octobre ; le versement passe par le circuit existant des paiements aux enseignants |
| Où l'on se retrouve | sur la même ligne, dans le même bloc |

### Geste B : « Retenir 60 minutes » (durée non mesurée, futur)

Même chaîne, serveur `paie_seance_retenir_duree(séance)` : la durée proposée est la fenêtre
payable de la séance (`pai_fenetre` : réglages `seance.duree_minutes_enfant` /
`seance.duree_minutes_adulte`), jamais calculée par Flutter ; le geste existant
`decider_tresorerie_duree` écrit la décision ; le recalcul paie ou dit « rien n'est dû » ; la ligne
se ferme dans les deux cas (une durée tranchée qui donne 0 ferme la séance : avant, elle restait
ouverte à jamais).

### Geste C : « Reprendre la paie de cette séance » (cause corrigée ailleurs)

Pour « réglage de durée absent », « taux de change absent », « montant invalide » : serveur
`paie_seance_reprendre(séance)` ; recalcul ; fermeture si la paie est écrite ou si rien n'est dû.

### Une séance déjà payée dont une ligne est restée ouverte

Aucun geste n'y écrit de décision (avant : « payée 250 » sur l'objet, décision 900 et audit
« montant décidé 900 » à côté). La lecture dit « Payée … » (jamais « en file »), la cause « déjà
payée : une ligne est restée ouverte » et le seul geste « Relire cette séance déjà payée ».
`paie_seance_fixer_montant`, `paie_seance_retenir_duree` et `paie_seance_reprendre` ferment alors
les lignes ouvertes avec le motif « Déjà payée le JJ/MM/AAAA : aucune décision écrite, la paie
reste celle écrite ce jour-là. », sans décision, et écrivent l'audit `tresorerie_seance_deja_payee`
(le geste et la saisie refusée) ; l'écran dit « Déjà payée … le … : rien n'a été décidé, la paie
reste celle écrite ce jour-là. » ; `decider_tresorerie_montant` appelé seul refuse
(« seance_deja_payee »). Choix : fermer plutôt que refuser, parce qu'un refus laisserait la ligne
ouverte et la séance payée resterait « à décider » dans la file (l'objet mentirait encore) ;
fermer ne change aucun argent.

### Personne n'est mesuré : la direction ; rien n'est dû sans elle seulement si l'enseignant est mesuré

La règle : `pai_due_seance` ne dit « rien n'est dû » sans la direction (0, la séance sort de la
file avec « Rien n'est dû : aucun élève compté présent. ») **que si l'enseignant est mesuré présent
et qu'aucun élève ne l'est**. Si personne n'est mesuré (ni l'enseignant ni aucun élève), la séance
reste dans la file de la direction : une panne de mesure de toute une séance a exactement cette
forme, et l'enseignant ne serait jamais payé sans que personne le voie.

Les deux séances de novembre (personne de mesuré) sortent de la file **par un geste explicite de
l'installation**, distinct de la règle : bloc 9 de la migration (fonction `pg_temp.h1s_rattrapage`),
prédicat strict (ligne « durée indéterminée » ouverte, sans décision, seule ligne ouverte de la
séance, séance `ended` d'une classe, politique à taux, non payée, enseignant non mesuré, aucun
élève compté), rejouable (une seconde passe ne change rien), plafonné (plus de 2 lignes : exception,
rien n'est installé), compté (`RAISE NOTICE`). Trace : `traite_le`, `traite_par` nul,
`traite_systeme = 'migration H1-SUITE'`, `traite_motif` « Rien n'est dû : personne n'a été mesuré
présent (ni l'enseignant ni aucun élève). Ligne fermée à l'installation de H1-SUITE, décision du
pilote du 18/12/2026. », et **une ligne `audit_logs` par ligne fermée** (action
`tresorerie_ligne_fermee_installation`, auteur nul = système, `par`, `quoi`, `pourquoi`, séance).
L'enseignant lit ces séances à 0, son élève absent, sans « en attente de la direction ».

## 3. R2 : la famille voit où en est son remboursement

États serveur déjà écrits (`remboursements_demandes.etat`) : `confirmee` (la direction a lancé :
« demandé »), `envoyee` (Stripe a accepté : réponse de `remboursement-stripe`), `remboursee`
(`charge.refunded` traité), `echec` (Stripe a refusé tout de suite). Aucun nouvel état n'est créé.

| Maillon | Ce qui se passe |
| :--- | :--- |
| Geste | la direction lance le remboursement (écran existant, inchangé) |
| Objet | la demande, puis la réponse de Stripe, puis l'événement `charge.refunded` |
| Ligne de la famille | sur la ligne du paiement (mouvements de l'élève côté tuteur, mouvements de l'élève adulte, dernières transactions du foyer, et la page des paiements du foyer `/tuteur/compte/paiements`, encore routée) : « Remboursement de 55 $ demandé par la direction le 18/12. » puis « Remboursement de 55 $ envoyé à votre banque le 18/12. Il apparaît sur votre relevé sous 5 à 10 jours ouvrés environ, selon votre banque. » ; échec : « Le remboursement de 55 $ n'a pas pu partir. La direction en est prévenue et peut le relancer. » (vrai : `private.push1_depuis_remboursement` appelle `notifier_direction('remboursement_echec')`, et `remboursement-stripe` accepte de relancer une demande en échec) |
| Jamais | « Reçu par votre banque » : personne ne le sait (arbitrage du pilote) |
| Source du délai | documentation Stripe, page « Refunds » (docs.stripe.com/refunds), lue le 18/12/2026 : « Your customer sees the refund as a credit approximately 5-10 business days later, depending upon the bank. » |
| Serveur | `private.h1s_remboursement_json(entrée)` ; clé `remboursement` ajoutée par `private.bf1_mouvement_json` (lignes de recharge seulement) et `public.paiements_foyer` |
| Priorité | une demande en cours (`confirmee` : « demandé », `envoyee` : « envoyé ») d'abord ; puis un fait de remboursement (une ligne `remboursements_paiement`, même faite depuis le tableau de bord Stripe, ou une demande `remboursee`) : « envoyé », avec la somme remboursée ; « échec » seulement s'il n'existe rien d'autre. Une seconde demande en échec ne cache jamais l'argent déjà parti |
| Date d'envoi | celle de `charge.refunded` (`remboursements_paiement.cree_le`, écrite une fois) ; **aucune colonne ne garde la date du passage à « envoyée »** (`maj_le` change à chaque réponse, dont l'arrivée de `charge.refunded`) : avant `charge.refunded`, « envoyé à votre banque » se dit sans date, jamais avec la date de la demande |

## 4. A1 : l'académie compte juste (vérifié en lecture seule le 18/12/2026)

Aucune correction : les trois comptes se rapprochent. Requêtes lancées en lecture seule sur la
production (`execute_sql`, aucun appel de fonction), résultats du 18/12 :

| Compte | Source | Résultat |
| :--- | :--- | :--- |
| Encaissé | `wallet_entries` (`reference_type = 'credit'`, confirmé) contre `tresorerie_mouvements` (`source_type = 'encaissement'`), appariés par `source_id = wallet_entries.id` et montant | 1 = 1, 30,00 $ = 30,00 $ ; l'écran Trésorerie (`series_tresorerie`) ne lit que `tresorerie_mouvements` |
| Commandes | `commandes_recharge` par `etat` | 43 commandes, toutes `stale` (aucune payée) : l'unique crédit (15/11) n'a **aucune commande** (`reference_id` nul). Écart à expliquer par le directeur (crédit saisi à la main ou essai) ; rien n'est faux dans les comptes |
| Dû | `factures_mensuelles` `a_financer` de plus de 0 $ | 6 factures, 315,90 $ ; deux factures de décembre à 0 $ restent `a_financer` (aucun lecteur ne les compte : tous filtrent `total_mineur > 0`) ; la facture d'octobre à 0 $ est `financee` sans débit, ce qui est juste |
| Remboursé | `remboursements_demandes`, `remboursements_paiement`, entrées `refund`, mouvements de remboursement | 0 = 0 = 0 = 0 |
| Prestations (paie) | paires `fonds_clients_engages` sortie / `paie_a_decaisser` entrée, même `source_id`, même montant, avec `transfert_id` | 14 = 14 paires, 14,41 $ ; ce sont des transferts : ils ne gonflent ni les encaissements ni les décaissements de l'écran |

Requête principale (lecture seule) :

```sql
WITH c AS (SELECT * FROM public.wallet_entries WHERE reference_type = 'credit')
SELECT (SELECT count(*) FROM c) AS credits,
       (SELECT count(*) FROM public.tresorerie_mouvements WHERE source_type = 'encaissement') AS encaissements,
       (SELECT count(*) FROM c JOIN public.tresorerie_mouvements m
          ON m.source_type = 'encaissement' AND m.source_id = c.id::text AND m.montant_minor = c.amount_minor) AS apparies,
       (SELECT count(*) FROM c JOIN public.commandes_recharge o ON o.id = c.reference_id) AS credits_avec_commande,
       (SELECT count(*) FROM public.remboursements_demandes) AS demandes_remboursement,
       (SELECT count(*) FROM public.remboursements_paiement) AS remboursements,
       (SELECT coalesce(sum(total_mineur), 0) FROM public.factures_mensuelles
         WHERE statut = 'a_financer' AND total_mineur > 0) AS du_mineur;
```

À savoir pour la paie d'octobre : un montant fixé par la direction s'écrit comme toute paie de
séance (`pai_due_seance`) : sortie de « fonds des clients engagés », entrée en « paie à
décaisser ». Les familles n'ont rien payé dans l'application en octobre ; ce coffre tient 15,59 $
le 18/12 (30,00 $ encaissés moins 14,41 $ de prestations). Règle du pilote du 18/12 (Q11,
`DIRECTEUR-2026-12-18-MATIN.md`) : ce coffre ne passe jamais sous zéro ; ce qui manque est pris
sur la trésorerie libre ; s'il n'y en a pas assez, la paie est refusée avec une phrase vraie à la
direction. **Pas encore codée** : elle le sera après l'installation de ce lot ; d'ici là, un
montant fixé ici peut encore faire passer ce coffre sous zéro.

À savoir pour le tarif : la règle de paie du jour est lue par `pai_politique_au`, qui suit
`politique_paie_effet`. En production (lecture du 18/12), cette table fait valoir la paie de
`v2.3.0` (1,90 $ par élève enfant présent et par heure) **dès le 01/12/2026** (décision du
directeur du 11/12, « le guide de l'enseignant prime ») ; 3 séances de décembre sont déjà payées
sous `v2.3.0`. Cela contredit la réponse Q13 du 18/12 (1,99 $ jusqu'au 31/12, `v2.2.0`). Ce lot
ne tranche pas : l'écran nomme la politique employée ; la contradiction est remontée au pilote.

## 5. Les gestes du directeur en production (la preuve)

1. E2 : Finance > Paie : le bloc « Séances à décider » dit « 10 séances terminées attendent une
   décision sur leur paie. » ; « Décider des séances en attente » ; chaque séance d'octobre a sa
   phrase (« Séance du …, ancienne politique sans taux par élève : la direction fixe le montant. »)
   et « Au tarif de paie en vigueur aujourd'hui (politique …), pour information seulement : … » ;
   « Fixer le montant de cette séance » : l'aide dit « Au plus 100 $ par séance » ; saisir 101 :
   « Ce montant dépasse le plafond d'une séance, 100,00 $ … Rien n'est écrit » ; saisir un montant
   et un motif, « Payer … pour cette séance » ; la ligne dit « Payée … : montant fixé par … le ….
   Motif : … » ; dans l'espace de l'enseignant, Revenus, octobre : la séance a son montant et
   « Montant fixé par la direction. »
2. E2 : Configuration > Règles, rubrique « Paie des enseignants » : la ligne « Plafond d'un montant
   fixé pour une séance » dit 100,00 $ et se change (entre 1 $ et 1 000 $).
3. E2 : espace de l'enseignant, Revenus, novembre : les séances du 14/11 et du 26/11 disent « Aucun
   élève présent : rien n'est dû pour cette séance. », et non plus « En attente de la direction ».
4. R2 : sur un paiement réel, lancer un remboursement depuis Finance ; côté famille (fiche de
   l'élève > Mouvements pour le tuteur, Mes finances > mouvements pour l'élève adulte, dernières
   transactions du foyer sur ordinateur) : « Remboursement de … demandé par la direction le … » puis
   « … envoyé à votre banque le …. Il apparaît sur votre relevé sous 5 à 10 jours ouvrés environ,
   selon votre banque. »

Captures (vraies polices, données fictives) : `docs/current/captures/E2E/h1-suite/`.
