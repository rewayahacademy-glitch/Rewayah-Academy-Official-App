-- H27 (19/12/2026) : le remplacement tient jusqu'au bout. Migration 20261221000000 ; chaines et preuves :
-- docs/current/HARMONISATION-2026-12-17/H27-REMPLACEMENT-BOUT.md.
--
-- Une matinee, horloge simulee (p_maintenant), reglages de la production du 18/12/2026 (relus et verifies) :
--   A (en cours) : le titulaire T n'entre pas ; R1, pret, prend la seance a D+8 ; il entre, puis sort : dans le delai,
--                  rien ; au-dela, le cycle repart a son nom ; R2 se dit pret et prend la seance a l'echeance. La paie
--                  compte R1 et R2 chacun a ses minutes (H13, inchangee).
--   N (en cours) : le titulaire T4 n'entre pas ; R3 prend la seance a D+8 et ne vient jamais : son cycle s'ouvre, la
--                  direction est prevenue ; personne n'est pret : rien n'est confie ; R3 arrive enfin : le cycle se ferme.
--   Z (demain, sans eleve) : la direction ne peut pas designer de remplacant ; le choix automatique ne designe personne.
--   B (demain, avec eleve) : les memes gestes marchent (controle).
--   Annulations a venir : la notification porte le motif (texte de la direction, classe fermee, aucun) ; la file des
--                  push le rend au travailleur.
--   Preferences : R4 a coupe la categorie "remplacements" ; son push ne compte pas pour une alerte de remplacement.
--                  H27-BIS (19/12/2026, 20261221100000) : la pre-alerte, offre a toute l'equipe, respecte son choix
--                  (aucun courriel, son push marche) ; une alerte qui le concerne (avertissement) part par courriel.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H27 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H27 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c2700000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Les seances A et N commencent a D (il y a dix minutes) ; t('3 minutes') = D + 3 min.
CREATE FUNCTION pg_temp.t(p_decalage text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at + p_decalage::interval FROM public.sessions WHERE id = pg_temp.u('a') $$;
CREATE FUNCTION pg_temp.ev(p_seance text, p_qui text, p_type text, p_decalage text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), p_type::public.session_event_type, pg_temp.t(p_decalage),
          'livekit_webhook') $$;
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
CREATE FUNCTION pg_temp.replis(p_qui text, p_modele text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants c
   WHERE c.destinataire_profil = pg_temp.u(p_qui) AND c.modele = p_modele
     AND c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text AND (c.donnees ->> 'repli')::boolean IS TRUE $$;
CREATE FUNCTION pg_temp.pushs(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
   WHERE s.destinataire = pg_temp.u(p_qui) AND s.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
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
CREATE FUNCTION pg_temp.envoi_push(p_qui text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '{"titre":"t","extrait":"e"}', '/enseignant/journee');
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination, statut, tentatives,
                                    cree_le, envoye_le)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '/enseignant/journee', 'envoye', 1,
          now() - interval '1 hour', now() - interval '1 hour')
  ON CONFLICT (notification_id) DO UPDATE
    SET statut = 'envoye', cree_le = EXCLUDED.cree_le, envoye_le = EXCLUDED.envoye_le;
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
-- Le dernier evenement de remplacement d'une seance : "evenement:remplacant".
CREATE FUNCTION pg_temp.dernier(p_seance text) RETURNS text LANGUAGE sql AS $$
  SELECT r.evenement || ':' || coalesce(r.enseignant_remplacant_id::text, '')
    FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u(p_seance)
   ORDER BY r.cree_le DESC, r.id DESC LIMIT 1 $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Reglages de la production (18/12/2026) : seul le delai de sortie est pose (la base nue a une autre valeur).
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
SELECT pg_temp.vrai(
  public.app_config_int('salle.sorties.delai_secondes', 30) = 60
  AND private.remplacement_reglage('remplacement.avertissement_minutes') = 3
  AND private.remplacement_reglage('remplacement.perte_acces_minutes') = 8
  AND private.remplacement_reglage('remplacement.alerte_direction_minutes') = 3
  AND 'remplacement_pre_alerte' = ANY (private.app_config_liste('courriels.repli_sans_push')),
  'reglages : sortie 60 s, avertissement 3, perte 8, direction 3 ; la pre-alerte a son repli par courriel');

