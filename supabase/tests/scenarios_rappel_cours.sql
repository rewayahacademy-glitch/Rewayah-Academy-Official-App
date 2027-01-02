-- RAPPEL-COURS (20261226403000) : un rappel avant chaque cours. Six classes, une par famille (K2 a deux eleves du meme
-- foyer, K6 un eleve adulte). Prouve : un avis par personne et par cours, a son heure, une seule fois ; le courriel
-- seulement quand le telephone ne recoit pas, jamais a un mineur ; rien pour un cours annule, lointain ou commence, ni
-- pour une absence annoncee ou declaree ; une classe sans eleve : l'enseignante apprend qu'elle n'a pas a venir ; un
-- cours deplace : un nouveau rappel ; le remplacant a la place du titulaire ; le reglage a 0 eteint ; droits fermes.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'RAPPEL-COURS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'RAPPEL-COURS OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('ac600000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.debut(p text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.statut(p text) RETURNS text
LANGUAGE sql AS $$ SELECT status::text FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.qui(p text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := pg_temp.u(p)::text;
  v_foyer text := (SELECT household_id::text FROM public.profiles WHERE id = pg_temp.u(p));
  v_jwt text := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_strip_nulls(pg_catalog.json_build_object('role', p_role, 'household_id', v_foyer)))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_id, true);
  PERFORM set_config('test.uid', v_id, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;

CREATE FUNCTION pg_temp.jour(p integer) RETURNS date
LANGUAGE sql AS $$ SELECT (pg_catalog.now() AT TIME ZONE 'Europe/Paris')::date + p $$;
CREATE FUNCTION pg_temp.noter(p_eleve text, p_du integer, p_au integer, p_motif text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('13', 'admin');
  v := public.noter_absence_eleve(pg_temp.u(p_eleve), pg_temp.jour(p_du), pg_temp.jour(p_au), p_motif, gen_random_uuid());
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Les avis du lot recus pour une seance, par geste.
CREATE FUNCTION pg_temp.avis(p_qui text, p_geste text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = 'eleve_absent_annonce'
     AND n.params ->> 'geste' = p_geste AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;

INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'rappel-' || x || '@test.invalid'
  FROM unnest(ARRAY['1','2','3','4','5','6','9','13','11','12','21','22','23','31','32','41','42','51','52','61','62']) AS x;
INSERT INTO public.households (id, timezone)
SELECT pg_temp.u('90' || x), 'Europe/Paris' FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x), 'RAPP-' || x, 'teacher'::public.app_role, NULL::uuid, 'Enseignante' || x, 'Essai', 'provisional_active'::public.account_status, 'female'::public.gender
  FROM unnest(ARRAY['1','2','3','4','5','6','9']) AS x
UNION ALL SELECT pg_temp.u('13'), 'RAPP-13', 'admin', NULL, 'Direction', 'Essai', 'active', 'female'
UNION ALL SELECT pg_temp.u(x || '1'), 'RAPP-' || x || '1', 'guardian', pg_temp.u('90' || x), 'Tuteur' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x
UNION ALL SELECT pg_temp.u(x), 'RAPP-' || x, 'student', pg_temp.u('90' || left(x, 1)), 'Eleve' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(x || '1')
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x WHERE h.id = pg_temp.u('90' || x);
INSERT INTO public.student_profiles (profile_id)
SELECT id FROM public.profiles WHERE id::text LIKE 'ac600000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'ac600000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'ac600000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_nda, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_notice) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
END
$contrats$;
SELECT pg_temp.personne();

INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'Classe essai ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'femmes',
       now() - interval '1 day'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u('10' || left(x, 1)), pg_temp.u(x), now() - interval '1 day'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(x), now() + interval '50 minutes', now() + interval '95 minutes', 'planned',
       'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u('20' || left(x, 1)), pg_temp.u(x), 'student'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x
 WHERE NOT EXISTS (SELECT 1 FROM public.session_participants sp
                    WHERE sp.session_id = pg_temp.u('20' || left(x, 1)) AND sp.profile_id = pg_temp.u(x));

-- Les rappels d'une personne pour un cours, par portee.
CREATE FUNCTION pg_temp.r(p_qui text, p_seance text, p_portee text) RETURNS integer LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = 'rappel_cours'
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text AND n.params ->> 'portee' = p_portee $$;
CREATE FUNCTION pg_temp.courriels(p_qui text) RETURNS integer LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele = 'rappel_cours' $$;
CREATE FUNCTION pg_temp.total() RETURNS integer LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications WHERE evenement = 'rappel_cours' $$;

UPDATE public.student_profiles SET student_type = 'autonomous' WHERE profile_id = pg_temp.u('62');
UPDATE public.households SET timezone = 'America/New_York' WHERE id = pg_temp.u('901');
UPDATE public.teacher_profiles SET timezone_iana = 'Africa/Dakar' WHERE profile_id = pg_temp.u('1');
-- L'enseignante 1 recoit sur son telephone ; l'eleve 52 a prevenu de son absence ; la classe 4 n'a plus d'eleve.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('1'), 'https://fcm.googleapis.com/fcm/send/rappel-1', repeat('p', 87), repeat('a', 22));
SELECT pg_temp.noter('52', 0, 1);
UPDATE public.groupe_membres SET left_at = now(), left_by = pg_temp.u('13'), left_reason = 'Essai' WHERE student_id = pg_temp.u('42');
UPDATE public.session_participants SET deleted_at = now() WHERE profile_id = pg_temp.u('42');

-- A. Le reglage.
UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'rappel_cours.minutes_avant';
SELECT pg_temp.vrai(private.rappel_cours_passer() = 0 AND pg_temp.total() = 0, 'A. a 0 : aucun rappel');
UPDATE public.app_config SET value = '30'::jsonb WHERE key = 'rappel_cours.minutes_avant';
SELECT pg_temp.vrai(private.rappel_cours_passer() = 0, 'A. a 30 : le cours dans 50 minutes attend');
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'rappel_cours.minutes_avant';

-- B. Le rappel.
SELECT private.rappel_cours_passer();
SELECT pg_temp.vrai(pg_temp.r('1', '201', 'classe') = 1 AND pg_temp.r('11', '201', 'foyer') = 1
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('12') AND evenement = 'rappel_cours'),
  'B. K1 : l''enseignante et la famille, pas l''enfant');
