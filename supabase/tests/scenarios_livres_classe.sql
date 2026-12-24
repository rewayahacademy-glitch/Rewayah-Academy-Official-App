-- SUPPORTS-BIBLIOTHEQUE (23/12/2026) : migrations 20261226280000 et
-- 20261226280100, rejouees sur un Postgres nu apres stub_auth.sql et toutes les
-- migrations. A executer sur base jetable seulement (le script finit par
-- ROLLBACK).
--
--   1. semer : cinq livres, publies, fermes ; semer deux fois ne change rien ;
--      sans compte de direction, rien n'est seme et rien n'echoue ;
--   2. ferme, un livre n'est vu que de la direction, par la fonction du lecteur
--      et par la RLS ;
--   3. la direction ouvre un livre depuis sa fiche : les autres restent fermes ;
--      elle le referme ;
--   4. la seconde migration ouvre les livres encore fermes, et ne touche ni un
--      livre archive, ni un livre confie a des classes ;
--   5. ouverts, l'enseignant, l'eleve et son foyer les voient dans l'ordre, apres
--      le Coran ; un anonyme jamais ;
--   6. la page de la Classe se retient avec la version que l'application envoie ;
--   7. aucun role de l'application ne peut semer.
BEGIN;

CREATE FUNCTION pg_temp.qui(p_uid text, p_role text, p_foyer text DEFAULT NULL) RETURNS void
LANGUAGE sql AS $$
  SELECT set_config('request.jwt.claim.sub', p_uid, true),
         set_config('request.jwt.claims', jsonb_build_object('sub', p_uid,
           'app_metadata', jsonb_build_object('role', p_role, 'household_id', p_foyer))::text, true);
$$;
-- Les livres de classe que la personne connectee voit, par la fonction du lecteur.
CREATE FUNCTION pg_temp.livres() RETURNS text
LANGUAGE sql AS $$
  SELECT coalesce(string_agg(right(e ->> 'id', 1), '' ORDER BY ord), '')
    FROM jsonb_array_elements(public.bibliotheque_catalogue_lecteur()) WITH ORDINALITY x(e, ord)
   WHERE (e ->> 'id') LIKE 'c1a55e00-%'
$$;
-- Les memes, par la RLS.
CREATE FUNCTION pg_temp.livres_rls() RETURNS text
LANGUAGE sql AS $$
  SELECT coalesce(string_agg(right(r.id::text, 1), '' ORDER BY r.ordre), '')
    FROM public.library_resource r WHERE r.id::text LIKE 'c1a55e00-%'
