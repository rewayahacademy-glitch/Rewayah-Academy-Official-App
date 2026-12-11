# VT-PAIEMENT : captures du suivi des demandes avec le premier mois (11/12/2026)

Produites par `test/capture/vt_paiement_capture_test.dart` (`CAPTURE_DIR` posé sur ce dossier), avec des données
fictives servies par un faux port : ce ne sont **pas** des captures de production, et rien n'est installé.

- `vt_paiement_<taille>_<thème>.png` : la carte d'une demande vivante sans Classe, « À payer », le montant rendu par
  le serveur (55 $), ce qui se passe si aucune Classe ne commence, le texte « faux comptes » et « Payer le premier
  mois » (qui ouvre la recharge existante, l'élève coché).
- `vt_paiement_suite_<taille>_<thème>.png` : « Payé, en attente de Classe » avec la date limite, puis le début de la
  carte d'une demande retirée (son bloc « À rembourser » est sous le pli à 390 et 1440).
- Tailles : 390 × 844, 1280 × 800, 1440 × 900, clair et sombre en français ; 390 sombre en arabe.

Non montré ici : le parcours de paiement lui-même (écran de recharge existant, inchangé), la feuille « Rembourser » de
la direction (règle « garantie », texte nouveau `admin.finance.pai.rembRegleGarantie`).
