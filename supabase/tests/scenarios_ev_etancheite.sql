-- EV-S1 (20261210170000 + 20261210171000) : l'etancheite de l'argent.
-- Une seance d'evaluation (session_type = 'evaluation', sans classe, un evaluateur, des eleves inscrits) tenue, puis
-- une dont l'evaluateur n'est pas venu, taches planifiees jouees (cloture automatique, remplacement, fenetres),
-- n'ecrit AUCUNE ligne dans l'argent (tresorerie, wallet, factures, a-reprendre, versements), dans le report de seance,
-- dans le remplacement, dans la presence de la classe, ni dans les notifications ; l'eleve garde sa classe.
-- Le TEMOIN : le meme parcours sur de vraies seances de classe ECRIT de l'argent et un report : la mesure voit donc
-- ce qu'elle doit voir. Rejoue sur un Postgres nu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
-- Personnes fictives, aucun nom reel.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales
   SET date_effet = CASE version WHEN 'v1.0.0' THEN DATE '1990-01-01' WHEN 'v2.0.0' THEN DATE '1990-01-02'
                                 WHEN 'v2.1.0' THEN DATE '1990-01-03' ELSE date_effet END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0');
UPDATE public.politiques_commerciales SET date_effet = (private.fac_aujourdhui() - 60) WHERE version = 'v1.0.0';
UPDATE public.politiques_commerciales SET date_effet = (private.fac_aujourdhui() - 3) WHERE version = 'v2.0.0';
UPDATE public.politiques_commerciales SET date_effet = private.fac_aujourdhui() WHERE version = 'v2.1.0';
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Le bilan : le nombre de lignes de chaque table qu'une seance ne doit pas toucher.
CREATE FUNCTION pg_temp.bilan() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_t text;
  v_n bigint;
  v_r jsonb := '{}'::jsonb;
BEGIN
  FOREACH v_t IN ARRAY ARRAY[
    -- argent, paie, factures, essais, remboursements
    'public.tresorerie_mouvements', 'public.tresorerie_a_reprendre', 'public.wallet_entries',
    'public.factures_mensuelles', 'public.payouts', 'public.remboursements_demandes',
    -- report de seance, remplacement, controle, pause
    'public.seances_reportees', 'public.remplacements_seance', 'private.controle_missions', 'public.pause_seances',
    -- classe de cours de l'eleve, presence consolidee, cahier, journal des sorties
    'public.groupe_membres', 'public.session_presence_override', 'public.lesson_reports', 'public.journal_sorties_app',
    -- ce que la famille et l'equipe lisent
    'public.notifications', 'public.courriels_sortants', 'public.push_sortants']
  LOOP
    IF pg_catalog.to_regclass(v_t) IS NOT NULL THEN
      EXECUTE pg_catalog.format('SELECT pg_catalog.count(*) FROM %s', v_t) INTO v_n;
      v_r := v_r || pg_catalog.jsonb_build_object(v_t, v_n);
    END IF;
  END LOOP;
  RETURN v_r;
END $$;
CREATE FUNCTION pg_temp.ecart(p_avant jsonb, p_apres jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.string_agg(k || ' : ' || (p_avant ->> k) || ' -> ' || (p_apres ->> k), ' ; '), '')
    FROM pg_catalog.jsonb_object_keys(p_apres) AS k WHERE p_avant ->> k IS DISTINCT FROM p_apres ->> k $$;

