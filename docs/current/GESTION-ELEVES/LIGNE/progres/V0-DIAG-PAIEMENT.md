# V0-DIAG-PAIEMENT : une famille doit pouvoir payer plusieurs mois, dette comprise (28/11/2026)

Demande du directeur : « un élève n'arrive pas à payer plus d'un mois […] il faut permettre à quelqu'un de payer
plusieurs mois y compris sa dette » (DECISIONS-ARBITREES A11).

## Ce qui est prouvé

1. **Les fonctions de production sont identiques au dépôt** (même empreinte md5 pour `rch_options`, `rch_prix_avance`,
   `rch_dette`, `rch_etat`, `rch_ligne_valide`, `recharge_verifier_montants`, `recharge_beneficiaires`,
   `dette_famille_bloque`, `fac_reste_a_payer`, relevée en lecture seule le 28/11).
2. **Un profil en classe qui doit son mois reçoit bien treize offres (dette seule, puis dette + 1 à 12 mois)**
   (`private.rch_options`, `20261204000000_recharge_avance_apres_factures.sql`). Reproduit sur Postgres nu ; déjà
   couvert par `scenarios_paiement_famille.sql` (section 5). La production le confirme : le 27/11 une vérification
   « dette 75,90 $ + 12 mois » est montée jusqu'à une session Stripe réelle de 734,90 $, expirée sans paiement.
3. **Aucune commande n'a jamais été payée en production** (0 sur 36 : 35 périmées `session_expiree`, 1 en préparation).

## Les causes, une phrase chacune

- **Défaut (corrigé ici) : une dette de FAMILLE ouverte bloque tout prépaiement et la famille ne peut pas la payer.**
  `private.dette_famille_bloque` (`20261203100000_paiement_famille_acces.sql:294-322`) refuse toute ligne de
  recapitulatif au-delà de `fac_reste_a_payer`, et le seul geste qui solde une dette de famille est
  `regler_dette_famille`, réservé à la direction (`:262`) : la famille endettée ne peut donc payer qu'un mois, jamais plus.
  Aucune dette de famille n'est ouverte en production aujourd'hui (0) : le défaut est prouvé par le code et par
  scénario, pas par une famille réelle.
- **Règle décidée (conservée) : pas d'avance sans classe.** `private.rch_options` (`20261204000000…:46-52`) : sans
  classe ni créneau, aucune offre ; créneau choisi sans classe active, un mois seulement
  (`DECISION-TARIFS` 23/11, `FAMILLE-SCENARIOS` D4). 16 des 19 profils élèves de production sont dans ce cas.
- **Règle décidée mais muette (non corrigée) : la bourse et l'accès offert.** `private.rch_prix_avance`
  (`20261203000000…:431-449`) refuse un nombre de mois qui dépasse la fin de la bourse, et un accès offert n'a aucune
  offre (prix nul) : « un mois » ou « rien » sans phrase qui l'explique. Un profil d'accès offert de production est dans ce cas.
- **Non prouvé** : pourquoi la session de 734,90 $ du 27/11 a expiré (pas de journal Stripe lu ; le directeur n'a peut-être
  simplement pas payé). Rien dans la chaîne serveur ne l'explique.

## Correctif (relecture Fable du 28/11 comprise)

Migration `20261210100000_paiement_dette_famille_avec_mois.sql` (additive, rejouable trois fois, aucune suppression).

- La dette de famille ouverte (de la devise du foyer) s'ajoute au même paiement dès qu'une ligne dépasse ce qui est dû ;
  `recharge_payer` refuse (« le montant a changé ») dès qu'une ligne dépasse le dû et que les dettes ouvertes ne sont plus
  exactement celles du récapitulatif, même si le récapitulatif n'en avait aucune ; les identifiants des dettes sont figés
  sur la commande (`dettes_famille_ids`).
- Le webhook solde seulement ces dettes (`UPDATE ... RETURNING`) ; l'écart avec la dette payée est un **trop-perçu à
  rendre** (`commandes_recharge.dette_famille_trop_percu_mineur` et ligne `dette_famille_trop_percu` du journal), jamais
  crédité à un profil, jamais perdu. Pas d'alerte à la direction : aucun nouvel événement de notification (liste fermée).
- Un remboursement qui dépasse les allocations, ou une contestation, **rouvre** les dettes soldées par la commande
  (`reglee_par_commande`) ; une contestation gagnée les solde de nouveau. Aucun CHECK de motif n'a eu besoin d'être élargi.
- **La part « dette » ne vit que dans `commandes_recharge.dette_famille_mineur`** (rapprochement Stripe : total de la
  commande = somme des allocations + cette colonne ; elle n'est ni dans les allocations, ni au solde d'un profil, ni dans un
  engagement).
- Le webhook et le remplacement de texte sont rejouables (le nouveau texte est cherché avant de remplacer).
- Edge `_shared/stripe.ts` : ligne « Frais dus par la famille », avec le code de taxe « non imposable » (jamais taxée,
  même avec Stripe Tax). Écran : une ligne au récapitulatif ; une phrase serveur quand la bourse limite les mois ou que
  l'accès est offert ; « un seul mois avant le début des cours » reste affichée quand l'offre est cochée.
- Option « Régler les frais dus » : le serveur la sait (`{"detteFamille": true}`, scénario 8.9) ; **l'écran ne l'envoie pas
  encore** : une famille endettée sans classe ne peut pas encore régler sa dette en ligne depuis l'application.
- Scénarios : `supabase/tests/scenarios_paiement_plusieurs_mois.sql` (52 contrôles), captures
  `docs/current/captures/E2E/paiement-correctif/` (fr et ar, 390) et `journal.txt`.

## Reste

- Installer la migration PUIS déployer la fonction Edge `recharge-payer` ; relecture Fable avant.
- Écran « Régler les frais dus » (point 9) ; alerte à la direction pour un trop-perçu (nouvel événement de notification).
- Un paiement réel de bout en bout n'a jamais eu lieu : « fait » = prouvé par le directeur en production.

## Suite (PR « paiement-suite », seconde relecture Fable, 29/11/2026)

Migration `20261210101000_paiement_suite_trop_percu_reouverture.sql` ; scénarios `scenarios_paiement_suite.sql` (21 contrôles).

- Un remboursement s'impute d'abord sur le **trop-perçu** de la commande (`dette_famille_trop_percu_rendu_mineur`), puis sur les
  allocations, puis sur la dette : rendre un trop-perçu ne débite jamais un enfant.
- Une dette n'est rouverte qu'à hauteur de la part dette remboursée (ce qui dépasse les allocations), au cent près, par un
  reliquat (motif `paiement_rembourse`, `rouvre_commande`) ; un remboursement ciblé sur un profil ne rouvre rien.
- Contestation gagnée : seules les dettes rouvertes par ce litige (`rouvre_litige`) sont resoldées ; déjà repayées : trop-perçu
  de l'autre commande, au journal.
- Écran famille « Régler les frais dus » (carte seulement quand aucun profil n'a de mois d'avance à payer) ; la direction lit
  « Trop-perçu à rendre » dans la fiche de paiement (`paiement.trop_percu`).
- Reste : alerte de notification à la direction (événement à créer) ; un paiement réel de bout en bout.
