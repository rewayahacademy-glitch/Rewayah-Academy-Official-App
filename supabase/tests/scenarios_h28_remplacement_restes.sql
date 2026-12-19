-- H28 (19/12/2026) : le remplacement, les derniers restes de H27. Migration 20261221300000 ; chaines et preuves :
-- docs/current/HARMONISATION-2026-12-17/H28-REMPLACEMENT-RESTES.md.
--
-- Une matinee, horloge simulee (p_maintenant) pour le circuit de chaque minute ; les gestes de la direction et les refus
-- de la salle se jouent a l'heure reelle (now(), dix minutes apres le debut des seances en cours). Reglages de la
-- production (relus le 19/12/2026) : sortie 60 s, avertissement 3, perte 8, direction 3, seance non tenue 30.
--   A (en cours) : le titulaire T n'entre pas ; R1, pret, prend la seance a D+8 et ne vient pas ; T entre le premier
--                  apres la prise (A3-bis : il tient la seance), puis sort. Point 8 : le cycle repart a son nom, R2 prend
--                  la seance a l'echeance. Point 12 : R1 lit que la seance a ete confiee a un autre enseignant.
--   N (en cours) : le titulaire T4 n'entre pas ; R3 prend la seance a D+8 et ne vient jamais ; son cycle s'ouvre (H27),
--                  R5 se dit pret. Point 9 : la direction designe R4 pendant la seance ; le cycle se ferme, R5 ne prend
--                  pas la seance a l'echeance. R4 ne vient pas : son cycle s'ouvre a son tour (point 8). Point 12 : R3.
--   X (en cours, sans eleve, puis un eleve) : rien sans eleve ; l'eleve arrive, le cycle s'ouvre.
--   L (en cours depuis 40 minutes) : trop tard pour designer.
--   B (demain) : la designation d'avant la seance ne change pas (controle).
--   M (dans trois jours) : une pre-alerte ecrite avant ce lot (sans remplacement_id) suit toujours la regle de H27.
--   F (ajout du pilote, 19/12) : private.absence_fuseau et public.whatsapp_modeles_eleve ne lisent plus la vue des
--                  fuseaux ; le fuseau de l'enseignant se lit comme avant (connu : le sien ; inconnu ou absent : La
--                  Mecque). Le comportement de public.whatsapp_modeles_eleve est prouve par scenarios_whatsapp_modeles.sql,
--                  la table et son repli par scenarios_fuseaux_connus.sql.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H28 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H28 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c2800000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Les seances A, N et X commencent a D (il y a dix minutes) ; t('3 minutes') = D + 3 min.
CREATE FUNCTION pg_temp.t(p_decalage text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at + p_decalage::interval FROM public.sessions WHERE id = pg_temp.u('a') $$;
CREATE FUNCTION pg_temp.ev(p_seance text, p_qui text, p_type text, p_decalage text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), p_type::public.session_event_type, pg_temp.t(p_decalage),
          'livekit_webhook') $$;
-- Un jeton enseignant emis maintenant (A3-bis : apres la derniere prise, le premier jeton dit qui tient la seance).
CREATE FUNCTION pg_temp.jeton(p_seance text, p_qui text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.video_token_grants (session_id, profile_id, role, provider, can_publish, can_publish_video,
                                         can_publish_data, emis_le, expire_le)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), 'teacher', 'cloud', true, true, true,
          clock_timestamp(), clock_timestamp() + interval '2 hours') $$;