CREATE FUNCTION pg_temp.sid(p_n text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('e5000000-0000-4000-8000-00000000050' || p_n)::uuid $$;
CREATE FUNCTION pg_temp.statut(p_n text) RETURNS text LANGUAGE sql AS
  $$ SELECT s.status::text FROM public.sessions s WHERE s.id = pg_temp.sid(p_n) $$;
CREATE FUNCTION pg_temp.paie(p_n text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.sid(p_n)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;

-- Fixtures : une direction, un evaluateur (enseignant), l'enseignante de la classe, deux eleves d'une classe d'enfants.
INSERT INTO auth.users(id, email)
SELECT ('e5000000-0000-4000-8000-0000000000' || x)::uuid, 'ev-etan-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1', 'b1', 'b2', 'e1', 'e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES ('e5000000-0000-4000-8000-0000000000f1', 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT ('e5000000-0000-4000-8000-0000000000' || x.id)::uuid, x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN 'e5000000-0000-4000-8000-0000000000f1'::uuid END,
       x.prenom, 'EVET', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1', 'EVET-ADM-01', 'admin', 'Direction'),
   ('b1', 'EVET-EVA-01', 'teacher', 'Evaluatrice'),
   ('b2', 'EVET-ENS-01', 'teacher', 'Maryam'),
   ('e1', 'EVET-ELV-01', 'student', 'Yasmine'),
   ('e2', 'EVET-ELV-02', 'student', 'Nour')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT ('e5000000-0000-4000-8000-0000000000' || x)::uuid, 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1', 'e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES ('e5000000-0000-4000-8000-000000000c01', 'e5000000-0000-4000-8000-0000000000b2', 'enfant', 5, 'An-Nour EVET', 1, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT 'e5000000-0000-4000-8000-000000000c01', ('e5000000-0000-4000-8000-0000000000' || x)::uuid, now() - interval '10 days'
  FROM unnest(ARRAY['e1', 'e2']) AS x;

-- 1. La salle admet le type : une seance sans classe, un evaluateur, des eleves inscrits.
--    ev1 : tenue (evaluatrice et deux eleves entres, fin depassee) ; ev2 : l'evaluatrice n'est jamais venue ;
--    ev3 : l'evaluatrice est entree, la seance n'a jamais ete lancee ; ev4 : commencee il y a 2 minutes, personne.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
SELECT pg_temp.sid(x.s), 'e5000000-0000-4000-8000-0000000000b1',
       now() - x.fin_il_y_a - interval '60 minutes', now() - x.fin_il_y_a, 'planned', 'evaluation', NULL
  FROM (VALUES ('1', interval '25 hours'), ('2', interval '27 hours'), ('3', interval '29 hours')) AS x(s, fin_il_y_a);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
VALUES (pg_temp.sid('4'), 'e5000000-0000-4000-8000-0000000000b1', now() - interval '2 minutes', now() + interval '58 minutes',
        'planned', 'evaluation', NULL);
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id = pg_temp.sid('4');
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.sid(x.s), ('e5000000-0000-4000-8000-0000000000' || x.e)::uuid, 'student'::public.participant_role
  FROM (VALUES ('1','e1'), ('1','e2'), ('2','e1'), ('3','e1'), ('3','e2'), ('4','e1')) AS x(s, e);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.sid(x.s), ('e5000000-0000-4000-8000-0000000000' || x.p)::uuid,
       'joined'::public.session_event_type, s.started_at + interval '1 minute', 'livekit_webhook'
  FROM (VALUES ('1','b1'), ('1','e1'), ('1','e2'), ('3','b1'), ('3','e1'), ('3','e2')) AS x(s, p)
  JOIN public.sessions s ON s.id = pg_temp.sid(x.s);
UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.sid('1');
UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.sid('1');
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET finance_started_at = started_at WHERE id = pg_temp.sid('1');
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

SELECT pg_temp.vrai((SELECT count(*) FROM public.sessions WHERE session_type = 'evaluation' AND groupe_id IS NULL) = 4,
  'la salle admet quatre seances d''evaluation sans classe');
SELECT pg_temp.vrai(private.pai_eleves_presents(pg_temp.sid('1')) = 0,
  'pai_eleves_presents : zero eleve paye pour une evaluation tenue (deux eleves y sont entres)');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.fac_seances_essai('e5000000-0000-4000-8000-0000000000e1', 10)),
  'fac_seances_essai : une evaluation n''est pas une seance d''essai');

-- 2. LA MESURE : avant, puis les taches planifiees, puis apres.
CREATE TEMP TABLE avant AS SELECT pg_temp.bilan() AS b;

SELECT pg_temp.vrai((private.ses_cloturer_seances_echues(now()) ->> 'erreurs')::int = 0,
  'cloture automatique jouee sans erreur');
SELECT pg_temp.vrai(pg_temp.statut('1') = 'ended', 'ev1 tenue : ended');
SELECT pg_temp.vrai(pg_temp.statut('2') = 'teacher_absent', 'ev2 evaluatrice absente : teacher_absent');
SELECT pg_temp.vrai(pg_temp.statut('3') = 'ended', 'ev3 evaluatrice entree : ended par les etapes');
-- Le remplacement automatique a T+30 (la seance ev4 a commence il y a 2 minutes), puis les fenetres.
SELECT private.remplacement_auto_passer(now() + interval '29 minutes');
SELECT private.remplacement_auto_passer(now() + interval '31 minutes');
SELECT private.remplacement_auto_passer(now() + interval '2 hours');
SELECT private.remplacement_fenetres_passer();
SELECT pg_temp.vrai(pg_temp.statut('4') = 'planned', 'ev4 : le remplacement automatique ne la touche pas');
-- Les entrees directes de la paie, par identifiant (reprendre_alimentation_tresorerie passe par la).
SELECT pg_temp.vrai(public.remuneration_due_seance(pg_temp.sid('1')) IS NULL
  AND public.remuneration_due_seance(pg_temp.sid('2')) IS NULL
  AND public.remuneration_due_seance(pg_temp.sid('3')) IS NULL,
  'remuneration_due_seance : rien pour une evaluation');
SELECT pg_temp.vrai(pg_temp.paie('1') IS NULL AND pg_temp.paie('3') IS NULL, 'aucune paie due ecrite pour une evaluation');

DO $mesure$
DECLARE
  v_apres jsonb := pg_temp.bilan();
  v_avant jsonb := (SELECT b FROM avant);
  v_ecart text := pg_temp.ecart(v_avant, v_apres);
BEGIN
  IF v_ecart <> '' THEN
    RAISE EXCEPTION 'ROUGE : une seance d''evaluation a ecrit : %', v_ecart;
  END IF;
  RAISE NOTICE 'OK argent avant/apres : AUCUN ecart sur % tables (%)', (SELECT count(*) FROM jsonb_object_keys(v_apres)),
    (SELECT string_agg(k, ', ' ORDER BY k) FROM jsonb_object_keys(v_apres) k);
  -- Les chiffres, pour le compte rendu.
  RAISE NOTICE 'COMPTE avant  = %', v_avant;
  RAISE NOTICE 'COMPTE apres  = %', v_apres;
END
$mesure$;

SELECT pg_temp.vrai((SELECT count(*) FROM public.groupe_membres
                      WHERE groupe_id = 'e5000000-0000-4000-8000-000000000c01' AND left_at IS NULL) = 2,
  'les deux eleves gardent leur classe de cours');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id IN
  (pg_temp.sid('1'), pg_temp.sid('2'), pg_temp.sid('3'), pg_temp.sid('4'))),
  'aucun report de seance pour une evaluation, meme sans evaluateur');

