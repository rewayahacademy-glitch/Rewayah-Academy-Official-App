-- L'historique se lit un mois à la fois, et les vues vérifient le droit une seule fois
-- (migrations 20261226398920 et 20261226398910). Passe avec les deux, ou avec 20261226398920 seule : 20261226398910
-- s'installe à part, et la section 9 la joue ici.
--  e1, 10 ans, et e2, 7 ans : même famille (t1). e3 : une autre famille (t2). a : un adulte qui apprend. Le mois lu est
--  l'avant-dernier, à l'heure de Paris.
--  1. les deux vues : la protection et les droits d'avant sont là ;
--  2. le mois du tuteur : chaque cours avec sa classe, sa présence, son point et les phrases ; un cours annulé dit pourquoi ;
--     la famille lit « à suivi » ou « à renforcer », jamais la note ni le tirage ;
--  3. un cours à 23 h 30 le dernier jour est du mois, un cours à 0 h 15 le lendemain ne l'est pas ; un cours à venir jamais ;
--  4. l'enfant de 7 ans lit ses cours et ses présences, jamais ses points ; son tuteur les lit ; e1 lit les siens ; l'adulte aussi ;
--  5. refusé : une autre famille, l'enseignant, la direction, un compte suspendu, sans élève ; anon n'exécute rien ;
--  6. refusé : plus d'un mois, à l'envers, sans date ;
--  7. le nombre de cours vient du serveur, au-delà de 200 ; un cours d'après le départ de la classe ne se lit ni ne se compte ;
--  8. historique_seances_eleve rend toujours la même chose : la note à la direction, rien à l'enfant de 7 ans ;
--  9. les migrations se rejouent ; chaque droit des deux vues est demandé une fois par lecture ; 20261226398920 refuse de
--     remplacer une ligne qui porte déjà les passages de chaque élève (le cahier par élève les y écrit après elle).
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated, anon;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'prof', pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
INSERT INTO ids SELECT 'prof2', pg_temp.mk_ens('female', ARRAY['francais'], 'Seconde');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Ilyes', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente',
                                              pg_temp.foyer_de(pg_temp.i('e1')));
INSERT INTO ids SELECT 'e3', pg_temp.mk_eleve('Mariam', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'a', pg_temp.adulte();
INSERT INTO ids SELECT 't1', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e1')));
INSERT INTO ids SELECT 't2', pg_temp.mk_tuteur(pg_temp.foyer_de(pg_temp.i('e3')));
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['direction', 'c1', 'c2']) x;

-- Les bornes du mois lu, à Paris.
CREATE TEMP TABLE mois AS
  SELECT d AT TIME ZONE 'Europe/Paris' AS debut, (d + interval '1 month') AT TIME ZONE 'Europe/Paris' AS fin, d AS jour1
    FROM (SELECT date_trunc('month', now() AT TIME ZONE 'Europe/Paris') - interval '2 months' AS d) x;
GRANT SELECT ON mois TO authenticated;
-- Le jour j du mois lu (1 : le premier), à l'heure h de Paris.
CREATE FUNCTION pg_temp.le(j int, h time) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT (jour1 + (j - 1) * interval '1 day' + h) AT TIME ZONE 'Europe/Paris' FROM mois $$;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i('direction'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status)
VALUES (pg_temp.i('direction'), 'FXD' || pg_temp.alea(13), 'admin', 'Direction', 'Fixture', 'active');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.i('c1'), pg_temp.i('prof'), 'enfant', 5, 'Classe Une', 1, 18, 'Europe/Paris'),
  (pg_temp.i('c2'), pg_temp.i('prof2'), 'enfant', 5, 'Classe Deux', 2, 18, 'Europe/Paris');
-- e1 change de classe le 15 ; les autres ne bougent pas.
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at, left_at, left_by, left_reason) VALUES
  (pg_temp.i('c1'), pg_temp.i('e1'), pg_temp.le(-60, '08:00'), pg_temp.le(15, '08:00'), pg_temp.i('direction'), 'fixture'),
  (pg_temp.i('c2'), pg_temp.i('e1'), pg_temp.le(15, '08:00'), NULL, NULL, NULL),
  (pg_temp.i('c1'), pg_temp.i('e2'), pg_temp.le(-60, '08:00'), NULL, NULL, NULL),
  (pg_temp.i('c2'), pg_temp.i('e3'), now() - interval '700 days', NULL, NULL, NULL),
  (pg_temp.i('c1'), pg_temp.i('a'), pg_temp.le(-60, '08:00'), NULL, NULL, NULL);