-- ---------------------------------------------------------------------------------------------------------------------
-- Personnes. T, T4 titulaires des seances en cours ; T2 (classe B), T3 (classe Z, sans eleve) ; R1 a R5 l'equipe
-- (R1, R4, R5 et la direction ont un push qui marche ; R4 a coupe la categorie "remplacements") ; ADM direction ;
-- P tuteur de S (classe A) ; S2 (classe B), S3 (classe N).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h27-t@test.invalid'), (pg_temp.u('2'), 'h27-t2@test.invalid'), (pg_temp.u('3'), 'h27-t3@test.invalid'),
 (pg_temp.u('4'), 'h27-t4@test.invalid'),
 (pg_temp.u('11'), 'h27-r1@test.invalid'), (pg_temp.u('12'), 'h27-r2@test.invalid'), (pg_temp.u('13'), 'h27-r3@test.invalid'),
 (pg_temp.u('14'), 'h27-r4@test.invalid'), (pg_temp.u('15'), 'h27-r5@test.invalid'),
 (pg_temp.u('21'), 'h27-adm@test.invalid'),
 (pg_temp.u('31'), 'h27-p@test.invalid'), (pg_temp.u('32'), 'h27-s@test.invalid'), (pg_temp.u('33'), 'h27-s2@test.invalid'),
 (pg_temp.u('34'), 'h27-s3@test.invalid');
