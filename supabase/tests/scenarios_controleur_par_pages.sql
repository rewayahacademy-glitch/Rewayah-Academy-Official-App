-- L'Historique et les Échanges du contrôleur se lisent vingt à la fois (migration 20261226398980).
--  A. Rapports : vingt à la fois, les mêmes que l'ancienne lecture et dans le même ordre, deux de la même heure au bord d'une page ; la
--     période, la classe et le statut cherchent dans tous les rapports ; le menu dit toutes les classes et le nombre de chaque statut.
--  B. Fils : les mêmes que l'ancienne lecture, le dernier message d'abord, avec sa date et sans les messages ; un message reçu entre deux
--     pages ne fait perdre aucun fil.
--  C. Droits : un contrôleur ne lit que les siens ; ni sans la seconde étape, ni sans capacité qui court, ni suspendu, ni un autre rôle ; la
--     direction, elle aussi connectée en deux étapes, lit tout.
--  D. Chaque lecture s'inscrit au journal d'accès, un refus non.
--  E. Curseur illisible, statut inconnu, tailles hors bornes, droits d'exécution ; la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'e', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['d', 'a', 'b', 'c', 's', 'm', 'f', 'k1', 'k2']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['d', 'a', 'b', 'c', 's', 'm']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.i('f'), pg_temp.i('m'), 'Europe/Paris');
-- a : quarante-cinq rapports ; b : trois, pour une seule classe ; c : capacité retirée ; s : suspendu.
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXC' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', x.s::public.account_status
    FROM (VALUES ('d', 'admin', NULL, 'active'), ('a', 'controller', NULL, 'active'), ('b', 'controller', NULL, 'active'),
                 ('c', 'controller', NULL, 'active'), ('s', 'controller', NULL, 'disabled'), ('m', 'guardian', 'f', 'active')) x(c, r, f, s);
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.i('k1'), pg_temp.i('p'), 'enfant', 5, 'Classe Une', 1, 18, 'Europe/Paris'), (pg_temp.i('k2'), pg_temp.i('p'), 'enfant', 5, 'Classe Deux', 2, 18, 'Europe/Paris');
INSERT INTO private.controle_capacites (profile_id, approved_by, active_from, expires_at, scope_all_groups, scope_group_ids, grant_idempotency_key, revoked_at, revoked_by, revoke_reason, revoke_idempotency_key)
  SELECT pg_temp.i(q), pg_temp.i('d'), now() - interval '1 year', now() + interval '1 day', q <> 'b', CASE WHEN q = 'b' THEN ARRAY[pg_temp.i('k2')] ELSE '{}' END, gen_random_uuid(),
         CASE q WHEN 'c' THEN now() END, CASE q WHEN 'c' THEN pg_temp.i('d') END, CASE q WHEN 'c' THEN 'Fixture' END, CASE q WHEN 'c' THEN gen_random_uuid() END
    FROM unnest(ARRAY['a', 'b', 'c', 's']) q;

-- La mission n a eu lieu il y a n jours ; 20 et 21 commencent à la même heure. 1 à 45 : a ; 46 à 48 : b, dont la 48 hors de sa classe ; 49 : c ; 50 : s.
-- La 51 est passée de b, qui a écrit le rapport, à a : son rapport n'est ni à l'un ni à l'autre, et elle n'a pas de fil.
CREATE TEMP TABLE v AS
  SELECT n, gen_random_uuid() AS seance, gen_random_uuid() AS mission, gen_random_uuid() AS rapport, gen_random_uuid() AS fil,
         CASE WHEN n <= 45 OR n = 51 THEN 'a' WHEN n <= 48 THEN 'b' WHEN n = 49 THEN 'c' ELSE 's' END AS qui,
         CASE WHEN n = 48 OR (n <= 45 AND n % 3 <> 0) THEN 'k1' ELSE 'k2' END AS classe,
         date_trunc('hour', now()) - (CASE n WHEN 21 THEN 20 ELSE n END) * interval '1 day' AS debut
    FROM generate_series(1, 51) n;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
  SELECT seance, CASE n WHEN 21 THEN pg_temp.i('d') ELSE pg_temp.i('p') END, debut, debut + interval '1 hour', 'ended', pg_temp.i(classe) FROM v;