$$;
CREATE FUNCTION pg_temp.attendre(p_qui text, p_voulu text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF pg_temp.livres() <> p_voulu OR pg_temp.livres_rls() <> p_voulu THEN
    RAISE EXCEPTION 'LIVRES ROUGE : % voit % (RLS %), attendu %',
      p_qui, pg_temp.livres(), pg_temp.livres_rls(), p_voulu;
  END IF;
END $$;

-- ---------------------------------------------------------------------------
-- 1. Semer
-- ---------------------------------------------------------------------------
DO $sans_direction$
BEGIN
  IF EXISTS (SELECT 1 FROM public.profiles WHERE role::text = 'admin' AND account_status::text = 'active') THEN
    RETURN;
  END IF;
  IF app_private.library_semer_livres_classe() <> 0
     OR EXISTS (SELECT 1 FROM public.library_resource WHERE id::text LIKE 'c1a55e00-%') THEN
    RAISE EXCEPTION 'LIVRES ROUGE : seme sans compte de direction';
  END IF;
END
$sans_direction$;

INSERT INTO auth.users (id, email) VALUES
  ('c1100000-0000-0000-0000-000000000001', 'livres-direction@example.test'),
  ('c1100000-0000-0000-0000-000000000002', 'livres-eleve@example.test'),
  ('c1100000-0000-0000-0000-000000000004', 'livres-tuteur@example.test'),
  ('c1100000-0000-0000-0000-000000000005', 'livres-enseignant@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('c11fffff-0000-0000-0000-000000000001', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('c1100000-0000-0000-0000-000000000001', 'LIVDIRECTION0001', 'admin', NULL, 'Direction', 'Livres', 'active', 'female'),
  ('c1100000-0000-0000-0000-000000000002', 'LIVELEVE0000002', 'student', 'c11fffff-0000-0000-0000-000000000001', 'Nour', 'Livres', 'active', NULL),
  ('c1100000-0000-0000-0000-000000000004', 'LIVTUTEUR000004', 'guardian', 'c11fffff-0000-0000-0000-000000000001', 'Tuteur', 'Livres', 'active', NULL),
  ('c1100000-0000-0000-0000-000000000005', 'LIVENSEIGN00005', 'teacher', NULL, 'Enseignant', 'Livres', 'provisional_active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, cohorte) VALUES
  ('c1100000-0000-0000-0000-000000000002', 'minor', 'child', 'enfant_6_9');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES
  ('c1100000-0000-0000-0000-000000000021', 'c1100000-0000-0000-0000-000000000005', 'enfant', 5, 'Classe des livres', 1, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('c1100000-0000-0000-0000-000000000021', 'c1100000-0000-0000-0000-000000000002');

DO $semer$
DECLARE v_n integer; v_versions text;
BEGIN
  v_n := app_private.library_semer_livres_classe();
  IF v_n <> 5 THEN RAISE EXCEPTION 'LIVRES ROUGE : % livres semes, 5 attendus', v_n; END IF;
  SELECT string_agg(current_version_id::text, ',' ORDER BY id) INTO v_versions
    FROM public.library_resource WHERE id::text LIKE 'c1a55e00-%';
  IF app_private.library_semer_livres_classe() <> 0
     OR (SELECT string_agg(current_version_id::text, ',' ORDER BY id) FROM public.library_resource
          WHERE id::text LIKE 'c1a55e00-%') IS DISTINCT FROM v_versions THEN
    RAISE EXCEPTION 'LIVRES ROUGE : semer deux fois change quelque chose';
  END IF;
  IF (SELECT count(*) FROM public.library_resource r
        JOIN public.resource_version v ON v.id = r.current_version_id
        JOIN public.library_version_rights d ON d.resource_version_id = v.id
       WHERE r.id::text LIKE 'c1a55e00-%' AND r.access_policy::text = 'admin' AND r.archived_at IS NULL
         AND r.resource_type::text = 'lesson' AND r.rayon = 'cours'
         AND r.ordre = right(r.id::text, 1)::integer
         AND cardinality(r.tranches) = 4
         AND v.statut = 'publiee' AND v.empreinte IS NULL AND v.download_asset_id IS NULL
         AND d.approuve AND d.usages = ARRAY['application', 'classe']) <> 5 THEN
    RAISE EXCEPTION 'LIVRES ROUGE : un livre est mal seme';
  END IF;
  IF (SELECT string_agg(title, ' | ' ORDER BY ordre) FROM public.library_resource WHERE id::text LIKE 'c1a55e00-%')
     <> 'Juz ''Amma en grands mots | Apprendre à lire | Les ablutions | La prière | Les invocations quotidiennes' THEN
    RAISE EXCEPTION 'LIVRES ROUGE : les titres ne sont pas ceux des couvertures';
  END IF;
END
$semer$;

-- ---------------------------------------------------------------------------
-- 2. Fermes : la direction seule
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000001', 'admin');
SELECT pg_temp.attendre('la direction (fermes)', '12345');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000005', 'teacher');
SELECT pg_temp.attendre('l''enseignant (fermes)', '');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000002', 'student', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve (fermes)', '');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000004', 'guardian', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('le tuteur (fermes)', '');
DO $par_id$
BEGIN
  IF public.bibliotheque_catalogue_lecteur('{"id":"c1a55e00-0000-4000-8000-000000000004"}') <> '[]'::jsonb THEN
    RAISE EXCEPTION 'LIVRES ROUGE : un livre ferme est rendu a qui connait son identifiant';
  END IF;
END
$par_id$;

-- ---------------------------------------------------------------------------
-- 3. La direction ouvre un livre depuis sa fiche, puis le referme
-- ---------------------------------------------------------------------------
CREATE FUNCTION pg_temp.visibilite(p_id uuid, p_v text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_revision integer; v jsonb;
BEGIN
  SELECT (public.library_get_detail(p_id) ->> 'revision')::integer INTO v_revision;
  v := public.library_mettre_a_jour(p_id, jsonb_build_object('visibilite', p_v), v_revision);
  IF v ->> 'resultat' <> 'EcritureFaite' THEN
    RAISE EXCEPTION 'LIVRES ROUGE : visibilite % refusee : %', p_v, v;
  END IF;
END $$;
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000001', 'admin');
SELECT pg_temp.visibilite('c1a55e00-0000-4000-8000-000000000004', 'inscrits');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000002', 'student', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve (la priere ouverte)', '4');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000001', 'admin');
SELECT pg_temp.visibilite('c1a55e00-0000-4000-8000-000000000004', 'admin');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000002', 'student', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve (la priere refermee)', '');
-- Un enseignant ne l'ouvre pas lui-meme.
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000005', 'teacher');
DO $enseignant$
BEGIN
  BEGIN
    PERFORM public.library_mettre_a_jour('c1a55e00-0000-4000-8000-000000000004', '{"visibilite":"inscrits"}', 1);
    RAISE EXCEPTION 'LIVRES ROUGE : un enseignant ouvre un livre';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$enseignant$;
RESET ROLE;

-- ---------------------------------------------------------------------------
-- 4. Ouvrir les livres encore fermes (le corps de 20261226280100)
-- ---------------------------------------------------------------------------
UPDATE public.library_resource SET access_policy = 'groupe_assigne'
 WHERE id = 'c1a55e00-0000-4000-8000-000000000003';
UPDATE public.library_resource SET archived_at = now()
 WHERE id = 'c1a55e00-0000-4000-8000-000000000005';
\ir ../migrations/20261226280100_livres_de_classe_ouverts.sql
DO $ouverts$
BEGIN
  IF (SELECT string_agg(access_policy::text, ',' ORDER BY ordre) FROM public.library_resource WHERE id::text LIKE 'c1a55e00-%')
     <> 'inscrits,inscrits,groupe_assigne,inscrits,admin' THEN
    RAISE EXCEPTION 'LIVRES ROUGE : ouverture %', (SELECT string_agg(access_policy::text, ',' ORDER BY ordre)
      FROM public.library_resource WHERE id::text LIKE 'c1a55e00-%');
  END IF;
END
$ouverts$;
UPDATE public.library_resource SET access_policy = 'admin', archived_at = NULL
 WHERE id IN ('c1a55e00-0000-4000-8000-000000000003', 'c1a55e00-0000-4000-8000-000000000005');
\ir ../migrations/20261226280100_livres_de_classe_ouverts.sql

-- ---------------------------------------------------------------------------
-- 5. Ouverts : les quatre roles de la classe
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000005', 'teacher');
SELECT pg_temp.attendre('l''enseignant', '12345');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000002', 'student', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve', '12345');
SELECT pg_temp.qui('c1100000-0000-0000-0000-000000000004', 'guardian', 'c11fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('le tuteur', '12345');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '{}', true);
DO $anonyme$
BEGIN
  BEGIN
    PERFORM public.bibliotheque_catalogue_lecteur();
    RAISE EXCEPTION 'LIVRES ROUGE : un anonyme lit la Bibliotheque';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$anonyme$;
RESET ROLE;

-- ---------------------------------------------------------------------------
-- 6. La page de la Classe se retient avec la version que l'application envoie
-- ---------------------------------------------------------------------------
INSERT INTO public.classe_position_support
  (groupe_id, support, version, page, pages, session_id, presentee_par)
SELECT 'c1100000-0000-0000-0000-000000000021', 'c1a55e00-0000-4000-8000-000000000002',
       'adolescents-f-lecture-519659b13baf', 142, 389, s.id, 'c1100000-0000-0000-0000-000000000005'
  FROM public.sessions s LIMIT 1;

-- ---------------------------------------------------------------------------
-- 7. Aucun role de l'application ne seme
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF has_function_privilege(v_role, 'app_private.library_semer_livres_classe()', 'EXECUTE') THEN
      RAISE EXCEPTION 'LIVRES ROUGE : % peut semer les livres', v_role;
    END IF;
  END LOOP;
END
$droits$;

SELECT 'SUPPORTS-BIBLIOTHEQUE : livres de classe, tous les scenarios sont verts' AS resultat;
ROLLBACK;
