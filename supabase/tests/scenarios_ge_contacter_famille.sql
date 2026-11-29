-- Scenarios d'acceptation de GE CONTACT-FAMILLE (20261210131000_ge_contacter_famille.sql).
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et TOUTES les migrations. Une transaction annulee a la fin.
-- Personnes fictives.

BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('9f000000-0000-0000-0000-000000000001', 'cf-admin@example.test'),
  ('9f000000-0000-0000-0000-000000000002', 'cf-associe@example.test'),
  ('9f000000-0000-0000-0000-000000000004', 'cf-tuteur@example.test'),
  ('9f000000-0000-0000-0000-000000000005', 'cf-enfant@example.test'),
  ('9f000000-0000-0000-0000-000000000008', NULL);
INSERT INTO public.households (id, timezone) VALUES
  ('9fffffff-0000-0000-0000-00000000000a', 'Europe/Paris'),
  ('9fffffff-0000-0000-0000-00000000000b', 'Europe/Paris'),
  ('9fffffff-0000-0000-0000-00000000000c', 'Europe/Paris'),
  ('9fffffff-0000-0000-0000-00000000000d', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('9f000000-0000-0000-0000-000000000001', 'CF-ADMIN-000001', 'admin', '9fffffff-0000-0000-0000-00000000000b', 'Nadia', 'Cherif', 'active', 'female'),
  ('9f000000-0000-0000-0000-000000000002', 'CF-ASSOC-000001', 'associe', '9fffffff-0000-0000-0000-00000000000b', 'Karim', 'Benali', 'active', 'male'),
  ('9f000000-0000-0000-0000-000000000004', 'CF-GUARD-000001', 'guardian', '9fffffff-0000-0000-0000-00000000000a', 'Aminata', 'Sarr', 'active', 'female'),
  ('9f000000-0000-0000-0000-000000000005', 'CF-STUD-000001', 'student', '9fffffff-0000-0000-0000-00000000000a', 'Yacine', 'Sarr', 'active', NULL),
  ('9f000000-0000-0000-0000-000000000008', 'CF-GUARD-000002', 'guardian', '9fffffff-0000-0000-0000-00000000000c', 'Awa', 'Ndiaye', 'active', 'female');
UPDATE public.households SET primary_guardian_id = '9f000000-0000-0000-0000-000000000004'
 WHERE id = '9fffffff-0000-0000-0000-00000000000a';
UPDATE public.households SET primary_guardian_id = '9f000000-0000-0000-0000-000000000008'
 WHERE id = '9fffffff-0000-0000-0000-00000000000c';
INSERT INTO public.student_profiles (profile_id, student_type) VALUES
  ('9f000000-0000-0000-0000-000000000005', 'minor');

CREATE FUNCTION pg_temp.moi(p_id uuid, p_role text) RETURNS void LANGUAGE sql AS $$
  SELECT set_config('test.uid', coalesce(p_id::text, ''), true),
         set_config('test.jwt', CASE WHEN p_id IS NULL THEN jsonb_build_object('role', p_role)::text
           ELSE jsonb_build_object('sub', p_id::text, 'role', 'authenticated',
                  'app_metadata', jsonb_build_object('role', p_role))::text END, true);
$$;
CREATE FUNCTION pg_temp.admin() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000001', 'admin') $$;
CREATE FUNCTION pg_temp.associe() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000002', 'associe') $$;

-- 0. Le geste est au catalogue, agent jamais ------------------------------------------------------------------
DO $c0$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.gestes_catalogue
                  WHERE nom = 'contacter_famille' AND capacite = 'messages.ecrire_familles'
                    AND agent = 'jamais' AND NOT lecture) THEN
    RAISE EXCEPTION 'C0 : ligne de catalogue absente ou fausse';
  END IF;
  RAISE NOTICE 'C0 ok : catalogue';
END
$c0$;

-- 1. Nominal : le courriel part au titulaire, une fois, journal et audit ----------------------------------------
SELECT pg_temp.admin();
DO $c1$
DECLARE
  v jsonb;
  n integer;