-- De 1 à 5, le compte rendu reste à terminer ; de 6 à 10, un complément suit le rapport ; les autres sont envoyés.
INSERT INTO private.controle_missions (id, session_id, groupe_id, enseignant_effectif_id, controleur_id, version_regles, cycle_debut, critere, affectee_le, echeance, commencee_le, terminee_le, statut, rapport_envoye, rapport_envoye_le)
  SELECT mission, seance, pg_temp.i(classe), pg_temp.i('p'), pg_temp.i(qui), 1, debut::date, 'aleatoire', debut - interval '1 day', debut + interval '1 hour', debut, debut + interval '1 hour', 'controlee',
         n > 5, CASE WHEN n > 5 THEN debut + interval '2 hours' END FROM v;
INSERT INTO public.rapports_mission (id, mission_id, session_id, controleur_id, classe, enseignant, debut, duree_observee_secondes, faits, presents)
  SELECT rapport, mission, seance, pg_temp.i(CASE n WHEN 51 THEN 'b' ELSE qui END), CASE classe WHEN 'k1' THEN 'Classe Une' ELSE 'Classe Deux' END, 'Enseignante Une', debut, 60 * n, jsonb_build_object('rang', n), ARRAY['Yasmine F.'] FROM v;
INSERT INTO private.controle_comptes_rendus (mission_id, controleur_id, choix, observation, cle, envoye_le)
  SELECT mission, pg_temp.i(qui), 'point_important', jsonb_build_object('nature', 'a_suivre', 'domaine', 'climat', 'personne', 'eleve_precis', 'eleve_id', pg_temp.i('e'), 'texte', 'Texte ' || n), gen_random_uuid(), now()
    FROM v WHERE n > 5;
INSERT INTO public.rapport_complements (rapport_id, auteur_id, texte, motif, cree_le)
  SELECT rapport, pg_temp.i(q), 'Complément ' || q, NULL, now() - (CASE q WHEN 'a' THEN 2 ELSE 1 END) * interval '1 hour' FROM v, unnest(ARRAY['a', 'd']) q WHERE n BETWEEN 6 AND 10;
