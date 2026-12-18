-- POINT-DE-SEANCE, la paie (11/12/2026, migration 20261211294000) : ligne P7 du guide de l'enseignant,
-- « Tant que ce point manque, la paie du mois attend » (le guide prime sur l'arbitrage du 03/12, point 6).
--
--  b1 : enseignante attitree de la Classe c1 ; b2 : autre enseignante (Classe c2), rien ne lui manque.
--  s04  25/11/2026, b1, e1 present, cahier      : avant point_seance.debut, n'attend aucun point
--  s01  02/12/2026, b1, e1 present, SANS cahier : montant en attente du cahier, point manquant
--  s02  09/12/2026, b1, e1 present, cahier      : montant ecrit, point manquant
--  s03  04/12/2026, b1, aucun eleve present     : pas de point possible, ne fait pas attendre le mois
--  s05  03/12/2026, b2, e2 present, cahier      : point ecrit
-- Ce qui est prouve : le mois attend (enseignant et direction le voient, avec la liste des seances) ; le
-- montant reste calcule ; le versement ne se note pas et Wise met l'enseignant a part ; le point tient
-- lieu de cahier ; des que les points sont ecrits, le versement redevient possible ; rien de retroactif.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\o /dev/null
BEGIN;
-- H16-CAISSE (20261219100000) : les fonds clients engages ne passent jamais sous zero ;
-- la base neuve n'a rien encaisse : une entree de fixture couvre les paies du scenario.
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD',
        '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-h16');
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9600000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
-- 'ok' ou le message de l'erreur.
CREATE FUNCTION pg_temp.essai(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN 'ok';
EXCEPTION
  WHEN insufficient_privilege THEN RETURN 'refus';
  WHEN OTHERS THEN RETURN SQLERRM;
END $$;
-- Le releve mensuel d'un enseignant (lu par la direction).
CREATE FUNCTION pg_temp.ligne(p_mois date, p_ens text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT e FROM jsonb_array_elements(public.releve_paie_mensuel(p_mois) -> 'enseignants') e
      WHERE e ->> 'enseignantId' = pg_temp.u(p_ens)::text $$;
-- Noter un versement de 1,00 $ pour [p_ens] et [p_mois].
CREATE FUNCTION pg_temp.noter(p_ens text, p_mois date) RETURNS text LANGUAGE sql AS
  $$ SELECT pg_temp.essai(format(
       'SELECT public.versement_paie_noter(%L, 100, %L, current_date, %L, NULL, %L, NULL, %L)',
       pg_temp.u(p_ens), 'USD', 'virement_bancaire', p_mois, gen_random_uuid())) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.d(text),
  pg_temp.essai(text), pg_temp.ligne(date, text), pg_temp.noter(text, date) TO authenticated;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'pp-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'PP', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','PP-ADM-01','admin','Direction'),
   ('b1','PP-ENS-01','teacher','Attitree'),
   ('b2','PP-ENS-02','teacher','Autre'),
   ('e1','PP-ELV-01','student','Eleve'),
   ('e2','PP-ELV-02','student','Seconde')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
VALUES (pg_temp.u('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode),
       (pg_temp.u('e2'), 'minor'::public.student_type, 'standard'::public.interface_mode);
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Classe PP', 1, 8, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b2'), 'enfant', 6, 'Classe PQ', 2, 8, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
VALUES (pg_temp.u('c1'), pg_temp.u('e1'), TIMESTAMPTZ '2026-11-01 00:00+01'),
       (pg_temp.u('c2'), pg_temp.u('e2'), TIMESTAMPTZ '2026-11-01 00:00+01');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u(x.ens), x.debut, x.debut + interval '60 minutes', 'planned', pg_temp.u(x.c)
  FROM (VALUES ('04', 'b1', 'c1', TIMESTAMPTZ '2026-11-25 08:00+01'),
               ('01', 'b1', 'c1', TIMESTAMPTZ '2026-12-02 08:00+01'),
               ('02', 'b1', 'c1', TIMESTAMPTZ '2026-12-09 08:00+01'),
               ('03', 'b1', 'c1', TIMESTAMPTZ '2026-12-04 08:00+01'),
               ('05', 'b2', 'c2', TIMESTAMPTZ '2026-12-03 08:00+01')) AS x(id, ens, c, debut);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('04','e1'), ('01','e1'), ('02','e1'), ('03','e1'), ('05','e2')) AS x(s, e);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'04','b1','joined',0), (2,'04','b1','left',3600),
    (3,'01','b1','joined',0), (4,'01','b1','left',3600),
    (5,'02','b1','joined',0), (6,'02','b1','left',3600),
    (7,'03','b1','joined',0), (8,'03','b1','left',3600),
    (9,'05','b2','joined',0), (10,'05','b2','left',3600),
    (11,'04','e1','joined',0), (12,'04','e1','left',3600),
    (13,'01','e1','joined',0), (14,'01','e1','left',3600),
    (15,'02','e1','joined',0), (16,'02','e1','left',3600),
    (17,'05','e2','joined',0), (18,'05','e2','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;
-- Le cahier de toutes les seances, sauf s01.
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x.s), 'pp-cahier-' || x.s, jsonb_build_object('version', 1, 'session_id', pg_temp.u(x.s)), pg_temp.u(x.e)
  FROM (VALUES ('04','b1'), ('02','b1'), ('03','b1'), ('05','b2')) AS x(s, e);

ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9600000-0000-4000-8000-0000000000__';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9600000-0000-4000-8000-0000000000__';
UPDATE public.sessions s
   SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
 WHERE s.id::text LIKE 'b9600000-0000-4000-8000-0000000000__';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- Le point est attendu depuis le 30/11/2026 (comme a l'installation : rien d'avant).
