# H1-TER : la facturation des familles sans défaut (18/12/2026)

Ordre du directeur (17/12) : « qui doit payer paie, qui doit être payé l'est, qui doit être remboursé
l'est ». Ce lot suit H1 (#986) et H1-SUITE (#996). Branche `claude/h1-ter-facturation`, PR brouillon #1004.

## 0. Ce qui est faux, bloqué ou non prouvé (à lire d'abord)

- **Rien n'est prouvé en production.** Les trois migrations ne sont pas installées (le pilote installe
  après la fusion) ; testé seulement sur un Postgres nu et dans les tests Flutter.
- **Stripe ne nous envoie pas encore les refus de remboursement.** Le directeur doit abonner le point
  d'arrivée Stripe de l'application aux événements `refund.failed`, `refund.updated` et
  `charge.refund.updated` (tableau de bord Stripe, Développeurs, Webhooks). Sans cet abonnement, le
  point 3 ne se déclenche jamais.
- Un remboursement refusé qui avait été imputé sur un trop-perçu ou une dette de famille
  (PAIEMENT-SUITE) n'est **pas** reversé au solde : la direction le voit dans sa cloche avec sa cause,
  et le règle à la main.
- **Inconnu** : quand Stripe refuse un remboursement, retire-t-il la somme de son cumul
  `amount_refunded` du paiement ? Si oui, un remboursement suivant sur le même paiement serait compté
  trop court par `remboursement_evenement_stripe`. Aucun cas en production, non prouvé dans un sens ni
  dans l'autre.
- Un `charge.refunded` reçu **après** le refus (ordre inversé) est compté au prorata comme avant ; la
  garantie d'une vitrine (VT) remboursée reste marquée remboursée après un refus.
- La famille ne reçoit **aucune notification nouvelle** pour un refus : elle le lit sur la ligne de son
  paiement (« Le remboursement de 30 $ n'a pas abouti ; l'académie s'en occupe. »). Choix du lot :
  l'académie s'en occupe, rien n'est demandé à la famille.
- Le « Relancer » de la direction sur une demande en échec peut renvoyer vers la même carte refusée ;
  hors lot (geste existant).
- `fiche_eleve_direction` (zone H13) n'est pas touchée : la fiche de la direction ne montre pas
  l'échec, seule la cloche le montre.
- Restent comptées comme payées, sans changement : une facture de 0 $ fermée dans
  `ge_comptes_effets.facturesFuturesFinancees` (compte informatif du menu de corrections) et dans
  `enregistrer_parrainage` (un filleul qui a un mois à 0 $ fermé est refusé). Préexistant, hors lot.
- La capture de la direction est prise dans la coquille d'essai de la cloche (même cloche, même texte),
  pas dans le bureau complet de la direction.
- Le scénario `supabase/tests/scenarios_h1ter_facturation.sql` n'est pas dans `ci.yml` (zone
  `.github/` interdite au lot) ; il se lance depuis la racine du dépôt (il relit le bloc de fermeture
  de la migration par `sed`).

## 1. Une facture de 0 $ se ferme seule

Constat (lecture du 18/12) : deux factures de décembre à 0 $ (comptes d'essai du directeur, accès
offert égal au prix) restaient « à financer » et se lisaient comme dues. Cause : le financement d'un
profil s'arrête sur la première facture payante non couverte, il n'atteint jamais la facture de 0 $ du
mois suivant.

| Maillon | Ce qui se passe |
| :--- | :--- |
| Geste | aucun geste : l'émission d'une facture de 0 $ (émission quotidienne, émission du mois par la direction, entrée en classe, « demander le paiement maintenant ») |
| Écriture | déclencheur après insertion `factures_mensuelles_nulle_close` → `private.h1t_clore_facture_nulle` : statut `financee`, `financee_le`, phrase dans `motif_cloture`, une ligne `audit_logs` (`facture_nulle_close`) ; aucun argent écrit (ni débit ni crédit) |
| Objet | la facture porte sa phrase : « Rien à payer pour ce mois (facture de 0). Close par le système le JJ/MM/AAAA, sans paiement. » ; un CHECK interdit cette phrase sur une facture qui n'est pas à 0 $ |
| Listes, compteurs | la facture sort des sommes dues de la famille et de l'état « à régulariser » ; elle ne compte pas comme argent dans l'historique d'un profil en double (`ge_double_historique`), sinon « Retirer un profil en double » serait refusé pour un profil qui n'a rien payé |
| Rôles | famille : plus de 0 $ « à payer » ; direction et comptable : la facture est close avec sa phrase ; enseignant : rien (la paie lit déjà `total_mineur > 0`) |
| Notifications | aucune (rien à payer, rien à dire) |
| Installation | les 2 factures de 0 $ encore ouvertes en production se ferment une fois, avec la même phrase et une ligne d'audit chacune ; **garde : plus de 2, arrêt sans rien écrire** |

