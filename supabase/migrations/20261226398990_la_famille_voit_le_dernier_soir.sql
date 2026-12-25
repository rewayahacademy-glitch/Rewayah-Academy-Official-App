-- PAIEMENT S2h (25/12/2026) : la famille voit le cours du dernier soir.
-- L'eleve sort de sa classe a la date de Riyad ; chez lui, ce peut etre encore la veille de son depart. Sa place dans ce cours
-- lui reste, la salle s'ouvre, mais public.mes_seances_v le cachait.
--   1. Une seule regle dit « ce cours est encore a lui » : private.cours_encore_a_lui. La remise du dernier soir et la vue la
--      lisent toutes les deux.
--   2. La vue ne cache plus un tel cours. Memes colonnes, options, droits, proprietaire et commentaire.
-- La vue part de l'une des deux versions connues : celle d'avant, ou celle de 20261226398910. Toute autre est refusee.
-- Aucune donnee ecrite. Rejouable : oui. A installer apres 20261226390475, et apres 20261226398910 si elle doit l'etre :
-- 398910 refuse de passer ensuite. Must-pass : supabase/tests/scenarios_s2e_dernier_jour.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.remb_dernier_soir(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S2h : installer d''abord 20261226390300 a 390470';
  END IF;
END
$preflight$;

-- 1. Un depart enregistre, ni annule ni suivi d'un retour ; un cours dont le jour, chez la famille, vient avant lui ; et une
-- sortie de classe due a ce depart (date de l'academie, comme la tournee), pas une sortie plus ancienne.
CREATE OR REPLACE FUNCTION private.cours_encore_a_lui(p_eleve uuid, p_debut timestamptz, p_sorti timestamptz) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.eleve_departs d
                   JOIN public.profiles p ON p.id = d.eleve_id
                   JOIN public.households h ON h.id = p.household_id
                  WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                    AND (p_debut AT TIME ZONE h.timezone)::date < d.date_effet
                    AND (p_sorti AT TIME ZONE coalesce((SELECT c.value #>> '{}' FROM public.app_config c
                          WHERE c.key = 'fuseau_academie'), 'UTC'))::date >= d.date_effet);
$f$;
REVOKE ALL ON FUNCTION private.cours_encore_a_lui(uuid, timestamptz, timestamptz) FROM public, anon, authenticated, service_role;
-- La vue l'appelle au nom de celui qui lit : les memes roles que la vue. Le schema « private » leur reste ferme.
GRANT EXECUTE ON FUNCTION private.cours_encore_a_lui(uuid, timestamptz, timestamptz) TO authenticated, service_role, agent_ro;

CREATE OR REPLACE FUNCTION private.remb_dernier_soir(p_eleve uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  UPDATE public.session_participants sp SET deleted_at = NULL
    FROM public.sessions s
   WHERE sp.profile_id = p_eleve AND sp.deleted_at = pg_catalog.now() AND s.id = sp.session_id AND s.deleted_at IS NULL
     AND s.started_at > pg_catalog.now() AND private.cours_encore_a_lui(p_eleve, s.started_at, sp.deleted_at);
$f$;

-- 2. La vue, prise telle qu'elle est en service.
DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_seances_v'::pg_catalog.regclass);
  v_ancre constant text := '(gm.left_at <= s.started_at)';
  -- La borne evite d'interroger la regle pour chaque vieux cours. Deux jours suffisent : la sortie ne precede pas minuit, a
  -- l'academie, le jour du depart ; le cours vient avant ce minuit chez la famille ; entre deux fuseaux (UTC-12 a UTC+14), 26 h
  -- au plus. Une sortie en retard rapproche les deux. La regle reste seule juge : la borne ne change aucun resultat.
  v_ajout constant text := ' AND (NOT ((s.started_at < (gm.left_at + ''2 days''::interval)) AND private.cours_encore_a_lui(eleve.id, s.started_at, gm.left_at)))';
BEGIN
  IF pg_catalog.strpos(v_def, v_ajout) > 0 THEN
    RETURN;  -- deja fait : rejeu sans effet
  END IF;
  IF pg_catalog.md5(v_def) NOT IN ('d3f5f54deb032adeca94013b7a1727c6',   -- avant 20261226398910
                                   '964180dae6066287f847572411edbb7e')   -- 20261226398910
     OR pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) IS DISTINCT FROM 2
     OR (SELECT c.reloptions FROM pg_catalog.pg_class c WHERE c.oid = 'public.mes_seances_v'::pg_catalog.regclass)
        IS DISTINCT FROM ARRAY['security_barrier=true'] THEN
    RAISE EXCEPTION 'S2h : public.mes_seances_v n''est pas la vue attendue (md5 %), rien n''est installe', pg_catalog.md5(v_def);
  END IF;
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS '
    || pg_catalog.replace(v_def, v_ancre, v_ancre || v_ajout);
END
$vue$;
