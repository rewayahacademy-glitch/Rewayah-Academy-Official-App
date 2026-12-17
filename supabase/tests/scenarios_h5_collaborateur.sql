-- H5-H6 CONTEXTES (17/12/2026, migration 20261217400000) : un enseignant qui porte une mission lit l'historique et le
-- personnel d'entretien des dossiers de SA mission, et rien d'autre.
--  1 porteur (enseignant) : historique et personnel d'un dossier de son perimetre ;
--  2 porteur : dossier hors de ses langues ou de l'autre cote : hors_portee, personnel refuse (42501) ;
--  3 porteur d'une mission sans le geste planifier_entretien : historique oui, personnel non ;
--  4 enseignant sans mission : les trois refusees (42501) ;
--  5 la photo du dossier et l'etat de la piece restent a la direction (42501 pour le porteur, decision BE-2a) ;
--  6 non-regression de la direction.
-- A rejouer sur une base NEUVE (stub_auth puis toutes les migrations). Annule tout a la fin. Aucun mot d'effacement.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal2') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := pg_catalog.json_build_object(
             'sub', p_id, 'role', 'authenticated', 'aal', p_aal,
             'app_metadata', pg_catalog.json_build_object('role', p_role))::text;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H5 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.garde(p_nom text, p_valeur jsonb) RETURNS void
LANGUAGE sql AS $$
  SELECT pg_catalog.set_config('test.' || p_nom, coalesce(p_valeur::text, 'null'), true);
$$;
CREATE FUNCTION pg_temp.lu(p_nom text) RETURNS jsonb
LANGUAGE sql AS $$
  SELECT pg_catalog.current_setting('test.' || p_nom)::jsonb;
$$;

-- Un appel sous le role authenticated, au nom d'un compte.
CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

-- Un appel qui doit etre refuse avec ce code.
CREATE FUNCTION pg_temp.refus_en(p_id uuid, p_role text, p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_passe boolean := false;
  v_code text;
  v_msg text;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
    v_msg := SQLERRM;
  END;
  IF v_passe THEN
    RAISE EXCEPTION 'H5 ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'H5 ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5c050000-0000-4000-8000-0000000000' || CASE p_n WHEN 'a1' THEN '01' WHEN 'h1' THEN '11'
    WHEN 'h2' THEN '12' WHEN 'h3' THEN '13' END)::uuid $$;
CREATE FUNCTION pg_temp.d(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5c05cccc-0000-4000-8000-0000000000' || CASE p_n WHEN 'M1' THEN '01' WHEN 'M2' THEN '02'
    WHEN 'F1' THEN '05' END)::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.u(text), pg_temp.d(text) TO authenticated, anon;

-- a1 direction homme ; h1 enseignant porteur (lire, planifier_entretien) ; h2 enseignant sans mission ; h3 enseignant
-- porteur d'une mission de lecture seule. M1 (francais) et M2 (poular) dossiers d'hommes, F1 dossier de femme.
-- Les enseignants actifs sont poses sans leurs signatures : les declencheurs de la fixture sont suspendus le temps des
-- insertions (session_replication_role, superutilisateur), puis retablis avant tout scenario.
SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.u(s), 'h5-' || s || '@test.invalid'
  FROM unnest(ARRAY['a1', 'h1', 'h2', 'h3']) AS s;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'H5-ADM-0001', 'admin', 'Direction', 'Essai', 'active', 'male'),
 (pg_temp.u('h1'), 'H5-ENS-0001', 'teacher', 'Porteur', 'Essai', 'active', 'male'),
 (pg_temp.u('h2'), 'H5-ENS-0002', 'teacher', 'Sans', 'Mission', 'active', 'male'),
 (pg_temp.u('h3'), 'H5-ENS-0003', 'teacher', 'Lecture', 'Seule', 'active', 'male');
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status)
SELECT pg_temp.u(s), 'SA', ARRAY['fr']::text[], 'approved' FROM unnest(ARRAY['h1', 'h2', 'h3']) s
ON CONFLICT (profile_id) DO NOTHING;
INSERT INTO auth.users (id, email) SELECT ('5c050000-0000-4000-8000-0000000000' || (20 + i))::uuid, 'h5-c' || i || '@test.invalid'
  FROM generate_series(1, 3) i;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT ('5c050000-0000-4000-8000-0000000000' || (20 + i))::uuid, 'H5-CAN-000' || i, 'teacher', 'Candidat', 'N' || i,
       'pending_kyc', CASE WHEN i = 3 THEN 'female'::public.gender ELSE 'male'::public.gender END
  FROM generate_series(1, 3) i;
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status)
SELECT ('5c050000-0000-4000-8000-0000000000' || (20 + i))::uuid, 'SA', ARRAY[]::text[], 'pending' FROM generate_series(1, 3) i
ON CONFLICT (profile_id) DO NOTHING;
INSERT INTO public.candidatures (id, profile_id, type_code, genre, nom_complet, etape, etat, issue, en_pause, source)
SELECT pg_temp.d(n), ('5c050000-0000-4000-8000-0000000000' || (20 + r))::uuid, 'enseignant', g::public.gender,
       'Fixture H5 ' || n, 'verifications', 'entretien_a_planifier', 'en_cours', false, 'lien_public'
  FROM (VALUES ('M1', 1, 'male'), ('M2', 2, 'male'), ('F1', 3, 'female')) v(n, r, g);
INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, brouillon, envoye_le)
SELECT pg_temp.d(n), 'salle-examen-2', pg_catalog.jsonb_build_object('languesExplication', l, 'langueMaternelle', 'ar'),
       'candidat', false, pg_catalog.clock_timestamp()
  FROM (VALUES ('M1', '["francais"]'::jsonb), ('M2', '["poular"]'::jsonb), ('F1', '["francais"]'::jsonb)) v(n, l);

SET LOCAL session_replication_role = origin;

-- Les missions, accordees par la direction (double verification : aal2).
SELECT pg_temp.garde('m1', pg_temp.en(pg_temp.u('a1'), 'admin', $$SELECT pg_catalog.to_jsonb(public.creer_mission(
  'Entretiens en francais', ARRAY['lire', 'planifier_entretien'], '15151515-0000-4000-8000-000000000001'::uuid))$$));
SELECT pg_temp.garde('m2', pg_temp.en(pg_temp.u('a1'), 'admin', $$SELECT pg_catalog.to_jsonb(public.creer_mission(
  'Lecture seule', ARRAY['lire'], '15151515-0000-4000-8000-000000000002'::uuid))$$));
CREATE FUNCTION pg_temp.mid(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT (pg_temp.lu(p) #>> '{}')::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.mid(text) TO authenticated, anon;
SELECT pg_temp.garde('att1', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT pg_catalog.to_jsonb(public.accorder_mission(%L::uuid, %L::uuid, %L::jsonb, NULL, NULL, %L::uuid))',
  pg_temp.u('h1'), pg_temp.mid('m1'), '{"langues": ["francais"]}', '15151515-0000-4000-8000-0000000000a1')));
SELECT pg_temp.garde('att3', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT pg_catalog.to_jsonb(public.accorder_mission(%L::uuid, %L::uuid, %L::jsonb, NULL, NULL, %L::uuid))',
  pg_temp.u('h3'), pg_temp.mid('m2'), '{"langues": ["francais"]}', '15151515-0000-4000-8000-0000000000a3')));
SELECT pg_temp.vrai((SELECT count(*) FROM private.mission_attributions
                      WHERE profile_id IN (pg_temp.u('h1'), pg_temp.u('h3')) AND retiree_le IS NULL) = 2,
  'fixture : deux missions accordees a des enseignants');

-- 1. Le porteur lit l'historique, l'etat de la piece et le personnel d'un dossier de son perimetre.
SELECT pg_temp.garde('h1_hist', pg_temp.en(pg_temp.u('h1'), 'teacher',
  $$SELECT public.historique_candidature(pg_temp.d('M1'), NULL, 20)$$));
SELECT pg_temp.vrai(pg_temp.lu('h1_hist') ? 'evenements' AND NOT pg_temp.lu('h1_hist') ? 'erreur',
  '1 : l''historique d''un dossier de la mission se lit');