INSERT INTO public.households (id, timezone) VALUES
 (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris'), (pg_temp.u('f3'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'H27-T', 'teacher', NULL, 'Titulaire', 'A', 'provisional_active', 'male'),
 (pg_temp.u('2'), 'H27-T2', 'teacher', NULL, 'Titulaire', 'B', 'provisional_active', 'male'),
 (pg_temp.u('3'), 'H27-T3', 'teacher', NULL, 'Titulaire', 'Z', 'provisional_active', 'male'),
 (pg_temp.u('4'), 'H27-T4', 'teacher', NULL, 'Titulaire', 'N', 'provisional_active', 'male'),
 (pg_temp.u('11'), 'H27-R1', 'teacher', NULL, 'Equipe', 'Un', 'provisional_active', 'male'),
 (pg_temp.u('12'), 'H27-R2', 'teacher', NULL, 'Equipe', 'Deux', 'provisional_active', 'male'),
 (pg_temp.u('13'), 'H27-R3', 'teacher', NULL, 'Equipe', 'Trois', 'provisional_active', 'male'),
 (pg_temp.u('14'), 'H27-R4', 'teacher', NULL, 'Equipe', 'Quatre', 'provisional_active', 'male'),
 (pg_temp.u('15'), 'H27-R5', 'teacher', NULL, 'Equipe', 'Cinq', 'provisional_active', 'male'),
 (pg_temp.u('21'), 'H27-ADM', 'admin', NULL, 'Direction', 'Un', 'active', 'female'),
 (pg_temp.u('31'), 'H27-P', 'guardian', pg_temp.u('f1'), 'Tuteur', 'P', 'active', 'female'),
 (pg_temp.u('32'), 'H27-S', 'student', pg_temp.u('f1'), 'Eleve', 'S', 'active', 'male'),
 (pg_temp.u('33'), 'H27-S2', 'student', pg_temp.u('f2'), 'Eleve', 'Deux', 'active', 'male'),
 (pg_temp.u('34'), 'H27-S3', 'student', pg_temp.u('f3'), 'Eleve', 'Trois', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('f1');
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, 'approved', ARRAY['fr'] FROM public.profiles p WHERE p.id::text LIKE 'c2700000-%' AND p.role = 'teacher';
DO $fixture_contrats$
DECLARE v_t record; v_version_ens text; v_version_avis text;
BEGIN
  SELECT version INTO v_version_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_version_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND account_status = 'provisional_active'
                AND id::text LIKE 'c2700000-%' LOOP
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
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.u('11'), 'https://fcm.googleapis.com/fcm/send/h27-r1', repeat('A', 87), repeat('B', 22)),
 (pg_temp.u('14'), 'https://fcm.googleapis.com/fcm/send/h27-r4', repeat('C', 87), repeat('D', 22)),
 (pg_temp.u('15'), 'https://fcm.googleapis.com/fcm/send/h27-r5', repeat('E', 87), repeat('F', 22)),
 (pg_temp.u('21'), 'https://fcm.googleapis.com/fcm/send/h27-adm', repeat('G', 87), repeat('H', 22)),
 (pg_temp.u('31'), 'https://fcm.googleapis.com/fcm/send/h27-p', repeat('I', 87), repeat('J', 22));
SELECT pg_temp.envoi_push(x) FROM unnest(ARRAY['11', '14', '15', '21', '31']) x;
INSERT INTO public.push_preferences (profile_id, categorie, actif) VALUES (pg_temp.u('14'), 'remplacements', false);

-- Classes. A, N : en cours (60 minutes, commencees il y a dix minutes). B, Z : demain. Z n'a aucun eleve.
INSERT INTO public.groupes
 (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, langue_code, created_at)
VALUES
 (pg_temp.u('aa1'), pg_temp.u('1'), 'enfant', 5, 'H27 classe A', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('ee1'), pg_temp.u('4'), 'enfant', 5, 'H27 classe N', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 19, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('bb1'), pg_temp.u('2'), 'enfant', 5, 'H27 classe B', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '4 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('dd1'), pg_temp.u('3'), 'enfant', 5, 'H27 classe Z', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '4 days')::int, 19, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('aa1'), pg_temp.u('32'), now() - interval '1 day'),
       (pg_temp.u('bb1'), pg_temp.u('33'), now() - interval '1 day'),
       (pg_temp.u('ee1'), pg_temp.u('34'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 (pg_temp.u('a'), pg_temp.u('1'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('e'), pg_temp.u('4'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('ee1')),
 (pg_temp.u('b'), pg_temp.u('2'), date_trunc('second', now()) + interval '1 day', date_trunc('second', now()) + interval '1 day 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('b2'), pg_temp.u('2'), date_trunc('second', now()) + interval '8 days', date_trunc('second', now()) + interval '8 days 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('d'), pg_temp.u('3'), date_trunc('second', now()) + interval '1 day 2 hours', date_trunc('second', now()) + interval '1 day 3 hours', 'planned', 'standard', pg_temp.u('dd1')),
 (pg_temp.u('f1'), pg_temp.u('1'), date_trunc('second', now()) + interval '2 days', date_trunc('second', now()) + interval '2 days 1 hour', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('f2'), pg_temp.u('2'), date_trunc('second', now()) + interval '15 days', date_trunc('second', now()) + interval '15 days 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('f3'), pg_temp.u('1'), date_trunc('second', now()) + interval '9 days', date_trunc('second', now()) + interval '9 days 1 hour', 'planned', 'standard', pg_temp.u('aa1'));
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE 'c2700000-%';
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('a'), pg_temp.u('e'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('a'), pg_temp.u('e'));

SELECT pg_temp.vrai(
  private.push_marche(pg_temp.u('14')) AND NOT private.push_marche(pg_temp.u('14'), 'remplacement_pre_alerte')
  AND NOT private.push_marche(pg_temp.u('14'), 'remplacement_pris:remplacant_maintenant')
  AND private.push_marche(pg_temp.u('14'), 'seance_annulee')
  AND private.push_marche(pg_temp.u('15'), 'remplacement_pre_alerte')
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('14'))
  AND private.courriel_repli_sans_push('remplacement_avertissement', pg_temp.u('14'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('15')),
  'point 4 : R4 a coupe "remplacements" : son push marche pour une seance annulee, pas pour une alerte de remplacement ; H27-BIS : la pre-alerte respecte son choix (pas de courriel), l''avertissement part par courriel ; R5 n''a rien coupe (pas de repli)');

-- =====================================================================================================================
-- Les titulaires de A et N n'entrent pas ; R1 (A) et R3 (N) se disent prets ; a D+8 chacun prend la seance.
-- =====================================================================================================================
SELECT pg_temp.passe('3 minutes');
SELECT pg_temp.vrai(private.remplacement_cycle(pg_temp.u('a')) = 1 AND private.remplacement_cycle(pg_temp.u('e')) = 1,
  'D+3 : le cycle du titulaire s''ouvre pour A et pour N (H2, inchange)');
SELECT pg_temp.vrai(pg_temp.pret('11', 'a') = 'retenu' AND pg_temp.pret('13', 'e') = 'retenu',
  'D+3 : R1 pret pour A, R3 pret pour N, retenus');
SELECT pg_temp.passe('8 minutes');
SELECT pg_temp.vrai(
  pg_temp.dernier('a') = 'remplacement_pris:' || pg_temp.u('11')::text
  AND pg_temp.dernier('e') = 'remplacement_pris:' || pg_temp.u('13')::text
  AND private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('11')
  AND private.c29_enseignant_effectif_session(pg_temp.u('e')) = pg_temp.u('13'),
  'D+8 : A est confiee a R1, N a R3 (H2, inchange)');
SELECT pg_temp.vrai(pg_temp.salle('32', 'a') = 'remplacant_arrive' AND pg_temp.salle('34', 'e') = 'remplacant_arrive',
  'D+8 : la salle d''attente des eleves dit qu''un remplacant arrive');

-- =====================================================================================================================
-- Point 1, N : R3 ne vient jamais.
-- =====================================================================================================================
SELECT pg_temp.ev('a', '11', 'joined', '8 minutes 30 seconds');
SELECT pg_temp.ev('a', '11', 'left', '13 minutes 20 seconds');
SELECT pg_temp.passe('14 minutes');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('e') AND p.evenement = 'pre_alerte' AND p.cycle = 2
             AND p.enseignant_absent_id = pg_temp.u('13') AND p.cree_le = pg_temp.t('14 minutes'))
  AND private.remplacement_cycle_remplacant_ouvert(pg_temp.u('e')) = pg_temp.t('14 minutes'),
  'point 1, N, D+14 : R3, pris a D+8, n''est pas entre dans le delai du titulaire : le cycle 2 s''ouvre a son nom (qui, quoi, depuis quand)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('13', 'remplacement_avertissement', 'e') x
           WHERE x.params ->> 'minutes' = '5' AND (x.params ->> 'cycle')::int = 2),
  'point 1, N : R3 est averti, la phrase du titulaire (entrez dans les 5 minutes)');
SELECT pg_temp.vrai(
  pg_temp.nc('12', 'remplacement_pre_alerte', 'e', 2) = 1 AND pg_temp.nc('15', 'remplacement_pre_alerte', 'e', 2) = 1
  AND pg_temp.nc('14', 'remplacement_pre_alerte', 'e', 2) = 1
  AND pg_temp.nc('13', 'remplacement_pre_alerte', 'e', 2) = 0 AND pg_temp.n('4', 'remplacement_pre_alerte', 'e') = 0
  AND pg_temp.nc('11', 'remplacement_pre_alerte', 'e', 2) = 0,
  'point 1, N : la pre-alerte du cycle 2 va a l''equipe libre (R2, R4, R5) ; ni au titulaire, ni a R3 parti, ni a R1 qui fait cours');
SELECT pg_temp.vrai(
  pg_temp.pushs('15', 'remplacement_pre_alerte', 'e') = 2 AND pg_temp.replis('15', 'remplacement_pre_alerte', 'e') = 0
  AND pg_temp.pushs('14', 'remplacement_pre_alerte', 'e') = 0 AND pg_temp.replis('14', 'remplacement_pre_alerte', 'e') = 0,
  'point 4 : R5 recoit le push ; R4, qui a coupe la categorie alors que son push marche : ni push ni courriel, la cloche la garde (H27-BIS)');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_temp.notifs('21', 'remplacement_personne_en_salle', 'e') x
    WHERE x.params ->> 'source_id' = 'h27-remplacant:' || pg_temp.u('e')::text || ':' || pg_temp.u('13')::text) = 1
  AND pg_temp.pushs('21', 'remplacement_personne_en_salle', 'e') >= 1,
  'point 1, N : la direction est prevenue (cloche et push) que personne n''est dans la salle : R3, pris apres son alerte de D+3, n''est jamais entre');
SELECT pg_temp.vrai(pg_temp.salle('34', 'e') = 'remplacant_cherche',
  'point 1, N : la salle d''attente de l''eleve dit qu''un remplacant est de nouveau recherche');
SELECT pg_temp.vrai(
  pg_temp.offres('12', 'e') = ARRAY['preparation'] AND pg_temp.offres('13', 'e') = ARRAY['prise_par_moi'],
  'point 1, N : R2 lit une preparation, une seule ligne ; R3 lit toujours la seance qu''il a prise');

-- =====================================================================================================================
-- Point 1, A : R1 entre, puis sort ; dans le delai rien, au-dela le cycle repart.
-- =====================================================================================================================
SELECT pg_temp.vrai(
  private.remplacement_cycle(pg_temp.u('a')) = 1
  AND private.enseignant_present(pg_temp.u('a'), pg_temp.u('11'), pg_temp.t('14 minutes')),
  'point 1, A, D+14 : R1 sorti depuis 40 s (dans le delai de 60 s) : aucun cycle nouveau');
SELECT pg_temp.passe('14 minutes 21 seconds');
SELECT private.as_sorties_enseignant(pg_temp.t('14 minutes 21 seconds'));
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('a') AND p.evenement = 'pre_alerte' AND p.cycle = 2
             AND p.enseignant_absent_id = pg_temp.u('11'))
  AND EXISTS (SELECT 1 FROM pg_temp.notifs('11', 'remplacement_avertissement', 'a') x WHERE (x.params ->> 'cycle')::int = 2),
  'point 1, A, D+14:21 : R1 sorti depuis 61 s : le cycle 2 s''ouvre a son nom, R1 est averti');
