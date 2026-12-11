-- PAIE-SUITE, volet 2 (11/12/2026) : P5 du guide de l'enseignant, le montant minimum verse au remplacant.
-- Guide (docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md, partie 6, « Si c'est vous le
-- remplacant ») : « Chaque seance de remplacement vous est payee. Ces gains s'additionnent dans votre
-- espace. Ils vous sont envoyes quand ils atteignent un montant minimum fixe par la direction, pour eviter
-- des virements de quelques dollars. » Le guide prime (directeur, 11/12/2026) ; il ne fixe pas le montant :
-- c'est un reglage de la direction, qui n'a encore rien fixe. Sans reglage, rien n'est retenu (minimum 0).
--
-- CE QUE FAIT CE FICHIER
--   1. Une table `public.paie_minimum_remplacement` : le minimum (unite mineure) a partir d'un mois. Une
--      ligne par mois d'effet ; le minimum d'un mois est celui de la ligne la plus recente au plus tard ce
--      mois ; aucune ligne : 0.
--   2. `public.fixer_minimum_remplacement(montant, mois)` : la direction (admin, compte valide) fixe le
--      minimum a partir du mois en cours ou d'un mois a venir, jamais d'un mois passe (deja verse) ; geste
--      journalise (`log_sensitive_access`).
--   3. `private.pai_remplacements_retenus(mois)` : pour chaque enseignant, ses gains de remplacement du mois
--      (seances dont il est l'enseignant effectif sans etre l'enseignant attitre de la Classe, montant
--      ecrit et versable : `private.pai_releve_seances`, corrections comprises), le report des mois
--      precedents retenus, le minimum du mois, ce qui est verse et ce qui est retenu. Regle : report +
--      gains du mois atteint le minimum -> tout est verse ce mois ; sinon tout est retenu et reporte au
--      mois suivant. Le calcul part du premier mois d'effet d'un minimum ; avant, rien n'est retenu. Jamais
--      un gain perdu : il est verse le premier mois ou le cumul atteint le minimum.
--   4. Les lectures de la paie appliquent la regle, cote serveur :
--        * `public.releve_paie_mensuel` (direction) : le `montant` de chaque enseignant, donc le `total`,
--          est ce qui est a verser (gains de remplacement retenus en moins, report libere en plus) ; un
--          champ `remplacement` (gains, report, minimum, verse, retenu) s'ajoute par enseignant, et
--          `minimumRemplacement` en tete ; un enseignant qui n'a qu'un report figure au releve ;
--        * `public.releve_paie_seances` (direction, un enseignant) : `remplacement`, et `total` ajuste de la
--          meme facon ;
--        * `public.mes_revenus_enseignant` (enseignant) : `totalARecevoir` ajuste de la meme facon, et le
--          champ `remplacement` (le motif : retenu jusqu'au minimum fixe par la direction).
--      Les montants des seances (`montantSeances`, `montant` par seance) ne changent pas : la regle porte sur
--      le versement, pas sur ce que la seance a rapporte.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucun montant n'est fixe : la direction ne l'a pas fait ; tant qu'elle ne le fait pas, rien ne change ;
--   * aucun ecran de la direction pour fixer le minimum (le geste existe cote serveur) ;
--   * les versements restent notes a la main (`versements_paie_notes`) : rien ne verifie qu'un versement
--     note suit le releve.
--
-- Fichier SANS mot d'effacement (B5), sans BEGIN ni COMMIT de premier niveau, rejouable. N'installe rien
-- tout seul. Scenario : supabase/tests/scenarios_paie_suite_minimum.sql.
-- PREREQUIS : 20261211260000_paie_suite_correction_decembre.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.pai_releve_seances(timestamptz,timestamptz)',
    'private.pai_politique_au(date)',
    'private.pai_correction_ecart(uuid)',
    'private.bf1_fuseau_comptable()',
    'private.bf1_montant(bigint,text)',
    'public.releve_paie_mensuel(date)',
    'public.releve_paie_seances(date,uuid)',
    'public.mes_revenus_enseignant(date)',
    'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'PAIE-SUITE minimum : % absente, installer d''abord 20261211260000', v_f;
    END IF;
  END LOOP;
END;
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.pm_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text, p_min integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n < p_min THEN
    RAISE EXCEPTION 'PAIE-SUITE minimum : ancre trouvee % fois dans % (au moins % attendue) : %',
      v_n, p_fonction, p_min, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. Le reglage de la direction
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.paie_minimum_remplacement (
  mois_effet date PRIMARY KEY CHECK (mois_effet = pg_catalog.date_trunc('month', mois_effet)::date),
  montant_minor bigint NOT NULL CHECK (montant_minor BETWEEN 0 AND 10000000),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  decide_par uuid NOT NULL,
  decide_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.paie_minimum_remplacement IS
  'PAIE-SUITE (11/12/2026, P5 du guide de l''enseignant) : le montant minimum a partir duquel les gains de remplacement d''un enseignant lui sont verses, par mois d''effet. Ecrite seulement par public.fixer_minimum_remplacement (mois en cours ou a venir). Aucune policy.';
ALTER TABLE public.paie_minimum_remplacement ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_minimum_remplacement FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.paie_minimum_remplacement FROM agent_ro';
  END IF;
END;
$agent_ro$;

CREATE OR REPLACE FUNCTION private.pai_minimum_remplacement_au(p_mois date)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((SELECT x.montant_minor FROM public.paie_minimum_remplacement x
                    WHERE x.mois_effet <= pg_catalog.date_trunc('month', p_mois)::date
                    ORDER BY x.mois_effet DESC LIMIT 1), 0)::bigint;
$function$;

CREATE OR REPLACE FUNCTION public.fixer_minimum_remplacement(p_montant_minor bigint, p_mois date DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_courant date;
  v_mois date;
  v_devise text;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_montant_minor IS NULL OR p_montant_minor < 0 OR p_montant_minor > 10000000 THEN
    RAISE EXCEPTION 'minimum de remplacement : montant entre 0 et 100 000,00 attendu' USING ERRCODE = '22023';
  END IF;
  v_courant := pg_catalog.date_trunc('month', (pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable()))::date;
  v_mois := pg_catalog.date_trunc('month', coalesce(p_mois, v_courant))::date;
  IF v_mois < v_courant THEN
    RAISE EXCEPTION 'minimum de remplacement : un mois passe ne se change pas' USING ERRCODE = '22023';
  END IF;
  v_devise := coalesce((private.pai_politique_au(v_mois)).devise, 'USD');
  INSERT INTO public.paie_minimum_remplacement (mois_effet, montant_minor, devise, decide_par)
  VALUES (v_mois, p_montant_minor, v_devise, v_uid)
  ON CONFLICT (mois_effet) DO UPDATE
    SET montant_minor = EXCLUDED.montant_minor, devise = EXCLUDED.devise,
        decide_par = EXCLUDED.decide_par, decide_le = pg_catalog.clock_timestamp();
  PERFORM public.log_sensitive_access('minimum_remplacement_fixe', 'paie_minimum_remplacement',
    v_mois::text, pg_catalog.jsonb_build_object('mois', v_mois, 'montant_minor', p_montant_minor, 'devise', v_devise));
  RETURN pg_catalog.jsonb_build_object('moisEffet', pg_catalog.to_char(v_mois, 'YYYY-MM-DD'),
    'minimum', private.bf1_montant(p_montant_minor, v_devise));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Le calcul : gains de remplacement, report, minimum, verse, retenu
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_remplacements_retenus(p_mois date)
RETURNS TABLE (enseignant uuid, gains_mois bigint, report_entrant bigint, minimum bigint,
               verse bigint, retenu bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_zone text := private.bf1_fuseau_comptable();
  v_cible date := pg_catalog.date_trunc('month', p_mois)::date;
  v_mois date;
  v_report jsonb := '{}'::jsonb;
  v_suivant jsonb;
  v_min bigint;
BEGIN
  IF p_mois IS NULL THEN
    RETURN;
  END IF;
  -- Avant le premier minimum fixe, rien n'est retenu : le calcul part du mois cible.
  v_mois := least(v_cible, coalesce((SELECT min(x.mois_effet) FROM public.paie_minimum_remplacement x), v_cible));
  LOOP
    v_min := private.pai_minimum_remplacement_au(v_mois);
    IF v_mois = v_cible THEN
      RETURN QUERY
      WITH g AS (
        SELECT r.enseignant AS ens, sum(r.montant)::bigint AS gains
          FROM private.pai_releve_seances(v_mois::timestamp AT TIME ZONE v_zone,
                                          (v_mois + interval '1 month')::timestamp AT TIME ZONE v_zone) r
          JOIN public.groupes gr ON gr.id = r.groupe
         WHERE gr.teacher_id IS DISTINCT FROM r.enseignant AND r.montant IS NOT NULL AND r.enseignant IS NOT NULL
         GROUP BY r.enseignant
      ), t AS (
        SELECT coalesce(g.ens, (k.key)::uuid) AS ens, coalesce(g.gains, 0)::bigint AS gains,
               coalesce((k.value)::text::bigint, 0)::bigint AS report
          FROM g FULL JOIN pg_catalog.jsonb_each(v_report) k ON (k.key)::uuid = g.ens
      )
      SELECT t.ens, t.gains, t.report, v_min,
             CASE WHEN t.report + t.gains >= v_min THEN t.report + t.gains ELSE 0 END::bigint,
             CASE WHEN t.report + t.gains >= v_min THEN 0 ELSE t.report + t.gains END::bigint
        FROM t
       WHERE t.gains <> 0 OR t.report <> 0;
      RETURN;
    END IF;
    -- Mois passe : ce qui reste retenu passe au mois suivant.
    WITH g AS (
      SELECT r.enseignant AS ens, sum(r.montant)::bigint AS gains
        FROM private.pai_releve_seances(v_mois::timestamp AT TIME ZONE v_zone,
                                        (v_mois + interval '1 month')::timestamp AT TIME ZONE v_zone) r
        JOIN public.groupes gr ON gr.id = r.groupe
       WHERE gr.teacher_id IS DISTINCT FROM r.enseignant AND r.montant IS NOT NULL AND r.enseignant IS NOT NULL
       GROUP BY r.enseignant
    ), t AS (
      SELECT coalesce(g.ens, (k.key)::uuid) AS ens,
             coalesce(g.gains, 0) + coalesce((k.value)::text::bigint, 0) AS cumul
        FROM g FULL JOIN pg_catalog.jsonb_each(v_report) k ON (k.key)::uuid = g.ens
    )
    SELECT coalesce(pg_catalog.jsonb_object_agg(t.ens::text, t.cumul), '{}'::jsonb) INTO v_suivant
      FROM t WHERE t.cumul <> 0 AND t.cumul < v_min;
    v_report := v_suivant;
    v_mois := (v_mois + interval '1 month')::date;
  END LOOP;
END;
$function$;

-- L'ecart entre ce qui est verse et ce qu'ont rapporte les remplacements du mois (0 sans remplacement).
CREATE OR REPLACE FUNCTION private.pai_remplacement_ajustement(p_enseignant uuid, p_mois date)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((SELECT x.verse - x.gains_mois FROM private.pai_remplacements_retenus(p_mois) x
                    WHERE x.enseignant = p_enseignant), 0)::bigint;
$function$;

-- Le motif, pour l'ecran : null sans gain de remplacement ni report.
CREATE OR REPLACE FUNCTION private.pai_remplacement_json(p_enseignant uuid, p_mois date, p_devise text)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'gainsMois', private.bf1_montant(x.gains_mois, p_devise),
           'reportEntrant', private.bf1_montant(x.report_entrant, p_devise),
           'minimum', private.bf1_montant(x.minimum, p_devise),
           'verse', private.bf1_montant(x.verse, p_devise),
           'retenu', private.bf1_montant(x.retenu, p_devise))
    FROM private.pai_remplacements_retenus(p_mois) x
   WHERE x.enseignant = p_enseignant;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Droits et commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY[
    'private.pai_minimum_remplacement_au(date)'::pg_catalog.regprocedure,
    'private.pai_remplacements_retenus(date)'::pg_catalog.regprocedure,
    'private.pai_remplacement_ajustement(uuid,date)'::pg_catalog.regprocedure,
    'private.pai_remplacement_json(uuid,date,text)'::pg_catalog.regprocedure,
    'public.fixer_minimum_remplacement(bigint,date)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_oid);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_oid);
    END IF;
  END LOOP;
END;
$droits$;
GRANT EXECUTE ON FUNCTION public.fixer_minimum_remplacement(bigint, date) TO authenticated;

COMMENT ON FUNCTION private.pai_minimum_remplacement_au(date) IS
  'PAIE-SUITE (P5) : le minimum de versement des gains de remplacement pour un mois (ligne la plus recente au plus tard ce mois), 0 sans reglage. Privee.';
COMMENT ON FUNCTION public.fixer_minimum_remplacement(bigint, date) IS
  'PAIE-SUITE (P5 du guide de l''enseignant) : la direction fixe le montant minimum (unite mineure, 0 a 10 000 000) a partir duquel les gains de remplacement sont verses, pour le mois en cours ou un mois a venir. Garde : admin + compte valide. Journalise (log_sensitive_access).';
COMMENT ON FUNCTION private.pai_remplacements_retenus(date) IS
  'PAIE-SUITE (P5) : par enseignant, gains de remplacement du mois (private.pai_releve_seances, enseignant effectif autre que l''attitre de la Classe, montant versable), report des mois retenus, minimum du mois, verse (report + gains s''ils atteignent le minimum) et retenu (sinon, reporte au mois suivant). Part du premier mois d''effet d''un minimum. Privee, lecture seule.';
COMMENT ON FUNCTION private.pai_remplacement_ajustement(uuid, date) IS
  'PAIE-SUITE (P5) : verse moins gains de remplacement du mois pour un enseignant, a ajouter a ce qui est a verser ; 0 sans remplacement. Privee.';
COMMENT ON FUNCTION private.pai_remplacement_json(uuid, date, text) IS
  'PAIE-SUITE (P5) : gains de remplacement du mois, report, minimum, verse et retenu d''un enseignant, pour l''ecran ; null sans remplacement ni report. Privee.';

-- ---------------------------------------------------------------------------
-- 4. Les lectures appliquent la regle
-- ---------------------------------------------------------------------------
-- 4.1 Releve mensuel de la direction
SELECT pg_temp.pm_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  'FROM par_enseignant e FULL JOIN autres x ON x.enseignant = e.enseignant',
  'FROM par_enseignant e FULL JOIN autres x ON x.enseignant = e.enseignant
      FULL JOIN private.pai_remplacements_retenus(v_mois) rr ON rr.enseignant = coalesce(e.enseignant, x.enseignant)', 1);
SELECT pg_temp.pm_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  'SELECT coalesce(e.enseignant, x.enseignant) AS enseignant,',
  'SELECT coalesce(e.enseignant, x.enseignant, rr.enseignant) AS enseignant,', 1);
SELECT pg_temp.pm_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  'coalesce(e.montant, 0) + coalesce(x.montant, 0) AS montant,',
  'coalesce(e.montant, 0) + coalesce(x.montant, 0) + coalesce(rr.verse - rr.gains_mois, 0) AS montant,
           rr.gains_mois AS r_gains, rr.report_entrant AS r_report, rr.minimum AS r_minimum,
           rr.verse AS r_verse, rr.retenu AS r_retenu,', 1);
SELECT pg_temp.pm_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  $a$'montantAutres', private.bf1_montant(e.montant_autres, v_devise),$a$,
  $b$'montantAutres', private.bf1_montant(e.montant_autres, v_devise),
           'remplacement', CASE WHEN e.r_gains IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
             'gainsMois', private.bf1_montant(e.r_gains, v_devise),
             'reportEntrant', private.bf1_montant(e.r_report, v_devise),
             'minimum', private.bf1_montant(e.r_minimum, v_devise),
             'verse', private.bf1_montant(e.r_verse, v_devise),
             'retenu', private.bf1_montant(e.r_retenu, v_devise)) END,$b$, 1);
SELECT pg_temp.pm_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  $a$'total', private.bf1_montant(v_total, v_devise));$a$,
  $b$'minimumRemplacement', private.bf1_montant(private.pai_minimum_remplacement_au(v_mois), v_devise),
    'total', private.bf1_montant(v_total, v_devise));$b$, 1);

