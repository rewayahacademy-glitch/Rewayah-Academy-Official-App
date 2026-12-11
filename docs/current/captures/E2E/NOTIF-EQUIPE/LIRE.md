# NOTIF-EQUIPE (11/12/2026)

Aucun écran ne change : la notification « une Classe à confier » (GUIDE-PRIME, A2) s'ouvre désormais sur l'équipe de la direction (`/admin/equipe`). Avant, l'application refusait cette destination, que la contrainte SQL admettait pourtant.

Preuve : `test/features/notifications/push1_reglages_test.dart` vérifie que `/admin/equipe` est une destination autorisée.
