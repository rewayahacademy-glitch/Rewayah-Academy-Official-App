# V0-DIAG-EQUIPE : progression (28/11/2026)

Cause : `inviter_associe` (20261129780000) ne créait que la ligne `invitations_associe`. La fonction Edge `invitation-compte`
(inscriptions fermées) passe par `invitation_compte_autoriser`, qui ne lisait que les invitations d'enseignant et de comptable :
`autorise = false`, aucun compte créé, aucun lien de connexion. `mon_invitation_accueil` ne connaissait pas non plus l'associé,
et aucun courriel n'était mis en file. Production : 2 invitations d'associé, toutes deux révoquées, jamais utilisées.

Fait : migration `20261210110000_equipe_invitation_associe.sql` (3 fonctions retouchées par ancre, courriel en file),
scénario `supabase/tests/scenarios_equipe_invitation.sql` (24 contrôles verts sur Postgres nu), modèle de courriel
`invitation_associe`, rôle `associe` dans l'accueil des invités (Dart), 3 langues.

Non prouvé : tests Dart et Deno non exécutés (ni Flutter ni Deno dans l'environnement de l'agent) ; courriel jamais
envoyé réellement ; texte du courriel non validé par le directeur ; migration non installée en production.
