-- REGLAGES-PAIE, point 2 (11/12/2026, migration 20261211297100) : la direction lit et change les reglages du
-- point de fin de seance ; bornes ; un parametre nul garde la valeur ; journal ; un enseignant est refuse.
--  a1 : direction ; b1 : enseignant.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9700000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text) TO authenticated;

INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'rs-' || x || '@test.invalid' FROM unnest(ARRAY['a1','b1']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role, x.prenom, 'RS',
       (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES ('a1','RS-ADM-01','admin','Direction'),
               ('b1','RS-ENS-01','teacher','Enseignante')) AS x(id, mat, role, prenom);

-- RS1 : les valeurs de l'installation
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((j ->> 'modifiableHeures')::int = 24 AND (j ->> 'aSuiviParSemaine')::int = 1
                    AND (j ->> 'tientLieuDeCahier')::boolean,
  'RS1 lecture : 24 h, 1 par semaine, tient lieu de cahier')
  FROM (SELECT public.reglages_point_seance_direction() AS j) q;

-- RS2 : un seul reglage change, les autres gardent leur valeur
SELECT pg_temp.vrai((j ->> 'modifiableHeures')::int = 48 AND (j ->> 'aSuiviParSemaine')::int = 1
                    AND (j ->> 'tientLieuDeCahier')::boolean,
  'RS2 delai 48 h, le reste inchange')
  FROM (SELECT public.fixer_reglages_point_seance(48, NULL, NULL) AS j) q;
SELECT pg_temp.vrai((j ->> 'aSuiviParSemaine')::int = 0 AND NOT (j ->> 'tientLieuDeCahier')::boolean,
  'RS2 « A suivi » 0 et cahier faux')
  FROM (SELECT public.fixer_reglages_point_seance(NULL, 0, false) AS j) q;

-- RS3 : bornes
DO $rs3$
BEGIN
  BEGIN
    PERFORM public.fixer_reglages_point_seance(0, NULL, NULL);
    RAISE EXCEPTION 'ROUGE : delai 0 accepte';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'OK RS3 delai 0 refuse'; END;
  BEGIN
    PERFORM public.fixer_reglages_point_seance(169, NULL, NULL);
    RAISE EXCEPTION 'ROUGE : delai 169 accepte';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'OK RS3 delai 169 refuse'; END;
  BEGIN
    PERFORM public.fixer_reglages_point_seance(NULL, 8, NULL);
    RAISE EXCEPTION 'ROUGE : « A suivi » 8 accepte';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'OK RS3 « A suivi » 8 refuse'; END;
END $rs3$;

-- RS4 : un enseignant ne lit ni ne change
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
DO $rs4$
BEGIN
  BEGIN
    PERFORM public.fixer_reglages_point_seance(12, NULL, NULL);
    RAISE EXCEPTION 'ROUGE : un enseignant a change les reglages';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'OK RS4 enseignant refuse (geste)'; END;
  BEGIN
    PERFORM public.reglages_point_seance_direction();
    RAISE EXCEPTION 'ROUGE : un enseignant a lu les reglages';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'OK RS4 enseignant refuse (lecture)'; END;
END $rs4$;
RESET ROLE;

-- RS5 : ecrit dans app_config, journalise, lu par le serveur
SELECT pg_temp.vrai(private.point_seance_reglage_int('point_seance.modifiable_heures', 24) = 48
                    AND (SELECT c.updated_by FROM public.app_config c
                          WHERE c.key = 'point_seance.modifiable_heures') = pg_temp.u('a1'),
  'RS5 app_config ecrit, par la direction');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.app_config_history h
                             WHERE h.key = 'point_seance.modifiable_heures' AND h.new_value = '48'::jsonb),
  'RS5 app_config_history garde le changement');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.fixer_reglages_point_seance(integer,integer,boolean)', 'EXECUTE')
                AND has_function_privilege('authenticated', 'public.fixer_reglages_point_seance(integer,integer,boolean)', 'EXECUTE'),
  'RS5 droits : rien a anon');

\o
ROLLBACK;