SELECT pg_temp.vrai(
  pg_temp.nc('12', 'remplacement_pre_alerte', 'a', 2) = 1 AND pg_temp.nc('15', 'remplacement_pre_alerte', 'a', 2) = 1
  AND pg_temp.nc('14', 'remplacement_pre_alerte', 'a', 2) = 1
  AND pg_temp.nc('11', 'remplacement_pre_alerte', 'a', 2) = 0 AND pg_temp.n('1', 'remplacement_pre_alerte', 'a') = 0
  AND pg_temp.nc('13', 'remplacement_pre_alerte', 'a', 2) = 0,
  'point 1, A : pre-alerte a l''equipe libre ; ni a R1 parti, ni au titulaire, ni a R3 (deja retenu pour N)');
SELECT pg_temp.vrai(
  pg_temp.n('21', 'enseignant_sorti_salle', 'a') = 1
  AND NOT EXISTS (SELECT 1 FROM pg_temp.notifs('21', 'remplacement_personne_en_salle', 'a') x
                   WHERE x.params ->> 'source_id' LIKE 'h27-remplacant:%'),
  'point 1, A : la direction lit la sortie de R1 (une alerte, celle des sorties), pas une seconde alerte pour le meme fait');
SELECT pg_temp.vrai(pg_temp.salle('32', 'a') = 'remplacant_cherche'
  AND pg_temp.offres('12', 'a') = ARRAY['preparation'] AND pg_temp.offres('11', 'a') = ARRAY['prise_par_moi'],
  'point 1, A : l''eleve lit qu''un remplacant est recherche ; R2 lit une preparation (une ligne) ; R1 la seance qu''il a prise');