CREATE FUNCTION pg_temp.passe(p_decalage text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT private.remplacement_auto_passer(pg_temp.t(p_decalage)) $$;
CREATE FUNCTION pg_temp.notifs(p_qui text, p_evenement text, p_seance text) RETURNS SETOF public.notifications
LANGUAGE sql AS $$
  SELECT n.* FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$ SELECT count(*) FROM pg_temp.notifs(p_qui, p_evenement, p_seance) $$;
CREATE FUNCTION pg_temp.nc(p_qui text, p_evenement text, p_seance text, p_cycle int) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM pg_temp.notifs(p_qui, p_evenement, p_seance) x WHERE (x.params ->> 'cycle')::int = p_cycle $$;
CREATE FUNCTION pg_temp.qui(p_qui text, p_role text DEFAULT 'teacher') RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', format('{"app_metadata":{"role":"%s"}}', p_role), true);
  PERFORM set_config('test.jwt', format('{"app_metadata":{"role":"%s"}}', p_role), true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;
-- L'etat de la salle d'attente, lu par l'eleve lui-meme.
CREATE FUNCTION pg_temp.salle(p_eleve text, p_seance text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(p_eleve, 'student');
  SET LOCAL ROLE authenticated;
  v := public.salle_etat_attente(pg_temp.u(p_seance)) ->> 'etat';
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Les offres d'un enseignant pour une seance : ses etats, une ligne par etat.
CREATE FUNCTION pg_temp.offres(p_qui text, p_seance text) RETURNS text[] LANGUAGE plpgsql AS $$
DECLARE v text[];
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  SELECT coalesce(array_agg(e ->> 'etat' ORDER BY e ->> 'etat'), ARRAY[]::text[]) INTO v
    FROM jsonb_array_elements(public.offres_remplacement()) e
   WHERE e ->> 'seance_id' = pg_temp.u(p_seance)::text;
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.pret(p_qui text, p_seance text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  v := public.se_declarer_pret_remplacement(pg_temp.u(p_seance)) ->> 'etat';
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- La direction designe p_qui pour p_seance : 'designe', ou le nom du refus du serveur.
CREATE FUNCTION pg_temp.designer(p_seance text, p_qui text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui('21', 'admin');
  SET LOCAL ROLE authenticated;
  BEGIN
    v := public.designer_remplacant_admin(pg_temp.u(p_seance), pg_temp.u(p_qui), gen_random_uuid(), false) ->> 'etat';
  EXCEPTION WHEN OTHERS THEN
    v := SQLERRM || ' (' || SQLSTATE || ')';
  END;
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Les remplacants que la direction peut designer pour p_seance (leurs identifiants).
CREATE FUNCTION pg_temp.possibles(p_seance text) RETURNS uuid[] LANGUAGE plpgsql AS $$
DECLARE v uuid[];
BEGIN
  PERFORM pg_temp.qui('21', 'admin');
  SET LOCAL ROLE authenticated;
  SELECT coalesce(array_agg((e ->> 'enseignant_id')::uuid), ARRAY[]::uuid[]) INTO v
    FROM jsonb_array_elements(public.remplacants_possibles_seance(pg_temp.u(p_seance))) e;
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Le motif du refus de la salle, tel que la fonction Edge create-room-token le lit (role service).
CREATE FUNCTION pg_temp.motif(p_seance text, p_qui text) RETURNS text LANGUAGE sql AS $$
  SELECT public.motif_refus_salle(pg_temp.u(p_seance), pg_temp.u(p_qui), NULL) ->> 'motif' $$;
-- Le dernier evenement de remplacement d'une seance : "evenement:remplacant".
CREATE FUNCTION pg_temp.dernier(p_seance text) RETURNS text LANGUAGE sql AS $$
  SELECT r.evenement || ':' || coalesce(r.enseignant_remplacant_id::text, '')
    FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u(p_seance)
   ORDER BY r.cree_le DESC, r.id DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.dernier_id(p_seance text) RETURNS uuid LANGUAGE sql AS $$
  SELECT r.id FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u(p_seance)
   ORDER BY r.cree_le DESC, r.id DESC LIMIT 1 $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Reglages de la production : seul le delai de sortie est pose (la base nue a une autre valeur).
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
SELECT pg_temp.vrai(
  public.app_config_int('salle.sorties.delai_secondes', 30) = 60
  AND private.remplacement_reglage('remplacement.avertissement_minutes') = 3
  AND private.remplacement_reglage('remplacement.perte_acces_minutes') = 8
  AND private.remplacement_reglage('remplacement.alerte_direction_minutes') = 3
  AND private.remplacement_reglage('remplacement.seance_non_tenue_minutes') = 30,
  'reglages : sortie 60 s, avertissement 3, perte 8, direction 3, seance non tenue 30');

-- ---------------------------------------------------------------------------------------------------------------------
-- Personnes. T (A), T4 (N), T5 (X), T6 (L), T2 (B, M) titulaires ; R1 a R5 l'equipe ; ADM direction ; P tuteur de S
-- (classe A) ; S2 (B), S3 (N), S4 (L), S5 (rejoint X en cours de route).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h28-t@test.invalid'), (pg_temp.u('2'), 'h28-t2@test.invalid'), (pg_temp.u('4'), 'h28-t4@test.invalid'),
 (pg_temp.u('5'), 'h28-t5@test.invalid'), (pg_temp.u('6'), 'h28-t6@test.invalid'),
 (pg_temp.u('11'), 'h28-r1@test.invalid'), (pg_temp.u('12'), 'h28-r2@test.invalid'), (pg_temp.u('13'), 'h28-r3@test.invalid'),
 (pg_temp.u('14'), 'h28-r4@test.invalid'), (pg_temp.u('15'), 'h28-r5@test.invalid'),
 (pg_temp.u('21'), 'h28-adm@test.invalid'),
 (pg_temp.u('31'), 'h28-p@test.invalid'), (pg_temp.u('32'), 'h28-s@test.invalid'), (pg_temp.u('33'), 'h28-s2@test.invalid'),
 (pg_temp.u('34'), 'h28-s3@test.invalid'), (pg_temp.u('35'), 'h28-s4@test.invalid'), (pg_temp.u('36'), 'h28-s5@test.invalid');
INSERT INTO public.households (id, timezone) VALUES
 (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris'), (pg_temp.u('f3'), 'Europe/Paris'),
 (pg_temp.u('f4'), 'Europe/Paris'), (pg_temp.u('f5'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'H28-T', 'teacher', NULL, 'Titulaire', 'A', 'provisional_active', 'male'),
 (pg_temp.u('2'), 'H28-T2', 'teacher', NULL, 'Titulaire', 'B', 'provisional_active', 'male'),
 (pg_temp.u('4'), 'H28-T4', 'teacher', NULL, 'Titulaire', 'N', 'provisional_active', 'male'),
 (pg_temp.u('5'), 'H28-T5', 'teacher', NULL, 'Titulaire', 'X', 'provisional_active', 'male'),
 (pg_temp.u('6'), 'H28-T6', 'teacher', NULL, 'Titulaire', 'L', 'provisional_active', 'male'),
 (pg_temp.u('11'), 'H28-R1', 'teacher', NULL, 'Equipe', 'Un', 'provisional_active', 'male'),
 (pg_temp.u('12'), 'H28-R2', 'teacher', NULL, 'Equipe', 'Deux', 'provisional_active', 'male'),
 (pg_temp.u('13'), 'H28-R3', 'teacher', NULL, 'Equipe', 'Trois', 'provisional_active', 'male'),
 (pg_temp.u('14'), 'H28-R4', 'teacher', NULL, 'Equipe', 'Quatre', 'provisional_active', 'male'),
 (pg_temp.u('15'), 'H28-R5', 'teacher', NULL, 'Equipe', 'Cinq', 'provisional_active', 'male'),
 (pg_temp.u('21'), 'H28-ADM', 'admin', NULL, 'Direction', 'Un', 'active', 'female'),
 (pg_temp.u('31'), 'H28-P', 'guardian', pg_temp.u('f1'), 'Tuteur', 'P', 'active', 'female'),
 (pg_temp.u('32'), 'H28-S', 'student', pg_temp.u('f1'), 'Eleve', 'S', 'active', 'male'),
 (pg_temp.u('33'), 'H28-S2', 'student', pg_temp.u('f2'), 'Eleve', 'Deux', 'active', 'male'),
 (pg_temp.u('34'), 'H28-S3', 'student', pg_temp.u('f3'), 'Eleve', 'Trois', 'active', 'male'),
 (pg_temp.u('35'), 'H28-S4', 'student', pg_temp.u('f4'), 'Eleve', 'Quatre', 'active', 'male'),
 (pg_temp.u('36'), 'H28-S5', 'student', pg_temp.u('f5'), 'Eleve', 'Cinq', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('f1');
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, 'approved', ARRAY['fr'] FROM public.profiles p WHERE p.id::text LIKE 'c2800000-%' AND p.role = 'teacher';
DO $fixture_contrats$
DECLARE v_t record; v_version_ens text; v_version_avis text;
BEGIN
  SELECT version INTO v_version_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_version_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND account_status = 'provisional_active'
                AND id::text LIKE 'c2800000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_version_ens, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_version_avis) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise())
    ON CONFLICT (profile_id, contract_kind, version) DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END
$fixture_contrats$;

-- Classes. A, N, X : en cours (60 minutes, commencees il y a dix minutes) ; X n'a encore aucun eleve. L : commencee il
-- y a quarante minutes. B, M : a venir.
INSERT INTO public.groupes
 (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, langue_code, created_at)
VALUES
 (pg_temp.u('aa1'), pg_temp.u('1'), 'enfant', 5, 'H28 classe A', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('ee1'), pg_temp.u('4'), 'enfant', 5, 'H28 classe N', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 19, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('cc1'), pg_temp.u('5'), 'enfant', 5, 'H28 classe X', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 20, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('dd1'), pg_temp.u('6'), 'enfant', 5, 'H28 classe L', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 17, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('bb1'), pg_temp.u('2'), 'enfant', 5, 'H28 classe B', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '4 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('aa1'), pg_temp.u('32'), now() - interval '1 day'),
       (pg_temp.u('bb1'), pg_temp.u('33'), now() - interval '1 day'),
       (pg_temp.u('ee1'), pg_temp.u('34'), now() - interval '1 day'),
       (pg_temp.u('dd1'), pg_temp.u('35'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 (pg_temp.u('a'), pg_temp.u('1'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('e'), pg_temp.u('4'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('ee1')),
 (pg_temp.u('c'), pg_temp.u('5'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('cc1')),
 (pg_temp.u('d'), pg_temp.u('6'), date_trunc('second', now()) - interval '40 minutes', date_trunc('second', now()) + interval '20 minutes', 'planned', 'standard', pg_temp.u('dd1')),
 (pg_temp.u('b'), pg_temp.u('2'), date_trunc('second', now()) + interval '1 day', date_trunc('second', now()) + interval '1 day 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('f'), pg_temp.u('2'), date_trunc('second', now()) + interval '3 days', date_trunc('second', now()) + interval '3 days 1 hour', 'planned', 'standard', pg_temp.u('bb1'));
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE 'c2800000-%';
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('a'), pg_temp.u('e'), pg_temp.u('c'), pg_temp.u('d'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('a'), pg_temp.u('e'), pg_temp.u('c'), pg_temp.u('d'));

-- =====================================================================================================================
-- Point 9, d'abord la fenetre : L a commence il y a quarante minutes (au-dela de la seance non tenue, 30) : trop tard.
-- =====================================================================================================================
SELECT pg_temp.vrai(
  pg_temp.designer('d', '15') = 'SeanceIndisponible (P0002)' AND pg_temp.possibles('d') = ARRAY[]::uuid[]
  AND NOT private.remplacement_seance_en_cours(pg_temp.u('d'), now())
  AND private.remplacement_seance_en_cours(pg_temp.u('e'), now()),
  'point 9, L : commencee depuis plus que la seance non tenue, la direction ne designe plus (SeanceIndisponible) et ne lit personne ; N, commencee depuis dix minutes, est encore a reprendre');

-- =====================================================================================================================
-- Les titulaires de A et N n'entrent pas ; R1 (A) et R3 (N) se disent prets ; a D+8 chacun prend la seance (H2).
-- Sur X (sans eleve), R2 a ete retenu (ligne posee) et T5 entre le premier, puis sort.
-- =====================================================================================================================
SELECT pg_temp.passe('3 minutes');
SELECT pg_temp.vrai(pg_temp.pret('11', 'a') = 'retenu' AND pg_temp.pret('13', 'e') = 'retenu',
  'D+3 : R1 pret pour A, R3 pret pour N, retenus');
SELECT pg_temp.passe('8 minutes');
SELECT pg_temp.vrai(
  pg_temp.dernier('a') = 'remplacement_pris:' || pg_temp.u('11')::text
  AND pg_temp.dernier('e') = 'remplacement_pris:' || pg_temp.u('13')::text
  AND private.remplacement_cycle(pg_temp.u('c')) = 0,
  'D+8 : A est confiee a R1, N a R3 (H2, inchange) ; X, sans eleve, n''a ouvert aucun cycle (H18-BIS)');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('c'), 'remplacement_pris', pg_temp.u('5'), pg_temp.u('12'), pg_temp.u('12'), gen_random_uuid(), 'auto');

-- T entre le premier dans A apres la prise de R1 (A3-bis) ; T5 de meme dans X.
SELECT pg_temp.jeton('a', '1');
SELECT pg_temp.jeton('c', '5');
SELECT pg_temp.ev('a', '1', 'joined', '9 minutes');
SELECT pg_temp.ev('c', '5', 'joined', '9 minutes');
SELECT pg_temp.vrai(
  private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('1')
  AND private.c29_enseignant_effectif_session(pg_temp.u('c')) = pg_temp.u('5')
  AND pg_temp.motif('a', '11') = 'titulaire_entre',
  'A3-bis : T est entre le premier apres la prise, il tient A ; R1 lit que le titulaire est entre (inchange)');
SELECT pg_temp.ev('a', '1', 'left', '15 minutes');
SELECT pg_temp.ev('c', '5', 'left', '15 minutes');

-- =====================================================================================================================
-- Point 8, A : le titulaire qui tient la seance sort ; dans le delai rien, au-dela le cycle repart a son nom.
-- =====================================================================================================================
SELECT pg_temp.passe('15 minutes 30 seconds');
SELECT pg_temp.vrai(
  private.remplacement_cycle(pg_temp.u('a')) = 1
  AND private.enseignant_present(pg_temp.u('a'), pg_temp.u('1'), pg_temp.t('15 minutes 30 seconds')),
  'point 8, A, D+15:30 : T sorti depuis 30 s (dans le delai de 60 s) : aucun cycle nouveau (contre-test)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('e') AND p.evenement = 'pre_alerte' AND p.cycle = 2
             AND p.enseignant_absent_id = pg_temp.u('13') AND p.remplacement_id = pg_temp.dernier_id('e')),
  'N, D+15:30 : R3, pris a D+8, n''est jamais entre : son cycle 2 s''ouvre (H27), sur sa prise (remplacement_id)');
SELECT pg_temp.vrai(pg_temp.pret('15', 'e') = 'retenu', 'N : R5 se dit pret pour le cycle 2, retenu');

SELECT pg_temp.passe('16 minutes 1 second');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('a') AND p.evenement = 'pre_alerte' AND p.cycle = 2
             AND p.enseignant_absent_id = pg_temp.u('1') AND p.cree_le = pg_temp.t('16 minutes 1 second')
             AND p.remplacement_id = pg_temp.dernier_id('a'))
  AND private.remplacement_cycle_remplacant_ouvert(pg_temp.u('a')) = pg_temp.t('16 minutes 1 second'),
  'point 8, A, D+16:01 : T, qui tenait la seance, est sorti depuis 61 s : le cycle 2 s''ouvre a son nom, sur la prise de R1 (qui, quoi, depuis quand)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('1', 'remplacement_avertissement', 'a') x
           WHERE x.params ->> 'minutes' = '5' AND (x.params ->> 'cycle')::int = 2),
  'point 8, A : T est averti (entrez dans les 5 minutes), la phrase de tout cycle');
SELECT pg_temp.vrai(
  pg_temp.nc('12', 'remplacement_pre_alerte', 'a', 2) = 1 AND pg_temp.nc('14', 'remplacement_pre_alerte', 'a', 2) = 1
  AND pg_temp.nc('15', 'remplacement_pre_alerte', 'a', 2) = 1
  AND pg_temp.nc('1', 'remplacement_pre_alerte', 'a', 2) = 0 AND pg_temp.nc('11', 'remplacement_pre_alerte', 'a', 2) = 0
  AND pg_temp.nc('13', 'remplacement_pre_alerte', 'a', 2) = 0,
  'point 8, A : la pre-alerte va a l''equipe libre (R2, R4, R5) ; ni a T qui la tenait, ni a R1 deja retenu, ni a R3 qui tient N a la meme heure');
SELECT private.as_sorties_enseignant(pg_temp.t('16 minutes 1 second'));
SELECT pg_temp.vrai(
  pg_temp.n('21', 'enseignant_sorti_salle', 'a') = 1
  AND NOT EXISTS (SELECT 1 FROM pg_temp.notifs('21', 'remplacement_personne_en_salle', 'a') x
                   WHERE x.params ->> 'source_id' LIKE 'h27-remplacant:%'),
  'point 8, A : la direction lit la sortie de T une fois (l''alerte des sorties), pas une seconde alerte pour le meme fait');
SELECT pg_temp.vrai(pg_temp.salle('32', 'a') = 'remplacant_cherche'
  AND pg_temp.offres('12', 'a') = ARRAY['preparation'],
  'point 8, A : l''eleve lit qu''un remplacant est recherche ; R2 lit une preparation (une ligne)');
SELECT pg_temp.vrai(private.remplacement_cycle(pg_temp.u('c')) = 0,
  'point 8, X, D+16:01 : T5 tenait X et en est sorti depuis 61 s, mais aucun eleve ne peut entrer : rien ne s''ouvre (contre-test)');

-- =====================================================================================================================
-- Point 9 : pendant la seance, la direction designe (gestes a l'heure reelle, D+10 environ).
-- =====================================================================================================================
SELECT pg_temp.vrai(
  pg_temp.designer('c', '14') = 'RemplacementSansEleve (22023)',
  'point 9, X : aucun eleve ne peut entrer : aucune designation pendant la seance non plus');
SELECT pg_temp.vrai(
  private.enseignant_present(pg_temp.u('a'), pg_temp.u('1'), now())
  AND pg_temp.designer('a', '14') = 'SeanceTenue (22023)',
  'point 9, A : a l''heure reelle, T est dans la salle (entre a D+9) : la direction ne designe personne (SeanceTenue)');
SELECT pg_temp.vrai(
  pg_temp.u('14') = ANY (pg_temp.possibles('e')) AND pg_temp.u('15') = ANY (pg_temp.possibles('e'))
  AND NOT pg_temp.u('4') = ANY (pg_temp.possibles('e')) AND NOT pg_temp.u('13') = ANY (pg_temp.possibles('e')),
  'point 9, N : la direction lit les enseignants libres (R4, R5), ni le titulaire T4, ni R3 deja retenu');
SELECT pg_temp.vrai(
  pg_temp.designer('e', '4') = 'RemplacantIncompatible (22023)'
  AND pg_temp.designer('e', '13') = 'RemplacantDejaRetenu (22023)',
  'point 9, N : jamais le titulaire (RemplacantIncompatible), jamais R3, deja retenu et absent (RemplacantDejaRetenu)');
SELECT pg_temp.vrai(
  NOT private.enseignant_present(pg_temp.u('e'), pg_temp.u('13'), now())
  AND NOT private.enseignant_present(pg_temp.u('e'), pg_temp.u('4'), now())
  AND pg_temp.designer('e', '14') = 'designe',
  'point 9, N : ni R3 ni T4 ne sont dans la salle : la direction designe R4 pendant la seance');
SELECT pg_temp.vrai(
  pg_temp.dernier('e') = 'remplacement_designe_admin:' || pg_temp.u('14')::text
  AND private.c29_enseignant_effectif_session(pg_temp.u('e')) = pg_temp.u('14')
  AND private.remplacement_cycle_remplacant_ouvert(pg_temp.u('e')) IS NULL
  AND NOT private.remplacement_preparation_vivante(pg_temp.u('e'), pg_temp.u('13')),
  'point 9, N : la seance est confiee a R4 (la verite sur l''objet) ; le cycle de R3 est ferme');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('14', 'remplacement_pris', 'e') x
           WHERE x.params ->> 'portee' = 'remplacant_maintenant')
  AND EXISTS (SELECT 1 FROM pg_temp.notifs('15', 'remplacement_pris', 'e') x WHERE NOT (x.params ? 'portee'))
  AND NOT EXISTS (SELECT 1 FROM public.notifications x
                   WHERE x.evenement = 'remplacement_pre_alerte' AND x.params ->> 'session_id' = pg_temp.u('e')::text
                     AND x.geste_requis AND x.geste_fait_le IS NULL),
  'point 9, N : R4 lit "la seance vous est confiee : entrez maintenant" ; R5, pret du cycle ferme, lit que le remplacement est attribue ; aucune pre-alerte n''attend plus de geste');
SELECT pg_temp.vrai(
  pg_temp.offres('15', 'e') = ARRAY['prise_par_un_collegue'] AND pg_temp.offres('14', 'e') = ARRAY['prise_par_moi']
  AND pg_temp.salle('34', 'e') = 'remplacant_arrive'
  AND pg_temp.n('34', 'remplacant_arrive', 'e') >= 1,
  'point 9, N : R5 lit la seance confiee a un collegue, R4 la sienne ; l''eleve lit qu''un remplacant arrive');
SELECT pg_temp.vrai(
  NOT pg_temp.u('14') = ANY (pg_temp.possibles('e')) AND NOT pg_temp.u('13') = ANY (pg_temp.possibles('e')),
  'point 9, N : la liste de la direction ecarte desormais R4 aussi (deja retenu)');
-- Avant la seance, rien ne change (controle) : B se designe, une seconde designation est refusee.
SELECT pg_temp.vrai(
  pg_temp.designer('b', '15') = 'designe' AND pg_temp.designer('b', '11') = 'RemplacementDejaPris (23505)'
  AND NOT pg_temp.u('15') = ANY (pg_temp.possibles('b')),
  'point 9, B (demain) : la designation d''avant la seance est inchangee, une seance deja remplacee le reste');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.audit_logs a
    WHERE a.action = 'replacement_admin_assigned' AND a.row_id = pg_temp.u('e')::text
      AND (a.payload ->> 'pendant_la_seance')::boolean) = 1,
  'point 9, N : la designation pendant la seance est tracee comme telle');

-- =====================================================================================================================
-- X : un eleve arrive ; le cycle de T5 s'ouvre a la minute suivante.
-- =====================================================================================================================
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('cc1'), pg_temp.u('36'), now() - interval '1 hour');
SELECT pg_temp.passe('17 minutes 1 second');
SELECT pg_temp.vrai(
  private.seance_sans_eleve(pg_temp.u('c')) IS NULL
  AND EXISTS (SELECT 1 FROM public.remplacements_preparation p
               WHERE p.session_id = pg_temp.u('c') AND p.evenement = 'pre_alerte' AND p.cycle = 1
                 AND p.enseignant_absent_id = pg_temp.u('5')),
  'point 8, X, D+17:01 : un eleve peut entrer : le cycle s''ouvre au nom de T5, qui tenait la seance');

-- =====================================================================================================================
-- Point 8, A : R2 se dit pret et prend la seance a l'echeance (D+16:01 + 5). N : R5, pret du cycle ferme, ne prend rien.
-- =====================================================================================================================
SELECT pg_temp.vrai(pg_temp.pret('11', 'a') = 'fermee' AND pg_temp.pret('12', 'a') = 'retenu',
  'point 8, A : R1, deja retenu pour cette seance et parti, ne peut pas se dire pret ; R2 se dit pret, retenu');
SELECT pg_temp.passe('21 minutes');
SELECT pg_temp.vrai(pg_temp.dernier('a') = 'remplacement_pris:' || pg_temp.u('11')::text,
  'point 8, A, D+21:00 : avant l''echeance, rien');
SELECT pg_temp.passe('21 minutes 1 second');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_seance r
           WHERE r.session_id = pg_temp.u('a') AND r.evenement = 'remplacement_pris' AND r.origine = 'auto'
             AND r.enseignant_remplacant_id = pg_temp.u('12') AND r.enseignant_titulaire_id = pg_temp.u('1')
             AND r.cle_idempotence = md5('h27-remplacant-pris:' || pg_temp.u('a')::text || ':2')::uuid)
  AND (SELECT count(*) FROM public.remplacements_seance r
        WHERE r.session_id = pg_temp.u('a') AND r.evenement = 'absence_declaree') = 1
  AND private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('12')
  AND private.remplacement_cycle_remplacant_ouvert(pg_temp.u('a')) IS NULL,
  'point 8, A, D+21:01 : a l''echeance, R2 prend la seance (prise automatique, aucune absence de plus) ; le cycle se ferme');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('12', 'remplacement_pris', 'a') x
           WHERE x.params ->> 'portee' = 'remplacant_maintenant')
  AND pg_temp.salle('32', 'a') = 'remplacant_arrive',
  'point 8, A : R2 lit que la seance lui est confiee (entrez maintenant) ; l''eleve lit qu''un remplacant arrive');
SELECT pg_temp.vrai(
  pg_temp.dernier('e') = 'remplacement_designe_admin:' || pg_temp.u('14')::text
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                   WHERE r.session_id = pg_temp.u('e') AND r.enseignant_remplacant_id = pg_temp.u('15')),
  'point 9, N, D+21:01 : l''echeance du cycle ferme est passee : R5, son enseignant pret, ne prend pas la seance (jamais deux remplacants)');

-- =====================================================================================================================
-- Point 12 : le remplacant parti qui revient lit une phrase vraie.
-- =====================================================================================================================
SELECT pg_temp.vrai(
  pg_temp.motif('a', '11') = 'confiee_autre'
  AND pg_temp.motif('a', '12') IS NULL AND pg_temp.motif('a', '15') IS NULL
  AND pg_temp.motif('a', '1') IS DISTINCT FROM 'confiee_autre'
  AND pg_temp.motif('e', '13') = 'confiee_autre' AND pg_temp.motif('e', '14') IS NULL,
  'point 12 : R1 (A) et R3 (N), partis, lisent "confiee a un autre enseignant" ; R2 et R4, qui tiennent les seances, R5 jamais retenu et le titulaire T, non');
DO $jetons$
BEGIN
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u('e'), pg_temp.u('13'), 'wss://a', 'wss://b');
    RAISE EXCEPTION 'H28 ROUGE : R3, remplace pendant la seance, a recu un jeton';
  EXCEPTION WHEN insufficient_privilege THEN
    IF SQLERRM <> 'non inscrit a cette seance' THEN
      RAISE EXCEPTION 'H28 ROUGE : refus inattendu (%)', SQLERRM;
    END IF;
  END;
  IF public.autoriser_jeton_video(pg_temp.u('e'), pg_temp.u('14'), 'wss://a', 'wss://b') ->> 'role' <> 'teacher' THEN
    RAISE EXCEPTION 'H28 ROUGE : R4, designe, n''a pas son jeton enseignant';
  END IF;
  RAISE NOTICE 'H28 OK point 12 : le jeton de R3 reste refuse (la fonction Edge lit alors le motif) ; R4 recoit le sien';
