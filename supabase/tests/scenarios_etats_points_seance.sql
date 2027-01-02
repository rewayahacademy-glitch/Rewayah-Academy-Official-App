-- Les etats du point de fin de seance que lit l'ecran de l'enseignant (migration 20261222100000).
-- b1 titulaire de c1 ; b2 remplacant de la seance s5 ; b3 enseignant d'une autre classe ; e1, e2 eleves de c1.
-- s1 avant la date de depart de la regle ; s2 tenue, presents, sans point ; s3 tenue, point envoye ; s4 tenue, personne
-- present ; s5 tenue, confiee a b2 ; s6 en cours ; s7 annulee.
-- Echoue sans la migration (la fonction n'existe pas). Tout est annule a la fin.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role, 'household_id', NULL))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT pg_catalog.md5('etats-points-' || p)::uuid $$;

-- La lecture, ou {"refus": true}.
CREATE FUNCTION pg_temp.etats() RETURNS jsonb
LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.mes_etats_points_seance();
EXCEPTION
  WHEN insufficient_privilege THEN RETURN '{"refus": true}'::jsonb;
END $$;

-- L'etat de [p_seance] dans [p_lecture] ; nul si elle n'y est pas.
CREATE FUNCTION pg_temp.etat(p_lecture jsonb, p_seance text) RETURNS text LANGUAGE sql AS
  $$ SELECT p_lecture -> 'seances' ->> pg_temp.u(p_seance)::text $$;

GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.etats(),
  pg_temp.etat(jsonb, text) TO authenticated, anon;

INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'ep-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b3','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NOT NULL THEN pg_temp.u(x.foyer) END,
       x.prenom, 'EP', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','EP-ADM-01','admin',NULL,'Direction'),
   ('b1','EP-ENS-01','teacher',NULL,'Titulaire'),
   ('b2','EP-ENS-02','teacher',NULL,'Remplacante'),
   ('b3','EP-ENS-03','teacher',NULL,'Autre'),
   ('e1','EP-ELV-01','student','f1','Aicha'),
   ('e2','EP-ELV-02','student','f1','Bilal')) AS x(id, mat, role, foyer, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode, cohorte)
SELECT pg_temp.u(e), 'minor'::public.student_type, 'standard'::public.interface_mode, 'enfant_10_13'
  FROM unnest(ARRAY['e1','e2']) AS e;
-- Une classe avec un enseignant et des eleves recoit seule ses seances de la semaine : son creneau est toujours a trois
-- jours d'ici, pour que la seance planifiee ne chevauche jamais s6, quels que soient le jour et l'heure du rejeu.
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
SELECT pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour EP',
       extract(isodow FROM (pg_catalog.now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::smallint,
       12, 'Europe/Paris';
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.u('c1'), pg_temp.u(e), pg_catalog.now() - interval '90 days'
  FROM unnest(ARRAY['e1','e2']) AS e;

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.s), pg_temp.u('b1'),
       pg_catalog.now() - x.j * interval '1 day',
       pg_catalog.now() - x.j * interval '1 day' + interval '60 minutes',
       x.st::public.session_status, pg_temp.u('c1')
  FROM (VALUES ('s1',12,'ended'), ('s2',8,'ended'), ('s3',7,'ended'), ('s4',6,'ended'), ('s5',5,'ended'),
               ('s7',4,'canceled')) AS x(s, j, st);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('s6'), pg_temp.u('b1'), pg_catalog.now() - interval '10 minutes',
        pg_catalog.now() + interval '50 minutes', 'in_progress', pg_temp.u('c1'));
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(s), pg_temp.u(e), 'student'::public.participant_role
  FROM unnest(ARRAY['s1','s2','s3','s4','s5','s6','s7']) AS s, unnest(ARRAY['e1','e2']) AS e;
-- Presents du debut a la fin, sauf a s4 (personne).
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT s.id, pg_temp.u(e.e), t.t::public.session_event_type,
       CASE WHEN t.t = 'joined' THEN s.started_at ELSE s.ended_at END, 'livekit_webhook'
  FROM public.sessions s
  CROSS JOIN (VALUES ('e1'), ('e2')) AS e(e)
  CROSS JOIN (VALUES ('joined'), ('left')) AS t(t)
 WHERE s.id IN (pg_temp.u('s1'), pg_temp.u('s2'), pg_temp.u('s3'), pg_temp.u('s5'));
INSERT INTO public.remplacements_seance(session_id, evenement, enseignant_titulaire_id,
  enseignant_remplacant_id, acteur_id, cle_idempotence, origine, cree_le)
VALUES (pg_temp.u('s5'), 'remplacement_designe_admin', pg_temp.u('b1'), pg_temp.u('b2'),
        pg_temp.u('a1'), pg_temp.u('r5'), 'manuelle', pg_catalog.now() - interval '6 days');
