# H1 : qui doit payer paie, qui doit être payé l'est, qui doit être remboursé l'est

Directeur, 17/12/2026 : « Faire en sorte que celui qui doit payer puisse payer. Celui qui doit être payé puisse être payé.
Celui qui doit récupérer l'argent puisse le récupérer, c'est-à-dire la personne qu'on rembourse, l'académie qui a son
argent, ainsi de suite. Étudie tous les scénarios possibles. On ne veut pas que quelqu'un essaie de payer, de se faire
payer, et qu'il se bloque pour un problème logique ou bug. »

## 0. État en production (17/12/2026, lecture seule)

- **43 commandes Stripe en mode réel, 0 payée** : 42 `stale` (motif `session_expiree`), 1 `preparing` sans session
  depuis le 01/11 ; 3 foyers ; dernière le 12/12. Aucune écriture `wallet_entries` venue de Stripe (1 seule écriture : une
  saisie manuelle du 15/11).
- Factures : 10 en tout (1 financée, 8 `a_financer` sur novembre et décembre, 2 annulées). 2 suspensions actives.
  Relances : 6 relances, 5 suspensions, 3 rétablissements. 2 accès offerts en cours. 0 remboursement demandé.
- 4 élèves en classe, 5 classes actives, 11 élèves, 17 tuteurs, 736 profils enseignants (candidats compris).
- Des appels de l'enseignant à `mes_coordonnees_versement` répondent 403 (journaux de l'API du 17/12).

## 1. À lire, dans cet ordre

`PAIEMENT/STRATEGIE-PAIEMENT-2026-11-23.md` (l'inventaire complet de l'existant et ses 16 défauts D1 à D16, à
**mettre à jour** et non à refaire), `PAIEMENT/FAMILLE-SCENARIOS-2026-11-23.md`, `DECISION-TARIFS-2026-10-18.md`,
`A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`, `REPONSES-HARMONISER-ARGENT-2026-11-08.md`,
`DECISION-QUESTIONS-VERSEMENT-2026-11-16.md`, `paie/COMPTAGE-DES-MINUTES.md`, `GESTION-ELEVES/PLAN-MAITRE-2026-12-13.md`
§5 (premier paiement à l'entrée en classe : `private.fac_premier_paiement_a_l_entree`), puis les lignes du
`REGISTRE-LOTS.md` qui parlent de paiement, facture, remboursement, paie, versement, après le 23/11.

## 2. La mission, en deux temps

### Temps 1 : l'étude (écrite avant toute correction)

`docs/current/HARMONISATION-2026-12-17/H1-ETUDE-SCENARIOS.md` : une ligne par scénario, quatre parties.

1. **Qui paie** : tuteur avec un enfant, plusieurs enfants, élève adulte qui paie pour lui, adulte qui est aussi tuteur ;
   entrée en classe en cours de mois (prorata) ; changement de classe ; élève jamais placé ; élève suspendu ; accès
   offert, prix spécial, bourse ; remise du foyer ; prépaiement ; carte refusée ; 3-D Secure ; page de paiement fermée ;
   session expirée ; double toucher ; deux tuteurs du même foyer en même temps ; webhook en retard ou perdu ; paiement sur
   iPhone (Safari, application installée), Android, ordinateur ; hors connexion ; recours manuel (paiement hors
   application saisi par la direction).
2. **Qui est payé** : l'enseignant (séances tenues, minutes réelles, élèves présents, 47 %), le remplaçant (100 % de la
   séance remplacée, minimum de versement), les coordonnées de versement (saisie, validation, refus 403 constaté), le
   versement mensuel, ce que l'enseignant voit à chaque étape.
3. **Qui récupère** : remboursement dans les 14 jours et après, partiel, échec chez Stripe, remboursement fait depuis le
   tableau de bord Stripe, contestation ; ce que la famille voit à chaque étape.
4. **L'académie** : ce que la direction voit de l'encaissé, du dû, du remboursé ; rapprochement d'une commande, d'une
   facture, d'une écriture du portefeuille.

Pour chaque ligne : ce qui se passe aujourd'hui (fichier et fonction, preuve), **où ça bloque**, la correction en une
phrase, sa zone. Puis **la cause des 43 commandes sans paiement**, prouvée (journaux des fonctions `recharge-payer` et
`stripe-webhook` par tranches de 24 h avec `query_logs`, événements Stripe reçus en base, chemin du formulaire dans
Flutter). Si la cause est un réglage du compte Stripe que seul le directeur peut faire (moyens de paiement activés, domaine
déclaré pour le formulaire intégré, clé publique), l'écrire en tête, avec le geste exact à faire dans le tableau de bord
Stripe.

### Temps 2 : les corrections, par ordre de gravité

Chaque blocage trouvé au temps 1 est corrigé dans **l'existant** (aucun second circuit). Ordre : ce qui empêche de payer ;
ce qui empêche l'accès après paiement ; ce qui empêche l'enseignant d'être payé ; ce qui empêche un remboursement ; ce
qui rend un état faux à l'écran. Ce qui n'est pas un blocage (les trois formes de formulaire D1, les taxes D9) n'est
**pas** refait, sauf si c'est la cause des échecs.

Arbitrages du pilote déjà pris (ne pas les reposer) :
- **Les textes disent la vérité du jour** : prix en dollars américains (USD) ; aucune taxe n'est ajoutée aujourd'hui (la
  phrase « la taxe de votre pays est ajoutée » et « le montant en euros, livres ou dollars canadiens » disparaissent de
  l'application et du site tant que Stripe Tax et les prix locaux ne sont pas activés).
- Le mot visible est « Payer », jamais « Recharger » ni « crédit » (D3, D4).
- Une commande sans état final après 30 min passe `stale` avec un motif lisible ; la famille relance un paiement neuf en
  un toucher, jamais une impasse.
- Une somme due se voit et se paie depuis l'accueil du foyer (ou de l'adulte) et depuis le compte : un seul écran de
  paiement, les autres y mènent.

## 3. Zone

Serveur : fonctions Edge `recharge-payer`, `stripe-webhook`, `remboursement-stripe`, `_shared/stripe.ts` ; migrations des
domaines `fac_*`, `recharge*`, `wallet*`, `remboursement*`, `bourses*`, paie et versements (`c29_*`, `versement*`,
`payout*`, coordonnées de versement) ; plage `20261217100000`–`20261217199999`.
Écrans : `lib/features/foyer/` (paiement, finances), `lib/core/finance/`, `lib/features/compte/paiements_page.dart`,
`lib/features/mon_espace_adulte/mes_finances_page.dart`, `lib/features/admin_finance/`, `lib/features/revenus_enseignant/`,
`lib/features/paiements_recus/`, `lib/features/acces_finance/`. Pas le routeur ni la coquille (lot H5-H6) : une route
nouvelle se demande au pilote.

## 4. Objectifs (00-LIRE-D-ABORD §2)

FAM-1 à FAM-5, ENS-4, ENS-5 (pour `mes_coordonnees_versement` et la paie), E3. Chacun « atteint » avec sa preuve, ou
« NON FAIT » avec la cause.

## 5. Preuves

`supabase/tests/scenarios_h1_paiement.sql` (chaque scénario serveur de l'étude), tests Deno des fonctions Edge touchées si
Deno est installable, tests de widget des écrans touchés, captures 390 / 1280 / 1440 avec les vraies polices des écrans
changés. Rien ne peut être prouvé avec un vrai paiement : l'écrire, et donner au directeur **le geste exact** pour la
preuve en production (un paiement de la plus petite somme possible, puis son remboursement).
