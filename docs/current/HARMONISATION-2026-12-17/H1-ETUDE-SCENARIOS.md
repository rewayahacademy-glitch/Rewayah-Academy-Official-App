# H1 PAIEMENT : étude des scénarios (17/12/2026)

Lot H1 de l'harmonisation du 17/12/2026. Cahier : `H1-PAIEMENT.md`. Tout ce qui suit a été lu dans le code de
`main` et, en lecture seule, dans la base de production le 17/12. Rien n'a été écrit en production.

## 0. La vérité d'abord

1. **Aucun paiement réel n'a jamais abouti dans l'application.** 43 commandes, 0 payée ; la seule écriture d'argent
   de la base est une saisie manuelle.
2. **La cause la plus probable est dans notre formulaire, elle est corrigée dans ce lot, mais elle n'est pas prouvée
   par un vrai paiement.** Je n'ai pas de clé Stripe de test ici : la preuve est un paiement réel du directeur
   (§1.3).
3. **20 séances tenues attendent une décision de paie que la direction ne peut prendre depuis aucun écran** (§3,
   ENS-4). Non corrigé dans ce lot.
4. **Le remboursement n'a jamais été exercé en production** (0 ligne). La famille ne voit ni « demandé » ni
   « reçu par votre banque » ; elle voit le remboursement une fois fait (§4, FAM-5). Non corrigé dans ce lot.
5. Les conditions générales (`cgv.s4`) disent encore « La taxe due selon votre pays est ajoutée au paiement » :
   c'est un texte de contrat, je ne l'ai pas modifié sans décision écrite. Le site public porte les mêmes phrases
   (zone H8).

## 1. Les 43 commandes jamais payées

### 1.1 Ce que dit la base (17/12, lecture seule)

