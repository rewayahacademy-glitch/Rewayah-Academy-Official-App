-- « Retard » se lit encore une fois la séance finie (migration 20261226330000).
--  e1 : entré à +6 min, sorti lui-même ; e2 : +4 min ; e3 : +20 min, excusé par la direction ; e4 : jamais entré ;
--  e5 : entré à +6 min, coupé (jamais « sorti »).
--  1. e1 et e5 : 6 minutes, avec l'état en direct inchangé (« sortie », « deconnectee ») ; e2, e3, e4 : rien ;
--  2. le seuil est le réglage : à 10 minutes, plus de retard ;
--  3. le tuteur lit son enfant, pas celui d'un autre ; anon n'exécute rien ; personne n'appelle le calcul ;
--  4. l'historique rend la même mesure à la direction, à l'enseignant et au tuteur ;
--  5. la migration se rejoue ;
--  6. une présence corrigée se lit par l'état corrigé et par qui l'a corrigée : la direction (e3), l'enseignant (e4) ;
--  7. les revenus de l'enseignant rendent la même mesure que l'historique, et les montants ne changent pas ;
--  8. la fiche lue par la direction dit la même chose que la famille : retard, présence partielle, correction ;
--     une séance où l'enseignant était absent (s2) n'est ni comptée ni mesurée.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated, anon;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'prof', pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
INSERT INTO ids SELECT 'e' || n, pg_temp.mk_eleve('Eleve' || n, 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente')
  FROM generate_series(1, 5) n;
INSERT INTO ids SELECT 't1', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e1')));
INSERT INTO ids SELECT 't2', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e2')));
INSERT INTO ids VALUES ('s1', gen_random_uuid()), ('c1', gen_random_uuid()), ('direction', gen_random_uuid());

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i('direction'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status)
VALUES (pg_temp.i('direction'), 'FXD' || pg_temp.alea(13), 'admin', 'Direction', 'Fixture', 'active');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.i('c1'), pg_temp.i('prof'), 'enfant', 6, 'Classe du retard', 1, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
  SELECT pg_temp.i('c1'), id, now() - interval '90 days' FROM ids WHERE cle LIKE 'e_';
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, finance_ended_at, status)
VALUES (pg_temp.i('s1'), pg_temp.i('prof'), pg_temp.i('c1'), now() - interval '5 hours', now() - interval '4 hours',
        now() - interval '4 hours', 'ended');
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT pg_temp.i('s1'), id, 'student' FROM ids WHERE cle LIKE 'e_';
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT s.id, pg_temp.i(x.e), x.t::public.session_event_type, s.started_at + x.m * interval '1 minute', x.src
  FROM (VALUES ('e1', 'joined', 6, 'livekit_webhook'), ('e1', 'left', 58, 'user_action'),
               ('e2', 'joined', 4, 'livekit_webhook'), ('e2', 'left', 58, 'user_action'),
               ('e3', 'joined', 20, 'livekit_webhook'), ('e3', 'left', 58, 'user_action'),
               ('e5', 'joined', 6, 'livekit_webhook'), ('e5', 'left', 58, 'livekit_webhook')) AS x(e, t, m, src),
       public.sessions s WHERE s.id = pg_temp.i('s1');
INSERT INTO public.session_presence_override (session_id, profile_id, etat, motif, decide_par)
VALUES (pg_temp.i('s1'), pg_temp.i('e3'), 'excusee', 'fixture', pg_temp.i('direction'));
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'app_metadata',
                    json_build_object('role', p_role, 'household_id', p_foyer))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
-- « prénom:état:mesure:retard » de chaque ligne lue.
CREATE FUNCTION pg_temp.lit() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  SET LOCAL ROLE authenticated;
  SELECT string_agg(prenom || ':' || etat || ':' || presence_temps || ':' || coalesce(retard_minutes::text, '-'), ' '
                    ORDER BY prenom) INTO v
    FROM public.presence_seance_v WHERE session_id = pg_temp.i('s1');
  RESET ROLE;
  RETURN coalesce(v, '');
