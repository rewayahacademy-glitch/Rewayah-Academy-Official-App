-- PAUSE ET PAIEMENT (25/12/2026), 1 sur 6 : un mois en pause ne se paie pas. La regle, ecrite une seule fois.
-- Sources : contrat de la famille, art. 9 (« Pendant la pause, vous ne payez pas et la place est gardee. ») ; GESTION-ELEVES,
-- ETUDE-DOMAINE, decision A1 (une pause accordee avant le 1er n'est pas facturee) ; directeur, 07/11/2026 (mois commence, mois du).
--   'du'         : le 1er n'est pas couvert par une pause accordee avant lui ;
--   'pause'      : chaque jour du mois est couvert par des pauses accordees avant le 1er : rien a payer ;
--   'a_trancher' : le 1er est couvert, mais la pause finit avant la fin du mois. Aucune regle ecrite : ni facture, ni
--                  coupure, et la direction est prevenue. Les gestes refusent ce cas (partie 6).
-- Les mois et le jour de l'accord se lisent a l'heure des factures (Paris). Aucune donnee ecrite, aucune fonction en service
-- modifiee par ce fichier. Rejouable : oui. Must-pass : supabase/tests/scenarios_pause_paiement.sql.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.pause_mois(p_eleve uuid, p_mois date) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH m AS (
    SELECT pg_catalog.date_trunc('month', p_mois::timestamp)::date AS premier,
           (pg_catalog.date_trunc('month', p_mois::timestamp) + interval '1 month - 1 day')::date AS dernier
  ), p AS (
    SELECT x.debut, x.fin FROM public.pauses_eleve x, m
     WHERE x.student_id = p_eleve AND x.statut = 'acceptee' AND x.debut <= m.dernier AND x.fin >= m.premier
       AND (coalesce(x.decidee_le, x.demandee_le) AT TIME ZONE private.bf1_fuseau_comptable())::date < m.premier)
  SELECT CASE
    WHEN NOT EXISTS (SELECT 1 FROM p, m WHERE m.premier BETWEEN p.debut AND p.fin) THEN 'du'
    WHEN EXISTS (SELECT 1 FROM m, pg_catalog.generate_series(0, m.dernier - m.premier) j
                  WHERE NOT EXISTS (SELECT 1 FROM p WHERE m.premier + j BETWEEN p.debut AND p.fin)) THEN 'a_trancher'
    ELSE 'pause' END;
$f$;

-- Le premier mois a payer, a partir de celui-ci : un mois en pause est saute.
CREATE OR REPLACE FUNCTION private.pause_mois_payable(p_eleve uuid, p_mois date) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT (p_mois + pg_catalog.make_interval(months => k))::date FROM pg_catalog.generate_series(0, 24) k
                    WHERE private.pause_mois(p_eleve, (p_mois + pg_catalog.make_interval(months => k))::date) = 'du'
                    ORDER BY k LIMIT 1), p_mois);
$f$;

-- Les mois en pause entre le mois en cours et celui-ci (non compris) : ils ne comptent pas comme payes d'avance.
CREATE OR REPLACE FUNCTION private.pause_mois_sautes(p_eleve uuid, p_mois date) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT count(*)::integer
    FROM pg_catalog.generate_series(private.fac_mois_courant() + interval '1 month', p_mois - interval '1 month', interval '1 month') m
   WHERE private.pause_mois(p_eleve, m::date) <> 'du';
$f$;

-- La phrase ecrite sur la facture d'un mois en pause ; elle dit si la famille l'avait deja payee.
CREATE OR REPLACE FUNCTION private.pause_motif(p_payee boolean) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $f$
  SELECT CASE WHEN p_payee THEN 'Mois en pause : rien à payer pour ce mois. La somme déjà versée passe au mois suivant.'
              ELSE 'Mois en pause : rien à payer pour ce mois.' END;
$f$;

-- Le prix deja paye pour un mois devenu une pause tient pour le premier mois a payer qui suit, tant que l'argent est au compte.
CREATE OR REPLACE FUNCTION private.pause_prix_tenu(p_eleve uuid, p_mois date) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT min(f.total_mineur) FROM public.factures_mensuelles f
   WHERE f.profile_id = p_eleve AND f.statut = 'annulee' AND f.motif_annulation = private.pause_motif(true)
     AND f.total_mineur > 0 AND f.mois <= p_mois
     AND private.pause_mois_payable(p_eleve, f.mois) = p_mois
     AND private.fac_solde_profil(p_eleve) >= f.total_mineur;
$f$;

