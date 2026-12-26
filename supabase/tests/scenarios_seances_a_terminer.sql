-- Une seule règle dit qu'une séance attend encore son point ou son cahier (migrations 20261226398930, 398935, 398940 et 398960).
--  Deux enseignantes : p1 (classe c1), p2 (classe c2, et une séance de c1 qu'elle remplace). La direction : d.
--  1. « À terminer » de chaque enseignante : la bonne liste, séance par séance ;
--  2. LES TROIS COMPTES, sur les mêmes séances : « À terminer » réunies = Qualité, séance par séance et enseignante par
--     enseignante ; la case du tableau de bord = la vue « Ouvertes » de Qualité ; et les pages de « À terminer » rendent les mêmes
--     lignes, dans le même ordre, que les deux lectures de l'application d'avant ;
--  3. la paie : aucun point qu'elle attend ne manque à la règle, et ce que la règle dit « cahier » n'est couvert par rien ;
--  4. un point envoyé sort la séance des trois comptes à la fois ; sans le réglage « le point tient lieu de cahier », non ;
--  5. « Marquer traité » : la ligne passe dans « Traitées », la case baisse, l'enseignante la doit toujours ; elle reste dans
--     « Traitées » quand le point arrive ;
--  6. plus de 200 séances : rien n'est coupé ; Qualité tourne ses pages sans perdre ni répéter une ligne, la plus récente d'abord ;
--     « À terminer » aussi, la plus ancienne d'abord, avec les classes qui attendent et les séances de moins de deux jours ;
--  7. refusé : enseignante, tuteur, direction sans seconde étape, vue inconnue, curseur illisible ; anon n'exécute rien ;
--  8. les migrations se rejouent.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated, anon;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p1', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'p2', pg_temp.mk_ens('female', ARRAY['francais'], 'Deux');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Mariam', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['d', 'c1', 'c2']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i('d'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status)
VALUES (pg_temp.i('d'), 'FXD' || pg_temp.alea(13), 'admin', 'Direction', 'Fixture', 'active');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.i('c1'), pg_temp.i('p1'), 'enfant', 5, 'Classe Une', 1, 18, 'Europe/Paris'),
  (pg_temp.i('c2'), pg_temp.i('p2'), 'enfant', 5, 'Classe Deux', 2, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
  (pg_temp.i('c1'), pg_temp.i('e1'), now() - interval '700 days'), (pg_temp.i('c2'), pg_temp.i('e2'), now() - interval '700 days');
-- La règle du point commence il y a vingt jours ; un cahier par séance depuis le 12/11/2026 (private.cahier_c3_coupure).
INSERT INTO public.app_config (key, value) VALUES
  ('point_seance.debut', to_jsonb((now() - interval '20 days')::text)), ('point_seance.tient_lieu_de_cahier', 'true')
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

CREATE TEMP TABLE s (cle text PRIMARY KEY, id uuid DEFAULT gen_random_uuid(), classe text, debut timestamptz, statut text DEFAULT 'ended',
                     genre text DEFAULT 'child', presents boolean DEFAULT true, point boolean DEFAULT false, cahier boolean DEFAULT false,
                     attend text);
GRANT SELECT ON s TO authenticated;
CREATE FUNCTION pg_temp.il_y_a(j int) RETURNS timestamptz LANGUAGE sql STABLE AS $$ SELECT now() - j * interval '1 day' - interval '2 hours' $$;
INSERT INTO s (cle, classe, debut, statut, genre, presents, point, cahier, attend) VALUES
  ('01 sans point',            'c1', pg_temp.il_y_a(1),  'ended',          'child', true,  false, false, 'p1'),
  ('02 point envoyé',          'c1', pg_temp.il_y_a(2),  'ended',          'child', true,  true,  false, NULL),
  ('03 cahier, pas de point',  'c1', pg_temp.il_y_a(3),  'ended',          'child', true,  false, true,  'p1'),
  ('04 personne n''est venu',  'c1', pg_temp.il_y_a(4),  'ended',          'child', false, false, false, 'p1'),
  ('05 élève absente',         'c1', pg_temp.il_y_a(5),  'student_absent', 'child', false, false, false, 'p1'),
  ('06 panne',                 'c1', pg_temp.il_y_a(6),  'tech_failure',   'child', false, false, false, 'p1'),
  ('07 enseignante absente',   'c1', pg_temp.il_y_a(7),  'teacher_absent', 'child', false, false, false, NULL),
  ('08 annulée',               'c1', pg_temp.il_y_a(8),  'canceled',       'child', false, false, false, NULL),
  ('09 demain',                'c1', now() + interval '1 day', 'planned',  'child', false, false, false, NULL),
  ('10 finie, pas encore close', 'c2', now() - interval '65 minutes', 'in_progress', 'child', true, false, false, 'p2'),
  ('11 en cours',              'c1', now() - interval '10 minutes', 'in_progress', 'child', true, false, false, NULL),
  ('12 entretien',             NULL, pg_temp.il_y_a(9),  'ended',          'entretien', false, false, false, NULL),
  ('13 réunion',               NULL, pg_temp.il_y_a(10), 'ended',          'reunion', false, false, false, NULL),
  ('14 remplacée par p2',      'c1', pg_temp.il_y_a(11), 'ended',          'child', true,  false, false, 'p2'),
  ('15 effacée',               'c1', pg_temp.il_y_a(12), 'ended',          'child', true,  false, false, NULL),
  ('16 traitée',               'c1', pg_temp.il_y_a(13), 'ended',          'child', true,  false, false, 'p1'),
  ('17 avant le point',        'c1', pg_temp.il_y_a(25), 'ended',          'child', true,  false, false, 'p1'),
  ('18 avant, avec cahier',    'c1', pg_temp.il_y_a(26), 'ended',          'child', true,  false, true,  NULL),
  -- Avant le 12/11/2026, un cahier par classe et par semaine : la dernière séance le demande pour les trois.
  ('19 semaine sans cahier, lundi',    'c2', '2026-10-05 16:00+00', 'ended', 'child', true, false, false, NULL),
  ('20 semaine sans cahier, mercredi', 'c2', '2026-10-07 16:00+00', 'ended', 'child', true, false, false, NULL),
  ('21 semaine sans cahier, vendredi', 'c2', '2026-10-09 16:00+00', 'ended', 'child', true, false, false, 'p2'),
  ('22 semaine couverte, lundi',       'c2', '2026-10-12 16:00+00', 'ended', 'child', true, false, false, NULL),
  ('23 semaine couverte, vendredi',    'c2', '2026-10-16 16:00+00', 'ended', 'child', true, false, true,  NULL),
  ('24 à l''heure de la 14',   'c2', pg_temp.il_y_a(11), 'ended',          'child', true,  false, false, 'p2');
INSERT INTO public.sessions (id, teacher_id, groupe_id, session_type, started_at, ended_at, finance_ended_at, status, deleted_at)
  SELECT s.id, coalesce(g.teacher_id, pg_temp.i('p1')), g.id, s.genre, s.debut, s.debut + interval '1 hour',
         CASE WHEN s.statut IN ('ended', 'tech_failure') THEN s.debut + interval '1 hour' END, s.statut::public.session_status,
         CASE WHEN s.cle LIKE '15%' THEN now() END
    FROM s LEFT JOIN public.groupes g ON g.id = pg_temp.i(s.classe);
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT s.id, pg_temp.i(CASE s.classe WHEN 'c2' THEN 'e2' ELSE 'e1' END), 'student' FROM s;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  SELECT s.id, sp.profile_id, x.t::public.session_event_type,
         s.debut + CASE x.t WHEN 'left' THEN interval '58 minutes' ELSE interval '1 minute' END, 'user_action'
    FROM s JOIN public.session_participants sp ON sp.session_id = s.id, (VALUES ('joined'), ('left')) x(t)
   WHERE s.presents AND s.debut + interval '58 minutes' < now();
CREATE FUNCTION pg_temp.envoyer(p_cle text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.point_seance (session_id, groupe_id, auteur_id, envoye_le)
    SELECT s.id, g.id, g.teacher_id, s.debut + interval '1 hour' FROM s JOIN public.groupes g ON g.id = pg_temp.i(s.classe) WHERE s.cle = p_cle $$;
SELECT pg_temp.envoyer(cle) FROM s WHERE point;
INSERT INTO public.lesson_reports (session_id, idempotency_key, author_profile_id, content)
  SELECT s.id, s.id::text, g.teacher_id,
         jsonb_build_object('eleves', jsonb_build_array(jsonb_build_object('student_id', pg_temp.i(CASE s.classe WHEN 'c2' THEN 'e2' ELSE 'e1' END))))
    FROM s JOIN public.groupes g ON g.id = pg_temp.i(s.classe) WHERE s.cahier;
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
  SELECT s.id, x.e, pg_temp.i('p1'), CASE x.e WHEN 'remplacement_pris' THEN pg_temp.i('p2') END, pg_temp.i('p2'), gen_random_uuid(), s.debut - x.a
    FROM s, (VALUES ('absence_declaree', interval '9 hours'), ('remplacement_pris', interval '8 hours')) x(e, a) WHERE s.cle LIKE '14%';
INSERT INTO public.controles_qualite (type_anomalie, ref_table, ref_id, statut, traite_par, traite_at, note)
  SELECT 'rapport_manquant', 'sessions', id, 'traite', pg_temp.i('d'), now(), 'Vu avec elle' FROM s WHERE cle LIKE '16%';
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_etape text DEFAULT 'aal2') RETURNS void LANGUAGE plpgsql AS $$
-- session_id : comme une vraie session, où la direction doit passer sa seconde étape (aal2).
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', p_etape, 'session_id', pg_temp.i(p_qui),
                                    'app_metadata', json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, p, p_attendu; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Ce que chacune lit, avec ses droits : « À terminer » (points et cahiers réunis, comme l'écran).
CREATE FUNCTION pg_temp.a_terminer(p_qui text) RETURNS TABLE (seance uuid) LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_qui, 'teacher');
  SET LOCAL ROLE authenticated;
  RETURN QUERY SELECT p.session_id FROM public.points_seance_a_faire() p UNION SELECT r.session_id FROM public.mes_rapports_en_attente() r;
  RESET ROLE;
END $$;
-- La même chose, page après page, et l'ordre de l'écran d'avant : les points, puis les cahiers sans point, la plus ancienne en tête.
CREATE FUNCTION pg_temp.page_a_terminer(p_qui text, p_curseur text DEFAULT NULL, p_taille int DEFAULT 20) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, 'teacher');
  SET LOCAL ROLE authenticated;
  v := public.enseignant_a_terminer_page(p_curseur, p_taille);
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.pages_a_terminer(p_qui text, p_taille int) RETURNS TABLE (n bigint, seance uuid, geste text, total int, pages int) LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_c text; v_n int := 0; v_l jsonb := '[]';
BEGIN
  LOOP
    v := pg_temp.page_a_terminer(p_qui, v_c, p_taille); v_n := v_n + 1; v_c := v ->> 'suivant'; v_l := v_l || (v -> 'lignes');
    EXIT WHEN v_c IS NULL OR v_n > 200;
  END LOOP;
  RETURN QUERY SELECT x.o, (x.l ->> 'session_id')::uuid, x.l ->> 'geste', (v ->> 'total')::int, v_n FROM jsonb_array_elements(v_l) WITH ORDINALITY x(l, o);
