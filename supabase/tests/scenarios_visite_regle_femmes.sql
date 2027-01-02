-- LA VISITE SANS ETRE VU, CHEZ UNE ENSEIGNANTE (20261227100110) : la regle A7 se relit a chaque jeton et fait sortir.
-- Personnes : TA, TB (hommes), TF, TG (femmes) enseignants ; D1 (homme), D2 (femme), D3 (homme, celui qui confie) direction.
-- Classes : A (TA) et B (TB), commencees il y a dix minutes, sans changement de main au depart.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
-- Sans 20261227100110, le controle 3 est rouge : le jeton de l'homme invisible est renouvele.
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'VISITE-REGLE ROUGE : %', p_label; END IF;
  RAISE NOTICE 'VISITE-REGLE OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('5f000000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.qui(p_qui text, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_sub text := CASE WHEN p_qui IS NULL THEN '' ELSE pg_temp.u(p_qui)::text END;
        v_jwt text := CASE WHEN p_qui IS NULL THEN '' ELSE format('{"app_metadata":{"role":"%s"}}', p_role) END;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_sub, true); PERFORM set_config('test.uid', v_sub, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true); PERFORM set_config('test.jwt', v_jwt, true);
END $$;
-- Un appel, sous le role et l'identite d'une personne : son resultat, ou {"refus": nom du refus}.
CREATE FUNCTION pg_temp.fait(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  BEGIN
    EXECUTE 'SELECT to_jsonb(' || p_sql || ')' INTO v;
  EXCEPTION WHEN OTHERS THEN v := jsonb_build_object('refus', SQLERRM);
  END;
  RESET ROLE;
  PERFORM pg_temp.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.jeton(p_seance text, p_qui text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.autoriser_jeton_video(pg_temp.u(p_seance), pg_temp.u(p_qui), 'wss://cloud.invalid', 'wss://local.invalid');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('refus', SQLERRM);
END $$;
CREATE FUNCTION pg_temp.entre_direction(p_seance text, p_qui text, p_role text DEFAULT 'admin_visible') RETURNS jsonb
LANGUAGE sql AS $$
  SELECT pg_temp.fait(p_qui, 'admin', format('public.entrer_observation(%L, %L)', pg_temp.u(p_seance), p_role)) $$;
CREATE FUNCTION pg_temp.confie(p_seance text, p_ens text, p_motif text DEFAULT 'absent', p_hors boolean DEFAULT false,
                               p_ok boolean DEFAULT false, p_qui text DEFAULT 'd3') RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(x ->> 'etat', x ->> 'refus') FROM pg_temp.fait(p_qui, 'admin', format(
    'public.confier_cours(%L, %L, gen_random_uuid(), %L, %L, %L)', pg_temp.u(p_seance), pg_temp.u(p_ens), p_motif, p_hors, p_ok)) x $$;
CREATE FUNCTION pg_temp.tient(p_seance text) RETURNS uuid LANGUAGE plpgsql AS $$
BEGIN RETURN private.salle_enseignant_effectif(pg_temp.u(p_seance)); END $$;
-- Le role du jeton, ou le refus.
CREATE FUNCTION pg_temp.place(p_seance text, p_qui text) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(j ->> 'refus', j ->> 'role') FROM pg_temp.jeton(p_seance, p_qui) j $$;
CREATE FUNCTION pg_temp.entre(p_seance text, p_qui text, p_role text) RETURNS boolean LANGUAGE sql AS $$
  SELECT (pg_temp.entre_direction(p_seance, p_qui, p_role) ->> 'autorise')::boolean $$;
-- Qui doit sortir de ce cours, lu comme les fonctions Edge le lisent : sous la cle de service.
CREATE FUNCTION pg_temp.dehors(p_seance text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE service_role;
  v := public.visites_hors_regle(CASE WHEN p_seance IS NULL THEN NULL ELSE ('5f000000-0000-4000-8000-' || lpad(p_seance, 12, '0'))::uuid END);
  RESET ROLE;
  RETURN coalesce((SELECT string_agg(right(x ->> 'identity', 2), ',' ORDER BY x ->> 'identity') FROM jsonb_array_elements(v) x
                    WHERE x ->> 'room_name' <> '' AND x ->> 'ws_url' <> ''), '');
END $$;

INSERT INTO auth.users (id, email)
SELECT pg_temp.u(q), 'vr-' || q || '@test.invalid' FROM unnest(ARRAY['a1','a2','a3','a4','d1','d2','d3','b1','e1','e2']) q;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'VR-TA', 'teacher', NULL, 'Essai', 'A', 'provisional_active', 'male'),
 (pg_temp.u('a2'), 'VR-TF', 'teacher', NULL, 'Essai', 'F', 'provisional_active', 'female'),
 (pg_temp.u('a3'), 'VR-TB', 'teacher', NULL, 'Essai', 'B', 'provisional_active', 'male'),
 (pg_temp.u('a4'), 'VR-TG', 'teacher', NULL, 'Essai', 'G', 'provisional_active', 'female'),
 (pg_temp.u('d1'), 'VR-D1', 'admin', NULL, 'Dir', 'Un', 'active', 'male'),
 (pg_temp.u('d2'), 'VR-D2', 'admin', NULL, 'Dir', 'Deux', 'active', 'female'),
 (pg_temp.u('d3'), 'VR-D3', 'admin', NULL, 'Dir', 'Trois', 'active', 'male'),
 (pg_temp.u('b1'), 'VR-P1', 'guardian', pg_temp.u('f1'), 'Parent', 'Un', 'active', 'female'),
 (pg_temp.u('e1'), 'VR-E1', 'student', pg_temp.u('f1'), 'Eleve', 'Un', 'active', 'male'),
 (pg_temp.u('e2'), 'VR-E2', 'student', pg_temp.u('f1'), 'Eleve', 'Deux', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('b1') WHERE id = pg_temp.u('f1');
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, 'approved', ARRAY['fr'] FROM public.profiles p WHERE p.immutable_id LIKE 'VR-T%';
DO $contrats$
DECLARE v_t record; v_ens text; v_avis text;
BEGIN
  SELECT version INTO v_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id, right(id::text, 2) AS q FROM public.profiles WHERE immutable_id LIKE 'VR-T%' LOOP
    PERFORM pg_temp.qui(v_t.q, 'teacher');
    PERFORM public.signer_contrat(v_ens, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version) VALUES
      (v_t.id, 'recording_and_control_notice', v_avis),
      (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
  PERFORM pg_temp.qui(NULL, NULL);
END $contrats$;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u(x.g), pg_temp.u(x.t), 'enfant', 5, x.nom,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, x.h, 'Europe/Paris', 'hommes', now() - interval '1 day'
  FROM (VALUES ('c1','a1','VR classe A',18), ('c2','a3','VR classe B',19)) x(g, t, nom, h);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
 (pg_temp.u('c1'), pg_temp.u('e1'), now() - interval '1 day'), (pg_temp.u('c2'), pg_temp.u('e2'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
SELECT pg_temp.u(x.s), pg_temp.u(x.t), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes',
       'planned', 'standard', pg_temp.u(x.g)
  FROM (VALUES ('51','a1','c1'), ('52','a3','c2')) x(s, t, g);
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
 (pg_temp.u('51'), pg_temp.u('e1'), 'student'), (pg_temp.u('52'), pg_temp.u('e2'), 'student') ON CONFLICT DO NOTHING;
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE '5f000000-%';
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE '5f000000-%' AND status = 'planned';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE '5f000000-%' AND status = 'preflight';

-- ===== 1. Chez un enseignant, rien ne change : un homme et une femme regardent sans etre vus, un autre est visible. =====
SELECT pg_temp.vrai(pg_temp.entre('51', 'd1', 'admin_masked') AND pg_temp.place('51', 'd1') = 'admin_masked', '1 : un homme invisible chez un enseignant');
SELECT pg_temp.vrai(pg_temp.entre('51', 'd2', 'admin_masked') AND pg_temp.place('51', 'd2') = 'admin_masked', '1 : une femme invisible chez un enseignant');
SELECT pg_temp.vrai(pg_temp.entre('51', 'd3', 'admin_visible') AND pg_temp.place('51', 'd3') = 'admin_visible', '1 : un homme visible');

-- ===== 2. Le cours passe a une enseignante. =====
SELECT pg_temp.vrai(pg_temp.confie('51', 'a2', 'connexion', true, true) = 'confie', '2 : le cours est confie a une enseignante');

-- ===== 3. L'homme invisible : plus de jeton, et il doit sortir. =====
SELECT pg_temp.vrai(pg_temp.place('51', 'd1') = 'visite du cours d''une enseignante reservee a une femme',
                    '3 : le jeton de l''homme invisible est refuse');
SELECT pg_temp.vrai(pg_temp.dehors('51') = 'd1', '3 : lui seul doit sortir ; ni la femme, ni l''homme visible');
SELECT pg_temp.vrai(pg_temp.dehors(NULL) = 'd1', '3 : la tache de chaque minute le lit aussi, sans connaitre le cours');
SELECT pg_temp.vrai(pg_temp.place('51', 'd2') = 'admin_masked', '3 : la femme invisible reste');
SELECT pg_temp.vrai(pg_temp.place('51', 'd3') = 'admin_visible', '3 : l''homme visible reste');
SELECT pg_temp.vrai(pg_temp.place('51', 'a2') = 'teacher' AND pg_temp.place('51', 'e1') = 'student', '3 : l''enseignante et l''eleve entrent');

-- ===== 4. Le meme homme entre visible : la phrase qu'il lit le lui propose. =====
SELECT pg_temp.vrai(pg_temp.entre('51', 'd1', 'admin_visible') AND pg_temp.place('51', 'd1') = 'admin_visible', '4 : il peut entrer visible');
SELECT pg_temp.vrai((SELECT j ->> 'identity' FROM pg_temp.jeton('51', 'd1') j) = 'direction-' || pg_temp.u('d1')::text,
                    '4 : sous une autre identite que celle qui sort');

SELECT pg_temp.vrai(pg_temp.dehors('51') = 'd1', '4 : son ancienne place invisible reste a faire sortir, sa place visible jamais');
SELECT pg_temp.vrai(pg_temp.entre('51', 'd1', 'admin_visible'), '4 : il ressort et rentre, autant de fois qu''il veut');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.guardian_session_visit v WHERE v.session_id = pg_temp.u('51')
                       AND v.observateur_profile_id = pg_temp.u('d1') AND v.left_at IS NULL)
  AND (SELECT count(*) = 2 FROM public.guardian_session_visit v WHERE v.session_id = pg_temp.u('51')
         AND v.observateur_profile_id = pg_temp.u('d1') AND v.fin_de_visite = 'deconnexion'), '4 : une seule visite ouverte, les autres closes');

-- ===== 5. Le cours revient a un homme : la regle s'ouvre de nouveau. =====
SELECT pg_temp.vrai(pg_temp.confie('51', 'a1', 'autre', false, true) = 'confie', '5 : le cours est rendu a son enseignant');
SELECT pg_temp.vrai(pg_temp.dehors('51') = '', '5 : plus personne ne doit sortir');
SELECT pg_temp.vrai(pg_temp.entre('51', 'd1', 'admin_masked') AND pg_temp.place('51', 'd1') = 'admin_masked', '5 : l''homme regarde de nouveau sans etre vu');

-- ===== 6. Sans la direction : une enseignante prend le cours elle-meme (remplacement ordinaire). Meme regle. =====
SELECT pg_temp.vrai(pg_temp.entre('52', 'd1', 'admin_masked') AND pg_temp.place('52', 'd1') = 'admin_masked', '6 : un homme invisible dans l''autre cours');
SELECT pg_temp.vrai(pg_temp.dehors('52') = '', '6 : un cours ordinaire ne fait sortir personne');
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('52'), 'remplacement_pris', pg_temp.u('a3'), pg_temp.u('a4'), pg_temp.u('a4'), gen_random_uuid());
SELECT pg_temp.vrai(pg_temp.tient('52') = pg_temp.u('a4'), '6 : l''enseignante tient le cours');
SELECT pg_temp.vrai(pg_temp.dehors('52') = 'd1' AND pg_temp.place('52', 'd1') LIKE 'visite du cours d''une enseignante%', '6 : il sort aussi');

-- ===== 7. Un cours fini ne se lit plus ; les droits. =====
UPDATE public.sessions SET started_at = now() - interval '3 hours', ended_at = now() - interval '2 hours' WHERE id = pg_temp.u('52');
SELECT pg_temp.vrai(pg_temp.dehors('52') = '', '7 : un cours fini n''est plus lu');
SELECT pg_temp.vrai(pg_temp.fait('d1', 'admin', 'public.visites_hors_regle()') ->> 'refus' LIKE 'permission denied%', '7 : fermee a un compte connecte');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.visites_hors_regle(uuid)', 'EXECUTE')
  AND (SELECT p.provolatile = 's' AND p.proconfig @> ARRAY['search_path=""'] FROM pg_proc p WHERE p.oid = 'public.visites_hors_regle(uuid)'::regprocedure),
  '7 : lecture seule, chemin ferme');
ROLLBACK;