-- Le fil n a son dernier message il y a n heures ; 20 et 21 à la même heure. La direction répond aux fils pairs. Le fil 45 n'a aucun message.
INSERT INTO public.mission_fils (id, mission_id, cree_le) SELECT fil, mission, now() - interval '60 days' FROM v WHERE n <= 50;
INSERT INTO public.mission_messages (fil_id, auteur_id, cle_client, texte, cree_le)
  SELECT fil, CASE WHEN x = 1 AND n % 2 = 0 THEN pg_temp.i('d') ELSE pg_temp.i(qui) END, gen_random_uuid(), 'Message ' || x, now() - (CASE n WHEN 21 THEN 20 ELSE n END) * interval '1 hour' - (x - 1) * interval '3 days'
    FROM v, generate_series(1, 3) x WHERE n NOT IN (45, 51);
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text, p_aal text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', p_aal, 'session_id', pg_temp.i(p_qui), 'app_metadata',
                    json_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.i(p_qui))))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('test.uid', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, left(p, 900), left(p_attendu, 900); END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.lire(p_sql text, p_qui text DEFAULT 'a', p_role text DEFAULT 'controller', p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role, p_aal);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
-- Toutes les lignes, page après page, et la taille de chacune.
CREATE FUNCTION pg_temp.pages(p_appel text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_lignes jsonb := '[]'; v_tailles text := '';
BEGIN
  LOOP
    v := pg_temp.lire(format(p_appel, v_curseur));
    IF jsonb_typeof(v) <> 'object' THEN RETURN v; END IF;
    v_lignes := v_lignes || (v -> 'lignes');
    v_tailles := v_tailles || ' ' || jsonb_array_length(v -> 'lignes');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL OR jsonb_array_length(v_lignes) > 900;
  END LOOP;
  RETURN jsonb_build_array(v_lignes, trim(v_tailles));
END $$;
CREATE FUNCTION pg_temp.trie(p jsonb) RETURNS text LANGUAGE sql AS $$ SELECT jsonb_agg(x ORDER BY x ->> 'id')::text FROM jsonb_array_elements(p) x $$;
-- Le rang de chaque ligne ; 20 et 21, de la même heure, se lisent dans un ordre ou dans l'autre.
CREATE FUNCTION pg_temp.rangs(p jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT regexp_replace(string_agg(v.n::text, ' ' ORDER BY o), '\m21 20\M', '20 21') FROM jsonb_array_elements(p) WITH ORDINALITY l(x, o) JOIN v ON x ->> 'id' IN (v.rapport::text, v.fil::text) $$;
CREATE FUNCTION pg_temp.serie(p_de integer, p_a integer) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(n::text, ' ' ORDER BY n) FROM generate_series(p_de, p_a) n $$;

-- A. Les rapports.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.controleur_rapports_page(p_curseur => %L)') ->> 1, '20 20 5', 'A vingt à la fois');
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.pages('SELECT public.controleur_rapports_page(p_curseur => %L)') -> 0), pg_temp.serie(1, 45), 'A le plus récent d''abord, une seule fois chacun');
SELECT pg_temp.egal(pg_temp.trie(pg_temp.pages('SELECT public.controleur_rapports_page(p_curseur => %L, p_taille => 7)') -> 0), pg_temp.trie(pg_temp.lire('SELECT public.controleur_lister_rapports()')),
                    'A les mêmes lignes que l''ancienne lecture');
SELECT pg_temp.egal((SELECT concat_ws(' | ', x ->> 'total', x ->> 'taille', x ->> 'classes', x ->> 'comptes') FROM pg_temp.lire('SELECT public.controleur_rapports_page()') x),
                    '45 | 20 | ["Classe Deux", "Classe Une"] | {"envoye": 35, "a_terminer": 5, "complement_ajoute": 5}', 'A le total, les classes et le nombre de chaque statut');
SELECT pg_temp.egal((SELECT concat_ws(' | ', x ->> 'total', x ->> 'classes', x ->> 'comptes') FROM pg_temp.lire('SELECT public.controleur_rapports_page(p_classe => ''Classe Deux'', p_statut => ''a_terminer'')') x),
                    '1 | ["Classe Deux", "Classe Une"] | {"envoye": 35, "a_terminer": 5, "complement_ajoute": 5}', 'A un filtre ne change ni les classes ni les nombres du menu');
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.lire(format('SELECT public.controleur_rapports_page(%s)', q)) ->> 'total') || ' : ' || coalesce(pg_temp.rangs(pg_temp.pages(format('SELECT public.controleur_rapports_page(%s, p_curseur => %%L, p_taille => 3)', q)) -> 0), 'aucun'), ' ; ' ORDER BY o),
                    'p_statut => ''a_terminer'' 5 : 1 2 3 4 5 ; p_statut => ''complement_ajoute'' 5 : 6 7 8 9 10 ; p_classe => ''Classe Deux'' 15 : 3 6 9 12 15 18 21 24 27 30 33 36 39 42 45 ; p_classe => ''Classe Trois'' 0 : aucun',
                    'A chaque filtre cherche dans tous les rapports, page après page')
  FROM unnest(ARRAY['p_statut => ''a_terminer''', 'p_statut => ''complement_ajoute''', 'p_classe => ''Classe Deux''', 'p_classe => ''Classe Trois''']) WITH ORDINALITY z(q, o);
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.lire(format('SELECT public.controleur_rapports_page(p_depuis => %L)', (SELECT debut FROM v WHERE n = 7))) -> 'lignes'), pg_temp.serie(1, 7), 'A depuis un instant, lui compris');
SELECT pg_temp.egal(string_agg(coalesce(pg_temp.rangs(x -> 'lignes'), 'aucun') || ' sur ' || (x ->> 'total'), ', ' ORDER BY n), '33 sur 1, aucun sur 0', 'A le seul rapport d''une séance ; rien pour celle d''un autre')
  FROM v, LATERAL pg_temp.lire(format('SELECT public.controleur_rapports_page(p_seance => %L)', seance)) x WHERE n IN (33, 46);