UPDATE public.app_config SET value = pg_catalog.to_jsonb(TIMESTAMPTZ '2026-11-30 00:00+00')
 WHERE key = 'point_seance.debut';
-- b2 a ecrit le point de s05.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
-- Premiere seance de c2 : pas d'eleve tire, le point part sans toucher.
SELECT pg_temp.vrai(pg_temp.essai(format('SELECT public.point_seance_envoyer(%L)', pg_temp.u('05'))) = 'ok',
  'fixture : b2 a ecrit le point de s05');
RESET ROLE;

SELECT pg_temp.vrai((SELECT count(*) = 4 FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'prestation' AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser'
                        AND m.source_id IN (pg_temp.u('04')::text, pg_temp.u('01')::text, pg_temp.u('02')::text,
                                            pg_temp.u('05')::text)),
  'fixture : les seances avec un present ont leur montant ecrit');

-- ------------------------------------------------------------------
-- 1. Ce qui fait attendre le mois
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT array_agg(m.seance ORDER BY m.debut) FROM private.pai_points_manquants(pg_temp.u('b1'), DATE '2026-12-01') m)
    = ARRAY[pg_temp.u('01'), pg_temp.u('02')],
  '1.1 decembre de b1 : s01 et s02 attendent leur point ; pas s03 (aucun present)');
SELECT pg_temp.vrai(private.pai_point_attente_json(pg_temp.u('b1'), DATE '2026-11-01') IS NULL,
  '1.2 novembre : s04 est d''avant point_seance.debut, rien de retroactif');
SELECT pg_temp.vrai(private.pai_point_attente_json(pg_temp.u('b2'), DATE '2026-12-01') IS NULL,
  '1.3 b2 a ecrit son point : son mois n''attend pas');
SELECT pg_temp.vrai(private.cahier_semaine_couvert(pg_temp.u('05')) AND NOT private.cahier_semaine_couvert(pg_temp.u('01')),
  '1.4 s01 sans cahier ni point n''est pas couverte');

-- ------------------------------------------------------------------
-- 2. L'enseignant le voit, avec la liste des seances
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
CREATE TEMP TABLE pp_r AS SELECT public.mes_revenus_enseignant(DATE '2026-12-01') AS r;
SELECT pg_temp.vrai((r -> 'attentePoint' ->> 'nombre') = '2'
                    AND (r -> 'attentePoint' -> 'seances' -> 0 ->> 'seanceId') = pg_temp.u('01')::text
                    AND (r -> 'attentePoint' -> 'seances' -> 1 ->> 'classe') = 'Classe PP',
  '2.1 l''enseignant lit « en attente du point » : 2 seances, dans l''ordre, avec leur classe') FROM pp_r;
SELECT pg_temp.vrai((SELECT (x -> 'montant' ->> 'mineur')::bigint > 0
                       FROM jsonb_array_elements(r -> 'seances') x WHERE x ->> 'seanceId' = pg_temp.u('02')::text)
                    AND (r -> 'totalARecevoir' ->> 'mineur')::bigint > 0,
  '2.2 le montant reste calcule : s02 a son montant, le total a recevoir aussi') FROM pp_r;
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.points_seance_a_faire()),
  '2.3 la liste « points a ecrire » montre les memes deux seances');
RESET ROLE;

-- ------------------------------------------------------------------
-- 3. La direction le voit ; le versement ne se note pas ; Wise le met a part
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
CREATE TEMP TABLE pp_l AS SELECT pg_temp.ligne(DATE '2026-12-01', 'b1') AS l;
SELECT pg_temp.vrai((l -> 'attentePoint' ->> 'nombre') = '2' AND (l -> 'montant' ->> 'mineur')::bigint > 0,
  '3.1 releve mensuel : b1 en attente du point, montant toujours calcule') FROM pp_l;