-- Le mois ou passe ce qui etait deja paye pour un mois en pause ; nul si rien n'est reporte.
CREATE OR REPLACE FUNCTION private.pause_report(p_eleve uuid) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT min(x.mois) FROM (
    SELECT e.mois_debut AS mois FROM public.engagements_prepaiement e
      JOIN public.commandes_recharge_allocations a ON a.commande_id = e.commande_id AND a.profile_id = e.profile_id
     WHERE e.profile_id = p_eleve AND e.annule_le IS NULL AND e.mois_debut > a.mois_debut
       AND e.mois_debut > private.fac_mois_courant()
    UNION ALL
    SELECT private.pause_mois_payable(p_eleve, f.mois) FROM public.factures_mensuelles f
     WHERE f.profile_id = p_eleve AND f.statut = 'annulee' AND f.motif_annulation = private.pause_motif(true)
       AND private.pause_mois(p_eleve, f.mois) = 'pause' AND f.mois >= private.fac_mois_courant()
       AND private.pause_prix_tenu(p_eleve, private.pause_mois_payable(p_eleve, f.mois)) IS NOT NULL) x;
$f$;

-- Une dette d'avant la pause (A1 : ni relance ni suspension pendant la pause). Au retour, un nouvel avis, puis le delai du
-- reglage. `retour` : le 1er qui suit la derniere pause passee depuis cette facture ; `avis` : le premier avis depuis ce jour.
CREATE OR REPLACE FUNCTION private.pause_dette(p_facture uuid, p_jour date,
  OUT en_pause boolean, OUT debut date, OUT retour date, OUT avis date, OUT limite date)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT x.en_pause, x.debut, x.retour, x.avis,
         x.avis + greatest(coalesce((SELECT (g.value #>> '{}')::integer FROM public.app_config g
                                      WHERE g.key = 'paiement.delai_jours'), 3), 1) - 1
    FROM (
      SELECT CASE private.pause_mois(f.profile_id, p_jour) WHEN 'pause' THEN true WHEN 'du' THEN false
                  ELSE private.eleve_en_pause(f.profile_id, p_jour) END AS en_pause,
             s.debut, s.retour,
             (SELECT min(r.jour) FROM public.relances_paiement r
               WHERE r.facture_id = f.id AND r.action IN ('relance', 'rappel') AND r.jour >= s.retour) AS avis
        FROM public.factures_mensuelles f
        CROSS JOIN LATERAL (
          SELECT min(m)::date AS debut,
                 (max(m) FILTER (WHERE m < pg_catalog.date_trunc('month', p_jour::timestamp)) + interval '1 month')::date AS retour
            FROM pg_catalog.generate_series(f.mois::timestamp, pg_catalog.date_trunc('month', p_jour::timestamp), interval '1 month') m
           WHERE EXISTS (SELECT 1 FROM public.pauses_eleve p WHERE p.student_id = f.profile_id AND p.statut = 'acceptee')
             AND private.pause_mois(f.profile_id, m::date) = 'pause') s
       WHERE f.id = p_facture) x;
$f$;

CREATE OR REPLACE FUNCTION private.pause_ni_coupure(p_facture uuid, p_jour date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT x.en_pause OR (x.retour IS NOT NULL AND (x.avis IS NULL OR p_jour <= x.limite))
                     FROM private.pause_dette(p_facture, p_jour) x), false);
$f$;

-- Un premier paiement en retard avant la pause le reste : la pause ne rend pas un acces deja ferme.
CREATE OR REPLACE FUNCTION private.pause_ni_retard(p_facture uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT private.pause_ni_coupure(p_facture, private.fac_aujourdhui())
     AND coalesce((SELECT (f.emise_le AT TIME ZONE private.bf1_fuseau_comptable())::date
                          + coalesce((SELECT (g.value #>> '{}')::integer FROM public.app_config g
                                       WHERE g.key = 'paiement.delai_jours'), 3) >= x.debut
                     FROM public.factures_mensuelles f, private.pause_dette(f.id, private.fac_aujourdhui()) x
                    WHERE f.id = p_facture), true);
$f$;

-- La direction est prevenue par la surveillance : une ligne par jour tant que le cas dure.
CREATE OR REPLACE FUNCTION private.pause_signaler(p_quoi text, p_source text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.notifications_echecs e
                  WHERE e.evenement = p_quoi AND e.source_id = p_source AND e.cree_le > pg_catalog.now() - interval '20 hours') THEN
    PERFORM private.push1_journaliser(p_quoi, p_source, 'P0001');
  END IF;
END;
$f$;

REVOKE ALL ON FUNCTION private.pause_mois(uuid, date), private.pause_mois_payable(uuid, date),
  private.pause_mois_sautes(uuid, date), private.pause_motif(boolean), private.pause_prix_tenu(uuid, date),
  private.pause_report(uuid), private.pause_dette(uuid, date), private.pause_ni_coupure(uuid, date),
  private.pause_ni_retard(uuid), private.pause_signaler(text, text) FROM public, anon, authenticated, service_role;