SELECT pg_temp.vrai(pg_temp.pret('11', 'a') = 'fermee' AND pg_temp.pret('12', 'a') = 'retenu',
  'point 1, A : R1 ne peut pas se dire pret pour la seance qu''il a laissee ; R2 se dit pret, retenu');

-- =====================================================================================================================
-- Point 1 : les echeances (pre-alerte + perte - avertissement = 5 minutes).
-- =====================================================================================================================
SELECT pg_temp.passe('19 minutes 20 seconds');
SELECT pg_temp.vrai(
  pg_temp.dernier('a') = 'remplacement_pris:' || pg_temp.u('11')::text
  AND pg_temp.dernier('e') = 'remplacement_pris:' || pg_temp.u('13')::text,
  'point 1, D+19:20 : A avant son echeance, rien ; N apres la sienne mais personne n''est pret : rien n''est confie');
SELECT pg_temp.passe('19 minutes 21 seconds') ->> 'prises_remplacant';
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_seance r
           WHERE r.session_id = pg_temp.u('a') AND r.evenement = 'remplacement_pris' AND r.origine = 'auto'
             AND r.enseignant_remplacant_id = pg_temp.u('12') AND r.enseignant_titulaire_id = pg_temp.u('1')
             AND r.cle_idempotence = md5('h27-remplacant-pris:' || pg_temp.u('a')::text || ':2')::uuid)
  AND (SELECT count(*) FROM public.remplacements_seance r
        WHERE r.session_id = pg_temp.u('a') AND r.evenement = 'absence_declaree') = 1
  AND private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('12')
  AND private.remplacement_cycle_remplacant_ouvert(pg_temp.u('a')) IS NULL,
  'point 1, A, D+19:21 : a l''echeance, R2 prend la seance (prise automatique, aucune absence de plus au titulaire) ; le cycle se ferme');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('12', 'remplacement_pris', 'a') x
           WHERE x.params ->> 'portee' = 'remplacant_maintenant')
  AND NOT EXISTS (SELECT 1 FROM public.notifications x
                   WHERE x.evenement = 'remplacement_pre_alerte' AND x.params ->> 'session_id' = pg_temp.u('a')::text
                     AND x.geste_requis AND x.geste_fait_le IS NULL),
  'point 1, A : R2 lit que la seance lui est confiee (entrez maintenant) ; toutes les pre-alertes de A sont closes');