INSERT INTO public.point_seance(session_id, groupe_id, auteur_id)
VALUES (pg_temp.u('s3'), pg_temp.u('c1'), pg_temp.u('b1'));

-- La regle commence il y a dix jours : s1 est avant.
UPDATE public.app_config SET value = pg_catalog.to_jsonb(pg_catalog.now() - interval '10 days')
 WHERE key = 'point_seance.debut';

SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('anon', 'public.mes_etats_points_seance()', 'EXECUTE')
  AND pg_catalog.has_function_privilege('authenticated', 'public.mes_etats_points_seance()', 'EXECUTE'),
  '1. rien pour anon');

SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((pg_temp.etats() ->> 'debut')::timestamptz = pg_catalog.now() - interval '10 days',
                    '2. la date de depart vient du reglage');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's1') IS NULL, '3. avant la regle : aucune ligne (le cahier reste)');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's2') = 'a_ecrire', '4. des presents, pas de point : a ecrire');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's3') = 'envoye', '5. point envoye');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's4') = 'sans_present', '6. personne present : pas de point a faire');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's5') IS NULL, '7. la seance confiee a un remplacant n''est plus la sienne');
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's6') IS NULL AND pg_temp.etat(pg_temp.etats(), 's7') IS NULL,
                    '8. en cours ou annulee : aucune ligne');
-- « a ecrire » dit exactement ce que dit la liste « a terminer ».
SELECT pg_temp.vrai(
  (SELECT pg_catalog.array_agg(k ORDER BY k) FROM pg_catalog.jsonb_each_text(pg_temp.etats() -> 'seances') AS x(k, v)
    WHERE v = 'a_ecrire')
  = (SELECT pg_catalog.array_agg(p.session_id::text ORDER BY p.session_id::text) FROM public.points_seance_a_faire() p),
  '9. les memes seances que points_seance_a_faire');
RESET ROLE;

SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.etat(pg_temp.etats(), 's5') = 'a_ecrire'
                    AND pg_temp.etat(pg_temp.etats(), 's2') IS NULL,
                    '10. le remplacant a le point de sa seance, et d''aucune autre');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('b3'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.etats() -> 'seances' = '{}'::jsonb, '11. un autre enseignant ne lit rien');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('e1'), 'student');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.etats() ? 'refus', '12. refuse a un eleve');
RESET ROLE;

-- La direction lit les memes etats sur son planning (COURS-TERMINES, migration 20261226402900).
CREATE FUNCTION pg_temp.termines(p_jours int DEFAULT 8) RETURNS jsonb
LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.cours_termines_direction(pg_catalog.now() - pg_catalog.make_interval(days => p_jours), pg_catalog.now());
EXCEPTION
  WHEN insufficient_privilege THEN RETURN '{"refus": true}'::jsonb;
  WHEN invalid_parameter_value THEN RETURN '{"periode": true}'::jsonb;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.termines(int) TO authenticated, anon;
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('anon', 'public.cours_termines_direction(timestamptz,timestamptz)', 'EXECUTE'),
  '14. rien pour anon');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.termines() ? 'refus', '15. refuse a un enseignant');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.termines() -> pg_temp.u('s2')::text = '{"presents":2,"inscrits":2,"point":"a_ecrire"}'::jsonb,
                    '16. deux presents, point a ecrire');
SELECT pg_temp.vrai(pg_temp.termines() -> pg_temp.u('s3')::text = '{"presents":2,"inscrits":2,"point":"envoye"}'::jsonb,
                    '17. point envoye');
SELECT pg_temp.vrai(pg_temp.termines() -> pg_temp.u('s4')::text = '{"presents":0,"inscrits":2}'::jsonb,
                    '18. personne : aucun point attendu');
SELECT pg_temp.vrai(pg_temp.termines() -> pg_temp.u('s5')::text ->> 'point' = 'a_ecrire', '19. le cours du remplacant aussi');
SELECT pg_temp.vrai(NOT pg_temp.termines() ?| ARRAY[pg_temp.u('s1')::text, pg_temp.u('s6')::text, pg_temp.u('s7')::text],
                    '20. hors periode, en cours ou annule : rien');
SELECT pg_temp.vrai(pg_temp.termines(9) ? 'periode', '21. huit jours au plus');
RESET ROLE;

-- Sans reglage lisible, aucune seance n'attend de point.
UPDATE public.app_config SET value = '"illisible"'::jsonb WHERE key = 'point_seance.debut';
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.etats() ->> 'debut' IS NULL AND pg_temp.etats() -> 'seances' = '{}'::jsonb,
                    '13. reglage illisible : rien n''est attendu');
RESET ROLE;

ROLLBACK;
\o
\echo scenarios_etats_points_seance : termine