END $$;
CREATE FUNCTION pg_temp.ecran_d_avant(p_qui text) RETURNS TABLE (n bigint, seance uuid, geste text) LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_qui, 'teacher');
  SET LOCAL ROLE authenticated;
  RETURN QUERY
    WITH p AS (SELECT x.session_id, x.debut FROM public.points_seance_a_faire() x),
         r AS (SELECT x.session_id, x.started_at FROM public.mes_rapports_en_attente() x WHERE x.session_id NOT IN (SELECT session_id FROM p))
    SELECT row_number() OVER (ORDER BY z.rang, z.quand, z.id), z.id, CASE z.rang WHEN 1 THEN 'point' ELSE 'cahier' END
      FROM (SELECT 1 AS rang, session_id AS id, debut AS quand FROM p UNION ALL SELECT 2, session_id, started_at FROM r) z;
  RESET ROLE;
END $$;
CREATE FUNCTION pg_temp.qualite(p_vue text, p_curseur text DEFAULT NULL, p_taille int DEFAULT 100) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('d', 'admin');
  SET LOCAL ROLE authenticated;
  v := public.qualite_page(p_vue, p_curseur, p_taille);
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.bord() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui('d', 'admin');
  SET LOCAL ROLE authenticated;
  v := (SELECT rapports_manquants FROM public.indicateurs_direction()) || ' ' || (SELECT rapports_manquants FROM public.indicateurs_admin());
  RESET ROLE;
  RETURN v;