BEGIN
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', '  Votre classe  ', ' Bonjour, voici une information. ', 'cle-nominale-0001');
  IF NOT (v ->> 'ok')::boolean OR v ->> 'code' <> 'fait' OR v ->> 'message' <> 'ge.codes.fait' OR (v ->> 'rejoue')::boolean THEN
    RAISE EXCEPTION 'C1 : reponse nominale fausse %', v;
  END IF;
  IF v -> 'donnees' ->> 'titulaire' <> '9f000000-0000-0000-0000-000000000004'
     OR v -> 'donnees' ->> 'foyer' <> '9fffffff-0000-0000-0000-00000000000a' OR v -> 'donnees' ->> 'courriel' IS NULL THEN
    RAISE EXCEPTION 'C1 : donnees fausses %', v;
  END IF;
  SELECT count(*) INTO n FROM public.courriels_sortants
   WHERE destinataire_adresse = 'cf-tuteur@example.test' AND modele = 'message_libre' AND categorie = 'direction'
     AND donnees ->> 'sujet' = 'Votre classe' AND donnees ->> 'corps' = 'Bonjour, voici une information.'
     AND destinataire_profil = '9f000000-0000-0000-0000-000000000004' AND cree_par = '9f000000-0000-0000-0000-000000000001';
  IF n <> 1 THEN RAISE EXCEPTION 'C1 : un courriel au titulaire attendu, vu %', n; END IF;
  IF EXISTS (SELECT 1 FROM public.courriels_sortants WHERE destinataire_adresse = 'cf-enfant@example.test') THEN
    RAISE EXCEPTION 'C1 : un courriel est parti vers un mineur';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'contacter_famille' AND issue = 'fait' AND code = 'fait'
                    AND cible_type = 'foyer' AND foyer_id = '9fffffff-0000-0000-0000-00000000000a' AND motif = 'Votre classe') THEN
    RAISE EXCEPTION 'C1 : ligne de journal absente';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.audit_logs WHERE action = 'contacter_famille') THEN
    RAISE EXCEPTION 'C1 : ligne d''audit absente';
  END IF;
  RAISE NOTICE 'C1 ok : nominal';
END
$c1$;

-- 2. Idempotence : meme cle, memes parametres = rejoue, un seul courriel ; meme cle, autre message = refus ------
DO $c2$
DECLARE
  v jsonb;
  n integer;
BEGIN
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Votre classe', 'Bonjour, voici une information.', 'cle-nominale-0001');
  IF NOT (v ->> 'ok')::boolean OR NOT (v ->> 'rejoue')::boolean OR v ->> 'code' <> 'fait' THEN
    RAISE EXCEPTION 'C2 : rejeu faux %', v;
  END IF;
  SELECT count(*) INTO n FROM public.courriels_sortants WHERE destinataire_adresse = 'cf-tuteur@example.test';
  IF n <> 1 THEN RAISE EXCEPTION 'C2 : un seul courriel attendu apres rejeu, vu %', n; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Votre classe', 'Un autre texte', 'cle-nominale-0001');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'cle_deja_utilisee' THEN RAISE EXCEPTION 'C2 : cle_deja_utilisee attendue %', v; END IF;
  -- Une cle en forme d'UUID est prise telle quelle.
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Second', 'Deuxieme message', '9f111111-1111-4111-8111-111111111111');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'C2 : cle UUID refusee %', v; END IF;
  SELECT count(*) INTO n FROM public.courriels_sortants WHERE destinataire_adresse = 'cf-tuteur@example.test';
  IF n <> 2 THEN RAISE EXCEPTION 'C2 : deux courriels attendus, vu %', n; END IF;
  RAISE NOTICE 'C2 ok : idempotence';
END
$c2$;

-- 3. Les refus nommes ------------------------------------------------------------------------------------------
DO $c3$
DECLARE
  v jsonb;
  n_avant integer;
  n_apres integer;