END $$;
CREATE FUNCTION pg_temp.histo(p_eleve text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.historique_seances_eleve(pg_temp.i(p_eleve)) -> 'seances' -> 0;
  RESET ROLE;
  RETURN concat_ws(':', v ->> 'presence', coalesce(v ->> 'retard_minutes', '-'), v ->> 'minutes_connectees');
END $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % »)', p_label, p; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.lit(), 'Eleve1:sortie:presente:6 Eleve2:sortie:presente:- Eleve3:excusee:excusee:- '
  || 'Eleve4:absente:absente:- Eleve5:deconnectee:presente:6', '1 le retard reste, l etat en direct ne change pas');
SELECT pg_temp.egal(pg_temp.histo('e1'), 'presente:6:52', '4 l historique de la direction');
SELECT pg_temp.egal(pg_temp.histo('e2'), 'presente:-:54', '4 l historique sans retard');

SAVEPOINT reglage;
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.app_config (key, value) VALUES ('presence.seuil_retard_secondes', '600'::jsonb)
  ON CONFLICT (key) DO UPDATE SET value = excluded.value;
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.vrai(pg_temp.lit() !~ ':6( |$)', '2 le seuil est le reglage');
ROLLBACK TO SAVEPOINT reglage;

SELECT pg_temp.qui('prof', 'teacher');
SELECT pg_temp.vrai(pg_temp.lit() LIKE 'Eleve1:sortie:presente:6 %', '3 l enseignant lit la meme mesure');
SELECT pg_temp.egal(pg_temp.histo('e1'), 'presente:6:52', '4 l historique de l enseignant');
SELECT pg_temp.qui('t1', 'guardian', pg_temp.foyer_de(pg_temp.i('e1')));
SELECT pg_temp.egal(pg_temp.lit(), 'Eleve1:sortie:presente:6', '3 le tuteur lit son enfant');
SELECT pg_temp.egal(pg_temp.histo('e1'), 'presente:6:52', '4 l historique du tuteur');
SELECT pg_temp.vrai(public.retard_seance(pg_temp.i('s1'), pg_temp.i('e5')) IS NULL, '3 rien sur l enfant d un autre');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.retard_seance(uuid,uuid)', 'EXECUTE')
                    AND NOT has_function_privilege('authenticated', 'private.retard_reel(uuid,uuid)', 'EXECUTE'),
                    '3 anon n execute rien, personne n appelle le calcul');

-- 6 et 7 : l'enseignant corrige e4 dans son cahier.
CREATE FUNCTION pg_temp.par() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  SET LOCAL ROLE authenticated;
  SELECT string_agg(prenom || ':' || presence_temps || ':' || coalesce(corrige_par, '-'), ' ' ORDER BY prenom) INTO v
    FROM public.presence_seance_v WHERE session_id = pg_temp.i('s1');
  RESET ROLE;
  RETURN coalesce(v, '');
END $$;
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.session_presence_override (session_id, profile_id, etat, motif, decide_par)
VALUES (pg_temp.i('s1'), pg_temp.i('e4'), 'corrigee_manuel', 'fixture', pg_temp.i('prof'));
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.par(), 'Eleve1:presente:- Eleve2:presente:- Eleve3:excusee:direction '
  || 'Eleve4:presente:enseignant Eleve5:presente:-', '6 l etat corrige et qui l a corrige');
SET LOCAL ROLE authenticated;
SELECT pg_temp.egal(public.historique_seances_eleve(pg_temp.i('e3')) -> 'seances' -> 0 ->> 'corrige_par', 'direction',
                    '6 l historique dit la direction');