SELECT pg_temp.vrai((SELECT params ->> 'debut_local' = to_char((now() + interval '50 minutes') AT TIME ZONE 'America/New_York', 'YYYY-MM-DD"T"HH24:MI:SS')
                            AND params ->> 'fuseau' = 'America/New_York' AND params -> 'eleves' = '["Eleve12"]' AND destination = '/tuteur'
                       FROM public.notifications WHERE destinataire = pg_temp.u('11') AND evenement = 'rappel_cours')
  AND (SELECT params ->> 'debut_local' = to_char((now() + interval '50 minutes') AT TIME ZONE 'Africa/Dakar', 'YYYY-MM-DD"T"HH24:MI:SS')
         FROM public.notifications WHERE destinataire = pg_temp.u('1') AND evenement = 'rappel_cours'),
  'B. chacun lit son heure');
SELECT pg_temp.vrai(pg_temp.r('21', '202', 'foyer') = 1
  AND (SELECT params -> 'eleves' = '["Eleve22", "Eleve23"]' FROM public.notifications
        WHERE destinataire = pg_temp.u('21') AND evenement = 'rappel_cours'), 'B. K2 : deux enfants, un seul rappel qui les nomme');
SELECT pg_temp.vrai(pg_temp.r('62', '206', 'soi') = 1
  AND (SELECT destination = '/eleve' FROM public.notifications WHERE destinataire = pg_temp.u('62') AND evenement = 'rappel_cours'),
  'B. K6 : l''eleve adulte recoit le sien');

-- C. Le courriel, seulement quand le telephone ne recoit pas.
SELECT pg_temp.vrai(pg_temp.courriels('1') = 0
  AND (SELECT count(*) FROM public.push_sortants WHERE destinataire = pg_temp.u('1') AND evenement = 'rappel_cours') = 1,
  'C. telephone actif : une alerte, aucun courriel');
SELECT pg_temp.vrai(pg_temp.courriels('11') = 1 AND pg_temp.courriels('62') = 1 AND pg_temp.courriels('3') = 1,
  'C. sans telephone : un courriel a la famille, a l''eleve adulte, a l''enseignante');
SELECT pg_temp.vrai(pg_temp.courriels('12') = 0 AND NOT EXISTS (
  SELECT 1 FROM public.courriels_sortants s JOIN public.student_profiles sp ON sp.profile_id = s.destinataire_profil
   WHERE s.modele = 'rappel_cours' AND sp.student_type = 'minor'), 'C. jamais de courriel a un mineur');