END $$;
-- Les séances d'une vue de Qualité, page après page, avec l'enseignante que la direction lit.
CREATE FUNCTION pg_temp.lignes(p_vue text) RETURNS TABLE (seance uuid, enseignante uuid) LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text;
BEGIN
  LOOP
    v := pg_temp.qualite(p_vue, v_curseur);
    RETURN QUERY SELECT (l ->> 'ref_id')::uuid, (l ->> 'teacher_id')::uuid FROM jsonb_array_elements(v -> 'lignes') l
                  WHERE l ->> 'type_anomalie' = 'rapport_manquant';
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL;
  END LOOP;
END $$;
CREATE FUNCTION pg_temp.nommer(p uuid[]) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(left(s.cle, 2), ' ' ORDER BY s.cle), 'aucune') FROM s WHERE s.id = ANY (p) $$;

-- 1. La liste de chacune.
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.a_terminer(p))),
                    (SELECT string_agg(left(cle, 2), ' ' ORDER BY cle) FROM s WHERE attend = p), '1 « À terminer » de ' || p)
  FROM unnest(ARRAY['p1', 'p2']) p;

-- 2. Les trois comptes, sur les mêmes séances. Rejoué après chaque geste.
CREATE FUNCTION pg_temp.les_trois(p_quand text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_traitees int;
BEGIN
  CREATE TEMP TABLE elles ON COMMIT DROP AS
    SELECT a.seance, pg_temp.i('p1') AS enseignante FROM pg_temp.a_terminer('p1') a
    UNION ALL SELECT a.seance, pg_temp.i('p2') FROM pg_temp.a_terminer('p2') a;
  CREATE TEMP TABLE direction ON COMMIT DROP AS SELECT l.*, false AS traitee FROM pg_temp.lignes('ouvertes') l
    UNION ALL SELECT l.*, true FROM pg_temp.lignes('traitees') l;
  PERFORM pg_temp.egal((SELECT count(*) FROM (SELECT seance, enseignante FROM direction WHERE NOT traitee EXCEPT TABLE elles) x)::text, '0',
                       p_quand || ' : rien d''ouvert dans Qualité qui ne soit dans « À terminer », avec la même enseignante');
  PERFORM pg_temp.egal((SELECT pg_temp.nommer(ARRAY(SELECT seance FROM (TABLE elles EXCEPT SELECT seance, enseignante FROM direction) x))), 'aucune',
                       p_quand || ' : rien dans « À terminer » que la direction ne voie');
  v_traitees := (SELECT count(*) FROM direction d JOIN elles USING (seance) WHERE d.traitee);
  PERFORM pg_temp.egal(pg_temp.bord(), format('%1$s %1$s', (SELECT count(*) FROM elles) - v_traitees),
                       p_quand || ' : la case du tableau de bord compte les mêmes, moins celles que la direction a traitées');
  PERFORM pg_temp.egal((SELECT count(*) FROM direction WHERE NOT traitee)::text, ((SELECT count(*) FROM elles) - v_traitees)::text,
                       p_quand || ' : et la vue « Ouvertes » aussi');
  PERFORM pg_temp.egal((SELECT string_agg(e.p || ' ' || (e.lignes = e.avant) || ' ' || (e.total = cardinality(e.avant)), ', ' ORDER BY e.p)
                          FROM (SELECT p, ARRAY(SELECT x.seance || x.geste FROM pg_temp.pages_a_terminer(p, 3) x ORDER BY x.n) AS lignes,
                                       (SELECT max(x.total) FROM pg_temp.pages_a_terminer(p, 3) x) AS total,
                                       ARRAY(SELECT x.seance || x.geste FROM pg_temp.ecran_d_avant(p) x ORDER BY x.n) AS avant
                                  FROM unnest(ARRAY['p1', 'p2']) p) e),
                       'p1 true true, p2 true true', p_quand || ' : les pages de « À terminer », ligne par ligne, comme l''écran d''avant');
  DROP TABLE elles, direction;
END $$;
SELECT pg_temp.les_trois('2');

-- « À terminer », page après page : ce que chaque ligne demande, les classes, les séances récentes.
SELECT pg_temp.egal((SELECT string_agg(left(s.cle, 2) || ' ' || p.geste, ', ' ORDER BY p.n) FROM pg_temp.pages_a_terminer('p1', 2) p JOIN s ON s.id = p.seance),
                    '16 point, 03 point, 01 point, 17 cahier, 06 cahier, 05 cahier, 04 cahier', '2 les points, puis les cahiers, la plus ancienne d''abord');
SELECT pg_temp.egal(replace((SELECT string_agg(left(s.cle, 2) || ' ' || p.geste, ', ' ORDER BY p.n) FROM pg_temp.pages_a_terminer('p2', 1) p JOIN s ON s.id = p.seance),
                            '24 point, 14 point', '14 point, 24 point'),
                    '14 point, 24 point, 10 point, 21 cahier', '2 la remplaçante a la séance qu''elle a tenue ; deux à la même heure, aucune perdue entre deux pages');
SELECT pg_temp.egal((SELECT string_agg(g.libelle || ' ' || (c.v ->> 'point') || ' ' || (c.v ->> 'cahier'), ', ' ORDER BY g.libelle)
                       FROM jsonb_each(pg_temp.page_a_terminer('p2', NULL, 1) -> 'classes') c(k, v) JOIN public.groupes g ON g.id = c.k::uuid),
                    'Classe Deux true true, Classe Une true false', '2 ses classes qui attendent un point, un cahier, dès la première page');
SELECT pg_temp.egal((SELECT string_agg(left(s.cle, 2) || ' ' || r.v, ', ' ORDER BY s.cle)
                       FROM unnest(ARRAY['p1', 'p2']) p, jsonb_each_text(pg_temp.page_a_terminer(p, NULL, 1) -> 'recentes') r(k, v) JOIN s ON s.id = r.k::uuid),
                    '01 true, 10 true', '2 les séances de moins de deux jours, une par une depuis le 12/11');
SELECT pg_temp.egal((SELECT string_agg(k, ' ' ORDER BY k) FROM jsonb_object_keys(pg_temp.page_a_terminer('p1') -> 'lignes' -> 0) k),
                    'classe debut geste groupe_id session_id', '2 une ligne porte ce que l''écran montre, rien d''autre');

-- 3. La paie.
SELECT pg_temp.egal((SELECT count(*) FROM (SELECT m.seance FROM unnest(ARRAY['p1', 'p2']) p, generate_series(0, 1) n,
                       LATERAL private.pai_points_manquants(pg_temp.i(p), (date_trunc('month', now()) - n * interval '1 month')::date) m
                      EXCEPT SELECT a.seance FROM private.seances_a_terminer() a) x)::text, '0', '3 la règle dit tous les points que la paie attend');
SELECT pg_temp.egal((SELECT count(*) > 0 FROM private.pai_points_manquants(pg_temp.i('p1'), (now() - interval '1 day')::date))::text, 'true',
                    '3 et la paie en attend bien');
SELECT pg_temp.egal((SELECT count(*) FROM private.seances_a_terminer() a WHERE a.cahier AND private.cahier_semaine_couvert(a.seance))::text, '0',
                    '3 aucune séance que la paie dit couverte');

-- 4. Un point envoyé.
SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.envoyer('01 sans point');
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.a_terminer('p1'))), '03 04 05 06 16 17', '4 le point envoyé sort de « À terminer »');
SELECT pg_temp.les_trois('4 après un point');
UPDATE public.app_config SET value = 'false' WHERE key = 'point_seance.tient_lieu_de_cahier';
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.a_terminer('p1'))), '01 02 03 04 05 06 16 17', '4 sans le réglage, le cahier reste dû');
SELECT pg_temp.les_trois('4 sans le réglage');
UPDATE public.app_config SET value = 'true' WHERE key = 'point_seance.tient_lieu_de_cahier';
SET LOCAL session_replication_role = 'origin';