| Fait | Valeur |
| :--- | :--- |
| Commandes | 43 : 42 `stale` motif `session_expiree` (environnement `live`), 1 `preparing` depuis le 01/11 (jamais partie chez Stripe) |
| Foyers | 3 : un foyer de 8 membres créé le 24/10 porte 36 commandes (montants jusqu'à 1 296 $, très probablement les essais de la direction) ; un foyer 6 commandes (02/11 et 08/11) ; un foyer 1 commande (03/12) |
| Événements Stripe reçus | 46, **tous** `checkout.session.expired`, arrivés 29 minutes en moyenne après la création (30 au plus) |
| `checkout.session.completed` reçus | 0 |
| Journal des fonctions (12/12) | `recharge-payer` répond 200 (session créée) ; `stripe-webhook` répond 200 aux expirations (signature valable) |
| Foyer avec deux factures de 55 $ impayées | 0 commande : cette famille n'a jamais essayé |

Le serveur crée la session, Stripe la garde 30 minutes, personne ne la paie, Stripe l'expire, le webhook le note.
Le circuit serveur fonctionne ; **rien n'est jamais arrivé jusqu'à la confirmation du paiement**.

### 1.2 La cause

Depuis le 06/11 (et seule forme depuis le 23/11), le formulaire est Stripe Checkout `ui_mode: 'elements'`, monté par
`lib/core/finance/formulaire_stripe_web.dart`. Ce fichier appelait `actions.confirm()` **sans jamais lire le total
de la session**. Or Stripe.js (le fichier réellement servi le 17/12 par `js.stripe.com/dahlia/stripe.js`, étape
`ensureAmountRead`) refuse alors la confirmation par une exception :
« checkout.confirm() - You must read the session's total amount before calling confirm() ». La documentation de
Stripe l'exige (le montant doit être montré au payeur).

Notre code attrapait cette exception avec toutes les autres et affichait `payUx.refus` : « une information de la
carte est sans doute incomplète ou refusée ». **La famille croyait sa carte refusée ; aucune demande de paiement
n'était partie.** Le formulaire `elements` n'a jamais été essayé contre le vrai Stripe.js : `UX_REVIEW_LINK-CHOIX`
le dit (« non prouvé »), et l'essai du 01/11 (`tool/e2e/paiement_integre.mjs`) portait sur l'ancienne forme.

Réserve honnête : dans Stripe.js ce contrôle dépend d'un drapeau de version que je n'ai pas pu lire sans session
réelle. Les commandes d'avant le 06/11 13:28 passaient par les anciennes formes (essais et abandons).

### 1.3 Ce que le directeur doit faire (personne d'autre ne le peut)

1. **La preuve.** Après fusion et déploiement : payer la plus petite somme due avec une vraie carte, voir
   « Paiement reçu » sans rien relancer, puis la rembourser depuis Finance > Encaisser.
2. **Stripe, tableau de bord > Développeurs > Webhooks > le point de terminaison `…/functions/v1/stripe-webhook`** :
   vérifier que ces sept événements sont cochés : `checkout.session.completed`,
   `checkout.session.async_payment_succeeded`, `checkout.session.async_payment_failed`,
   `checkout.session.expired`, `charge.refunded`, `charge.dispute.created`, `charge.dispute.closed`. La base prouve
   seulement que `expired` arrive ; rien ne prouve que `completed` est abonné. Depuis ce lot, un `completed` non
   abonné ne bloque plus la famille (la page relit Stripe), mais les remboursements et litiges en dépendent.
3. **Stripe > Développeurs > Clés API** : la clé publiable posée dans le secret `STRIPE_PUBLISHABLE_KEY` de
   Supabase est celle du même compte et du même mode (`pk_live_…`) que `STRIPE_SECRET_KEY`.

## 2. Qui paie (la famille, l'adulte)

| # | Scénario | Aujourd'hui (fichier, fonction) | Où ça bloque | Correction (une phrase) | Zone |
| :- | :--- | :--- | :--- | :--- | :--- |
| P1 | Une somme est due, je veux payer | `Routes.rechargePour` depuis l'accueil du foyer (`foyer_page.dart`), l'accueil adulte, Compte (`carte_a_regler.dart`), la fiche Finances, le blocage d'accès (`acces_finance.dart`), la garantie d'une demande | Rien : un seul écran de paiement, cinq entrées | Aucune ; le mot du bouton devient « Payer » partout | écrans |
| P2 | Je choisis, le serveur arrête le montant | `recharge_verifier_montants` puis `recharge_payer` : le total de la commande est celui du récapitulatif | Rien (scénario 2 de `scenarios_h1_paiement.sql`) | Aucune | serveur |
| P3 | Je presse « Payer » dans le formulaire | `formulaire_stripe_web.dart`, `_confirmer` | **Bloquant** : confirmation refusée par Stripe.js, message de carte refusée (§1.2) | Le formulaire lit et affiche le total de Stripe avant de confirmer ; une erreur d'envoi dit « le paiement n'a pas pu être envoyé » et part au journal du serveur | écran + Edge |
| P4 | J'ai payé, le webhook tarde ou n'arrive pas | `resultat_recharge.dart` : « en attente », « Actualiser » à la main | La famille a payé, l'accès ne suit pas | La page fait vérifier la session chez Stripe par `recharge-payer` (`verifier`) ; payée, elle est créditée par la même fonction que le webhook, une seule fois | Edge + adaptateur |
| P5 | Je paie à la 31e minute, ou les événements arrivent dans le désordre | `recharge_evenement_stripe` répondait `etat_stale` | **Argent pris sans crédit** | Une session payée crédite aussi une commande périmée | migration |
| P6 | J'ouvre le formulaire puis je recharge la page | `peutRouvrir` ne lisait que la mémoire du navigateur | 30 minutes d'impasse : ni formulaire, ni reprise | « Reprendre le paiement » marche aussi après rechargement (le serveur relit la commande) | Edge + adaptateur |
| P7 | J'abandonne | Stripe expire à 30 min ; sans événement, la commande restait `preparing` ou en attente | Commande sans état final (1 depuis le 01/11) | Tâche toutes les 5 minutes : périmée après `paiement.commande_delai_minutes` (30), motif lisible ; « Payer de nouveau » rouvre un paiement neuf | migration |
| P8 | Carte refusée par la banque | `recharge_evenement_stripe` → `failed`, motif `paiement_refuse`, notification | Rien | Aucune | |
| P9 | Montant reçu différent | `failed`, motif `montant_incoherent`, rien crédité | Rien | Aucune | |
| P10 | Paiement reçu | `fac_financer_profil`, `fac_retablir_acces` dans la même transaction que le crédit | Rien (scénario 4) | Aucune | |
| P11 | Les textes de prix | `adulte.recharge.prixEtTaxes`, `argent.transparence.taxesPhrase` promettaient une taxe ajoutée | Faux tant que Stripe Tax est éteint | Textes : dollars américains, aucune taxe ajoutée | i18n |
| P12 | Paiement hors application (virement, espèces) | `enregistrer_paiement` par la comptabilité, validation de la direction | Non étudié en production (1 écriture) | Aucune | |
| P13 | Factures à 0 $ derrière une facture impayée | `fac_financer_profil` s'arrête à la première facture non couverte | Sans effet : tous les filtres lisent `total_mineur > 0` | Aucune | |

## 3. Qui est payé (l'enseignant, le remplaçant)

| # | Scénario | Aujourd'hui | Où ça bloque | Correction | Zone |
| :- | :--- | :--- | :--- | :--- | :--- |
| E1 | Une séance se termine | Déclencheur `sessions_tresorerie_cloture` → `private.pai_due_seance` : écrit la ligne de paie à la clôture | Production, 45 jours : 19 séances tenues, 14 payées, 3 à 0 avec leur motif (aucun élève à jour), 2 en attente | Aucune pour les 17 | |
| E2 | Durée non mesurée ou règle absente | La séance part en file (`tresorerie_a_reprendre`) | **20 séances en file depuis le 24/10** (10 « durée indéterminée », 10 « règle absente ») ; `decider_tresorerie_duree`, `decider_tresorerie_montant`, `reprendre_alimentation_tresorerie` existent mais **aucun écran ne les appelle** | Brancher ces trois gestes dans Finance (PR 2) | écran direction |
| E3 | Le remplaçant | `c29_enseignant_effectif_session` attribue la séance à celui qui l'a tenue ; `paie_minimum_remplacement`, `pai_remplacement_ajustement` | Lu dans le code, jamais exercé en production | À prouver sur un vrai remplacement | |
| E4 | Mes coordonnées de versement | `mes_coordonnees_versement` (enseignant au compte valide) | Les 403 du journal sont la question posée par des comptes qui ne sont pas enseignants à l'ouverture de Compte | La question n'est plus posée quand le jeton dit déjà non | écran |
| E5 | Le versement | `versement_paie_noter`, export Wise | 0 versement, 0 coordonnée enregistrée pour 5 enseignants valides | Aucun bug lu ; rien n'a été exercé | |

## 4. Qui récupère (la personne remboursée)

| # | Scénario | Aujourd'hui | Où ça bloque | Correction | Zone |
| :- | :--- | :--- | :--- | :--- | :--- |
| R1 | La direction rembourse | `remboursement_paiements_eleve`, Edge `remboursement-stripe`, webhook `charge.refunded` → `remboursement_evenement_stripe` | 0 remboursement en production : jamais exercé | Preuve du directeur (§1.3, point 1) | |
| R2 | La famille suit son remboursement | Notification « Un remboursement est fait », ligne « Remboursement » dans les mouvements | Ni « demandé » ni « envoyé » avant le fait ; « reçu par votre banque » n'est connu de personne (Stripe ne le dit pas) | Afficher « demandé » et « envoyé » sur le paiement ; remplacer la troisième marche par le délai de la banque (PR 2, décision à écrire) | serveur + écran |
| R3 | Litige bancaire | `charge.dispute.*` → `litiges_paiement` | Non exercé | | |

## 5. L'académie

| # | Scénario | Aujourd'hui | Où ça bloque | Correction |
| :- | :--- | :--- | :--- | :--- |
| A1 | Encaissé, dû, remboursé | Finance (`admin_finance`) lit la trésorerie et les factures | Non recompté dans ce lot | À faire avec la preuve du premier paiement |
| A2 | Un paiement que le formulaire n'a pas pu envoyer | Invisible avant ce lot | | Journal de `recharge-payer` : « formulaire de paiement en erreur » (compte, étape, message) |
| A3 | Commandes sans état final | 1 depuis le 01/11 | | Tâche `recharge-commandes-abandonnees` |

## 6. Ce que ce lot livre et ce qui reste

Livré (PR 1, « ce qui empêche de payer ») : P1 (mot), P3, P4, P5, P6, P7, P11, E4, A2, A3.
Reste (PR 2) : E2 (écran des séances en file), R2 (états du remboursement côté famille), A1 (recompte), texte de
`cgv.s4`, site public (H8).