SELECT pg_temp.vrai(pg_temp.salle('32', 'a') = 'remplacant_arrive'
  AND pg_temp.offres('11', 'a') = ARRAY['prise_par_un_collegue']
  AND pg_temp.offres('12', 'a') = ARRAY['prise_par_moi'],
  'point 1, A : l''eleve lit qu''un remplacant arrive ; R1 lit que la seance est confiee a un collegue (plus la sienne) ; R2 l''a');
DO $jetons$
BEGIN
  IF public.autoriser_jeton_video(pg_temp.u('a'), pg_temp.u('12'), 'wss://a', 'wss://b') ->> 'role' <> 'teacher' THEN
    RAISE EXCEPTION 'H27 ROUGE : R2 n''a pas son jeton enseignant';
  END IF;
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u('a'), pg_temp.u('11'), 'wss://a', 'wss://b');
    RAISE EXCEPTION 'H27 ROUGE : R1, remplace, a recu un jeton';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H27 OK point 1, A : R2 recoit son jeton de salle ; R1, remplace, n''en recoit plus';
END
$jetons$;

-- N : R3 arrive enfin et reste : le cycle se ferme sans remplacant (b).
SELECT pg_temp.ev('e', '13', 'joined', '20 minutes');
SELECT pg_temp.passe('21 minutes 1 second') ->> 'inutiles_remplacant';
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('e') AND p.evenement = 'remplacement_inutile' AND p.cycle = 2)
  AND pg_temp.dernier('e') = 'remplacement_pris:' || pg_temp.u('13')::text
  AND pg_temp.salle('34', 'e') = 'remplacant_arrive' AND pg_temp.offres('15', 'e') = ARRAY['prise_par_un_collegue']
  AND pg_temp.offres('12', 'e') = ARRAY[]::text[],
  'point 1, N, D+21:01 : R3 est la depuis une minute : remplacement inutile, la seance reste a R3 ; la salle le dit, R5 lit la seance confiee a un collegue, R2 (qui fait cours dans A) ne la lit plus');

