-- LISTES-IMPRIMEES (migration 20261222700000) : 1. droits ; 2. demande invalide ; 3. élèves : trace, et contact du
-- titulaire ; 4. enseignants : périmètre de genre ; 5. équipe ; 6. familles, classes, paiements (20261226402800). Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('listes-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    json_build_object('role', (SELECT x.role FROM public.profiles x WHERE x.id = p)))::text, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;

INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u('adm'), 'li-adm@test.invalid'), (pg_temp.u('mere'), 'li-mere@test.invalid'),
  (pg_temp.u('e1'), 'li-e1@test.invalid'), (pg_temp.u('elle'), 'li-elle@test.invalid'),
  (pg_temp.u('lui'), 'li-lui@test.invalid');
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.u('f'), pg_temp.u('mere'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'LI-ADM-0001', 'admin', NULL, 'Direction', 'LI', 'active', 'female'),
  (pg_temp.u('mere'), 'LI-TUT-0001', 'guardian', pg_temp.u('f'), 'Amina', 'LI', 'active', 'female'),
  (pg_temp.u('e1'), 'LI-ELV-0001', 'student', pg_temp.u('f'), 'Nour', 'LI', 'active', 'female'),
  (pg_temp.u('elle'), 'LI-ENS-0001', 'teacher', NULL, 'Maryam', 'LI', 'active', 'female'),
  (pg_temp.u('lui'), 'LI-ENS-0002', 'teacher', NULL, 'Omar', 'LI', 'active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type) VALUES (pg_temp.u('e1'), 'minor');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source) VALUES
  (pg_temp.u('c-mere'), 'famille', pg_temp.u('mere'), 'female', 'Amina LI', 'confirmee', 'en_cours', 'lien_public'),
  (pg_temp.u('c-elle'), 'enseignant', pg_temp.u('elle'), 'female', 'Maryam LI', 'confirmee', 'en_cours', 'lien_public'),
  (pg_temp.u('c-lui'), 'enseignant', pg_temp.u('lui'), 'male', 'Omar LI', 'confirmee', 'en_cours', 'lien_public');
INSERT INTO public.candidature_contacts (candidature_id, courriel, telephone) VALUES
  (pg_temp.u('c-mere'), 'li-mere@test.invalid', '+33600000001'),
  (pg_temp.u('c-elle'), 'li-elle@test.invalid', '+33600000002'),
  (pg_temp.u('c-lui'), 'li-lui@test.invalid', '+33600000003');
SELECT set_config('session_replication_role', 'origin', true);

-- 1. Droits.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.preparer_liste(text,uuid[],text[],text)', 'EXECUTE'),
  '1. pas de visiteur');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.preparer_liste(%L, ARRAY[%L]::uuid[], ARRAY[%L], %L)',
  q, pg_temp.u('e1'), 'matricule', 'pdf')) = '42501', '1. une famille n''imprime pas : ' || q)
  FROM unnest(ARRAY['eleves', 'enseignants', 'equipe', 'familles', 'classes', 'paiements']) q;

-- 2. Demande invalide.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.preparer_liste('inconnue', ARRAY[gen_random_uuid()], '{}', 'pdf')$s$) = '22023'
  AND pg_temp.refus($s$SELECT public.preparer_liste('eleves', '{}', '{}', 'pdf')$s$) = '22023'
  AND pg_temp.refus($s$SELECT public.preparer_liste('eleves', ARRAY[gen_random_uuid()], '{}', 'autre')$s$) = '22023'
  AND pg_temp.refus($s$SELECT public.preparer_liste('eleves', ARRAY[gen_random_uuid()], ARRAY['A b'], 'pdf')$s$) = '22023'
  AND pg_temp.refus($s$SELECT public.preparer_liste('eleves',
        ARRAY(SELECT gen_random_uuid() FROM generate_series(1, 501)), '{}', 'pdf')$s$) = '22023', '2. demandes refusées');

-- 3. Élèves.
SELECT pg_temp.vrai(public.preparer_liste('eleves', ARRAY[pg_temp.u('e1')], ARRAY['matricule'], 'pdf') = '{}'::jsonb,
  '3. sans moyen de joindre demandé, rien n''est rendu');
SELECT pg_temp.vrai(public.preparer_liste('eleves', ARRAY[pg_temp.u('e1')], ARRAY['courriel', 'telephone'], 'tableau')
  -> pg_temp.u('e1')::text = '{"courriel": "li-mere@test.invalid", "telephone": "+33600000001"}'::jsonb,
  '3. le contact est celui du titulaire');
SELECT pg_temp.vrai((SELECT count(*) = 2 AND bool_and(payload ->> 'nombre' = '1') FROM public.audit_logs
  WHERE action = 'liste_imprimee' AND table_name = 'eleves' AND actor = pg_temp.u('adm')), '3. deux traces au journal');

-- 4. Enseignants : la direction ne joint que dans son périmètre.
SELECT pg_temp.vrai(x ? pg_temp.u('c-elle')::text AND NOT x ? pg_temp.u('c-lui')::text AND NOT x ? pg_temp.u('c-mere')::text,
  '4. périmètre de genre')
  FROM (SELECT public.preparer_liste('enseignants',
    ARRAY[pg_temp.u('c-elle'), pg_temp.u('c-lui'), pg_temp.u('c-mere')], ARRAY['telephone'], 'pdf') AS x) r;

-- 5. Équipe.
SELECT pg_temp.vrai(public.preparer_liste('equipe', ARRAY[pg_temp.u('mere')], ARRAY['courriel'], 'pdf') = '{}'::jsonb,
  '5. une famille n''est jamais rendue comme membre de l''équipe');
-- 6. Familles : le contact du titulaire ; classes et paiements : la trace seule, jamais de contact.
SELECT pg_temp.vrai(public.preparer_liste('familles', ARRAY[pg_temp.u('f')], ARRAY['courriel', 'telephone'], 'pdf')
  -> pg_temp.u('f')::text = '{"courriel": "li-mere@test.invalid", "telephone": "+33600000001"}'::jsonb,
  '6. le contact d''une famille est celui de son titulaire');
SELECT pg_temp.vrai(public.preparer_liste(q, ARRAY[pg_temp.u('e1')], ARRAY['courriel', 'telephone'], 'tableau') = '{}'::jsonb,
  '6. aucun contact : ' || q) FROM unnest(ARRAY['classes', 'paiements']) q;
SELECT pg_temp.vrai((SELECT count(*) = 3 FROM public.audit_logs WHERE action = 'liste_imprimee'
  AND table_name IN ('familles', 'classes', 'paiements') AND actor = pg_temp.u('adm')), '6. trois traces au journal');
\o
SELECT 'LISTES-IMPRIMEES : tout est vert' AS resultat;
ROLLBACK;