CREATE TEMP TABLE s (cle text PRIMARY KEY, id uuid DEFAULT gen_random_uuid(), classe text, debut timestamptz, statut text DEFAULT 'ended', motif text);
INSERT INTO s (cle, classe, debut, statut, motif) VALUES
  ('avant', 'c1', pg_temp.le(-9, '18:00'), 'ended', NULL),
  ('s02', 'c1', pg_temp.le(2, '18:00'), 'ended', NULL),
  ('s04', 'c1', pg_temp.le(4, '18:00'), 'ended', NULL),
  ('s09', 'c1', pg_temp.le(9, '18:00'), 'canceled', 'Fête de l''Aïd'),
  ('s16', 'c1', pg_temp.le(16, '18:00'), 'ended', NULL),
  ('s17', 'c2', pg_temp.le(17, '18:00'), 'ended', NULL),
  ('sfin', 'c2', (SELECT fin - interval '30 minutes' FROM mois), 'ended', NULL),
  ('apres', 'c2', (SELECT fin + interval '15 minutes' FROM mois), 'ended', NULL),
  ('encours', 'c2', now() - interval '10 minutes', 'in_progress', NULL),
  ('demain', 'c2', now() + interval '1 day', 'planned', NULL);
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, finance_ended_at, status, motif_annulation)
  SELECT s.id, g.teacher_id, g.id, s.debut, s.debut + interval '1 hour',
         CASE WHEN s.statut = 'ended' THEN s.debut + interval '1 hour' END, s.statut::public.session_status, s.motif
    FROM s JOIN public.groupes g ON g.id = pg_temp.i(s.classe);
-- e1 reste inscrite au cours s16 de la classe qu'elle a quittée la veille.
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT s.id, pg_temp.i('e1'), 'student'::public.participant_role FROM s
  UNION ALL SELECT s.id, pg_temp.i(x), 'student' FROM s, unnest(ARRAY['e2', 'a']) x WHERE s.classe = 'c1';
-- s02 : tous présents ; s04 : e1 en retard de 7 minutes ; s17 : e1 n'est pas venue ; sfin : présente.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  SELECT s.id, sp.profile_id, x.t::public.session_event_type,
         s.debut + CASE WHEN x.t = 'left' THEN interval '58 minutes' WHEN s.cle = 's04' THEN interval '7 minutes' ELSE interval '1 minute' END,
         'user_action'
    FROM s JOIN public.session_participants sp ON sp.session_id = s.id, (VALUES ('joined'), ('left')) x(t)
   WHERE s.cle IN ('avant', 's02', 's04', 'sfin', 'apres');
INSERT INTO public.point_seance (session_id, groupe_id, auteur_id, envoye_le, eleve_tire, page_arret, note)
  SELECT s.id, g.id, g.teacher_id, s.debut + interval '1 hour', pg_temp.i('e1'), 12, 'Note pour la direction'
    FROM s JOIN public.groupes g ON g.id = pg_temp.i(s.classe) WHERE s.cle IN ('avant', 's02', 's04', 's17', 'sfin');
INSERT INTO public.point_seance_eleves (session_id, student_id, reponse, tire)
  SELECT s.id, pg_temp.i(x.e), x.r, x.t FROM (VALUES
    ('s02', 'e1', 'acquis', true), ('s02', 'e2', 'a_renforcer', false), ('s02', 'a', 'a_renforcer', false),
    ('s04', 'e1', 'a_renforcer', true), ('sfin', 'e1', 'pas_ecoute', true)) AS x(s, e, r, t) JOIN s ON s.cle = x.s;
INSERT INTO public.phrases_classe (session_id, auteur_id, texte, cle, envoyee_le)
  SELECT s.id, pg_temp.i('prof2'), 'Relisez la page ' || n, gen_random_uuid(), s.debut + n * interval '1 minute'
    FROM s, generate_series(1, 1) n WHERE s.cle = 's17';
-- e3 : 205 cours finis depuis deux ans, un par jour.
CREATE TEMP TABLE longue AS SELECT gen_random_uuid() AS id, now() - n * interval '1 day' - interval '100 days' AS debut FROM generate_series(1, 205) n;
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, finance_ended_at, status)
  SELECT id, pg_temp.i('prof2'), pg_temp.i('c2'), debut, debut + interval '1 hour', debut + interval '1 hour', 'ended' FROM longue;