-- =====================================================================================================================
-- Point 1, paie (H13, inchangee) : chacun ses minutes reelles.
-- =====================================================================================================================
SELECT pg_temp.ev('a', '12', 'joined', '20 minutes');
SELECT pg_temp.ev('a', '12', 'left', '45 minutes');
-- Fin financiere posee comme le fait scenarios_h13_paie_juste (le declencheur la pose sinon a l'heure reelle).
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET finance_ended_at = ended_at WHERE id = pg_temp.u('a');
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
SELECT pg_temp.vrai(
  (SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('1')) = 0
  AND (SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('11')) = 4
  AND (SELECT m.minutes FROM private.h13_mesures(pg_temp.u('a')) m WHERE m.enseignant = pg_temp.u('12')) = 25
  AND (SELECT count(*) FROM private.h13_mesures(pg_temp.u('a'))) = 3,
  'point 1, paie : le titulaire 0 minute, R1 parti ses 4 minutes (8:30 a 13:20), R2 ses 25 minutes ; aucun calcul nouveau');

-- =====================================================================================================================
-- Point 2 : sans eleve, aucune designation.
-- =====================================================================================================================
SELECT pg_temp.vrai(private.seance_sans_eleve(pg_temp.u('d')) = 'aucun_eleve'
  AND private.seance_sans_eleve(pg_temp.u('b')) IS NULL,
  'point 2 : Z n''a aucun eleve, B en a un');
SELECT pg_temp.qui('21', 'admin');
SET LOCAL ROLE authenticated;
DO $designation$
BEGIN
  BEGIN
    PERFORM public.designer_remplacant_admin(pg_temp.u('d'), pg_temp.u('15'), gen_random_uuid(), false);
    RAISE EXCEPTION 'H27 ROUGE : la direction a designe un remplacant pour une seance sans eleve';
  EXCEPTION WHEN invalid_parameter_value THEN
    IF SQLERRM <> 'RemplacementSansEleve' THEN
      RAISE EXCEPTION 'H27 ROUGE : refus inattendu (%)', SQLERRM;
    END IF;
  END;
  IF public.designer_remplacant_admin(pg_temp.u('b'), pg_temp.u('15'), gen_random_uuid(), false) ->> 'etat' <> 'designe' THEN
    RAISE EXCEPTION 'H27 ROUGE : la designation de B (avec eleve) ne marche plus';
  END IF;
  RAISE NOTICE 'H27 OK point 2 : la direction ne designe pas pour Z (RemplacementSansEleve, 22023) ; elle designe pour B';
END
$designation$;
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('d')
               AND r.evenement = 'remplacement_designe_admin'),
  'point 2 : rien n''est ecrit sur Z');
-- Le choix automatique : une absence declaree, une acceptation dont la fenetre est passee.
INSERT INTO public.remplacements_seance (id, session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('abd'), pg_temp.u('d'), 'absence_declaree', pg_temp.u('3'), pg_temp.u('3'), gen_random_uuid()),
       (pg_temp.u('abb'), pg_temp.u('b2'), 'absence_declaree', pg_temp.u('2'), pg_temp.u('2'), gen_random_uuid());
INSERT INTO private.remplacements_acceptations (absence_id, session_id, enseignant_id, rang, cle_idempotence, recu_le)
VALUES (pg_temp.u('abd'), pg_temp.u('d'), pg_temp.u('14'), 1, gen_random_uuid(), clock_timestamp() - interval '1 minute'),
       (pg_temp.u('abb'), pg_temp.u('b2'), pg_temp.u('14'), 1, gen_random_uuid(), clock_timestamp() - interval '1 minute');
SELECT pg_temp.vrai(
  private.remplacement_candidat(pg_temp.u('d'), pg_temp.u('14'))
  AND private.remplacement_choisir(pg_temp.u('abd')) IS NULL
  AND pg_temp.dernier('d') = 'absence_declaree:'
  AND private.remplacement_choisir(pg_temp.u('abb')) = pg_temp.u('14')
  AND pg_temp.dernier('b2') = 'remplacement_pris:' || pg_temp.u('14')::text,
  'point 2 : le choix automatique ne designe personne pour Z (sans eleve) ; pour B2 (avec eleve), il designe R4');

-- =====================================================================================================================
-- Point 3 : une seance annulee dit pourquoi, dans la cloche et dans le push.
-- =====================================================================================================================
UPDATE public.sessions SET status = 'canceled', motif_annulation = 'Changement d''horaire de la classe.'
 WHERE id = pg_temp.u('f1');
UPDATE public.groupes SET nature_fermeture = 'fusionnee' WHERE id = pg_temp.u('bb1');
UPDATE public.sessions SET status = 'canceled',
       motif_annulation = 'fermeture de la classe (fusionnee) : regroupement avec la classe du mardi'
 WHERE id = pg_temp.u('f2');
UPDATE public.sessions SET status = 'canceled' WHERE id = pg_temp.u('f3');
SELECT pg_temp.vrai(
  (SELECT x.params ->> 'motif_annulation' FROM pg_temp.notifs('31', 'seance_annulee', 'f1') x) = 'Changement d''horaire de la classe.'
  AND (SELECT x.params ->> 'motif_annulation' FROM pg_temp.notifs('32', 'seance_annulee', 'f1') x) = 'Changement d''horaire de la classe.'
  AND (SELECT x.params ->> 'motif_annulation' FROM pg_temp.notifs('1', 'seance_annulee', 'f1') x) = 'Changement d''horaire de la classe.'
  AND (SELECT x.params ? 'motif_annulation_code' FROM pg_temp.notifs('31', 'seance_annulee', 'f1') x) = false,
  'point 3 : le texte de la direction est porte par la notification du tuteur, de l''eleve et de l''enseignant');