-- 4.2 Releve d'un enseignant (direction)
SELECT pg_temp.pm_remplacer('public.releve_paie_seances(date,uuid)'::regprocedure,
  $a$'total', private.bf1_montant(v_total + v_total_autres, v_devise));$a$,
  $b$'remplacement', private.pai_remplacement_json(p_enseignant, v_mois, v_devise),
    'total', private.bf1_montant(v_total + v_total_autres
                                 + private.pai_remplacement_ajustement(p_enseignant, v_mois), v_devise));$b$, 1);

-- 4.3 Revenus de l'enseignant
SELECT pg_temp.pm_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  $a$'totalARecevoir', private.bf1_montant(v_a_recevoir, v_devise),$a$,
  $b$'totalARecevoir', private.bf1_montant(v_a_recevoir + private.pai_remplacement_ajustement(v_uid, v_mois), v_devise),
    'remplacement', private.pai_remplacement_json(v_uid, v_mois, v_devise),$b$, 1);

-- ---------------------------------------------------------------------------
-- 5. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.releve_paie_mensuel(date)',
    'public.releve_paie_seances(date,uuid)',
    'public.mes_revenus_enseignant(date)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'private.pai_remplacement') = 0 THEN
      RAISE EXCEPTION 'PAIE-SUITE minimum postflight : % n''applique pas le minimum', v_f;
    END IF;
  END LOOP;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.paie_minimum_remplacement'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'PAIE-SUITE minimum postflight : table sans RLS';
  END IF;
  IF pg_catalog.has_table_privilege('authenticated', 'public.paie_minimum_remplacement', 'SELECT')
     OR pg_catalog.has_function_privilege('anon', 'public.fixer_minimum_remplacement(bigint,date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.fixer_minimum_remplacement(bigint,date)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.fixer_minimum_remplacement(bigint,date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_remplacements_retenus(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_remplacement_json(uuid,date,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIE-SUITE minimum postflight : droits incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('private.pai_minimum_remplacement_au(date)'::pg_catalog.regprocedure,
                        'private.pai_remplacements_retenus(date)'::pg_catalog.regprocedure,
                        'private.pai_remplacement_ajustement(uuid,date)'::pg_catalog.regprocedure,
                        'private.pai_remplacement_json(uuid,date,text)'::pg_catalog.regprocedure,
                        'public.fixer_minimum_remplacement(bigint,date)'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[]
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'PAIE-SUITE minimum postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
END;
$postflight$;
