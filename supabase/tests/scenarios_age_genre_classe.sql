-- P6-AGE-GENRE-CLASSE : le genre de la classe (`genre`, `groupe_genre`) et son public
-- (`groupe_type_public`) lus par les quatre vues de l'enseignant et de la famille.
-- Une classe d'enfants, trois etats : filles, mixte, genre non determine. Une seance hors
-- classe n'a pas de genre. Donnees inventees, tout est annule a la fin.
\o /dev/null
BEGIN;
\ir _acl_photo.sql
GRANT SELECT ON public.mes_seances_v, public.mes_seances_enseignant_v, public.mes_groupes_v, public.mes_groupes_famille_v TO authenticated;

CREATE FUNCTION pg_temp.qui_foyer(p_id uuid, p_role text, p_foyer uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_build_object('role', p_role, 'household_id', p_foyer))::text;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'ROUGE : % (aucun refus)', p_label USING ERRCODE = 'P0001';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'ROUGE : % (code % au lieu de % : %)', p_label, SQLSTATE, p_code, SQLERRM;
    END IF;
  END;
  RAISE NOTICE 'OK %', p_label;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui_foyer(uuid, text, uuid), pg_temp.vrai(boolean, text),
  pg_temp.refus(text, text, text) TO authenticated, anon;

INSERT INTO auth.users(id, email) VALUES
 ('d1800000-0000-4000-8000-0000000000b1','ag-t1@test.invalid'),
 ('d1800000-0000-4000-8000-0000000000d1','ag-g1@test.invalid'),
 ('d1800000-0000-4000-8000-0000000000e1','ag-e1@test.invalid');
INSERT INTO public.households(id, timezone) VALUES
 ('d1800000-0000-4000-8000-0000000000f1','Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('d1800000-0000-4000-8000-0000000000b1','AG-ENS-0001','teacher',NULL,'Maryam','AG','provisional_active','female'),
 ('d1800000-0000-4000-8000-0000000000d1','AG-TUT-0001','guardian','d1800000-0000-4000-8000-0000000000f1','Amina','AG','active','female'),
 ('d1800000-0000-4000-8000-0000000000e1','AG-ELV-0001','student','d1800000-0000-4000-8000-0000000000f1','Yasmine','AG','active','female');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 ('d1800000-0000-4000-8000-0000000000e1','minor','child');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public) VALUES
 ('d1800000-0000-4000-8000-0000000000c1','d1800000-0000-4000-8000-0000000000b1','enfant',5,'An-Nour AG',1,9,'Europe/Paris','femmes');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 ('d1800000-0000-4000-8000-0000000000c1','d1800000-0000-4000-8000-0000000000e1');
DELETE FROM public.session_participants sp USING public.sessions s
 WHERE sp.session_id = s.id AND s.groupe_id = 'd1800000-0000-4000-8000-0000000000c1';
DELETE FROM public.sessions WHERE groupe_id = 'd1800000-0000-4000-8000-0000000000c1';
-- 503 : prevue, dans la classe ; 504 : prevue, hors classe.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
 ('d1800000-0000-4000-8000-000000000503','d1800000-0000-4000-8000-0000000000b1',
  now() + interval '2 days', now() + interval '2 days 45 minutes', 'planned',
  'd1800000-0000-4000-8000-0000000000c1'),
 ('d1800000-0000-4000-8000-000000000504','d1800000-0000-4000-8000-0000000000b1',
  now() + interval '3 days', now() + interval '3 days 45 minutes', 'planned', NULL);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT s.id, 'd1800000-0000-4000-8000-0000000000e1', 'student'
  FROM public.sessions s WHERE s.id IN ('d1800000-0000-4000-8000-000000000503','d1800000-0000-4000-8000-000000000504');