END
$jetons$;

-- =====================================================================================================================
-- Point 9 encore, N : R4 n'est pas venu. La direction ne peut pas designer R2 (il tient A a la meme heure) ni redesigner
-- R4. Point 8 : le cycle de R4, designe, s'ouvre a son nom ; la direction est prevenue une fois.
-- =====================================================================================================================
SELECT pg_temp.vrai(
  pg_temp.designer('e', '12') = 'RemplacantOccupe (22023)'
  AND pg_temp.designer('e', '14') = 'RemplacantDejaRetenu (22023)',
  'point 9, N : R2 tient A a la meme heure (RemplacantOccupe) ; R4 est deja retenu (RemplacantDejaRetenu)');
SELECT pg_temp.passe('23 minutes 31 seconds');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('e') AND p.evenement = 'pre_alerte' AND p.cycle = 3
             AND p.enseignant_absent_id = pg_temp.u('14') AND p.remplacement_id = pg_temp.dernier_id('e')),
  'point 8, N, D+23:31 : R4, designe par la direction, n''est jamais entre : le cycle 3 s''ouvre a son nom, sur sa designation');
SELECT pg_temp.vrai(
  pg_temp.nc('13', 'remplacement_pre_alerte', 'e', 3) = 0 AND pg_temp.nc('14', 'remplacement_pre_alerte', 'e', 3) = 0
  AND pg_temp.nc('4', 'remplacement_pre_alerte', 'e', 3) = 0 AND pg_temp.nc('15', 'remplacement_pre_alerte', 'e', 3) = 1,
  'point 8, N : la pre-alerte du cycle 3 va a l''equipe libre (R5) ; ni a R3 ni a R4, deja retenus, ni au titulaire');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_temp.notifs('21', 'remplacement_personne_en_salle', 'e') x
    WHERE x.params ->> 'source_id' = 'h27-remplacant:' || pg_temp.u('e')::text || ':' || pg_temp.u('14')::text) = 1,
  'point 8, N : la direction est prevenue une fois que R4 n''est jamais entre');