SELECT pg_temp.vrai(pg_temp.ligne(DATE '2026-12-01', 'b2') -> 'attentePoint' = 'null'::jsonb,
  '3.2 releve mensuel : b2 n''attend rien');
SELECT pg_temp.vrai((public.releve_paie_seances(DATE '2026-12-01', pg_temp.u('b1')) -> 'attentePoint' ->> 'nombre') = '2',
  '3.3 releve de b1 : les seances sans point sont nommees');
SELECT pg_temp.vrai(pg_temp.noter('b1', DATE '2026-12-01') LIKE 'versement_attente_point%',
  '3.4 ROUGE : le versement de decembre de b1 ne se note pas');
SELECT pg_temp.vrai(pg_temp.noter('b1', DATE '2026-11-01') = 'ok',
  '3.5 novembre (avant le point) se note');
SELECT pg_temp.vrai(pg_temp.noter('b2', DATE '2026-12-01') = 'ok',
  '3.6 decembre de b2 (point ecrit) se note');
RESET ROLE;
-- Wise : b1 a part, raison « attente_point », aucune ligne a son nom.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
CREATE TEMP TABLE pp_w AS SELECT public.versement_export_wise(DATE '2026-12-01') AS w;
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM jsonb_array_elements(w -> 'manquants') m
           WHERE m ->> 'enseignantId' = pg_temp.u('b1')::text AND m ->> 'raison' = 'attente_point')
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(w -> 'manquants') m
           WHERE m ->> 'enseignantId' = pg_temp.u('b2')::text AND m ->> 'raison' = 'attente_point'),
  '3.7 Wise : b1 mis a part (attente_point), pas b2') FROM pp_w;
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. Les points s'ecrivent : le point tient lieu de cahier, le versement redevient possible
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.essai(format('SELECT public.point_seance_envoyer(%L, %L::jsonb)', pg_temp.u('01'),
                                         jsonb_build_object(pg_temp.u('e1')::text, 'acquis'))) = 'ok',
  '4.1 b1 ecrit le point de s01');
RESET ROLE;
SELECT pg_temp.vrai(private.cahier_semaine_couvert(pg_temp.u('01')),
  '4.2 s01 : le point tient lieu de cahier');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((SELECT (x ->> 'enAttente') = 'false' AND (x -> 'montant' ->> 'mineur')::bigint > 0
                       FROM jsonb_array_elements(public.releve_paie_seances(DATE '2026-12-01', pg_temp.u('b1')) -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('01')::text),
  '4.3 s01 n''attend plus le cahier : son montant est lu');
SELECT pg_temp.vrai((pg_temp.ligne(DATE '2026-12-01', 'b1') -> 'attentePoint' ->> 'nombre') = '1'
                    AND pg_temp.noter('b1', DATE '2026-12-01') LIKE 'versement_attente_point%',
  '4.4 un point manque encore (s02) : le mois attend toujours');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.essai(format('SELECT public.point_seance_envoyer(%L, %L::jsonb)', pg_temp.u('02'),
                                         jsonb_build_object(pg_temp.u('e1')::text, 'a_renforcer'))) = 'ok',
  '4.5 b1 ecrit le point de s02');
SELECT pg_temp.vrai(public.mes_revenus_enseignant(DATE '2026-12-01') -> 'attentePoint' = 'null'::jsonb
                    AND NOT EXISTS (SELECT 1 FROM public.points_seance_a_faire()),
  '4.6 plus rien n''attend : ni le mois, ni la liste');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.ligne(DATE '2026-12-01', 'b1') -> 'attentePoint' = 'null'::jsonb
                    AND pg_temp.noter('b1', DATE '2026-12-01') = 'ok',
  '4.7 le versement de decembre de b1 se note');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.versement_export_wise(DATE '2026-12-01') -> 'manquants') m
                                 WHERE m ->> 'raison' = 'attente_point'),
  '4.8 Wise : plus personne en attente du point');
RESET ROLE;

-- ------------------------------------------------------------------
-- 5. Garde-fous
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('authenticated', 'private.pai_points_manquants(uuid,date)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('authenticated', 'private.pai_point_attente_json(uuid,date)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('anon', 'public.points_seance_a_faire()', 'EXECUTE'),
  '5.1 fonctions de paie privees, rien pour anon');
SELECT pg_temp.vrai(
  pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.releve_paie_mensuel(date)'::regprocedure), 'pai_remplacements_retenus') > 0
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.mes_revenus_enseignant(date)'::regprocedure), 'pai_remplacement_ajustement') > 0,
  '5.2 PAIE-SUITE intacte : le minimum de remplacement est toujours applique');

ROLLBACK;
\o
\echo scenarios_point_de_seance_paie : termine
