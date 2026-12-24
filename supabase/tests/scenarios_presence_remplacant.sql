-- Le remplaçant lit les prénoms et la présence de la séance qu'il a prise (migration 20261226320000).
--  1. avant la prise : aucune ligne ; après : les élèves de la séance, avec leur prénom et leur temps de présence ;
--  2. une autre séance du même titulaire reste fermée ;
--  3. un autre enseignant ne lit rien ; anon n'exécute pas la fonction ;
--  4. le titulaire lit comme avant ;
--  5. la séance confiée à un autre remplaçant : le premier ne lit plus rien ;
--  6. la migration se rejoue.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
BEGIN;
CREATE TEMP TABLE ids (cle text PRIMARY KEY, id uuid NOT NULL);
GRANT SELECT ON ids TO authenticated, anon;
INSERT INTO ids SELECT 'titulaire', pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
INSERT INTO ids SELECT 'remplacant', pg_temp.mk_ens('female', ARRAY['francais'], 'Remplacante');
INSERT INTO ids SELECT 'autre', pg_temp.mk_ens('female', ARRAY['francais'], 'Autre');
INSERT INTO ids SELECT 'e1', pg_temp.mk_eleve('Yasmine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
INSERT INTO ids SELECT 'e2', pg_temp.mk_eleve('Ilyes', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
INSERT INTO ids VALUES ('s1', gen_random_uuid()), ('s2', gen_random_uuid());
CREATE FUNCTION pg_temp.i(p text) RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT id FROM ids WHERE cle = p $$;

SET LOCAL session_replication_role = 'replica';
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status) VALUES
  (pg_temp.i('s1'), pg_temp.i('titulaire'), now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress'),
  (pg_temp.i('s2'), pg_temp.i('titulaire'), now() + interval '1 day', now() + interval '1 day 1 hour', 'planned');
INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT s.id, e.id, 'student' FROM ids s, ids e WHERE s.cle IN ('s1', 's2') AND e.cle IN ('e1', 'e2');
SET LOCAL session_replication_role = 'origin';

CREATE FUNCTION pg_temp.lit(p_qui text, p_seance text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.i(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', pg_temp.i(p_qui), 'app_metadata',
    json_build_object('role', 'teacher'))::text, true);
  PERFORM set_config('test.uid', pg_temp.i(p_qui)::text, true);
  SET LOCAL ROLE authenticated;
  SELECT string_agg(prenom || ':' || coalesce(presence_temps, '?'), ',' ORDER BY prenom) INTO v
    FROM public.presence_seance_v WHERE session_id = pg_temp.i(p_seance);
  RESET ROLE;
  RETURN coalesce(v, '');
END $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

SELECT pg_temp.vrai(pg_temp.lit('titulaire', 's1') LIKE 'Ilyes:%,Yasmine:%', '4 le titulaire lit ses eleves');
SELECT pg_temp.vrai(pg_temp.lit('remplacant', 's1') = '', '1 avant la prise, rien');

SET LOCAL session_replication_role = 'replica';
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
                                         acteur_id, cle_idempotence, cree_le)
VALUES (pg_temp.i('s1'), 'remplacement_pris', pg_temp.i('titulaire'), pg_temp.i('remplacant'), pg_temp.i('remplacant'),
        gen_random_uuid(), now() - interval '5 minutes');
SET LOCAL session_replication_role = 'origin';

SELECT pg_temp.vrai(pg_temp.lit('remplacant', 's1') = pg_temp.lit('titulaire', 's1')
                    AND pg_temp.lit('remplacant', 's1') LIKE 'Ilyes:%,Yasmine:%',
                    '1 apres la prise, les prenoms et la presence, comme le titulaire');
SELECT pg_temp.vrai(pg_temp.lit('remplacant', 's2') = '', '2 une autre seance du titulaire reste fermee');
SELECT pg_temp.vrai(pg_temp.lit('autre', 's1') = '', '3 un autre enseignant ne lit rien');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.seances_prises_en_remplacement()', 'EXECUTE'),
                    '3 anon n execute pas la fonction');

SET LOCAL session_replication_role = 'replica';
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
                                         acteur_id, cle_idempotence, cree_le)
VALUES (pg_temp.i('s1'), 'remplacement_designe_admin', pg_temp.i('titulaire'), pg_temp.i('autre'), pg_temp.i('autre'),
        gen_random_uuid(), now());
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.vrai(pg_temp.lit('remplacant', 's1') = '' AND pg_temp.lit('autre', 's1') <> '',
                    '5 la seance passee a un autre, le premier remplacant ne lit plus rien');

-- La vue a depuis une colonne de plus (20261226330000) : c'est la derniere definition qui se rejoue.
\ir ../migrations/20261226330000_retard_apres_la_seance.sql
SELECT pg_temp.vrai(pg_temp.lit('autre', 's1') <> '' AND pg_temp.lit('remplacant', 's1') = '',
                    '6 la migration se rejoue, les droits restent');
ROLLBACK;