## 2. Jamais de suspension le jour de l'émission, jamais sans avis d'abord

Constat : une facture émise après le 4 du mois n'avait jamais d'avis et suspendait l'accès au premier
traitement de 05:15 (cas du 15/11 : émise à 04:04, suspendue à 05:15 le même jour). La règle écrite
(DECISION-TARIFS : relances J-7, J-3, J-1, grâce du 1er au 3, suspension le 4) n'était tenue que pour
une facture émise à l'heure.

Réglages lus, aucun nouveau : `jours_relance` et `jour_suspension` de la politique de la facture
(`politiques_commerciales`), et `paiement.delai_jours` (déjà lu pour une première facture).

| Maillon | Ce qui se passe |
| :--- | :--- |
| Événement | le traitement quotidien `fac_traiter_relances` (05:15) |
| Avis d'échéance | nouveau pas « 2 bis » : une facture à financer, de plus de 0 $, dont le mois a commencé et qui n'a reçu **aucun** avis, reçoit l'avis du jour (notification `paiement_relance`, « Un paiement arrive à échéance. Il se règle dans Paiements. »), journalisé comme une relance (`relances_paiement`, `jours_avant` 0) avec une ligne d'audit `avis_echeance` ; mêmes exclusions que la suspension (paiement en attente, remise qui couvre, sans adhésion, déjà suspendu) |
| Suspension | exige au moins un avis journalisé, et n'arrive qu'à la fin de la grâce : au plus tôt le 1er + (`jour_suspension` − 1) jours, et au plus tôt le premier avis + (`jour_suspension` − 1) jours (au moins un jour). Avec la politique actuelle (4) : 3 jours après le premier avis |
| Exemples | facture à l'heure : avis J-7, J-3, J-1, suspension le 4, **comme avant** ; facture émise le 15 : avis le 15, pas de suspension les 15, 16 et 17, suspension le 18 ; « demander le paiement maintenant » et le premier paiement à l'entrée en classe journalisent leur avis (jours_avant 0) : la grâce part de lui |
| Objet | la suspension garde sa ligne `acces_suspensions_paiement` ; la relance du jour est une ligne de `relances_paiement` |
| Rôles | famille : un avis avant toute suspension, puis 3 jours ; direction : la suspension arrive plus tard, jamais le jour de l'émission |
| Installation | **rien n'est écrit** : aucun avis, aucune suspension levée ni changée. La règle nouvelle est strictement plus étroite que l'ancienne (elle ne peut que retarder une suspension) |

## 3. Un remboursement que Stripe n'a pas pu faire aboutir

| Maillon | Ce qui se passe |
| :--- | :--- |
| Événement | Stripe envoie `refund.failed`, ou `refund.updated` / `charge.refund.updated` avec un remboursement passé à `failed` ou `canceled` |
| Fonction Edge | `stripe-webhook` lit le remboursement (`parametresEchecRemboursement`) et appelle `public.remboursement_echec_stripe(...)` (service_role seulement) ; tout autre événement suit son chemin d'avant |
| Écriture | idempotent par événement et par remboursement Stripe ; une ligne par élève dans `remboursements_echecs` (le remboursement, la cause, la somme revenue, la phrase qui-quoi-depuis-quand) ; si une demande de la direction existe, elle passe à l'état `echec` (`erreur` = `stripe:<cause>`) ; si le remboursement avait été écrit (demande remboursée, ou remboursement fait depuis Stripe), la somme revient sur le solde de l'élève **par la règle de trésorerie existante** (celle d'une contestation gagnée) : un crédit confirmé par part, encaissement en trésorerie, puis financement des factures ouvertes ; aucun montant écrit à la main |
| Objet | la demande dit « échec » et sa cause ; le retour de la somme se lit « Avoir » dans les mouvements et n'est pas un paiement dans Compte > Paiements |
| Famille | sur la ligne de son paiement (suivi livré par H1-SUITE) : « Le remboursement de 30 $ n'a pas abouti ; l'académie s'en occupe. » (encre d'alerte), au lieu de « envoyé à votre banque » qui était faux |
| Direction et comptable | la notification existante `remboursement_echec` (onglet « À faire » de la cloche) dit la cause en premier, par exemple « Carte déclarée perdue ou volée : un remboursement n'a pas abouti. » ; six causes Stripe ont leur phrase, une cause inconnue garde la phrase générale ; un code Stripe ne s'affiche jamais |
| Où l'on arrive | la notification ouvre Finance (direction) ou Trésorerie > Paiements des familles (comptable) |
| Installation | rien n'est écrit (0 remboursement en production le 18/12) |

Captures (vraies polices) : `docs/current/captures/E2E/h1-ter/` (mouvements de la famille en français
et en arabe, 390×844 et 1440×900 ; cloche de la direction, clair et sombre).