SELECT pg_temp.egal(coalesce(pg_temp.lire('SELECT public.controleur_rapports_page(p_statut => ''a_terminer'', p_taille => 5)') ->> 'suivant', 'aucune'), 'aucune', 'A une dernière page pleine n''annonce pas de suite');
SELECT pg_temp.egal((SELECT concat_ws(' | ', x ->> 'eleve', x #>> '{observation,texte}', (SELECT string_agg(coalesce(c ->> 'auteur', 'soi'), ' ' ORDER BY o) FROM jsonb_array_elements(x -> 'complements') WITH ORDINALITY l(c, o)))
                       FROM jsonb_array_elements(pg_temp.lire('SELECT public.controleur_rapports_page()') -> 'lignes') x WHERE x #>> '{faits,rang}' = '6'),
                    'Yasmine ' || (SELECT upper(left(last_name, 1)) || '.' FROM public.profiles WHERE id = pg_temp.i('e')) || ' | Texte 6 | soi Administration', 'A le prénom et l''initiale de l''élève, le texte, et qui a ajouté chaque complément');

-- B. Les fils.
SELECT pg_temp.egal(pg_temp.pages('SELECT public.controleur_fils_page(%L)') ->> 1, '20 20 5', 'B vingt à la fois');
SELECT pg_temp.egal(pg_temp.rangs(pg_temp.pages('SELECT public.controleur_fils_page(%L)') -> 0), pg_temp.serie(1, 45), 'B le dernier message d''abord, une seule fois chacun');
SELECT pg_temp.egal((SELECT jsonb_agg(x ORDER BY x ->> 'id')::text FROM jsonb_array_elements(pg_temp.pages('SELECT public.controleur_fils_page(%L, 7)') -> 0) x),
                    (SELECT jsonb_agg(x - 'messages' || jsonb_build_object('dernier_message_le', x #> '{messages,-1,date}') ORDER BY x ->> 'id')::text FROM jsonb_array_elements(pg_temp.lire('SELECT public.controleur_lister_fils()')) x),
                    'B les mêmes fils que l''ancienne lecture, avec la date du dernier message et sans les messages');
SELECT pg_temp.egal((SELECT (x ->> 'total') || ' ' || (x ->> 'taille') FROM pg_temp.lire('SELECT public.controleur_fils_page()') x), '45 20', 'B le total');
CREATE FUNCTION pg_temp.message_entre_deux() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_1 jsonb; v_2 jsonb;
BEGIN
  v_1 := pg_temp.lire('SELECT public.controleur_fils_page(NULL, 3)');
  INSERT INTO public.mission_messages (fil_id, auteur_id, cle_client, texte, cree_le) SELECT fil, pg_temp.i('d'), gen_random_uuid(), 'Réponse', now() FROM v WHERE n = 3;
  v_2 := pg_temp.lire(format('SELECT public.controleur_fils_page(%L, 3)', v_1 ->> 'suivant'));
  RAISE EXCEPTION USING ERRCODE = 'P0099', MESSAGE = pg_temp.rangs(v_2 -> 'lignes') || ' puis ' || pg_temp.rangs(pg_temp.lire('SELECT public.controleur_fils_page(NULL, 3)') -> 'lignes');
EXCEPTION WHEN SQLSTATE 'P0099' THEN RETURN SQLERRM; END $$;
SELECT pg_temp.egal(pg_temp.message_entre_deux(), '4 5 6 puis 3 1 2', 'B un message reçu entre deux pages : son fil passe en tête, aucun autre ne se perd');

-- C. Les droits.
CREATE TEMP VIEW appels AS SELECT * FROM (VALUES (1, 'SELECT public.controleur_rapports_page(p_curseur => %L)'), (2, 'SELECT public.controleur_fils_page(%L)')) a(rang, appel);
SELECT pg_temp.egal(string_agg(pg_temp.rangs(pg_temp.lire(format(appel, NULL), 'b') -> 'lignes'), ' ; ' ORDER BY rang), '46 47 ; 46 47', 'C un contrôleur ne lit que les siens, dans les classes de sa capacité') FROM appels;
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, NULL), 'd', 'admin') ->> 'total', ' ' ORDER BY rang), '51 50', 'C la direction lit tout') FROM appels;
SELECT pg_temp.egal(string_agg(q || ' ' || (SELECT string_agg(DISTINCT pg_temp.lire(format(appel, NULL), q, r, a) #>> '{}', ' ') FROM appels), ', ' ORDER BY o),
                    'a 42501, a 42501, d 42501, c 42501, s 42501, p 42501, m 42501, e 42501, personne 42501', 'C ni sans la seconde étape, ni sans capacité, ni suspendu, ni un autre rôle')
  FROM (VALUES (1, 'a', 'controller', 'aal1'), (2, 'a', 'controller', NULL), (3, 'd', 'admin', 'aal1'), (4, 'c', 'controller', 'aal2'), (5, 's', 'controller', 'aal2'),
               (6, 'p', 'teacher', 'aal2'), (7, 'm', 'guardian', 'aal2'), (8, 'e', 'student', 'aal2'), (9, 'personne', 'controller', 'aal2')) x(o, q, r, a);

-- D. Le journal d'accès.
CREATE FUNCTION pg_temp.journal() RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(x.action || ' ' || x.n, ', ' ORDER BY x.action), 'rien') FROM (SELECT action, count(*) AS n FROM public.audit_logs WHERE actor = pg_temp.i('b') AND action LIKE 'b12_lire%' GROUP BY action) x $$;
SELECT pg_temp.egal(pg_temp.journal(), 'b12_lire_fils 1, b12_lire_rapports 1', 'D une ligne par lecture');
SELECT pg_temp.egal((SELECT string_agg(pg_temp.lire(format(appel, NULL), 'b', 'controller', 'aal1') #>> '{}', ' ') FROM appels) || ' ' || pg_temp.journal(), '42501 42501 b12_lire_fils 1, b12_lire_rapports 1', 'D un refus n''est pas une lecture');

-- E. Refus et rejeu.
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, 'rien')) #>> '{}', ' '), '22023 22023', 'E curseur illisible') FROM appels;
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, private.ge_curseur_coder('0|2026-01-01', gen_random_uuid()))) #>> '{}', ' '), '22023 22023', 'E curseur venu d''une autre liste') FROM appels;
SELECT pg_temp.egal(pg_temp.lire('SELECT public.controleur_rapports_page(p_statut => ''autre'')') #>> '{}', '22023', 'E statut inconnu');
SELECT pg_temp.egal(string_agg((pg_temp.lire(format('SELECT public.controleur_rapports_page(p_taille => %s)', n)) ->> 'taille') || ' ' || (pg_temp.lire(format('SELECT public.controleur_fils_page(NULL, %s)', n)) ->> 'taille'), ' ' ORDER BY n),
                    '1 1 100 100', 'E une page a de 1 à 100 lignes') FROM unnest(ARRAY[0, 5000]) n;
SELECT pg_temp.egal((SELECT string_agg(r || ' ' || (SELECT string_agg(has_function_privilege(r, f, 'EXECUTE')::text, ' ' ORDER BY o) FROM unnest(ARRAY[
                       'public.controleur_rapports_page(timestamptz,text,text,uuid,text,integer)', 'public.controleur_fils_page(text,integer)', 'private.b12_exiger_lecture()']) WITH ORDINALITY z(f, o)), ', ' ORDER BY r)
                       FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r),
                    'anon false false false, authenticated true true false, service_role false false false', 'E un compte connecté seulement, et la garde à personne');
\ir ../migrations/20261226398980_controleur_par_pages.sql
SELECT pg_temp.egal(string_agg(pg_temp.lire(format(appel, NULL)) ->> 'total', ' '), '45 45', 'E rejouée') FROM appels;
ROLLBACK;
