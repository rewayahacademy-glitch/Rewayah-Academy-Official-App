# Relecture Fable de la PR #728 (paiement : dette et plusieurs mois), 29/11/2026

Verdict : **installer après corrections**. Checklist d'installation respectée ; les sept ancres correspondent aux corps
installés en production (une fois chacune). Production : 0 dette de famille, Stripe Tax éteint.

Problèmes renvoyés à l'agent pour correction dans la même PR :
1. Important : dette encaissée deux fois (deux commandes ouvertes, ou règlement par la direction pendant la session).
2. Important : contestation ou remboursement d'un paiement qui contenait une dette : la dette reste réglée.
3. Important : course entre le contrôle de `recharge_payer` et l'insertion de la commande.
4. Important : contournement du contrôle quand le récapitulatif n'avait pas de dette.
5. Mineur : migration non rejouable (ancre contenue dans le nouveau texte).
6. Mineur : devises additionnées.
7. Mineur : ligne de dette taxable si Stripe Tax est allumé.
8. Mineur : la part dette ne vit que dans `commandes_recharge.dette_famille_mineur`.
9. Portée : une famille endettée sans classe ne peut pas régler sa dette seule en ligne.

Sain : montant Stripe = somme des lignes serveur ; webhook rejoué rend `doublon` ; prix, remises, plafonds,
engagements et paie des enseignants inchangés ; ordre migration puis Edge correct.