SELECT pg_temp.vrai(
  (SELECT x.params ->> 'motif_annulation_code' FROM pg_temp.notifs('33', 'seance_annulee', 'f2') x) = 'classe_fermee'
  AND (SELECT x.params ->> 'motif_annulation' FROM pg_temp.notifs('33', 'seance_annulee', 'f2') x) = 'regroupement avec la classe du mardi'
  AND (SELECT x.params ->> 'motif_annulation_code' FROM pg_temp.notifs('2', 'seance_annulee', 'f2') x) = 'classe_fermee',
  'point 3 : une classe fermee : le code et ce que la direction a ajoute, la regle des ecrans');
SELECT pg_temp.vrai(
  (SELECT NOT (x.params ? 'motif_annulation') AND NOT (x.params ? 'motif_annulation_code')
     FROM pg_temp.notifs('31', 'seance_annulee', 'f3') x),
  'point 3 : sans motif ecrit, rien (l''ecran dit "motif non communique")');
-- Aucun courriel nouveau : le motif part dans la cloche et le push. Le courriel "seance annulee" d'avant H27 (liste
-- blanche existante, une ligne par notification) reste tel quel ; aucun repli H15 ne s'y ajoute.
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'seance_annulee'
               AND c.donnees ->> 'session_id' IN (pg_temp.u('f1')::text, pg_temp.u('f2')::text, pg_temp.u('f3')::text)
               AND ((c.donnees ->> 'repli')::boolean IS TRUE OR c.cle_idempotence NOT LIKE 'notification:%'))
  AND (SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'seance_annulee'
        AND c.donnees ->> 'session_id' IN (pg_temp.u('f1')::text, pg_temp.u('f2')::text, pg_temp.u('f3')::text))
      <= (SELECT count(*) FROM public.notifications n WHERE n.evenement = 'seance_annulee'
           AND n.params ->> 'session_id' IN (pg_temp.u('f1')::text, pg_temp.u('f2')::text, pg_temp.u('f3')::text)),
  'point 3 : aucun courriel nouveau pour une seance annulee (ni repli, ni second envoi) ; le motif va a la cloche et au push');
DO $file_push$
DECLARE v jsonb := public.push_reserver(100); v_libre text; v_fermee text; v_rien text; v_ligne jsonb;
BEGIN
  FOR v_ligne IN SELECT * FROM jsonb_array_elements(v) LOOP
    IF v_ligne ->> 'evenement' = 'seance_annulee' THEN
      IF EXISTS (SELECT 1 FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
                  WHERE s.id = (v_ligne ->> 'id')::uuid AND n.params ->> 'session_id' = pg_temp.u('f1')::text) THEN
        v_libre := coalesce(v_ligne ->> 'motif_code', 'nul');
      ELSIF EXISTS (SELECT 1 FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
                     WHERE s.id = (v_ligne ->> 'id')::uuid AND n.params ->> 'session_id' = pg_temp.u('f3')::text) THEN
        v_rien := coalesce(v_ligne ->> 'motif_code', 'nul');
      END IF;
    END IF;
  END LOOP;
  IF v_libre IS DISTINCT FROM 'libre' OR v_rien IS DISTINCT FROM 'nul' THEN
    RAISE EXCEPTION 'H27 ROUGE : la file des push rend motif_code % (texte) et % (aucun)', v_libre, v_rien;
  END IF;
  RAISE NOTICE 'H27 OK point 3 : la file des push dit "libre" pour le texte de la direction, rien sans motif';
END
$file_push$;
SELECT pg_temp.vrai(
  (SELECT CASE WHEN n.evenement = 'seance_annulee' THEN coalesce(n.params ->> 'motif_annulation_code',
           CASE WHEN n.params ? 'motif_annulation' THEN 'libre' END) END
     FROM pg_temp.notifs('33', 'seance_annulee', 'f2') n) = 'classe_fermee',
  'point 3 : la classe fermee donnerait "classe_fermee" a la file (meme expression que public.push_reserver)');

ROLLBACK;
