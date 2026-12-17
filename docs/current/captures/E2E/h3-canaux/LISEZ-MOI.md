# H3 CANAUX : captures (17/12/2026)

Le lot ne change aucun écran. Ce qu'il change dans `lib/` est invisible : un appareil abonné aux notifications
que le serveur ne connaît plus (le service de push l'a refusé, puis le serveur l'a retiré) se réabonne seul à
l'ouverture suivante, sans fenêtre ni demande d'autorisation.

- `01_fr_390_fenetre_premiere_connexion.png`, `02_ar_390_fenetre_premiere_connexion.png` : la fenêtre de première
  connexion, inchangée ; elle n'apparaît pas pendant le réabonnement (test
  `test/features/notifications/push1_reglages_test.dart`, « H3 : un appareil abonné que le serveur ne connaît plus »).

Limite connue : `test/capture/push1_reglages_capture_test.dart` échoue déjà sur `main` (captures sautées en CI,
donc non vues) ; il n'est pas réparé par ce lot.