BEGIN
  SELECT count(*) INTO n_avant FROM public.courriels_sortants;
  v := public.contacter_famille('9fffffff-0000-0000-0000-0000000000ff', 'Sujet', 'Message', 'cle-refus-foyer-01');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'introuvable' OR v -> 'params' ->> 'cible' <> 'foyer' THEN RAISE EXCEPTION 'C3 : foyer inconnu %', v; END IF;
  v := public.contacter_famille(NULL, 'Sujet', 'Message', 'cle-refus-foyer-02');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'introuvable' THEN RAISE EXCEPTION 'C3 : foyer nul %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000d', 'Sujet', 'Message', 'cle-refus-titulaire-1');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'titulaire_sans_adresse' THEN RAISE EXCEPTION 'C3 : foyer sans titulaire %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000c', 'Sujet', 'Message', 'cle-refus-titulaire-2');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'titulaire_sans_adresse' THEN RAISE EXCEPTION 'C3 : titulaire sans adresse %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', '   ', 'Message', 'cle-refus-sujet-001');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'parametre_invalide' OR v -> 'params' ->> 'champ' <> 'sujet' THEN RAISE EXCEPTION 'C3 : sujet vide %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', repeat('s', 121), 'Message', 'cle-refus-sujet-002');
  IF (v ->> 'ok')::boolean OR v -> 'params' ->> 'champ' <> 'sujet' THEN RAISE EXCEPTION 'C3 : sujet trop long %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', '', 'cle-refus-message-01');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'parametre_invalide' OR v -> 'params' ->> 'champ' <> 'message' THEN RAISE EXCEPTION 'C3 : message vide %', v; END IF;
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', repeat('m', 4001), 'cle-refus-message-02');
  IF (v ->> 'ok')::boolean OR v -> 'params' ->> 'champ' <> 'message' THEN RAISE EXCEPTION 'C3 : message trop long %', v; END IF;
  -- Les bornes hautes passent.
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', repeat('s', 120), repeat('m', 4000), 'cle-bornes-hautes-1');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'C3 : bornes hautes refusees %', v; END IF;
  SELECT count(*) INTO n_apres FROM public.courriels_sortants;
  IF n_apres <> n_avant + 1 THEN RAISE EXCEPTION 'C3 : seul le courriel des bornes hautes devait partir (% -> %)', n_avant, n_apres; END IF;
  IF (SELECT count(*) FROM private.ge_journal WHERE geste = 'contacter_famille' AND issue = 'refuse') <> 8 THEN
    RAISE EXCEPTION 'C3 : huit refus journalises attendus';
  END IF;
  -- Un refus n'est pas enregistre : la meme cle corrigee passe.
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', 'Message corrige', 'cle-refus-message-01');
  IF NOT (v ->> 'ok')::boolean OR (v ->> 'rejoue')::boolean THEN RAISE EXCEPTION 'C3 : cle apres refus %', v; END IF;
  -- Cle trop courte ou nulle : exception.
  BEGIN
    PERFORM public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', 'Message', 'court');
    RAISE EXCEPTION 'C3 : cle courte acceptee';
  EXCEPTION WHEN sqlstate '22023' THEN NULL; END;
  BEGIN
    PERFORM public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', 'Message', NULL);
    RAISE EXCEPTION 'C3 : cle nulle acceptee';
  EXCEPTION WHEN sqlstate '22023' THEN NULL; END;
  RAISE NOTICE 'C3 ok : refus';
END
$c3$;

-- 4. Sans capacite : 42501, rien ecrit ; avec la capacite accordee : passe ---------------------------------------
SELECT pg_temp.associe();
DO $c4$
DECLARE
  n_avant integer;
BEGIN
  SELECT count(*) INTO n_avant FROM public.courriels_sortants;
  BEGIN
    PERFORM public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', 'Message', 'cle-sans-capacite-1');
    RAISE EXCEPTION 'C4 : un collaborateur sans capacite a pu ecrire';
  EXCEPTION WHEN sqlstate '42501' THEN NULL; END;
  IF (SELECT count(*) FROM public.courriels_sortants) <> n_avant THEN RAISE EXCEPTION 'C4 : un courriel est parti'; END IF;
  RAISE NOTICE 'C4 ok : 42501 sans capacite';
END
$c4$;
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES
  ('9f000000-0000-0000-0000-000000000002', 'messages.ecrire_familles', 'accordee',
   '9f000000-0000-0000-0000-000000000001', 'essai du contact famille', '9f222222-2222-4222-8222-222222222222');
DO $c4b$
DECLARE
  v jsonb;
BEGIN
  v := public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet collab', 'Message collab', 'cle-avec-capacite-1');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'C4b : collaborateur avec capacite refuse %', v; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.courriels_sortants
                  WHERE donnees ->> 'sujet' = 'Sujet collab' AND cree_par = '9f000000-0000-0000-0000-000000000002'
                    AND destinataire_adresse = 'cf-tuteur@example.test') THEN
    RAISE EXCEPTION 'C4b : courriel du collaborateur absent';
  END IF;
  RAISE NOTICE 'C4b ok : avec capacite';
END
$c4b$;

-- 5. Anonyme : 42501 --------------------------------------------------------------------------------------------
SELECT pg_temp.moi(NULL, 'anon');
DO $c5$
BEGIN
  BEGIN
    PERFORM public.contacter_famille('9fffffff-0000-0000-0000-00000000000a', 'Sujet', 'Message', 'cle-anonyme-00001');
    RAISE EXCEPTION 'C5 : un anonyme a pu ecrire';
  EXCEPTION WHEN sqlstate '42501' THEN NULL; END;
  RAISE NOTICE 'C5 ok : anonyme refuse';
END
$c5$;

ROLLBACK;