-- D. Absence annoncee, classe sans eleve.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire IN (pg_temp.u('5'), pg_temp.u('51')) AND evenement = 'rappel_cours'),
  'D. K5 : absence annoncee, aucun rappel a personne');
SELECT pg_temp.vrai(pg_temp.r('4', '204', 'sans_eleve') = 1 AND pg_temp.r('4', '204', 'classe') = 0 AND pg_temp.courriels('4') = 1
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('41') AND evenement = 'rappel_cours'),
  'D. K4 : aucun eleve, l''enseignante lit qu''elle n''a pas a venir, la famille partie ne lit rien');
SELECT pg_temp.qui('4', 'teacher');
SELECT pg_temp.vrai(NOT private.remplacement_proposable(pg_temp.u('204'), pg_temp.u('9')), 'D. K4 : aucun remplacant n''est cherche');
SELECT pg_temp.personne();

-- E. Une seule fois, meme ecarte.
UPDATE public.notifications SET ecartee_le = now() WHERE destinataire = pg_temp.u('11') AND evenement = 'rappel_cours';
CREATE TEMP TABLE avant AS SELECT pg_temp.total() AS n;
SELECT pg_temp.vrai(private.rappel_cours_passer() = 0 AND private.rappel_cours_passer(now() + interval '10 minutes') = 0
  AND pg_temp.total() = (SELECT n FROM avant), 'E. la tache repasse : rien de plus, meme apres un rappel ecarte');

-- F. Un eleve arrive dans la classe vide : le vrai rappel part.
UPDATE public.groupe_membres SET left_at = NULL, left_by = NULL, left_reason = NULL WHERE student_id = pg_temp.u('42');
SELECT private.rappel_cours_passer();
SELECT pg_temp.vrai(pg_temp.r('4', '204', 'classe') = 1 AND pg_temp.courriels('4') = 2 AND pg_temp.r('41', '204', 'foyer') = 1,
  'F. K4 : un eleve est attendu, l''enseignante et la famille sont prevenues');

-- G. Annule, commence, lointain, absence declaree, remplacant, deplace.
DELETE FROM public.notifications WHERE evenement = 'rappel_cours';
UPDATE public.sessions SET started_at = now() - interval '5 minutes' WHERE id = pg_temp.u('201');
UPDATE public.sessions SET status = 'canceled' WHERE id = pg_temp.u('202');
INSERT INTO public.remplacements_seance (session_id, enseignant_titulaire_id, acteur_id, evenement, cle_idempotence)
VALUES (pg_temp.u('203'), pg_temp.u('3'), pg_temp.u('3'), 'absence_declaree', gen_random_uuid());
INSERT INTO public.remplacements_seance (session_id, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, evenement, cle_idempotence)
VALUES (pg_temp.u('204'), pg_temp.u('4'), pg_temp.u('9'), pg_temp.u('13'), 'remplacement_designe_admin', gen_random_uuid());
UPDATE public.sessions SET started_at = started_at + interval '3 hours', ended_at = ended_at + interval '3 hours' WHERE id = pg_temp.u('206');
SELECT private.rappel_cours_passer();
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'rappel_cours'
  AND params ->> 'session_id' IN (pg_temp.u('201')::text, pg_temp.u('202')::text, pg_temp.u('206')::text)),
  'G. commence, annule ou dans plusieurs heures : rien');
SELECT pg_temp.vrai(pg_temp.r('3', '203', 'classe') = 0 AND pg_temp.r('31', '203', 'foyer') = 1,
  'G. K3 : l''enseignante qui a dit son absence ne recoit rien, la famille si');
SELECT pg_temp.vrai(pg_temp.r('4', '204', 'classe') = 0 AND pg_temp.r('9', '204', 'classe') = 1, 'G. K4 : le rappel va a la remplacante');
SELECT private.rappel_cours_passer(now() + interval '3 hours');
SELECT pg_temp.vrai(pg_temp.r('62', '206', 'soi') = 1, 'G. K6 : le cours deplace est rappele a sa nouvelle heure');

-- H. Droits.
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.rappel_cours_passer(timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.rappel_cours_destinataires(uuid)', 'EXECUTE'), 'H. fonctions fermees au client');
ROLLBACK;
