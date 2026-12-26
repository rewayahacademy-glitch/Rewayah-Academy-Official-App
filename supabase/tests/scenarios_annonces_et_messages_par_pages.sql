-- Les annonces d'une classe et les messages de l'académie se lisent page par page (migration 20261226398955).
--  Classe c1 (enseignante p, élèves e1 et ad), classe c2 (enseignante p, aucun de ces élèves). Mère m de e1 et e2, autre mère q,
--  adulte ad.
--  A. Annonces : 1. trois à la fois, les mêmes que l'ancienne lecture, dans l'ordre, y compris deux annonces de la même heure au bord
--     d'une page ; ni celle de demain, ni celle d'une autre classe, ni celle de toute l'académie ; 2. les mêmes personnes qu'avant :
--     famille, adulte, enseignante, direction ; refusé : autre famille, autre enseignante ; 3. « lue » et « peut publier ».
--  B. Messages : 1. trois à la fois, au-delà des 20 d'avant, les mêmes que la vue ; 2. chacun les siens : un enfant à la fois pour la
--     mère, les siens pour l'adulte, rien pour l'enfant ni pour une autre famille ; sans élève nommé, jamais ceux de ses enfants ;
--     3. les cinq champs d'un message, jamais la note interne de l'enseignant, ni par cette lecture ni dans la table.
--  C. Refus : curseur illisible, sans personne, anon et service_role ; la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated;
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;
INSERT INTO ids SELECT 'p', pg_temp.mk_ens('female', ARRAY['francais'], 'Une');
INSERT INTO ids SELECT 'p2', pg_temp.mk_ens('female', ARRAY['francais'], 'Deux');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Mariam', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'ad', pg_temp.mk_eleve('Salma', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
INSERT INTO ids SELECT x, gen_random_uuid() FROM unnest(ARRAY['m', 'q', 'd', 'fm', 'fq', 'c1', 'c2']) x;

