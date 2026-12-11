# INSCRIPTIONS-R03 : captures

Rejouées après R-03 par `CAPTURE_DIR=docs/current/captures/E2E/INSCRIPTIONS-R03 flutter test --no-pub test/features/connexion/inscriptions_p2_test.dart --plain-name Captures` (données de démonstration).

- `connexion_rechargee_*`, `recuperation_*` : `/connexion` et la récupération d'accès, inchangées par R-03 (pas de régression).
- **Non capturé** : la phrase ajoutée au bandeau « Restez sur cette page » (avant l'envoi, dans le navigateur de Facebook ou d'Instagram). Elle est vérifiée par les tests de `test/features/inscription/inscription_facebook_test.dart`, pas par une image.
- **Non capturable ici** : la reprise des réponses depuis le serveur ; elle n'a pas d'écran propre (le formulaire se remplit).
