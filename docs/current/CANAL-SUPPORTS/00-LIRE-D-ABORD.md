# Canal des supports payants (directeur, 23/12/2026)

« Je veux que les paiements des cours aillent dans un canal à part, parce que la bibliothèque va contenir après des supports
payants qui ne sont pas la propriété de l'académie, mais une collaboration. » « Un seul paiement peut activer le support, ou
bien le bundle, pour toute la famille sur tous les appareils. C'est valable aussi pour un élève. »

## Décision du pilote : un second compte Stripe

Un compte Stripe verse tout son argent, pour une devise, à un seul endroit : deux argents dans un compte se mélangent. Stripe
prévoit un second compte pour la même entreprise : même société, autre solde, autre compte bancaire, autre nom sur les relevés,
autres rapports. Le compte actuel garde les cours, sans changement.

Écarté : reverser sa part au partenaire automatiquement (Stripe Connect). Cela dépend du pays du partenaire et lui demande
d'ouvrir un compte. Possible plus tard ; la part de chacun est déjà calculée et figée à chaque achat.

## Ce qui est construit

- Base : `20261226100000_acces_par_achat.sql`, `20261226110000_supports_payants.sql`, scénario `scenarios_supports_payants.sql`.
  Un document « achat » est fermé partout par défaut ; seul un achat l'ouvre, au foyer entier, sans date de fin. Un mois de
  cours impayé ne le ferme pas. Remboursement complet ou contestation : il se ferme, y compris quand une simple demande de la
  banque finit perdue (#1057, installé le 23/12).
- Paiement : fonction `support-payer`. Webhook : `stripe-webhook?canal=supports`. Clés : `STRIPE_SUPPORTS_SECRET_KEY`,
  `STRIPE_SUPPORTS_PUBLISHABLE_KEY`, `STRIPE_SUPPORTS_WEBHOOK_SECRET`. Sans elles, ou si ce sont celles du compte des cours, la
  vente est impossible : jamais de repli.
- Écrans : maquettes montrées au directeur le 23/12 (`test/capture/supports_payants_maquette_test.dart`). Aucun écran dans `lib/`.

## Ce qui manque

1. Le second compte Stripe est ouvert et relié (nuit du 23/12) : adresse d'événements `stripe-webhook?canal=supports` active avec
   ses sept événements, domaine de paiement `app.rewayahacademy.com`, libellé de relevé « REWAYAH SUPPORTS », image de marque.
   Reste au directeur : coller lui-même les trois clés dans Supabase. Aucun agent ne les lit ni ne les écrit.
2. Son accord sur les maquettes, puis les écrans (famille, enfant, direction, comptable), la notification et le reçu.
3. Le contrat avec chaque partenaire : sa part, et qui supporte les frais de Stripe (aujourd'hui, la part se compte sur le prix
   payé moins les remboursements, avant frais).
4. **La TVA : décision du pilote, 23/12.** Sur ce compte, Stripe est le vendeur officiel (« Managed Payments ») : il calcule,
   encaisse et déclare la TVA dans plus de 80 pays, et traite la fraude et les litiges, pour 3,5 % de plus par vente. Réservé
   aux produits entièrement numériques : jamais un cours en direct. Ce que cela impose au code, à faire avec les écrans :
   - `managed_payments: { enabled: true }`, et `ui_mode` hébergé ou `embedded_page` : `elements` n'est pas accepté ;
   - un `tax_code` admissible par ligne (`txcd_10302000` cahier à télécharger, `txcd_20060158` leçons enregistrées,
     `txcd_20060358` cours écrit) ;
   - ni `automatic_tax`, ni `payment_method_types`, ni description de paiement propre au relevé ;
   - la taxe et la devise locale s'ajoutent au prix : le webhook compare le prix hors taxe, pas le total ;
   - la mise en route chez Stripe s'arrête à « Créer un produit » (catégorie choisie : livre électronique) : à finir avec le
     premier vrai support, jamais avec un produit inventé ;
   - Stripe peut rembourser de lui-même dans les 60 jours : `charge.refunded` ferme déjà le support.
   Sources : docs.stripe.com/payments/managed-payments/eligibility et /update-checkout (lues le 23/12).
5. Un remboursement refusé par la banque après coup est seulement journalisé, pas annoncé à la direction.
6. Les magasins : dans leur version, aucune offre ni aucun prix (voir `../HARMONISATION-2026-12-17/ETUDE-MAGASINS-2026-12-22.md`).