-- 5. « Marquer traité ».
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.lignes('traitees'))), '16', '5 une ligne traitée au départ');
SELECT pg_temp.egal(pg_temp.bord(), '9 9', '5 la case avant');
SELECT pg_temp.qui('d', 'admin');
SET LOCAL ROLE authenticated;
SELECT public.traiter_anomalie_qualite('rapport_manquant', (SELECT id FROM s WHERE cle LIKE '04%'), 'Appelée') IS NOT NULL AS traite;
RESET ROLE;
SELECT pg_temp.egal(pg_temp.bord(), '8 8', '5 la case baisse');
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.lignes('traitees'))), '04 16', '5 la ligne passe dans « Traitées »');
SELECT pg_temp.egal((SELECT l ->> 'controle_note' FROM jsonb_array_elements(pg_temp.qualite('traitees') -> 'lignes') l
                      WHERE l ->> 'ref_id' = (SELECT id::text FROM s WHERE cle LIKE '04%')), 'Appelée', '5 avec sa note');
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.a_terminer('p1'))), '03 04 05 06 16 17', '5 l''enseignante la doit toujours');
SELECT pg_temp.les_trois('5 après « traité »');
SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.envoyer('16 traitée');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.nommer(ARRAY(SELECT seance FROM pg_temp.lignes('traitees'))), '04 16', '5 le point arrive : elle reste dans « Traitées »');
SELECT pg_temp.egal((SELECT teacher_id FROM jsonb_to_recordset(pg_temp.qualite('traitees') -> 'lignes') l(ref_id uuid, teacher_id uuid)
                      WHERE ref_id = (SELECT id FROM s WHERE cle LIKE '16%'))::text, pg_temp.i('p1')::text, '5 avec le nom de son enseignante');
