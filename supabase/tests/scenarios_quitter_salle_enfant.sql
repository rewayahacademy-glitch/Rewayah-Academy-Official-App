-- LE PARENT QUITTE LA SALLE OUVERTE POUR SON ENFANT (migration 20261226400700, 26/12/2026).
--   1. la sortie est notée au nom de l'enfant, qui est dit « sorti » et non « connexion perdue » ; un second appel n'écrit rien ;
--      une entrée après la sortie rouvre la présence ;
--   2. refusés, sans rien écrire : l'enfant entré ensuite lui-même, ou par un autre tuteur ; un parent qui n'a pas ouvert la salle ;
--      un parent d'une autre famille ; un ancien tuteur ; l'élève, l'enseignant, la direction ; une autre séance ;
--   3. les minutes et la paie, avec et sans le geste, que la sortie vidéo arrive avant, après ou jamais ;
--   4. deux enfants, deux appareils : chacun sa sortie.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n, 1, 'a_jour', 'ordinaire') FROM generate_series(1, 2) n;
SELECT essai.creer_eleve(1, 2, 'a_jour', 'ordinaire');
UPDATE public.groupe_membres SET groupe_id = essai.classe(1) WHERE student_id = essai.eleve(1, 2);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
  (essai.seance_id(1, 1), essai.prof(1), now() - interval '40 minutes', now() + interval '20 minutes', 'in_progress', essai.classe(1)),
  (essai.seance_id(2, 1), essai.prof(2), now() - interval '40 minutes', now() + interval '20 minutes', 'in_progress', essai.classe(2));
INSERT INTO public.session_participants(session_id, profile_id, role) VALUES
  (essai.seance_id(1, 1), essai.eleve(1), 'student'), (essai.seance_id(1, 1), essai.eleve(1, 2), 'student'),
  (essai.seance_id(2, 1), essai.eleve(2), 'student') ON CONFLICT DO NOTHING;
SELECT public.autoriser_jeton_video_eleve(essai.seance_id(1, 1), essai.titulaire(1), e, 'wss://a.test', 'wss://b.test')
  FROM unnest(ARRAY[essai.eleve(1), essai.eleve(1, 2)]) e;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT essai.seance_id(1, 1), q, 'joined', now() - interval '40 minutes', 'livekit_webhook'
  FROM unnest(ARRAY[essai.prof(1), essai.eleve(1), essai.eleve(1, 2)]) q;

