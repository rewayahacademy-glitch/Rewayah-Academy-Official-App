# Seconde relecture Fable de la PR #728 (29/11/2026)

Verdict : **installer**. Les 9 points de la première relecture sont corrigés (vérifiés fichier:ligne), les 8 ancres
correspondent aux corps installés, checklist respectée, 0 dette de famille en production, Stripe Tax éteint.

À corriger dans une PR suivante (`…-paiement-suite`), et d'ici là **aucun remboursement Stripe sur une commande dont
`dette_famille_mineur > 0`** :
1. Important : rendre un trop-perçu débite les allocations des enfants.
2. Important : la réouverture d'une dette se déclenche sur « rendu plafonné » et rouvre toute la dette.
3. Mineur : la contestation gagnée re-solde trop ou pas assez.
4. Mineur : trop-perçu invisible pour la direction.
5. Mineur : dette dans une autre devise : message inatteignable.
6. Mineur : `dettes_famille` lisible par `authenticated` (à confirmer voulu).
Non couvert : aucun vrai paiement Stripe ; écran « régler la dette seule » absent ; part dette hors du grand livre.