SELECT pg_temp.les_trois('5 après le point');
SELECT pg_temp.qui('d', 'admin');
SET LOCAL ROLE authenticated;
SELECT count(*) || ' ' || count(*) FILTER (WHERE controle_statut = 'traite') AS ancienne FROM public.anomalies_qualite() \gset
RESET ROLE;
SELECT pg_temp.egal(:'ancienne', (q ->> 'toutes') || ' ' || (q ->> 'traitees'), '5 l''application d''avant lit les mêmes lignes') FROM (SELECT pg_temp.qualite('toutes') -> 'comptes' AS q) x;

-- 6. Plus de 200 séances ; et les deux autres groupes de Qualité.
SET LOCAL session_replication_role = 'replica';
CREATE TEMP TABLE longue AS SELECT gen_random_uuid() AS id, now() - interval '3 hours' - n * interval '90 minutes' AS debut FROM generate_series(1, 230) n;
INSERT INTO public.sessions (id, teacher_id, groupe_id, session_type, started_at, ended_at, finance_ended_at, status)
  SELECT id, pg_temp.i('p2'), pg_temp.i('c2'), 'child', debut, debut + interval '1 hour', debut + interval '1 hour', 'ended' FROM longue;
INSERT INTO public.session_participants (session_id, profile_id, role) SELECT id, pg_temp.i('e2'), 'student' FROM longue;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  SELECT l.id, pg_temp.i('e2'), x.t::public.session_event_type, l.debut + x.a, 'user_action'
    FROM longue l, (VALUES ('joined', interval '1 minute'), ('left', interval '59 minutes')) x(t, a);
