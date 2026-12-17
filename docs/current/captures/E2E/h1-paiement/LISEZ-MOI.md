# H1 PAIEMENT : captures

L'écran « Paiement » du tuteur (`/tuteur/foyer/recharge`, vrai routeur, données de démonstration), 390 de large, français
et arabe, vraies polices : les mots du lot (« Paiement », « Profils à payer », « Payer ») et la phrase des prix sans taxe
ajoutée, en bas. Produites par `CAPTURE_DIR=docs/current/captures/E2E/h1-paiement flutter test --no-pub
test/features/foyer/h1_paiement_capture_test.dart`.

Le formulaire de carte lui-même (Stripe, élément web du navigateur) ne se rend pas dans un test de widget : sa preuve est le
premier vrai paiement du directeur en production.