CREATE FUNCTION pg_temp.quitte(p_qui uuid, p_role text, p_seance uuid, p_eleve uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := 'fait'; n int := (SELECT count(*) FROM public.session_events);
BEGIN
  PERFORM essai.qui(p_qui, p_role);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    PERFORM public.quitter_salle_enfant(p_seance, p_eleve);
  EXCEPTION WHEN insufficient_privilege THEN v := 'refus';
  END;
  EXECUTE 'RESET ROLE';
  PERFORM essai.qui(NULL, NULL);
  RETURN v || ' ' || ((SELECT count(*) FROM public.session_events) - n);
END $$;
CREATE FUNCTION pg_temp.etat(p_eleve uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM essai.qui(essai.prof(1), 'teacher');
  v := public.etat_presence(essai.seance_id(1, 1), p_eleve)::text;
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.parent() RETURNS text LANGUAGE sql AS
$$ SELECT pg_temp.quitte(essai.titulaire(1), 'guardian', essai.seance_id(1, 1), essai.eleve(1)) $$;
-- La sortie vidéo de l'élève 1, à maintenant plus p secondes.
CREATE FUNCTION pg_temp.video(p numeric) RETURNS boolean LANGUAGE sql AS $$
  SELECT public.enregistrer_webhook_livekit(gen_random_uuid()::text, 'participant_left',
           (SELECT room_name FROM public.session_video_route WHERE session_id = essai.seance_id(1, 1)),
           essai.eleve(1), now() + p * interval '1 second') $$;
SAVEPOINT depart;

-- 1. La sortie, une fois
SELECT essai.vrai(pg_temp.parent() = 'fait 1', '1 la sortie est notée');
SELECT essai.vrai(pg_temp.etat(essai.eleve(1)) = 'sortie', '1 l''enseignant lit « sorti »');
SELECT essai.vrai(pg_temp.parent() = 'fait 0', '1 un second appel n''écrit rien');
SELECT essai.vrai(pg_temp.etat(essai.eleve(1, 2)) <> 'sortie', '4 l''autre enfant, sur l''autre appareil, reste en classe');
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
VALUES (essai.seance_id(1, 1), essai.eleve(1), 'joined', now() + interval '1 second', 'livekit_webhook');
SELECT essai.vrai(pg_temp.etat(essai.eleve(1)) NOT IN ('sortie', 'deconnectee', 'en_reconnexion'), '1 revenu, il est de nouveau en classe');
ROLLBACK TO depart;

-- 2. Refusés
SELECT essai.vrai(pg_temp.quitte(q, r, s, e) = 'refus 0', '2 ' || quoi || ' : refusé') FROM (VALUES
  ('second parent qui n''a pas ouvert la salle', essai.second(1), 'guardian', essai.seance_id(1, 1), essai.eleve(1)),
  ('autre famille', essai.titulaire(2), 'guardian', essai.seance_id(1, 1), essai.eleve(1)),
  ('son enfant, une autre séance', essai.titulaire(1), 'guardian', essai.seance_id(2, 1), essai.eleve(1)),
  ('élève', essai.eleve(1), 'student', essai.seance_id(1, 1), essai.eleve(1)),
  ('enseignant', essai.prof(1), 'teacher', essai.seance_id(1, 1), essai.eleve(1)),
  ('direction', 'a0000000-0000-4000-8000-000000000001', 'admin', essai.seance_id(1, 1), essai.eleve(1))) x(quoi, q, r, s, e);
UPDATE public.profiles SET household_id = essai.foyer(2) WHERE id = essai.eleve(1);
SELECT essai.vrai(pg_temp.parent() = 'refus 0', '2 ancien tuteur : refusé');
ROLLBACK TO depart;
UPDATE public.profiles SET account_status = 'disabled' WHERE id = essai.titulaire(1);
SELECT essai.vrai(pg_temp.parent() = 'refus 0', '2 compte désactivé : refusé');
ROLLBACK TO depart;
-- L'enfant entre ensuite sur son appareil : le même jeton, plus récent, sans ligne de tuteur.
INSERT INTO public.video_token_grants(session_id, profile_id, role, provider, can_publish, can_publish_video, can_publish_data, hidden, emis_le, expire_le)
SELECT session_id, profile_id, role, provider, can_publish, can_publish_video, can_publish_data, hidden, now() + interval '1 second', now() + interval '5 minutes'
  FROM public.video_token_grants WHERE profile_id = essai.eleve(1);
SELECT essai.vrai(pg_temp.parent() = 'refus 0', '2 l''enfant est entré ensuite : refusé, sa présence continue');
-- Puis c'est l'autre tuteur qui a demandé cette entrée.
INSERT INTO public.audit_logs(actor, actor_role, action, table_name, row_id, payload, prev_hash, hash, created_at)
VALUES (NULL, NULL, 'video_token_par_tuteur', 'video_token_grants', essai.seance_id(1, 1)::text,
        jsonb_build_object('profile_id', essai.eleve(1), 'demande_par', essai.second(1)), 'differe', 'essai', now() + interval '1 second');
SELECT essai.vrai(pg_temp.parent() = 'refus 0', '2 l''autre tuteur est entré ensuite : refusé');
SELECT essai.vrai(pg_temp.quitte(essai.second(1), 'guardian', essai.seance_id(1, 1), essai.eleve(1)) = 'fait 1', '2 et lui peut quitter');
ROLLBACK TO depart;

-- 3. Minutes de l'élève et paie de l'enseignant, une fois la séance finie
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
CREATE FUNCTION pg_temp.bilan(p_geste boolean, p_video text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    IF p_video = 'avant' THEN PERFORM pg_temp.video(-1); END IF;
    IF p_geste THEN PERFORM pg_temp.parent(); END IF;
    IF p_video = 'apres' THEN PERFORM pg_temp.video(2); END IF;
    INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
    VALUES (essai.seance_id(1, 1), essai.prof(1), 'left', now() + interval '20 minutes', 'livekit_webhook');
    UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended' WHERE id = essai.seance_id(1, 1);
    v := (SELECT minutes || ' ' || statut FROM private.presence_temps_reel(essai.seance_id(1, 1), essai.eleve(1))) || ' ' || essai.paie(1, 1);
    RAISE EXCEPTION USING ERRCODE = 'ZZ001', MESSAGE = v;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN v := SQLERRM;
  END;
  RETURN v;
END $$;
SELECT essai.vrai(pg_temp.bilan(false, 'apres') LIKE '40 presente %' AND split_part(pg_temp.bilan(false, 'apres'), ' ', 3)::bigint > 0,
                  '3 aujourd''hui : 40 minutes, présent, payé (' || pg_temp.bilan(false, 'apres') || ')');
SELECT essai.vrai(pg_temp.bilan(true, 'apres') = pg_temp.bilan(false, 'apres'), '3 sortie vidéo après le geste : mêmes minutes, même paie');
SELECT essai.vrai(pg_temp.bilan(true, 'avant') = pg_temp.bilan(false, 'avant'), '3 sortie vidéo avant le geste : mêmes minutes, même paie');
SELECT essai.vrai(pg_temp.bilan(true, 'jamais') = pg_temp.bilan(true, 'apres'), '3 sortie vidéo jamais reçue : le geste arrête le compte au bon moment');
-- Deux entrées (la seconde sans sortie entre les deux), une sortie vidéo il y a 20 minutes, puis seulement le geste.
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source) VALUES
  (essai.seance_id(1, 1), essai.eleve(1), 'joined', now() - interval '39 minutes', 'livekit_webhook'),
  (essai.seance_id(1, 1), essai.eleve(1), 'left', now() - interval '20 minutes', 'livekit_webhook');
SELECT essai.vrai(pg_temp.bilan(false, 'jamais') LIKE '20 %' AND pg_temp.bilan(true, 'jamais') = pg_temp.bilan(false, 'jamais'),
                  '3 geste tardif, 20 minutes après la sortie vidéo : la présence ne s''allonge pas (' || pg_temp.bilan(true, 'jamais') || ')');
SELECT essai.vrai(pg_temp.parent() = 'fait 1' AND pg_temp.etat(essai.eleve(1)) = 'sortie', '3 et l''enseignant lit « sorti »');
SELECT essai.vrai(NOT has_function_privilege('anon', 'public.quitter_salle_enfant(uuid,uuid)', 'EXECUTE'), '2 anon');
\o
SELECT 'QUITTER LA SALLE POUR SON ENFANT : scenarios verts' AS resultat;
ROLLBACK;