SET LOCAL session_replication_role = 'replica';
SELECT pg_temp.mk_user(pg_temp.i(x)) FROM unnest(ARRAY['m', 'q', 'd']) x;
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES
  (pg_temp.i('fm'), pg_temp.i('m'), 'Europe/Paris'), (pg_temp.i('fq'), pg_temp.i('q'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status)
  SELECT pg_temp.i(x.c), 'FXA' || pg_temp.alea(13), x.r::public.app_role, pg_temp.i(x.f), x.c, 'Fixture', 'active'
    FROM (VALUES ('m', 'guardian', 'fm'), ('q', 'guardian', 'fq'), ('d', 'admin', NULL)) x(c, r, f);
UPDATE public.profiles SET household_id = pg_temp.i('fm') WHERE id IN (pg_temp.i('e1'), pg_temp.i('e2'));
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.i('c1'), pg_temp.i('p'), 'adulte', 6, 'Classe Une', 1, 18, 'Europe/Paris'),
  (pg_temp.i('c2'), pg_temp.i('p'), 'enfant', 5, 'Classe Deux', 2, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
  (pg_temp.i('c1'), pg_temp.i('e1'), now() - interval '90 days'), (pg_temp.i('c1'), pg_temp.i('ad'), now() - interval '90 days');

-- Huit annonces pour c1 : a3 et a4 à la même heure, au bord de la première page ; a9 est pour demain.
CREATE TEMP TABLE a AS SELECT n, gen_random_uuid() AS id FROM generate_series(1, 11) n;
GRANT SELECT ON a TO authenticated;
INSERT INTO public.com_annonces (id, auteur_id, audience, groupe_id, titre, texte, diffusee_le, programmee, cle_idempotence)
  SELECT a.id, pg_temp.i('p'), CASE WHEN n = 11 THEN 'toutes' ELSE 'classe' END,
         CASE WHEN n = 10 THEN pg_temp.i('c2') WHEN n < 10 THEN pg_temp.i('c1') END, 'Annonce ' || n, 'Texte ' || n,
         CASE n WHEN 9 THEN now() + interval '1 day' WHEN 4 THEN now() - interval '3 days' ELSE now() - n * interval '1 day' END,
         n = 9, gen_random_uuid()
    FROM a;
INSERT INTO public.com_annonce_lectures (annonce_id, profile_id) SELECT id, pg_temp.i('m') FROM a WHERE n = 2;

-- Vingt-cinq messages transmis sur e1, deux sur e2, quatre sur ad ; un message écrit mais pas transmis sur e1.
CREATE TEMP TABLE s AS
  SELECT 'e1' AS eleve, n, gen_random_uuid() AS id FROM generate_series(1, 26) n
  UNION ALL SELECT 'e2', n, gen_random_uuid() FROM generate_series(1, 2) n
  UNION ALL SELECT 'ad', n, gen_random_uuid() FROM generate_series(1, 4) n;
GRANT SELECT ON s TO authenticated;
INSERT INTO public.student_concern (id, categorie, groupe_id, student_id, teacher_id, internal_details, family_summary, statut,
                                    transmis_le, transmis_a)
  SELECT s.id, 'pedagogique', pg_temp.i('c1'), pg_temp.i(s.eleve), pg_temp.i('p'), 'NOTE INTERNE', 'Message ' || s.eleve || ' ' || s.n,
         (CASE WHEN s.eleve = 'e1' AND s.n = 26 THEN 'ouvert' ELSE 'transmis' END)::public.concern_status,
         CASE WHEN NOT (s.eleve = 'e1' AND s.n = 26) THEN now() - (CASE s.n WHEN 4 THEN 3 ELSE s.n END) * interval '2 days' END,
         (CASE s.eleve WHEN 'ad' THEN 'eleve_adulte' ELSE 'tuteur_du_mineur' END)::public.concern_target
    FROM s;
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.qui(p_qui text, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('sub', pg_temp.i(p_qui), 'aal', 'aal2', 'session_id', pg_temp.i(p_qui), 'app_metadata',
                    json_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.i(p_qui))))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('test.uid', coalesce(pg_temp.i(p_qui)::text, ''), true);
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.egal(p text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION 'ROUGE : % (lu « % », attendu « % »)', p_label, p, p_attendu; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Un appel avec les droits de la personne ; un refus rend son code.
CREATE FUNCTION pg_temp.lire(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN to_jsonb(SQLSTATE); END $$;
-- Toutes les pages, « 1 2 3 | 4 5 6 | … », d'après le titre ou le message.
CREATE FUNCTION pg_temp.pages(p_qui text, p_role text, p_appel text, p_champ text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_curseur text; v_texte text := '';
BEGIN
  LOOP
    v := pg_temp.lire(p_qui, p_role, format(p_appel, v_curseur));
    IF jsonb_typeof(v) <> 'object' THEN RETURN v #>> '{}'; END IF;
    v_texte := v_texte || coalesce((SELECT string_agg(substring(l.x ->> p_champ FROM '\d+$'), ' ' ORDER BY l.rang)
                                      FROM jsonb_array_elements(v -> 'lignes') WITH ORDINALITY l(x, rang)), '');
    v_curseur := v ->> 'suivant';
    EXIT WHEN v_curseur IS NULL;
    v_texte := v_texte || ' | ';
  END LOOP;
  RETURN v_texte;
END $$;
CREATE FUNCTION pg_temp.annonces(p_qui text, p_role text, p_classe text DEFAULT 'c1') RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.pages(p_qui, p_role, format('SELECT public.com_annonces_classe_page(%L, %%L)', pg_temp.i(p_classe)), 'titre') $$;
CREATE FUNCTION pg_temp.messages(p_qui text, p_role text, p_eleve text DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.pages(p_qui, p_role, format('SELECT public.messages_academie_page(%L::uuid, %%L)', pg_temp.i(p_eleve)), 'family_summary') $$;

-- A1. Les pages.
CREATE FUNCTION pg_temp.sans_ordre_egal(p text) RETURNS text LANGUAGE sql AS $$ SELECT replace(replace(p, '4 | 3', '3 | 4'), '4 3', '3 4') $$;
SELECT pg_temp.egal(pg_temp.sans_ordre_egal(pg_temp.annonces('m', 'guardian')), '1 2 3 | 4 5 6 | 7 8', 'A1 trois à la fois, la plus récente d''abord');
SELECT pg_temp.egal(replace(pg_temp.annonces('m', 'guardian'), ' | ', ' '),
                    (SELECT string_agg(substring(x ->> 'titre' FROM '\d+$'), ' ' ORDER BY rang)
                       FROM jsonb_array_elements(pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_de_classe(%L)', pg_temp.i('c1'))) -> 'annonces')
                            WITH ORDINALITY l(x, rang)), 'A1 les mêmes annonces que l''ancienne lecture');
SELECT pg_temp.egal((SELECT (x ->> 'total') || ' ' || (x ->> 'taille') FROM pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_classe_page(%L)', pg_temp.i('c1'))) x),
                    '8 3', 'A1 le total est celui de la classe');
SELECT pg_temp.egal(coalesce(pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_classe_page(%L, NULL, 8)', pg_temp.i('c1'))) ->> 'suivant', 'aucune'),
                    'aucune', 'A1 une dernière page pleine n''annonce pas de suite');
SELECT pg_temp.egal((SELECT jsonb_agg(x -> 'lignes' -> 0 ORDER BY 1)::text FROM pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_classe_page(%L)', pg_temp.i('c1'))) x),
                    (SELECT jsonb_agg(x -> 'annonces' -> 0)::text FROM pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_de_classe(%L)', pg_temp.i('c1'))) x),
                    'A1 une ligne porte les mêmes mots qu''avant');
-- A2. Qui lit.
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.annonces(q, r) = pg_temp.annonces('m', 'guardian')), ', ' ORDER BY q), 'ad true, d true, p true',
                    'A2 l''adulte, la direction et l''enseignante lisent comme la famille')
  FROM (VALUES ('ad', 'student'), ('d', 'admin'), ('p', 'teacher')) x(q, r);
SELECT pg_temp.egal(string_agg(q || ' ' || pg_temp.annonces(q, r, c), ', ' ORDER BY q, c), 'm 42501, p2 42501, q 42501', 'A2 refusé : une autre classe, une autre enseignante, une autre famille')
  FROM (VALUES ('q', 'guardian', 'c1'), ('p2', 'teacher', 'c1'), ('m', 'guardian', 'c2')) x(q, r, c);
-- A3. Lue, et publier.
SELECT pg_temp.egal((SELECT string_agg(l ->> 'lue', ' ' ORDER BY rang) FROM jsonb_array_elements(
                       pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_classe_page(%L)', pg_temp.i('c1'))) -> 'lignes') WITH ORDINALITY z(l, rang)),
                    'false true false', 'A3 « lue » est celle de la personne');
SELECT pg_temp.egal(string_agg(q || ' ' || (pg_temp.lire(q, r, format('SELECT public.com_annonces_classe_page(%L)', pg_temp.i('c1'))) ->> 'peut_publier'), ', ' ORDER BY q),
                    'm false, p true', 'A3 seule l''enseignante de la classe peut y publier')
  FROM (VALUES ('m', 'guardian'), ('p', 'teacher')) x(q, r);

-- B1. Les messages.
SELECT pg_temp.egal(pg_temp.sans_ordre_egal(pg_temp.messages('m', 'guardian', 'e1')),
                    '1 2 3 | 4 5 6 | 7 8 9 | 10 11 12 | 13 14 15 | 16 17 18 | 19 20 21 | 22 23 24 | 25', 'B1 trois à la fois, au-delà de vingt, sans celui qui n''est pas transmis');
CREATE FUNCTION pg_temp.vue(p_qui text, p_role text, p_eleve text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  v := (SELECT string_agg(substring(c.family_summary FROM '\d+$'), ' ' ORDER BY c.transmis_le DESC, c.id DESC)
          FROM public.concern_famille_v c WHERE p_eleve IS NULL OR c.student_id = pg_temp.i(p_eleve));
  RESET ROLE;
  RETURN v;
END $$;
SELECT pg_temp.egal(replace(pg_temp.messages('m', 'guardian', 'e1'), ' | ', ' '), pg_temp.vue('m', 'guardian', 'e1'), 'B1 les mêmes que la vue, dans l''ordre');
SELECT pg_temp.egal(pg_temp.lire('m', 'guardian', format('SELECT public.messages_academie_page(%L)', pg_temp.i('e1'))) ->> 'total', '25', 'B1 le total compte tous les messages');
SELECT pg_temp.egal(coalesce(pg_temp.lire('m', 'guardian', format('SELECT public.messages_academie_page(%L, NULL, 25)', pg_temp.i('e1'))) ->> 'suivant', 'aucune'),
                    'aucune', 'B1 une dernière page pleine n''annonce pas de suite');
-- B2. Chacun les siens.
SELECT pg_temp.egal(pg_temp.messages('m', 'guardian', 'e2'), '1 2', 'B2 un enfant à la fois');
SELECT pg_temp.egal(pg_temp.sans_ordre_egal(pg_temp.messages('ad', 'student')), '1 2 3 | 4', 'B2 l''adulte lit les siens');
SELECT pg_temp.egal(pg_temp.messages('m', 'guardian'), '', 'B2 sans élève nommé, la mère ne lit pas ceux de ses enfants sans leur nom');
SELECT pg_temp.egal(string_agg(q || ' « ' || pg_temp.messages(q, r, e) || ' »', ', ' ORDER BY q), 'd «  », e1 «  », p «  », q «  »', 'B2 ni l''enfant, ni une autre famille, ni l''enseignante, ni la direction par cette porte')
  FROM (VALUES ('e1', 'student', 'e1'), ('q', 'guardian', 'e1'), ('p', 'teacher', 'e1'), ('d', 'admin', 'e1')) x(q, r, e);
-- B3. Les cinq champs d'un message, et jamais la note interne, ni par cette lecture ni dans la table.
CREATE FUNCTION pg_temp.note_interne(p_qui text, p_role text) RETURNS text LANGUAGE sql AS $$
  SELECT (SELECT string_agg(DISTINCT k, ' ' ORDER BY k) FROM jsonb_array_elements(x -> 'lignes') l, jsonb_object_keys(l) k)
         || CASE WHEN x::text LIKE '%NOTE INTERNE%' THEN ', avec la note' ELSE '' END
    FROM pg_temp.lire(p_qui, p_role, format('SELECT public.messages_academie_page(%L, NULL, 100)', pg_temp.i(CASE p_qui WHEN 'm' THEN 'e1' ELSE p_qui END))) x $$;
SELECT pg_temp.egal(string_agg(DISTINCT pg_temp.note_interne(q, r), ' ; '), 'categorie family_summary id transmis_a transmis_le',
                    'B3 la mère et l''adulte lisent cinq champs, jamais la note interne')
  FROM (VALUES ('m', 'guardian'), ('ad', 'student')) x(q, r);
SELECT pg_temp.egal(string_agg(q || ' ' || pg_temp.lire(q, r, 'SELECT to_jsonb(count(*)) FROM public.student_concern'), ', ' ORDER BY q), 'ad 0, m 0',
                    'B3 la table des signalements ne leur rend aucune ligne')
  FROM (VALUES ('m', 'guardian'), ('ad', 'student')) x(q, r);

-- C. Refus et rejeu.
SELECT pg_temp.egal(pg_temp.lire('m', 'guardian', format('SELECT public.com_annonces_classe_page(%L, %L)', pg_temp.i('c1'), 'rien')) #>> '{}', '22023', 'C curseur illisible, annonces');
SELECT pg_temp.egal(pg_temp.lire('m', 'guardian', 'SELECT public.messages_academie_page(NULL, ''rien'')') #>> '{}', '22023', 'C curseur illisible, messages');
SELECT pg_temp.egal(pg_temp.lire('personne', 'guardian', 'SELECT public.messages_academie_page()') #>> '{}', '42501', 'C sans personne connectée');
SELECT pg_temp.egal((SELECT string_agg(r || ' ' || has_function_privilege(r, f, 'EXECUTE'), ', ' ORDER BY f, r)
                       FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r,
                            unnest(ARRAY['public.com_annonces_classe_page(uuid,text,integer)', 'public.messages_academie_page(uuid,text,integer)']) f),
                    'anon false, authenticated true, service_role false, anon false, authenticated true, service_role false', 'C un compte connecté, personne d''autre');
\ir ../migrations/20261226398955_annonces_et_messages_par_pages.sql
SELECT pg_temp.egal(pg_temp.sans_ordre_egal(pg_temp.annonces('m', 'guardian')), '1 2 3 | 4 5 6 | 7 8', 'C rejouée');
ROLLBACK;