SELECT pg_temp.garde('h1_pers', pg_temp.en(pg_temp.u('h1'), 'teacher',
  $$SELECT pg_catalog.to_jsonb(count(*)) FROM public.personnel_pour_entretien(pg_temp.d('M1'))$$));
SELECT pg_temp.vrai((pg_temp.lu('h1_pers') #>> '{}')::int >= 0,
  '1 : le personnel d''un entretien a planifier se lit (geste planifier_entretien)');

-- 2. Hors perimetre : hors_portee (langue), hors_portee (autre cote), personnel refuse.
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('h1'), 'teacher',
    $$SELECT public.historique_candidature(pg_temp.d('M2'), NULL, 20)$$) ->> 'erreur' = 'hors_portee'
  AND pg_temp.en(pg_temp.u('h1'), 'teacher',
    $$SELECT public.historique_candidature(pg_temp.d('F1'), NULL, 20)$$) ->> 'erreur' = 'hors_portee',
  '2 : l''historique hors des langues ou de l''autre cote reste hors de portee');
SELECT pg_temp.refus_en(pg_temp.u('h1'), 'teacher',
  $$SELECT count(*) FROM public.personnel_pour_entretien(pg_temp.d('M2'))$$, '42501',
  '2 : le personnel d''un dossier hors des langues est refuse');
SELECT pg_temp.refus_en(pg_temp.u('h1'), 'teacher',
  $$SELECT count(*) FROM public.personnel_pour_entretien(pg_temp.d('F1'))$$, '42501',
  '2 : le personnel d''un dossier de l''autre cote est refuse');

-- 3. Une mission de lecture seule : l'historique oui, le personnel non.
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('h3'), 'teacher',
    $$SELECT public.historique_candidature(pg_temp.d('M1'), NULL, 20)$$) ? 'evenements',
  '3 : lecture seule : l''historique se lit');
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'teacher',
  $$SELECT count(*) FROM public.personnel_pour_entretien(pg_temp.d('M1'))$$, '42501',
  '3 : sans le geste planifier_entretien, le personnel est refuse');

-- 4. Un enseignant sans mission : rien.
SELECT pg_temp.refus_en(pg_temp.u('h2'), 'teacher',
  $$SELECT public.historique_candidature(pg_temp.d('M1'), NULL, 20)$$, '42501', '4 : sans mission, pas d''historique');
SELECT pg_temp.refus_en(pg_temp.u('h2'), 'teacher',
  $$SELECT count(*) FROM public.personnel_pour_entretien(pg_temp.d('M1'))$$, '42501', '4 : sans mission, pas de personnel');

-- 5. La photo du dossier et la piece d'identite (son etat compris) restent a la direction (decision BE-2a).
SELECT pg_temp.refus_en(pg_temp.u('h1'), 'teacher',
  $$SELECT public.photo_dossier_candidat(pg_temp.d('M1'))$$, '42501', '5 : la photo du dossier reste a la direction');
SELECT pg_temp.refus_en(pg_temp.u('h1'), 'teacher',
  $$SELECT public.piece_dossier_candidat(pg_temp.d('M1'))$$, '42501', '5 : l''etat de la piece reste a la direction');

-- 6. La direction n'est pas touchee.
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin',
    $$SELECT public.historique_candidature(pg_temp.d('M2'), NULL, 20)$$) ? 'evenements'
  AND pg_temp.en(pg_temp.u('a1'), 'admin',
    $$SELECT public.piece_dossier_candidat(pg_temp.d('M2'))$$) ->> 'statut' = 'a_deposer'
  AND pg_temp.en(pg_temp.u('a1'), 'admin',
    $$SELECT public.historique_candidature(pg_temp.d('F1'), NULL, 20)$$) ->> 'erreur' = 'hors_portee',
  '6 : la direction lit tout son cote, et rien de l''autre (hors exception)');
SELECT pg_temp.vrai((pg_temp.en(pg_temp.u('a1'), 'admin',
    $$SELECT pg_catalog.to_jsonb(count(*)) FROM public.personnel_pour_entretien(pg_temp.d('M2'))$$) #>> '{}')::int >= 0,
  '6 : la direction lit le personnel de tout dossier de son cote');

\o
SELECT 'H5 : tous les controles sont verts' AS verdict;
ROLLBACK;