## 4. Migrations, empreintes, ordre d'installation

| Fichier | md5 du fichier | DROP / DELETE / TRUNCATE | Écrit à l'installation |
| :--- | :--- | :--- | :--- |
| `20261218700000_h1ter_factures_nulles.sql` | `18c4c0ac6841e396288a879150fb28f3` | 0 / 0 / 0 | au plus 2 factures fermées (garde), 2 lignes `audit_logs` |
| `20261218710000_h1ter_avis_avant_suspension.sql` | `9c1fb6ea11c837f712787d5633d67d00` | 0 / 0 / 0 | rien |
| `20261218720000_h1ter_remboursement_echoue.sql` | `d0fef489bbc88f8fab3bf2c3f4daf356` | 0 / 0 / 0 | rien (table neuve, RLS active) |

Fonctions retouchées par remplacement ancré (préflight sur `md5(prosrc)`, relus en production le 18/12,
identiques à la base rejouée) : `fac_facture_figee` `dc849c35…`, `ge_double_historique` `15aeba54…`,
`fac_traiter_relances` `3cb5d6df…`, `demander_paiement_maintenant` `f7c551df…`,
`fac_premier_paiement_a_l_entree` `af27f7b9…`, `h1s_remboursement_json` `872e4b35…`,
`bf1_mouvement_json` `39402c6b…`, `paiements_foyer` `f23c81bd…`, `push1_depuis_remboursement`
`6a930151…`. Chaque fonction nouvelle en SECURITY DEFINER a `search_path = ''` et est fermée à
`PUBLIC`, `anon` (et `authenticated` sauf lecture prévue), prouvé par `has_function_privilege` dans le
postflight.

Ordre : **700000, puis 710000, puis 720000** ; **ensuite** déployer la fonction Edge `stripe-webhook`
(elle appelle `remboursement_echec_stripe`, qui doit exister avant) ; **enfin** abonner Stripe aux trois
événements. Le traitement de 05:15 prend la règle nouvelle dès 710000 installée.

Page des réglages : **aucune ligne à ajouter** (les délais viennent de `jours_relance`,
`jour_suspension` et `paiement.delai_jours`, déjà existants).

## 5. Lecture de la production (18/12, lecture seule)

8 factures à financer. Les 2 de 0 $ (décembre) sont celles que 700000 ferme : le compte de la garde est
juste. Toutes les factures de plus de 0 $ ont déjà au moins un avis journalisé : le prochain traitement
n'enverra **aucun avis nouveau**. Les profils déjà suspendus le restent (aucune levée) ; les deux profils
d'essai de novembre non suspendus sont écartés par les exclusions existantes, et la règle nouvelle,
plus étroite, ne peut pas en suspendre un de plus. La famille réelle (55 $ en novembre, 55 $ en
décembre) est suspendue depuis le 15/11 ; rien ne change pour elle à l'installation.

## 6. Vérifications faites

- Postgres nu : `stub_auth.sql`, toutes les migrations de `main`, les trois du lot (deux fois chacune,
  rejouables), puis `scenarios_h1ter_facturation.sql` : vert. **Contre-preuve** sans les migrations :
  rouge sur le point 1, sur la facture émise le 15 (2b), sur « demander le paiement maintenant » (2c) et
  sur tout le point 3 ; le cas à l'heure (2a) reste vert (aucune régression).
- Les 252 scénarios nommés dans `ci.yml` : verts avec les migrations du lot. Deux scénarios hors CI
  adaptés à la règle nouvelle : `scenarios_ge_famille_gestes.sql` (montants des factures d'essai) et,
  dans la CI, `scenarios_paiement_unifie.sql` (l'élève dont la facture vient d'être émise reçoit l'avis,
  puis est suspendu 3 jours plus tard).
- Deno : `deno check`, `deno lint`, `deno test _shared/stripe_test.ts` (23 verts, dont 2 du lot).
- Flutter : slang, build_runner, `dart analyze --fatal-infos`, tests des notifications, du foyer, des
  libellés (typographie et ponctuation françaises), `verifier_jetons`, `verifier_branchement`,
  `verifier_conversations`, `trier_libelles_sources --verifier`, `verifier_revue` (règles de la CI).

## 7. Ce que le directeur peut essayer, après installation

1. Ouvrir le compte d'essai qui avait une facture de décembre à 0 $ : plus rien « à payer » pour
   décembre.
2. Le prochain mois, émettre une facture en milieu de mois sur un compte d'essai : un avis arrive le
   jour même, l'accès reste ouvert trois jours.
3. Un refus de remboursement ne se provoque pas sur commande en production ; il se voit sur la ligne du
   paiement de la famille et dans la cloche le jour où Stripe en envoie un (après l'abonnement).
