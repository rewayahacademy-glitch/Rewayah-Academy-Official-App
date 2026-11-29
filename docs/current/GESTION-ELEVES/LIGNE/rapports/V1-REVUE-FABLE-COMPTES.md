# Relecture Fable de la PR #731 (corrections de comptes K1 à K5), 29/11/2026

Verdict : **fusionner et installer après corrections (2 bloquantes)**. Renvoyé à l'agent le 29/11.

Bloquants :
1. K4b laisse les appareils appairés de l'ancien foyer (la tablette de l'ancienne famille rouvre la session de
   l'enfant) : révoquer les appareils de l'enfant.
2. K5 mineur vers adulte crée un état inexistant (rôle élève autonome sans titulaire ni identité de connexion,
   messagerie ouverte, interface d'enfant) : **refusé en vague 1** (code nommé), vraie bascule en vague 2.

Importants : K5 vers mineur sur un tuteur non titulaire ; K4b et K5 sans alerte aux responsables ; K4b sans refus
pendant une séance ni rendu des factures restées à l'ancien foyer ; état « avant » insuffisant pour défaire ;
`retablir_profil_eleve` rouvre trop.
Mineurs : SQLERRM avalé, année non confrontée au type, préflight du CHECK, en-tête faux.
Conforme : aucun effacement, RLS, search_path, matricule intact, factures annulées et non réécrites, agent IA exclu
des écritures, admin jamais endossé, verrous et idempotence.

Pilote, même jour : la CI « Migrations applicables » a aussi échoué (liste blanche AF-LB des fonctions volatiles) ;
correction demandée, et tous les lots serveur prévenus.