INSERT INTO public.session_participants (session_id, profile_id, role) SELECT id, pg_temp.i('e3'), 'student' FROM longue;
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
CREATE FUNCTION pg_temp.famille(p_qui text, p_role text, p_eleve text) RETURNS void LANGUAGE sql AS $$
  SELECT pg_temp.qui(p_qui, p_role, pg_temp.foyer_de(pg_temp.i(p_eleve))) $$;
-- Le mois lu par la personne ; le code de l'erreur quand le serveur refuse.
CREATE FUNCTION pg_temp.lire(p_eleve uuid, p_debut timestamptz, p_fin timestamptz) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.historique_du_mois(p_eleve, p_debut, p_fin);
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RETURN jsonb_build_object('erreur', SQLSTATE);
END $$;
CREATE FUNCTION pg_temp.mois(p_eleve text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.lire(pg_temp.i(p_eleve), debut, fin) FROM mois $$;
-- « cours:classe:présence:retard:point » de chaque cours du mois.
CREATE FUNCTION pg_temp.dit(p_mois jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(p_mois ->> 'erreur', (
    SELECT string_agg(concat_ws(':', (SELECT s.cle FROM s WHERE s.id = (c -> 'seance' ->> 'session_id')::uuid),
                                c -> 'seance' ->> 'groupe_libelle', c -> 'presence' ->> 'presence_temps',
                                coalesce(c -> 'presence' ->> 'retard_minutes', '-'), coalesce(c -> 'point' ->> 'reponse', '-')), ' ' ORDER BY o)
      FROM jsonb_array_elements(p_mois -> 'cours') WITH ORDINALITY AS l(c, o)), '') $$;
CREATE FUNCTION pg_temp.comptes() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.historique_par_eleve();
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % »)', p_label, p; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- 1. Les vues.
SELECT pg_temp.egal(string_agg(c.relname || ' ' || c.reloptions::text || ' ' || has_table_privilege('authenticated', c.oid, 'SELECT')
                               || ' ' || has_table_privilege('agent_ro', c.oid, 'SELECT') || ' ' || has_table_privilege('anon', c.oid, 'SELECT'), ', ' ORDER BY c.relname),
                    'mes_seances_v {security_barrier=true} true true false, presence_seance_v {security_barrier=true} true true false',
                    '1 la protection et les droits des vues')
  FROM pg_class c WHERE c.oid IN ('public.mes_seances_v'::regclass, 'public.presence_seance_v'::regclass);
SELECT pg_temp.famille('t1', 'guardian', 'e1');
SET LOCAL ROLE agent_ro;
SELECT count(*) > 0 AS agent_lit_les_cours FROM public.mes_seances_v \gset
SELECT count(*) > 0 AS agent_lit_les_presences FROM public.presence_seance_v \gset
RESET ROLE;
SELECT pg_temp.egal(:'agent_lit_les_cours' || :'agent_lit_les_presences', 'tt', '1 Praxis lit encore les deux vues');

-- 2 et 3. Le mois du tuteur.
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e1')),
  's02:Classe Une:presente:-:a_suivi s04:Classe Une:presente:7:a_renforcer s09:Classe Une:absente:-:- '
  || 's17:Classe Deux:absente:-:- sfin:Classe Deux:presente:-:-', '2 et 3 le mois de Yasmine, deux classes');
SELECT pg_temp.egal(c -> 'seance' ->> 'motif_annulation' || ' ' || (c -> 'seance' ->> 'status'), 'Fête de l''Aïd canceled', '2 le cours annulé dit pourquoi')
  FROM jsonb_array_elements(pg_temp.mois('e1') -> 'cours') c WHERE c -> 'seance' ->> 'session_id' = (SELECT id::text FROM s WHERE cle = 's09');
SELECT pg_temp.egal(c -> 'point' ->> 'phrases', '["Relisez la page 1"]', '2 l élève absente lit ce qui a été écrit à la classe')
  FROM jsonb_array_elements(pg_temp.mois('e1') -> 'cours') c WHERE c -> 'seance' ->> 'session_id' = (SELECT id::text FROM s WHERE cle = 's17');