SELECT pg_temp.passe('24 minutes 31 seconds');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.remplacements_preparation p
    WHERE p.session_id = pg_temp.u('e') AND p.evenement = 'pre_alerte') = 3
  AND (SELECT count(*) FROM pg_temp.notifs('21', 'remplacement_personne_en_salle', 'e') x
        WHERE x.params ->> 'source_id' = 'h27-remplacant:' || pg_temp.u('e')::text || ':' || pg_temp.u('14')::text) = 1,
  'point 8, N, D+24:31 : une minute plus tard, ni second cycle ni seconde alerte (un seul cycle a la fois, une fois par fait)');

-- =====================================================================================================================
-- Point 8, paie (H13, inchangee) : chacun ses minutes reelles.
-- =====================================================================================================================
SELECT pg_temp.ev('a', '12', 'joined', '21 minutes 30 seconds');
SELECT pg_temp.ev('a', '12', 'left', '45 minutes');
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET finance_ended_at = ended_at WHERE id = pg_temp.u('a');
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
SELECT pg_temp.vrai(
  (SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('1')) = 6
  AND (SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('12')) = 23
  AND coalesce((SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('11')), 0) = 0,
  'point 8, paie : T ses 6 minutes (9:00 a 15:00), R2 ses 23 minutes, R1 jamais venu 0 ; aucun calcul nouveau');

