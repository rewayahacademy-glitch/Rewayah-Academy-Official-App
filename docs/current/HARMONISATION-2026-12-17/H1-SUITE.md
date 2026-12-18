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
| 2, le 14/11 et le 26/11 | « durée indéterminée » | enseignant non mesuré dans la fenêtre payable (0 et moins d'une minute), **aucun élève compté présent** : sous la politique `v2.1.0` (par élève présent), rien n'est dû, quelle que soit la durée | la file attendait une durée qui ne pouvait rien changer ; une durée décidée recalculait 0 et `reprendre` ne fermait jamais une ligne sans mouvement |

Lien vers l'enseignant : `mes_revenus_enseignant` rendait `regle: null` pour un mois dont la
politique n'a pas de taux (octobre) ; l'écran des revenus levait alors « indisponible ».

## 2. E2 : la chaîne de chaque geste (écrite avant le code)

### Geste A : « Payer cette séance » (octobre, montant fixé par la direction)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Finance > Paie, bloc « Séances à décider » (en tête, avant les réglages, seulement quand la file n'est pas vide) ; lien « Décider des séances en attente » qui ouvre la liste (panneau de côté sur ordinateur, feuille au téléphone) ; sur la séance, « Fixer le montant de cette séance » |
| Feuille | la phrase vraie (« Séance du 24/10, ancienne politique sans taux par élève : la direction fixe le montant ») ; à titre d'information, **« au tarif d'aujourd'hui »** le montant calculé par le serveur avec la politique en vigueur ce jour (taux par élève présent et par heure lu dans la politique, jamais en dur), jamais prérempli ni appliqué ; champ du montant (saisi : aucune règle n'existe pour cette date), champ du motif (saisi : c'est la trace de la décision) ; un seul bouton plein « Payer 1,20 $ pour cette séance » (le montant saisi) |
| Attente | action sensible (argent) : le bouton attend le serveur avec l'animation d'attente (`ActionPrincipale.enCours`, DECISION-FLUIDITE) ; double vérification demandée si la session n'est pas en `aal2` (`avecDoubleVerification`) |
| Serveur | `paie_seance_fixer_montant(séance, montant, motif)` : garde direction + compte valide + `aal2` ; appelle le geste existant `decider_tresorerie_montant` (corrigé : il accepte aussi la ligne « règle absente ») ; écrit le motif ; recalcule la séance (`remuneration_due_seance`, qui passe par `pai_due_seance` dès qu'un montant décidé existe) ; ferme les lignes ouvertes de la séance si la paie est écrite |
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

### Sans geste : « Rien n'est dû, aucun élève compté »

`pai_due_seance` ne met plus en file une séance close (`ended`) dont aucun élève ne compte
(ancienne règle : aucun présent ; règle de décembre : aucun poids) : rien n'est dû quelle que soit
la durée. Les deux séances de novembre sortent de la file à l'installation (bloc de la migration,
prédicat strict, rejouable, plafonné à 2 lignes) avec `traite_le`, `traite_motif`,
`traite_systeme = 'migration_h1_suite'`. L'enseignant lit la séance à 0 avec « Aucun élève présent :
rien n'est dû pour cette séance. »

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
le 18/12 (30,00 $ encaissés moins 14,41 $ de prestations) et aucune règle n'interdit qu'il passe
sous zéro. Question au directeur dans le bilan.

## 5. Les gestes du directeur en production (la preuve)

1. E2 : Finance > Paie : le bloc « Séances à décider » dit « 10 séances terminées attendent une
   décision sur leur paie. » ; « Décider des séances en attente » ; chaque séance d'octobre a sa
   phrase (« Séance du …, ancienne politique sans taux par élève : la direction fixe le montant. »)
   et « Au tarif d'aujourd'hui, pour information seulement : … » ; « Fixer le montant de cette
   séance », saisir un montant et un motif, « Payer … pour cette séance » ; la ligne dit « Payée … :
   montant fixé par … le …. Motif : … » ; dans l'espace de l'enseignant, Revenus, octobre : la séance
   a son montant et « Montant fixé par la direction. »
2. E2 : espace de l'enseignant, Revenus, novembre : les séances du 14/11 et du 26/11 disent « Aucun
   élève présent : rien n'est dû pour cette séance. », et non plus « En attente de la direction ».
3. R2 : sur un paiement réel, lancer un remboursement depuis Finance ; côté famille (fiche de
   l'élève > Mouvements pour le tuteur, Mes finances > mouvements pour l'élève adulte, dernières
   transactions du foyer sur ordinateur) : « Remboursement de … demandé par la direction le … » puis
   « … envoyé à votre banque le …. Il apparaît sur votre relevé sous 5 à 10 jours ouvrés environ,
   selon votre banque. »

Captures (vraies polices, données fictives) : `docs/current/captures/E2E/h1-suite/`.