SELECT pg_temp.egal((pg_temp.mois('e1')::text ~ '"(note|tire)"')::text, 'false', '2 jamais la note ni le tirage');
SELECT pg_temp.egal((m ->> 'premiere')::timestamptz || ' ' || (m ->> 'derniere')::timestamptz,
                    (SELECT string_agg(debut::text, ' ' ORDER BY debut) FROM s WHERE cle IN ('avant', 'apres')),
                    '2 le premier et le dernier cours fini, hors du mois lu') FROM pg_temp.mois('e1') m;
SELECT pg_temp.egal(pg_temp.dit(pg_temp.lire(pg_temp.i('e1'), now() - interval '1 day', now() + interval '2 days')), '',
                    '3 ni le cours en cours, ni celui de demain');

-- 4. L'enfant de 7 ans, celle de 10 ans, l'adulte.
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e2')), 's02:Classe Une:presente:-:a_renforcer s04:Classe Une:presente:7:- '
  || 's09:Classe Une:absente:-:- s16:Classe Une:absente:-:-', '4 le tuteur lit les points de l enfant de 7 ans');
SELECT pg_temp.famille('e2', 'student', 'e1');
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e2')) || ' ' || (pg_temp.mois('e2')::text ~ '"point"'), 's02:Classe Une:presente:-:- '
  || 's04:Classe Une:presente:7:- s09:Classe Une:absente:-:- s16:Classe Une:absente:-:- false', '4 l enfant de 7 ans lit ses cours, jamais ses points');
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e1')), '42501', '4 ni ceux de sa sœur');
SELECT pg_temp.famille('e1', 'student', 'e1');
SELECT pg_temp.egal((pg_temp.dit(pg_temp.mois('e1')) LIKE 's02:Classe Une:presente:-:a_suivi %')::text, 'true', '4 l enfant de 10 ans lit les siens');
SELECT pg_temp.famille('a', 'student', 'a');
SELECT pg_temp.egal((pg_temp.dit(pg_temp.mois('a')) LIKE 's02:Classe Une:presente:-:a_renforcer %')::text, 'true', '4 l adulte lit les siens');

-- 5 et 6. Les refus.
SELECT pg_temp.famille('t2', 'guardian', 'e3');
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e1')), '42501', '5 une autre famille');
SELECT pg_temp.qui('prof', 'teacher');
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e2')), '42501', '5 l enseignant n a pas cette lecture');
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.dit(pg_temp.mois('e1')) || ' ' || pg_temp.comptes()::text, '42501 {}', '5 la direction non plus');
SELECT pg_temp.famille('t1', 'guardian', 'e1');
SELECT pg_temp.egal(pg_temp.lire(NULL, debut, fin) ->> 'erreur', '42501', '5 sans élève') FROM mois;
SELECT pg_temp.egal((has_function_privilege('anon', 'public.historique_du_mois(uuid,timestamptz,timestamptz)', 'EXECUTE')
                     OR has_function_privilege('anon', 'public.historique_par_eleve()', 'EXECUTE')
                     OR has_function_privilege('authenticated', 'private.historique_lecteur(uuid)', 'EXECUTE')
                     OR has_function_privilege('authenticated', 'private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)', 'EXECUTE'))::text,
                    'false', '5 anon n exécute rien, personne n appelle les deux aides');
SELECT pg_temp.egal(concat_ws(' ', pg_temp.lire(pg_temp.i('e1'), debut, debut + interval '33 days') ->> 'erreur',
                              pg_temp.lire(pg_temp.i('e1'), fin, debut) ->> 'erreur', pg_temp.lire(pg_temp.i('e1'), NULL, fin) ->> 'erreur'),
                    '22023 22023 22023', '6 plus d un mois, à l envers, sans date') FROM mois;

-- 7. Les nombres.
SELECT pg_temp.egal(concat_ws(' ', pg_temp.comptes() ->> pg_temp.i('e1')::text, pg_temp.comptes() ->> pg_temp.i('e2')::text,
                              (SELECT count(*) FROM jsonb_object_keys(pg_temp.comptes()))),
                    '7 5 2', '7 les cours finis de chaque enfant, sans celui d après le départ');
SELECT pg_temp.famille('t2', 'guardian', 'e3');
SELECT pg_temp.egal(pg_temp.comptes() ->> pg_temp.i('e3')::text, '205', '7 au-delà de 200');
SET LOCAL session_replication_role = 'replica';
UPDATE public.profiles SET account_status = 'disabled' WHERE id = pg_temp.i('t2');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.egal(pg_temp.comptes()::text || ' ' || pg_temp.dit(pg_temp.mois('e3')), '{} 42501', '5 un compte suspendu ne lit rien');