-- =====================================================================================================================
-- M : une pre-alerte ecrite avant ce lot (sans remplacement_id) suit la regle de H27 ; une pre-alerte de ce lot suit la
-- prise dont elle parle.
-- =====================================================================================================================
INSERT INTO public.remplacements_seance
  (id, session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('baa1'), pg_temp.u('f'), 'remplacement_pris', pg_temp.u('2'), pg_temp.u('14'), pg_temp.u('14'),
        gen_random_uuid(), 'auto');
INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, enseignant_absent_id)
VALUES (pg_temp.u('f'), 'pre_alerte', 1, pg_temp.u('14'));
SELECT pg_temp.vrai(
  private.remplacement_preparation_vivante(pg_temp.u('f'), pg_temp.u('14'))
  AND NOT private.remplacement_preparation_vivante(pg_temp.u('f'), pg_temp.u('2'))
  AND NOT private.remplacement_preparation_vivante(pg_temp.u('f'), NULL),
  'M : une pre-alerte d''avant ce lot (sans remplacement_id) vit tant que la prise de son absent est la derniere (regle de H27)');
INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, enseignant_absent_id, remplacement_id)
VALUES (pg_temp.u('f'), 'pre_alerte', 2, pg_temp.u('2'), pg_temp.u('baa1'));
SELECT pg_temp.vrai(private.remplacement_preparation_vivante(pg_temp.u('f'), pg_temp.u('2')),
  'M : une pre-alerte de ce lot au nom du titulaire vit tant que la prise dont elle parle est la derniere');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('f'), 'remplacement_pris', pg_temp.u('2'), pg_temp.u('15'), pg_temp.u('15'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(
  NOT private.remplacement_preparation_vivante(pg_temp.u('f'), pg_temp.u('14'))
  AND NOT private.remplacement_preparation_vivante(pg_temp.u('f'), pg_temp.u('2')),
  'M : une prise plus recente ferme les deux');
DO $contrainte$
BEGIN
  BEGIN
    INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, enseignant_id, remplacement_id)
    VALUES (pg_temp.u('f'), 'pret', 2, pg_temp.u('12'), pg_temp.u('baa1'));
    RAISE EXCEPTION 'H28 ROUGE : un "pret" porte un remplacement_id';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  RAISE NOTICE 'H28 OK la contrainte : seule une pre-alerte nommee porte la prise dont elle parle';
