-- PAIEMENT S1 (24/12/2026) : la paie de l'enseignant ne depend ni du prix paye par la famille, ni des lots S1a, S1b et
-- S1c. Memes montants, ecrits en dur, pour quatre eleves (prix ordinaire, prix special, acces offert, mois rembourse),
-- present puis absent. Ce fichier passe a l'identique sur une base d'avant ces lots.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD', '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-s1');
-- La politique et la paie en vigueur ce mois-ci : v2.3.0, 1,90 $ par eleve et par heure (enfant).
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01' WHEN 'v2.1.0' THEN DATE '2000-03-01'
    WHEN 'v2.2.0' THEN DATE '2000-04-01' WHEN 'v2.3.0' THEN essai.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = essai.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

SELECT essai.creer_foyer(n) FROM generate_series(1,4) n;
SELECT essai.creer_eleve(1,1,'doit','ordinaire'), essai.creer_eleve(2,1,'doit','special_500'),
       essai.creer_eleve(3,1,'doit','offert'), essai.creer_eleve(4,1,'doit','ordinaire');
SELECT essai.regler(1,'cs_paie_1'), essai.regler(2,'cs_paie_2');
SELECT essai.vrai(essai.rembourser(essai.regler(4,'cs_paie_4'), 5500, 'paie_4') = 'rembourse', 'fixture : mois rembourse');

-- Deux seances d'une heure par eleve : il vient a la premiere, pas a la seconde. L'enseignante est la aux deux.
CREATE FUNCTION pg_temp.s(n int, i int) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('ab00000'||i||'-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.s(n,i), essai.prof(n), essai.mois() + i * interval '1 day' + interval '8 hours',
       essai.mois() + i * interval '1 day' + interval '9 hours', 'planned', essai.classe(n)
  FROM generate_series(1,4) n, generate_series(1,2) i;
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.s(n,i), essai.eleve(n), 'student'::public.participant_role FROM generate_series(1,4) n, generate_series(1,2) i
ON CONFLICT DO NOTHING;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.s(n,i), CASE q WHEN 'prof' THEN essai.prof(n) ELSE essai.eleve(n) END, t::public.session_event_type,
       s.started_at + m * interval '1 minute', 'livekit_webhook'
  FROM generate_series(1,4) n, generate_series(1,2) i, (VALUES ('joined',0),('left',60)) x(t,m), (VALUES ('prof'),('eleve')) y(q),
       public.sessions s
 WHERE s.id = pg_temp.s(n,i) AND (q = 'prof' OR i = 1) ORDER BY m;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended' WHERE id::text LIKE 'ab00000%';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

CREATE FUNCTION pg_temp.paie(n int, i int) RETURNS bigint LANGUAGE sql AS
$$ SELECT coalesce((SELECT montant_minor FROM public.tresorerie_mouvements WHERE source_type = 'prestation'
     AND source_id = pg_temp.s(n,i)::text AND regle = 'remuneration_due' AND coffre = 'paie_a_decaisser' AND sens = 'entree'), 0) $$;
\o
SELECT n AS eleve, pg_temp.paie(n,1) AS present, pg_temp.paie(n,2) AS absent FROM generate_series(1,4) n;
\o /dev/null
SELECT essai.vrai(pg_temp.paie(1,1) = 190 AND pg_temp.paie(1,2) = 95, 'prix ordinaire paye : 1,90 $ present, la moitie absent');
SELECT essai.vrai(pg_temp.paie(2,1) = 190 AND pg_temp.paie(2,2) = 95, 'prix special paye : la meme paie');
SELECT essai.vrai(pg_temp.paie(3,1) = 190 AND pg_temp.paie(3,2) = 0, 'acces offert : la meme paie present, rien absent');
SELECT essai.vrai(pg_temp.paie(4,1) = 190 AND pg_temp.paie(4,2) = 0, 'mois rembourse : la meme paie present, rien absent');
\o
SELECT 'S1 PAIE INCHANGEE : scenarios verts' AS resultat;
ROLLBACK;