-- 3. LE TEMOIN : les memes gestes sur de vraies seances de classe ecrivent de l'argent et un report.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type, groupe_id)
VALUES (pg_temp.sid('5'), 'e5000000-0000-4000-8000-0000000000b2', now() - interval '31 hours' - interval '60 minutes',
        now() - interval '31 hours', 'planned', 'child', 'e5000000-0000-4000-8000-000000000c01'),
       (pg_temp.sid('6'), 'e5000000-0000-4000-8000-0000000000b2', now() - interval '2 minutes', now() + interval '58 minutes',
        'planned', 'child', 'e5000000-0000-4000-8000-000000000c01');
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id = pg_temp.sid('6');
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.sid(x.s), ('e5000000-0000-4000-8000-0000000000' || x.e)::uuid, 'student'::public.participant_role
  FROM (VALUES ('5','e1'), ('5','e2'), ('6','e2')) AS x(s, e);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.sid(x.s), ('e5000000-0000-4000-8000-0000000000' || x.p)::uuid,
       'joined'::public.session_event_type, s.started_at + interval '1 minute', 'livekit_webhook'
  FROM (VALUES ('5','b2'), ('5','e1'), ('5','e2')) AS x(s, p)
  JOIN public.sessions s ON s.id = pg_temp.sid(x.s);
UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.sid('5');
UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.sid('5');
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET finance_started_at = started_at WHERE id = pg_temp.sid('5');
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

SELECT pg_temp.vrai(private.pai_eleves_presents(pg_temp.sid('5')) = 2, 'temoin : deux eleves presents sur une seance de classe');
CREATE TEMP TABLE avant_temoin AS SELECT pg_temp.bilan() AS b;
SELECT private.ses_cloturer_seances_echues(now());
SELECT private.remplacement_auto_passer(now() + interval '31 minutes');
SELECT pg_temp.vrai(pg_temp.statut('5') = 'ended' AND pg_temp.paie('5') = 398,
  'temoin : la seance de classe est payee 1,99 x 2 x 1 h = 3,98 USD');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM private.fac_seances_essai('e5000000-0000-4000-8000-0000000000e1', 10)
                             WHERE session_id = pg_temp.sid('5')),
  'temoin : la seance de classe tenue est une seance d''essai (et jamais l''evaluation)');
SELECT pg_temp.vrai((SELECT count(*) FROM public.seances_reportees WHERE session_id = pg_temp.sid('6')) = 1,
  'temoin : la seance de classe sans enseignante est reportee a T+30');
DO $temoin$
DECLARE
  v_ecart text := pg_temp.ecart((SELECT b FROM avant_temoin), pg_temp.bilan());
BEGIN
  IF v_ecart = '' THEN
    RAISE EXCEPTION 'ROUGE : le temoin n''ecrit rien : la mesure serait aveugle';
  END IF;
  RAISE NOTICE 'OK temoin : la meme mesure voit les ecritures d''une vraie seance de classe (%)', v_ecart;
END
$temoin$;

-- 4. Les listes de cours ne montrent pas l'evaluation ; la salle de l'evaluation garde sa presence.
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'e5000000-0000-4000-8000-0000000000b1', true);
SELECT pg_catalog.set_config('test.uid', 'e5000000-0000-4000-8000-0000000000b1', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
SELECT pg_catalog.set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.mes_seances_enseignant_v v WHERE v.session_type = 'evaluation'),
  'mes_seances_enseignant_v : le planning de l''evaluatrice ne montre pas ses evaluations comme des cours');
RESET ROLE;
SELECT pg_catalog.set_config('request.jwt.claim.sub', 'e5000000-0000-4000-8000-0000000000e1', true);
SELECT pg_catalog.set_config('test.uid', 'e5000000-0000-4000-8000-0000000000e1', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"app_metadata":{"role":"student"}}', true);
SELECT pg_catalog.set_config('test.jwt', '{"app_metadata":{"role":"student"}}', true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.mes_seances_v v WHERE v.session_type = 'evaluation'),
  'mes_seances_v : l''eleve ne voit pas l''evaluation comme un cours');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.mes_seances_v v WHERE v.session_id = pg_temp.sid('5')),
  'mes_seances_v : la seance de classe reste visible');
RESET ROLE;

-- 5. Un candidat enseignant ne devient pas evaluateur (le declencheur recree).
DO $candidat$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'sessions_candidat_non_affectable'
                   AND pg_catalog.pg_get_triggerdef(t.oid) LIKE '%evaluation%') THEN
    RAISE EXCEPTION 'ROUGE : le declencheur sessions_candidat_non_affectable ignore evaluation';
  END IF;
  RAISE NOTICE 'OK declencheur sessions_candidat_non_affectable recree avec evaluation';
END
$candidat$;

ROLLBACK;