RESET ROLE;
SELECT pg_temp.qui('prof', 'teacher');
-- Le mois de la fin, à l'heure des comptes : une séance de la nuit du 31 au 1er est payée dans le mois où elle finit.
CREATE TEMP TABLE rev ON COMMIT DROP AS
  SELECT s.j FROM (SELECT public.mes_revenus_enseignant((x.finance_ended_at AT TIME ZONE 'Europe/Paris')::date) AS r FROM public.sessions x WHERE x.id = pg_temp.i('s1')) q,
         LATERAL jsonb_array_elements(q.r -> 'seances') AS s(j) WHERE s.j ->> 'seanceId' = pg_temp.i('s1')::text;
SELECT pg_temp.egal((SELECT string_agg(concat_ws(':', e ->> 'prenom', e ->> 'presence', e ->> 'mesure', e ->> 'minutesConnecte',
                                                 coalesce(e ->> 'retardMinutes', '-'), coalesce(e ->> 'corrigePar', '-')), ' '
                                       ORDER BY e ->> 'prenom')
                       FROM rev, jsonb_array_elements(j -> 'eleves') e),
  'Eleve1:presente:presente:52:6:- Eleve2:presente:presente:54:-:- Eleve3:absente:excusee:38:-:direction '
  || 'Eleve4:presente:presente:0:-:enseignant Eleve5:presente:presente:52:6:-', '7 les revenus lisent la meme mesure');

-- 8 : e2 ne reste que 20 minutes dans une séance d'hier ; dans une autre, l'enseignant n'est pas venu.
INSERT INTO ids VALUES ('s2', gen_random_uuid()), ('s3', gen_random_uuid());
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, finance_ended_at, status) VALUES
  (pg_temp.i('s2'), pg_temp.i('prof'), pg_temp.i('c1'), now() - interval '53 hours', now() - interval '52 hours',
   now() - interval '52 hours', 'teacher_absent'),
  (pg_temp.i('s3'), pg_temp.i('prof'), pg_temp.i('c1'), now() - interval '29 hours', now() - interval '28 hours',
   now() - interval '28 hours', 'ended');
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT pg_temp.i(s), pg_temp.i('e2'), 'student' FROM unnest(ARRAY['s2', 's3']) s;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT s.id, pg_temp.i('e2'), x.t::public.session_event_type, s.started_at + x.m * interval '1 minute', 'user_action'
  FROM (VALUES ('joined', 0), ('left', 20)) AS x(t, m), public.sessions s WHERE s.id = pg_temp.i('s3');
SET LOCAL session_replication_role = 'origin';
CREATE FUNCTION pg_temp.fiche(p_eleve text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.fiche_eleve_direction(pg_temp.i(p_eleve)) -> 'presences';
  RESET ROLE;
  RETURN concat_ws('/', v ->> 'total', v ->> 'presents', v ->> 'retards', v ->> 'partiels', v ->> 'absents', v ->> 'excuses')
    || ' ' || (SELECT string_agg(concat_ws(':', coalesce(d ->> 'mesure', 'non tenue'), coalesce(d ->> 'retard_minutes', '-'),
                                           coalesce(d ->> 'corrige_par', '-')), ' ' ORDER BY d ->> 'debut' DESC)
                 FROM jsonb_array_elements(v -> 'dernieres') d);
END $$;
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.fiche('e1'), '1/0/1/0/0/0 presente:6:-', '8 la fiche dit le retard de la famille');
SELECT pg_temp.egal(pg_temp.fiche('e2'), '2/1/0/1/0/0 presente:-:- partielle:-:- non tenue:-:-',
                    '8 la presence partielle se compte a part, la seance non tenue ne se compte pas');
SELECT pg_temp.egal(pg_temp.fiche('e3'), '1/0/0/0/0/1 excusee:-:direction', '8 l excuse et qui l a ecrite');
SELECT pg_temp.egal(pg_temp.fiche('e4'), '1/1/0/0/0/0 presente:-:enseignant', '8 la correction du cahier');

\ir ../migrations/20261226330000_retard_apres_la_seance.sql
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.vrai(pg_temp.lit() LIKE 'Eleve1:sortie:presente:6 %', '5 la migration se rejoue');
ROLLBACK;
