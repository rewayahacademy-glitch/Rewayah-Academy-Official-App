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

## Correctif

Migration `20261210100000_paiement_dette_famille_avec_mois.sql` (additive, rejouable) : la dette de famille ouverte
s'ajoute au même paiement dès qu'une ligne dépasse ce qui est dû ; le webhook signé la solde (jamais une dette née
pendant le paiement) sans la créditer à un profil ni à un engagement ; `recharge_payer` refuse si la dette a changé.
Edge `_shared/stripe.ts` : une ligne « Frais dus par la famille ». Écran : une ligne dans le récapitulatif.
Scénarios : `supabase/tests/scenarios_paiement_plusieurs_mois.sql` (30 contrôles).

## Reste

- Installer la migration PUIS déployer la fonction Edge `recharge-payer` (le nom de la ligne) ; relecture Fable avant.
- Dire en mots, dans l'écran, pourquoi un profil sous bourse ou en accès offert n'a pas d'offre de plusieurs mois.
- Un paiement réel de bout en bout n'a jamais eu lieu : « fait » = prouvé par le directeur en production.
