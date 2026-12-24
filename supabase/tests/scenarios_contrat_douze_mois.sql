-- CONTRAT, DOUZE MOIS (migration 20261226370400, directeur 23/12/2026 : « Oui, ajoute la clause avec douze mois ») :
-- 1. le contrat dit douze mois dans les trois langues ; 2. qui avait ouvert le texte à six mois le relit avant de signer ;
-- 3. l'exemplaire signé garde son nombre. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('douze-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p))::text, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE || ' ' || SQLERRM; END $$;
CREATE FUNCTION pg_temp.contrat(p jsonb) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT x ->> 'texte' FROM jsonb_array_elements(p -> 'pieces') x WHERE x ->> 'piece' = 'contrat' $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'dz-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'prof']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'DZ-ADM-0001', 'admin', NULL, 'Direction', 'DZ', 'active', 'male'),
  (pg_temp.u('prof'), 'DZ-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple Test', 'active', 'male');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, pays_residence) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris', 'SA');
SELECT set_config('session_replication_role', 'origin', true);

-- 1. Douze mois, dans les trois langues.
SELECT pg_temp.vrai((SELECT value FROM public.app_config WHERE key = 'contrat.non_sollicitation_mois') = '12'::jsonb, '1. le réglage vaut 12');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(pg_temp.contrat(public.contrat_lire('fr')) LIKE '%Pendant ce contrat et 12 mois après sa fin%', '1. français');
SELECT pg_temp.vrai(pg_temp.contrat(public.contrat_lire('en')) LIKE '%for 12 months after it ends%', '1. anglais');
SELECT pg_temp.vrai(translate(pg_temp.contrat(public.contrat_lire('ar')), E'\u2068\u2069', '') LIKE '%ولمدة 12 شهرًا بعد انتهائه%', '1. arabe');

-- 2. Ouvert à six mois, signé après le changement : refusé, on relit.
UPDATE public.app_config SET value = '6'::jsonb WHERE key = 'contrat.non_sollicitation_mois';
SELECT set_config('t.six', public.contrat_lire('fr')::text, true);
SELECT pg_temp.vrai(pg_temp.contrat(current_setting('t.six')::jsonb) LIKE '%et 6 mois après sa fin%', '2. le texte lu disait six');
UPDATE public.app_config SET value = '12'::jsonb WHERE key = 'contrat.non_sollicitation_mois';
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L::jsonb)', '2026-12-23', 'fr', 'Idris Exemple Test',
  current_setting('t.six')::jsonb ->> 'empreinte', '{"religion": true}')) = 'PT409 texte_change', '2. le texte à six mois ne se signe plus');
SELECT set_config('t.signe', public.contrat_signer('2026-12-23', 'fr', 'Idris Exemple Test',
  public.contrat_lire('fr') ->> 'empreinte', '{"religion": true}')::text, true);

-- 3. L'exemplaire signé garde son nombre, même si le réglage change ensuite.
UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'contrat.non_sollicitation_mois';
SELECT pg_temp.vrai((SELECT chiffres ->> 'non_sollicitation' = '12' AND s.textes::text LIKE '%et 12 mois après sa fin%'
  FROM private.contrats_signatures s WHERE s.profile_id = pg_temp.u('prof')), '3. le nombre et le texte sont figés');
SELECT pg_temp.vrai(public.contrat_relire((SELECT id FROM private.contrats_signatures WHERE profile_id = pg_temp.u('prof')), 'fr')::text
  LIKE '%et 12 mois après sa fin%', '3. il se relit tel qu''il a été signé');
ROLLBACK;
\o
\echo 'CONTRAT, DOUZE MOIS : VERT'
