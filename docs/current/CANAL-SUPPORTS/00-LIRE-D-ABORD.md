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
  cours impayé ne le ferme pas. Remboursement complet ou contestation : il se ferme.
- Paiement : fonction `support-payer`. Webhook : `stripe-webhook?canal=supports`. Clés : `STRIPE_SUPPORTS_SECRET_KEY`,
  `STRIPE_SUPPORTS_PUBLISHABLE_KEY`, `STRIPE_SUPPORTS_WEBHOOK_SECRET`. Sans elles, ou si ce sont celles du compte des cours, la
  vente est impossible : jamais de repli.
- Écrans : maquettes montrées au directeur le 23/12 (`test/capture/supports_payants_maquette_test.dart`). Aucun écran dans `lib/`.

## Ce qui manque

1. Le directeur : ouvrir le second compte Stripe, y mettre un compte bancaire à part, poser les trois clés dans Supabase.
2. Son accord sur les maquettes, puis les écrans (famille, enfant, direction, comptable), la notification et le reçu.
3. Le contrat avec chaque partenaire : sa part, et qui supporte les frais de Stripe (aujourd'hui, la part se compte sur le prix
   payé moins les remboursements, avant frais).
4. La TVA d'un contenu numérique vendu en Europe et au Royaume-Uni : à voir avec un comptable avant la première vente.
5. Un remboursement refusé par la banque après coup est seulement journalisé, pas annoncé à la direction.
6. Les magasins : dans leur version, aucune offre ni aucun prix (voir `../HARMONISATION-2026-12-17/ETUDE-MAGASINS-2026-12-22.md`).