-- 8. L'historique d'avant.
CREATE FUNCTION pg_temp.avant(p_eleve text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.historique_seances_eleve(pg_temp.i(p_eleve), 2);
  RESET ROLE;
  RETURN concat_ws(' ', v ->> 'lecteur', jsonb_array_length(v -> 'seances'), (v::text ~ '"note"')::text, v -> 'synthese' ->> 'a_renforcer');
EXCEPTION WHEN insufficient_privilege THEN
  RESET ROLE;
  RETURN SQLSTATE;
END $$;
SELECT pg_temp.qui('direction', 'admin');
SELECT pg_temp.egal(pg_temp.avant('e1'), 'academie 2 true true', '8 la direction lit la note');
SELECT pg_temp.famille('t1', 'guardian', 'e1');
SELECT pg_temp.egal(pg_temp.avant('e1'), 'famille 2 false true', '8 la famille ne la lit pas');
SELECT pg_temp.famille('e2', 'student', 'e2');
SELECT pg_temp.egal(pg_temp.avant('e2'), '42501', '8 l enfant de 7 ans : refusé, comme avant');

-- 9. Rejouer. 20261226398910 est jouée ici pour la première fois quand elle n'est pas encore installée.
\ir ../migrations/20261226398910_vues_seances_droit_une_fois.sql
SELECT pg_temp.egal(string_agg(v || ' ' || (regexp_replace(d, '^.*\n  WHERE \(\(', '') ~ '(?<!SELECT )(app_role|app_account_valid|app_household_id|auth\.uid)\(\)')::text, ', ' ORDER BY v),
                    'mes_seances_v false, presence_seance_v false', '9 aucun droit redemandé à chaque ligne')
  FROM (SELECT v, pg_get_viewdef(('public.' || v)::regclass) AS d FROM unnest(ARRAY['mes_seances_v', 'presence_seance_v']) v) x;
-- Le bloc de contrôle qui ouvre 20261226398920, lu dans son fichier : « rien à dire », ou la phrase de son refus.
\set controle `sed -n '/^DO \$preflight\$/,/^\$preflight\$;/p' supabase/migrations/20261226398920_historique_du_mois.sql | sed '$ s/;$//'`
CREATE FUNCTION pg_temp.controle(p_bloc text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_bloc;
  RETURN 'rien à dire';
EXCEPTION WHEN raise_exception THEN
  RETURN SQLERRM;
END $$;
SELECT strpos(prosrc, 'passages_eleve') > 0 AS cahier FROM pg_proc WHERE oid = 'private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)'::regprocedure \gset
\if :cahier
\else
SELECT pg_temp.egal(pg_temp.controle(:'controle'), 'rien à dire', '9 rejouer sur elle-même est permis');
SELECT md5(string_agg(pg_get_functiondef(oid), '' ORDER BY oid)) AS avant FROM pg_proc WHERE proname ~ '^historique_(lecteur|lignes|du_mois|par_eleve|seances_eleve)$' \gset
\ir ../migrations/20261226398920_historique_du_mois.sql
SELECT pg_temp.egal(md5(string_agg(pg_get_functiondef(oid), '' ORDER BY oid)), :'avant', '9 rejouée, les cinq fonctions sont les mêmes')
  FROM pg_proc WHERE proname ~ '^historique_(lecteur|lignes|du_mois|par_eleve|seances_eleve)$';
-- La ligne d'un cours telle que le cahier par élève la réécrit.
DO $$ BEGIN
  EXECUTE replace(pg_get_functiondef('private.historique_lignes(uuid,boolean,timestamptz,timestamptz,integer)'::regprocedure),
                  '''page_arret'', pt.page_arret,', '''page_arret'', pt.page_arret, ''passages'', ''passages_eleve''::text,');
END $$;
\endif
SELECT pg_temp.egal(pg_temp.controle(:'controle'), 'private.historique_lignes porte déjà les passages de chaque élève (passages_eleve) : cette migration les retirerait, rien n''est changé',
                    '9 après le cahier par élève, rejouer est refusé');
SELECT pg_temp.famille('t1', 'guardian', 'e1');
SELECT pg_temp.egal((pg_temp.dit(pg_temp.mois('e1')) LIKE 's02:Classe Une:presente:-:a_suivi %')::text, 'true', '9 et le mois se lit toujours');
ROLLBACK;