-- 1. Filles : les quatre vues disent « femmes » (le libelle garcons/filles vient du public).
SELECT pg_temp.qui_foyer('d1800000-0000-4000-8000-0000000000b1','teacher',NULL::uuid);
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT genre FROM public.mes_groupes_v) = 'femmes', 'enseignant : mes_groupes_v dit femmes');
SELECT pg_temp.vrai((SELECT groupe_genre FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000503') = 'femmes', 'enseignant : la seance dit femmes');
SELECT pg_temp.vrai((SELECT groupe_type_public FROM public.mes_seances_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000503') = 'enfant', 'enseignant : mes_seances_v dit enfant');
SELECT pg_temp.vrai((SELECT groupe_genre IS NULL FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000504'), 'enseignant : une seance hors classe n a pas de genre');
SELECT pg_temp.vrai((SELECT groupe_genre IS NULL AND groupe_type_public IS NULL FROM public.mes_seances_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000504'), 'mes_seances_v : hors classe, ni genre ni public');
RESET ROLE;
SELECT pg_temp.qui_foyer('d1800000-0000-4000-8000-0000000000d1','guardian','d1800000-0000-4000-8000-0000000000f1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT genre FROM public.mes_groupes_famille_v) = 'femmes', 'famille : mes_groupes_famille_v dit femmes');
SELECT pg_temp.vrai((SELECT groupe_genre FROM public.mes_seances_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000503') = 'femmes', 'famille : la seance dit femmes');
RESET ROLE;

-- 2. Mixte : le reglage explicite de la direction l'emporte sur genre_public.
UPDATE public.groupes SET mixte = true, genre_public = 'indetermine' WHERE id = 'd1800000-0000-4000-8000-0000000000c1';
SELECT pg_temp.qui_foyer('d1800000-0000-4000-8000-0000000000b1','teacher',NULL::uuid);
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT genre FROM public.mes_groupes_v) = 'mixte', 'mixte : mes_groupes_v');
SELECT pg_temp.vrai((SELECT groupe_genre FROM public.mes_seances_enseignant_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000503') = 'mixte', 'mixte : mes_seances_enseignant_v');
RESET ROLE;
SELECT pg_temp.qui_foyer('d1800000-0000-4000-8000-0000000000d1','guardian','d1800000-0000-4000-8000-0000000000f1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT genre FROM public.mes_groupes_famille_v) = 'mixte', 'mixte : mes_groupes_famille_v');
SELECT pg_temp.vrai((SELECT groupe_genre FROM public.mes_seances_v
  WHERE session_id = 'd1800000-0000-4000-8000-000000000503') = 'mixte', 'mixte : mes_seances_v');
RESET ROLE;

-- 3. Genre non determine : « indetermine », jamais NULL pour une vraie classe.
UPDATE public.groupes SET mixte = false, genre_public = NULL WHERE id = 'd1800000-0000-4000-8000-0000000000c1';
SELECT pg_temp.qui_foyer('d1800000-0000-4000-8000-0000000000d1','guardian','d1800000-0000-4000-8000-0000000000f1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT genre FROM public.mes_groupes_famille_v) = 'indetermine', 'non determine : indetermine');
RESET ROLE;

-- 4. Forme : les colonnes ajoutees sont les dernieres, options et droits gardes.
SELECT pg_temp.vrai((SELECT a.attname FROM pg_catalog.pg_attribute a
  WHERE a.attrelid = 'public.mes_groupes_v'::pg_catalog.regclass AND a.attnum > 0 AND NOT a.attisdropped
  ORDER BY a.attnum DESC LIMIT 1) = 'genre', 'mes_groupes_v : genre en derniere colonne');
SELECT pg_temp.vrai((SELECT a.attname FROM pg_catalog.pg_attribute a
  WHERE a.attrelid = 'public.mes_groupes_famille_v'::pg_catalog.regclass AND a.attnum > 0 AND NOT a.attisdropped
  ORDER BY a.attnum DESC LIMIT 1) = 'genre', 'mes_groupes_famille_v : genre en derniere colonne');
SELECT pg_temp.vrai((SELECT a.attname FROM pg_catalog.pg_attribute a
  WHERE a.attrelid = 'public.mes_seances_v'::pg_catalog.regclass AND a.attnum > 0 AND NOT a.attisdropped
  -- ELV-2-BIS (20261220400000) ajoute ensuite le motif d'une seance annulee.
  AND a.attname NOT IN ('motif_annulation', 'motif_annulation_code')
  -- 20261226340000 ajoute ensuite le remplacant qui donne la seance.
  AND a.attname NOT LIKE 'remplacant\_%'
  -- 20261226402500 ajoute ensuite l'absence annoncee de l'eleve.
  AND a.attname <> 'absence_annoncee'
  ORDER BY a.attnum DESC LIMIT 1) = 'groupe_genre', 'mes_seances_v : groupe_genre en derniere colonne');
SELECT pg_temp.vrai((SELECT a.attname FROM pg_catalog.pg_attribute a
  WHERE a.attrelid = 'public.mes_seances_enseignant_v'::pg_catalog.regclass AND a.attnum > 0 AND NOT a.attisdropped
  -- ELV-2-BIS (20261220400000) ajoute ensuite le motif d'une seance annulee ; H25 (20261220700000), l'etat de l'absence.
  AND a.attname NOT IN ('motif_annulation', 'motif_annulation_code', 'absence_etat')
  ORDER BY a.attnum DESC LIMIT 1) = 'groupe_genre', 'mes_seances_enseignant_v : groupe_genre en derniere colonne');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM pg_catalog.pg_class c
  WHERE c.oid IN ('public.mes_groupes_v'::pg_catalog.regclass, 'public.mes_groupes_famille_v'::pg_catalog.regclass,
                  'public.mes_seances_v'::pg_catalog.regclass, 'public.mes_seances_enseignant_v'::pg_catalog.regclass)
    AND coalesce(c.reloptions, '{}') @> ARRAY['security_barrier=true']) = 4, 'security_barrier garde sur les quatre vues');
SET LOCAL ROLE anon;
SELECT pg_temp.refus($$SELECT genre FROM public.mes_groupes_famille_v$$, '42501', 'anon : mes_groupes_famille_v refusee');
RESET ROLE;

ROLLBACK;