INSERT INTO public.progression_exceptions (student_id, type, motif, cree_par, created_at)
  SELECT pg_temp.i('e1'), 'blocage', 'fixture', pg_temp.i('d'), now() - j * interval '1 day' FROM unnest(ARRAY[3, 9, 20]) j;
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.qui('p2', 'teacher');
SET LOCAL ROLE authenticated;
SELECT count(*) AS points FROM public.points_seance_a_faire() \gset
RESET ROLE;
SELECT pg_temp.egal(:'points', '233', '6 « À terminer » n''est plus coupée à 200');
SELECT pg_temp.les_trois('6 avec 230 séances de plus');
SELECT pg_temp.egal((SELECT count(*) || ' ' || count(DISTINCT seance) || ' ' || max(total) || ' ' || max(pages) FROM pg_temp.pages_a_terminer('p2', 20)),
                    '234 234 234 12', '6 « À terminer » : douze pages de vingt, chaque séance une fois');
SELECT pg_temp.egal((SELECT count(*) || ' ' || max(pages) FROM pg_temp.pages_a_terminer('p2', 78)), '234 3',
                    '6 « À terminer » : une dernière page pleine n''annonce pas de suite');
-- Toutes les pages, l'une après l'autre.
CREATE TEMP TABLE pages (n int, page jsonb);
DO $$
DECLARE v jsonb; v_c text; v_n int := 0;
BEGIN
  LOOP
    v := pg_temp.qualite('ouvertes', v_c, 20); v_n := v_n + 1; v_c := v ->> 'suivant';
    INSERT INTO pages VALUES (v_n, v);
    EXIT WHEN v_c IS NULL OR v_n > 40;
  END LOOP;
