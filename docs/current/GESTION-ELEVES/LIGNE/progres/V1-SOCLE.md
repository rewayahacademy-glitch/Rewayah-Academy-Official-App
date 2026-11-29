# V1-SOCLE : progres (29/11/2026)

- Fait : `20261210115000_ge_socle.sql` (7 tables en RLS sans droit API, 3 colonnes, 42 capacites, reglage
  `classes.mixite_enfants`, 17 fonctions privees + `mes_capacites()` et `catalogue_gestes()`), rejouee sur Postgres nu.
- Fait : `supabase/tests/scenarios_ge_socle.sql` (S1 a S14, transaction annulee) ; `scenarios_b18_security_definer.sql` passe aussi.
- A savoir (non prevu au contrat) : `public.notifications` a deux CHECK fermes, `notifications_evenement_check` et
  `notifications_destination_check`. Les 7 evenements du contrat 1.8 et les destinations `/admin/familles/<foyer>`,
  `/admin/equipe/signalements-contact` y sont refuses. Le socle ne les etend pas : une migration de reecriture
  des deux CHECK (superset, ajout seulement) est a poser avant le premier lot qui notifie.
- Choix : l'empreinte d'idempotence couvre les parametres ET le motif ; `motif_requis` et `cle_deja_utilisee`
  rendus par `ge_ouvrir` ne sont pas journalises (aucune cible connue) ; seuls les refus metier (`ge_refuser`) le sont.
