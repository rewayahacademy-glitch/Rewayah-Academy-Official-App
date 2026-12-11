-- REGLAGES-PAIE (11/12/2026, migration 20261211297000) : la direction lit le minimum de versement des gains
-- de remplacement (en vigueur, depuis quand, a venir) ; un enseignant ne le lit pas.
--  a1 : direction ; b1 : enseignant.
--  Sans reglage : 0 en vigueur, depuis null, rien a venir. Minimum 3,00 $ ce mois et 5,00 $ dans deux mois
--  (fixes par la direction) : 3,00 $ en vigueur depuis ce mois, 5,00 $ a venir.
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
  $$ SELECT ('b9600000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
-- Le mois comptable en cours, et le meme plus n mois.
-- Lu une fois avant de prendre le role authenticated (le schema private lui est ferme).
SELECT pg_catalog.set_config('test.mois0',
  pg_catalog.date_trunc('month', pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable())::date::text, false);
CREATE FUNCTION pg_temp.mois(n integer) RETURNS date LANGUAGE sql AS
  $$ SELECT (pg_catalog.current_setting('test.mois0')::date + n * interval '1 month')::date $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.mois(integer) TO authenticated;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'rp-' || x || '@test.invalid' FROM unnest(ARRAY['a1','b1']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role, x.prenom, 'RP',
       (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES ('a1','RP-ADM-01','admin','Direction'),
               ('b1','RP-ENS-01','teacher','Enseignante')) AS x(id, mat, role, prenom);

-- ------------------------------------------------------------------
-- RP1 : sans reglage
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(
  (j -> 'minimumRemplacement' -> 'enVigueur' ->> 'mineur')::bigint = 0
  AND j -> 'minimumRemplacement' -> 'depuis' = 'null'::jsonb
  AND pg_catalog.jsonb_array_length(j -> 'minimumRemplacement' -> 'aVenir') = 0
  AND j ->> 'moisCourant' = pg_catalog.to_char(pg_temp.mois(0), 'YYYY-MM-DD'),
  'RP1 sans reglage : 0, jamais fixe, rien a venir')
  FROM (SELECT public.reglages_paie_direction() AS j) q;

-- ------------------------------------------------------------------
-- RP2 : la direction fixe ce mois et un mois a venir, puis lit
-- ------------------------------------------------------------------
SELECT public.fixer_minimum_remplacement(300, NULL);
SELECT public.fixer_minimum_remplacement(500, pg_temp.mois(2));
SELECT pg_temp.vrai(
  (j -> 'minimumRemplacement' -> 'enVigueur' ->> 'mineur')::bigint = 300
  AND j -> 'minimumRemplacement' ->> 'depuis' = pg_catalog.to_char(pg_temp.mois(0), 'YYYY-MM-DD')
  AND pg_catalog.jsonb_array_length(j -> 'minimumRemplacement' -> 'aVenir') = 1
  AND j -> 'minimumRemplacement' -> 'aVenir' -> 0 ->> 'moisEffet' = pg_catalog.to_char(pg_temp.mois(2), 'YYYY-MM-DD')
  AND (j -> 'minimumRemplacement' -> 'aVenir' -> 0 -> 'montant' ->> 'mineur')::bigint = 500,
  'RP2 en vigueur 3,00 depuis ce mois, 5,00 dans deux mois')
  FROM (SELECT public.reglages_paie_direction() AS j) q;

-- ------------------------------------------------------------------
-- RP3 : un enseignant ne lit pas les reglages
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
DO $rp3$
BEGIN
  BEGIN
    PERFORM public.reglages_paie_direction();
    RAISE EXCEPTION 'ROUGE : un enseignant a lu les reglages de la paie';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK RP3 enseignant refuse';
  END;
END $rp3$;
RESET ROLE;

-- ------------------------------------------------------------------
-- RP4 : droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.reglages_paie_direction()', 'EXECUTE')
                AND has_function_privilege('authenticated', 'public.reglages_paie_direction()', 'EXECUTE'),
  'RP4 droits : rien a anon');

\o
ROLLBACK;