END $$;
SELECT pg_temp.egal((SELECT count(*) || ' ' || count(DISTINCT l ->> 'ref_id') || ' ' || max(page ->> 'total') || ' ' || min(page ->> 'total') || ' ' || (SELECT max(n) FROM pages)
                       FROM pages, jsonb_array_elements(page -> 'lignes') l), '240 240 240 240 12',
                    '6 douze pages, chaque ligne une fois, le même total ; la dernière, pleine, n''annonce pas de suite');
SELECT pg_temp.egal((SELECT bool_and(avant IS NULL OR (- rang, depuis) <= (- r0, avant))::text
                       FROM (SELECT rang, depuis, lag(depuis) OVER w AS avant, lag(rang) OVER w AS r0
                               FROM (SELECT p.n, o, CASE l ->> 'type_anomalie' WHEN 'rapport_manquant' THEN 1 WHEN 'blocage_sans_suivi' THEN 2 ELSE 3 END AS rang,
                                            (l ->> 'depuis')::timestamptz AS depuis
                                       FROM pages p, jsonb_array_elements(p.page -> 'lignes') WITH ORDINALITY x(l, o)) z WINDOW w AS (ORDER BY n, o)) y),
                    'true', '6 la plus récente d''abord dans chaque groupe, les groupes dans l''ordre');
SELECT pg_temp.egal((SELECT count(*) FROM pages, jsonb_array_elements(page -> 'lignes') l WHERE l ->> 'type_anomalie' = 'blocage_sans_suivi')::text, '2',
                    '6 les deux blocages de plus de sept jours, pas celui de trois');

