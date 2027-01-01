-- JUZ-AMMA-OUVERT (24/12/2026) : migration 20261226280200, rejouee sur un Postgres
-- nu apres stub_auth.sql et toutes les migrations. A executer sur base jetable
-- seulement (le script finit par ROLLBACK).
--
--   1. rejouer la migration ne change rien ; private.coran_id() est celui d'avant ;
--   2. une famille a jour voit les cinq livres ;
--   3. suspendue pour impaye, elle garde tous ses livres (01/01/2027, 20261226401900) :
--      l'eleve et son tuteur, par la fonction du lecteur et par la RLS ;
--   4. ferme par la direction, Juz 'Amma est ferme a tous ;
--   5. l'age compte toujours ;
--   6. un anonyme ne voit rien.
BEGIN;

CREATE FUNCTION pg_temp.empreintes() RETURNS text
LANGUAGE sql AS $$
  SELECT md5(pg_get_functiondef('private.n4_ressource_lisible(uuid)'::regprocedure)) || ' '
      || (SELECT md5(pg_get_expr(p.polqual, p.polrelid)) FROM pg_policy p
           WHERE p.polname = 'library_resource_lecture' AND p.polrelid = 'public.library_resource'::regclass)
$$;
SELECT set_config('juz.avant', pg_temp.empreintes(), true);
\ir ../migrations/20261226280200_juz_amma_ouvert.sql
DO $rejouer$
BEGIN
  IF pg_temp.empreintes() <> current_setting('juz.avant') THEN
    RAISE EXCEPTION 'JUZ ROUGE : rejouer la migration change quelque chose';
  END IF;
  IF private.coran_id() <> 'c0a4a000-0000-4000-8000-0000000c0a4a'::uuid THEN
    RAISE EXCEPTION 'JUZ ROUGE : private.coran_id() a change';
  END IF;
END
$rejouer$;

CREATE FUNCTION pg_temp.qui(p_uid text, p_role text, p_foyer text DEFAULT NULL) RETURNS void
LANGUAGE sql AS $$
  SELECT set_config('request.jwt.claim.sub', p_uid, true),
         set_config('request.jwt.claims', jsonb_build_object('sub', p_uid,
           'app_metadata', jsonb_build_object('role', p_role, 'household_id', p_foyer))::text, true);
$$;
-- Le Coran (C) et les cinq livres (1 a 5), par la fonction du lecteur, puis par la RLS.
CREATE FUNCTION pg_temp.court(p_id text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_id = 'c0a4a000-0000-4000-8000-0000000c0a4a' THEN 'C'
              WHEN p_id LIKE 'c1a55e00-%' THEN right(p_id, 1) END
$$;
CREATE FUNCTION pg_temp.attendre(p_qui text, p_voulu text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_liste text; v_rls text;
BEGIN
  SELECT coalesce(string_agg(pg_temp.court(e ->> 'id'), '' ORDER BY ord), '') INTO v_liste
    FROM jsonb_array_elements(public.bibliotheque_catalogue_lecteur()) WITH ORDINALITY x(e, ord);
  SELECT coalesce(string_agg(pg_temp.court(r.id::text), '' ORDER BY pg_temp.court(r.id::text) = 'C' DESC, r.ordre), '') INTO v_rls
    FROM public.library_resource r WHERE pg_temp.court(r.id::text) IS NOT NULL;
  IF v_liste <> p_voulu OR v_rls <> p_voulu THEN
    RAISE EXCEPTION 'JUZ ROUGE : % voit % (RLS %), attendu %', p_qui, v_liste, v_rls, p_voulu;
  END IF;
END $$;

INSERT INTO auth.users (id, email) VALUES
  ('c1200000-0000-0000-0000-000000000001', 'juz-direction@example.test'),
  ('c1200000-0000-0000-0000-000000000002', 'juz-eleve@example.test'),
  ('c1200000-0000-0000-0000-000000000004', 'juz-tuteur@example.test'),
  ('c1200000-0000-0000-0000-000000000005', 'juz-enseignant@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('c12fffff-0000-0000-0000-000000000001', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('c1200000-0000-0000-0000-000000000001', 'JUZDIRECTION0001', 'admin', NULL, 'Direction', 'Juz', 'active', 'female'),
  ('c1200000-0000-0000-0000-000000000002', 'JUZELEVE0000002', 'student', 'c12fffff-0000-0000-0000-000000000001', 'Nour', 'Juz', 'active', NULL),
  ('c1200000-0000-0000-0000-000000000004', 'JUZTUTEUR000004', 'guardian', 'c12fffff-0000-0000-0000-000000000001', 'Tuteur', 'Juz', 'active', NULL),
  ('c1200000-0000-0000-0000-000000000005', 'JUZENSEIGN00005', 'teacher', NULL, 'Enseignant', 'Juz', 'provisional_active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, cohorte) VALUES
  ('c1200000-0000-0000-0000-000000000002', 'minor', 'child', 'enfant_6_9');
SELECT app_private.library_semer_livres_classe();
SELECT app_private.library_semer_coran();
UPDATE public.library_resource SET access_policy = 'inscrits' WHERE id::text LIKE 'c1a55e00-%';

-- 2. A jour.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000002', 'student', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve a jour', 'C12345');
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000004', 'guardian', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('le tuteur a jour', 'C12345');

-- 3. Suspendue pour impaye.
RESET ROLE;
SET LOCAL session_replication_role = replica;
INSERT INTO public.acces_suspensions_paiement (id, profile_id, facture_id, jour)
VALUES ('c1200000-0000-0000-0000-0000000000a1', 'c1200000-0000-0000-0000-000000000002',
        'c1200000-0000-0000-0000-0000000000f1', current_date);
SET LOCAL session_replication_role = origin;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000002', 'student', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve suspendu', 'C12345');
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000004', 'guardian', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('le tuteur de l''eleve suspendu', 'C12345');
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000005', 'teacher');
SELECT pg_temp.attendre('l''enseignant', 'C12345');

-- 4. Fermes par la direction.
RESET ROLE;
UPDATE public.library_resource SET access_policy = 'admin' WHERE id = 'c1a55e00-0000-4000-8000-000000000001';
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000002', 'student', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''eleve suspendu, Juz ''Amma ferme', 'C2345');
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000005', 'teacher');
SELECT pg_temp.attendre('l''enseignant, Juz ''Amma ferme', 'C2345');
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000001', 'admin');
SELECT pg_temp.attendre('la direction', 'C12345');

-- 5. L'age : reserve aux adultes, l'enfant ne le voit pas, meme avec l'exception.
RESET ROLE;
UPDATE public.library_resource
   SET access_policy = 'inscrits', tranches = ARRAY[(SELECT x FROM unnest(tranches) x WHERE x::text LIKE '%adulte%' LIMIT 1)]
 WHERE id = 'c1a55e00-0000-4000-8000-000000000001';
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui('c1200000-0000-0000-0000-000000000002', 'student', 'c12fffff-0000-0000-0000-000000000001');
SELECT pg_temp.attendre('l''enfant suspendu, Juz ''Amma pour adultes', 'C2345');

-- 6. Un anonyme.
RESET ROLE;
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '{}', true);
DO $anonyme$
BEGIN
  BEGIN
    IF (SELECT count(*) FROM public.library_resource) <> 0 THEN
      RAISE EXCEPTION 'JUZ ROUGE : un anonyme voit un document';
    END IF;
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$anonyme$;
RESET ROLE;

SELECT 'JUZ-AMMA-OUVERT : tous les scenarios sont verts' AS resultat;
ROLLBACK;