END
$contrainte$;

-- F. Le fuseau sans lire la vue des fuseaux (ajout du pilote, 19/12).
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
               WHERE p.oid IN ('private.absence_fuseau(uuid)'::regprocedure,
                               'public.whatsapp_modeles_eleve(uuid,text)'::regprocedure)
                 AND p.prosrc ILIKE '%pg_timezone_names%')
  AND (SELECT pg_catalog.count(*) FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('private.absence_fuseau(uuid)'::regprocedure,
                        'public.whatsapp_modeles_eleve(uuid,text)'::regprocedure)
          AND p.prosrc LIKE '%app_private.fuseau_connu(%') = 2,
  'F : absence_fuseau et whatsapp_modeles_eleve passent par app_private.fuseau_connu, sans lire la vue des fuseaux');
UPDATE public.teacher_profiles SET timezone_iana = 'Europe/Paris' WHERE profile_id = pg_temp.u('2');
UPDATE public.teacher_profiles SET timezone_iana = 'Mars/Olympus' WHERE profile_id = pg_temp.u('4');
UPDATE public.teacher_profiles SET timezone_iana = '' WHERE profile_id = pg_temp.u('12');
SELECT pg_temp.vrai(
  private.absence_fuseau(pg_temp.u('2')) = 'Europe/Paris'
  AND private.absence_fuseau(pg_temp.u('4')) = 'Asia/Riyadh'
  AND private.absence_fuseau(pg_temp.u('12')) = 'Asia/Riyadh'
  AND private.absence_fuseau(pg_temp.u('fff')) = 'Asia/Riyadh',
  'F : le fuseau de l''enseignant, connu : le sien ; inconnu, vide ou sans profil : La Mecque (comme avant)');
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('authenticated', 'private.absence_fuseau(uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('service_role', 'private.absence_fuseau(uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('anon', 'private.absence_fuseau(uuid)', 'EXECUTE')
  AND pg_catalog.has_function_privilege('authenticated', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('anon', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('service_role', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE'),
  'F : memes droits qu''avant (absence_fuseau : aucun client ; whatsapp_modeles_eleve : authenticated seul)');

ROLLBACK;