-- 7. Refusé.
CREATE FUNCTION pg_temp.refus(p_qui text, p_role text, p_etape text, p_vue text, p_curseur text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role, p_etape);
  SET LOCAL ROLE authenticated;
  PERFORM public.qualite_page(p_vue, p_curseur, 20);
  RESET ROLE;
  RETURN 'lu';
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RETURN SQLSTATE;
END $$;
SELECT pg_temp.egal(concat_ws(' ', pg_temp.refus('p1', 'teacher', 'aal2', 'ouvertes', NULL), pg_temp.refus('e1', 'guardian', 'aal2', 'ouvertes', NULL),
                              pg_temp.refus('d', 'admin', 'aal1', 'ouvertes', NULL), pg_temp.refus('d', 'admin', 'aal2', 'autre', NULL),
                              pg_temp.refus('d', 'admin', 'aal2', NULL, NULL), pg_temp.refus('d', 'admin', 'aal2', 'ouvertes', 'x'),
                              pg_temp.refus('d', 'admin', 'aal2', 'ouvertes', private.ge_curseur_coder('x|hier', gen_random_uuid()))),
                    '42501 42501 42501 22023 22023 22023 22023', '7 chaque refus');
CREATE FUNCTION pg_temp.refus_page(p_qui text, p_role text, p_curseur text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  PERFORM public.enseignant_a_terminer_page(p_curseur);
  RESET ROLE;
  RETURN 'lu';
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RETURN SQLSTATE;
END $$;
SELECT pg_temp.egal(concat_ws(' ', pg_temp.refus_page('d', 'admin', NULL), pg_temp.refus_page('e1', 'guardian', NULL), pg_temp.refus_page('e1', 'student', NULL),
                              pg_temp.refus_page('p1', 'teacher', 'x'), pg_temp.refus_page('p1', 'teacher', private.ge_curseur_coder('1|hier', gen_random_uuid())),
                              pg_temp.refus_page('p1', 'teacher', NULL)),
                    '42501 42501 42501 22023 22023 lu', '7 « À terminer » : l''enseignante seulement, et un curseur illisible');
SELECT pg_temp.qui('e1', 'guardian');
SET LOCAL ROLE authenticated;
SELECT count(*) AS lues FROM public.anomalies_qualite() \gset
SELECT count(*) AS rapports FROM public.mes_rapports_en_attente() \gset
RESET ROLE;
SELECT pg_temp.egal(:'lues' || ' ' || :'rapports', '0 0', '7 une famille ne lit rien');
SELECT set_config('request.jwt.claims', '', true), set_config('test.jwt', '', true), set_config('request.jwt.claim.sub', '', true), set_config('test.uid', '', true) \g /dev/null
SET LOCAL ROLE authenticated;
SELECT count(*) AS rapports FROM public.mes_rapports_en_attente() \gset
RESET ROLE;
SELECT pg_temp.egal(:'rapports', '0', '7 sans personne, « À terminer » ne rend pas toute l''académie');
SELECT pg_temp.egal(string_agg(f || ' ' || has_function_privilege('anon', f, 'EXECUTE')::text || ' ' || has_function_privilege('authenticated', f, 'EXECUTE')::text, ', ' ORDER BY f),
  'private.nombre_seances_a_terminer() false false, private.qualite_lignes() false false, private.seances_a_terminer(uuid) false false, public.enseignant_a_terminer_page(text,integer) false true, public.qualite_page(text,text,integer) false true',
  '7 les droits')
  FROM unnest(ARRAY['private.nombre_seances_a_terminer()', 'private.qualite_lignes()', 'private.seances_a_terminer(uuid)', 'public.qualite_page(text,text,integer)',
                    'public.enseignant_a_terminer_page(text,integer)']) f;

-- 8. Rejouer.
\ir ../migrations/20261226398930_seances_a_terminer_une_regle.sql
\ir ../migrations/20261226398935_qualite_par_pages.sql
\ir ../migrations/20261226398940_tableau_de_bord_seances_a_terminer.sql
\ir ../migrations/20261226398960_a_terminer_par_pages.sql
SELECT pg_temp.les_trois('8 rejouées');
ROLLBACK;
