-- INSCRIPTION-MESURE (P2-F de l'audit A1, 11/12/2026) : le journal d'entonnoir de l'inscription.
-- Migration 20261211250000.
--   1. droits : anon execute l'ecriture seulement ; il ne lit rien (table, entonnoir) ;
--   2. anon ecrit sans compte : la ligne n'a pas de compte ; un compte connecte y est rattache ;
--   3. etape inconnue, absente, visite absente : 22023, rien d'ecrit ; aucune colonne de texte libre ;
--   4. la famille (tuteur) ne lit ni la table ni l'entonnoir ; l'enseignant non plus ;
--   5. la direction lit la table et l'entonnoir (une ligne par etape de la liste blanche) ;
--   6. l'entonnoir compte des personnes distinctes, rattache une visite a son compte, separe 7 et 30 jours ;
--   7. aucune modification ni purge depuis le client (authenticated, anon, direction comprise) ;
--   8. plafond par visite (80 par heure) et plafond global (seau a fuite de rate_limits).
-- Tout est annule a la fin.
\o /dev/null
BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('a2500000-0000-0000-0000-000000000001', 'mesure-admin@example.test'),
  ('a2500000-0000-0000-0000-000000000002', 'mesure-tuteur@example.test'),
  ('a2500000-0000-0000-0000-000000000003', 'mesure-prof@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('a25fffff-ffff-ffff-ffff-000000000001', 'Europe/Paris');
INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('a2500000-0000-0000-0000-000000000001', 'ADM-MES-000001', 'admin',
   'a25fffff-ffff-ffff-ffff-000000000001', 'Admin', 'Fixture', 'active', 'female'),
  ('a2500000-0000-0000-0000-000000000002', 'GRD-MES-000001', 'guardian',
   'a25fffff-ffff-ffff-ffff-000000000001', 'Tuteur', 'Fixture', 'active', 'female'),
  ('a2500000-0000-0000-0000-000000000003', 'TCH-MES-000001', 'teacher',
   'a25fffff-ffff-ffff-ffff-000000000001', 'Prof', 'Fixture', 'provisional_active', 'male');

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
END $$;

CREATE FUNCTION pg_temp.refuse(p_sql text, p_etat text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_etat text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_etat = RETURNED_SQLSTATE;
    IF v_etat IS DISTINCT FROM p_etat THEN
      RAISE EXCEPTION 'ROUGE : % (attendu %, recu %)', p_label, p_etat, v_etat;
    END IF;
    RETURN;
  END;
  RAISE EXCEPTION 'ROUGE : % (aucune erreur)', p_label;
END $$;

-- Compte les lignes de la table sous le role en cours, sans passer par la RLS d'un autre role.
CREATE FUNCTION pg_temp.lignes() RETURNS bigint
LANGUAGE sql AS $$ SELECT count(*) FROM public.inscription_evenements $$;
GRANT EXECUTE ON FUNCTION pg_temp.lignes() TO PUBLIC;

-- ------------------------------------------------------------------
-- 1. Droits et structure
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  has_function_privilege('anon', 'public.inscription_etape_noter(text,uuid,boolean,text)', 'execute')
  AND has_function_privilege('authenticated', 'public.inscription_etape_noter(text,uuid,boolean,text)', 'execute')
  AND NOT has_function_privilege('anon', 'public.inscription_entonnoir()', 'execute')
  AND has_function_privilege('authenticated', 'public.inscription_entonnoir()', 'execute')
  AND NOT has_function_privilege('anon', 'private.inscription_etapes()', 'execute')
  AND NOT has_function_privilege('authenticated', 'private.inscription_etapes()', 'execute'),
  'droits d''execution : ecriture a anon et authenticated, lecture a authenticated, liste blanche fermee');
SELECT pg_temp.vrai(
  NOT has_table_privilege('anon', 'public.inscription_evenements', 'select')
  AND has_table_privilege('authenticated', 'public.inscription_evenements', 'select')
  AND NOT has_table_privilege('anon', 'public.inscription_evenements', 'insert,update,delete,truncate')
  AND NOT has_table_privilege('authenticated', 'public.inscription_evenements', 'insert,update,delete,truncate'),
  'droits de table : lecture a authenticated (RLS), aucune ecriture ni purge pour personne');
SELECT pg_temp.vrai(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.inscription_evenements'::regclass)
  AND (SELECT count(*) FROM pg_policies WHERE tablename = 'inscription_evenements') = 1
  AND (SELECT cmd FROM pg_policies WHERE tablename = 'inscription_evenements') = 'SELECT',
  'RLS active, une seule politique, en lecture');
SELECT pg_temp.vrai(
  (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
     FROM pg_proc p WHERE p.oid = 'public.inscription_etape_noter(text,uuid,boolean,text)'::regprocedure)
  AND (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
     FROM pg_proc p WHERE p.oid = 'public.inscription_entonnoir()'::regprocedure),
  'security definer et search_path vide');
-- Aucune colonne de texte libre : seules l'etape (liste blanche, a-z et _) et la langue (3 valeurs) sont du texte.
SELECT pg_temp.vrai(
  (SELECT string_agg(column_name, ',' ORDER BY ordinal_position)
     FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'inscription_evenements')
  = 'id,cree_le,etape,visite,compte,integre,langue',
  'colonnes : aucune donnee personnelle possible');

-- ------------------------------------------------------------------
-- 2. anon ecrit, sans compte
-- ------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claims', '{"role":"anon"}', true);
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000a1', false, 'fr'),
  'anon : accueil_vue ecrit');
SELECT pg_temp.vrai(
  public.inscription_etape_noter('mode_courriel', 'a2500000-0000-0000-0000-0000000000a1', false, 'fr'),
  'anon : mode_courriel ecrit');
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000a2', true, 'ar'),
  'anon : une autre visite, en navigateur integre');
-- Une langue hors liste n'est pas gardee ; la ligne l'est quand meme.
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000a3', NULL, 'jean@example.test'),
  'anon : langue hors liste ecartee, ligne ecrite');
-- Il ne lit rien : ni la table, ni l'entonnoir.
SELECT pg_temp.refuse('SELECT count(*) FROM public.inscription_evenements', '42501', 'anon : lire la table');
SELECT pg_temp.refuse('SELECT * FROM public.inscription_entonnoir()', '42501', 'anon : lire l''entonnoir');
RESET ROLE;

SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.inscription_evenements WHERE compte IS NOT NULL) = 0
  AND (SELECT count(*) FROM public.inscription_evenements) = 4
  AND (SELECT integre FROM public.inscription_evenements
        WHERE visite = 'a2500000-0000-0000-0000-0000000000a2') = true
  AND (SELECT integre FROM public.inscription_evenements
        WHERE visite = 'a2500000-0000-0000-0000-0000000000a3') = false
  AND (SELECT langue FROM public.inscription_evenements
        WHERE visite = 'a2500000-0000-0000-0000-0000000000a3') IS NULL
  AND (SELECT langue FROM public.inscription_evenements
        WHERE visite = 'a2500000-0000-0000-0000-0000000000a2') = 'ar',
  'anon : quatre lignes, aucun compte, navigateur integre et langue exacts');

-- ------------------------------------------------------------------
-- 3. Etape inconnue, absente, visite absente
-- ------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT pg_temp.refuse($q$SELECT public.inscription_etape_noter('jean@example.test', 'a2500000-0000-0000-0000-0000000000a1')$q$,
  '22023', 'etape inconnue (une adresse)');
SELECT pg_temp.refuse($q$SELECT public.inscription_etape_noter('Accueil_Vue', 'a2500000-0000-0000-0000-0000000000a1')$q$,
  '22023', 'etape inconnue (casse)');
SELECT pg_temp.refuse($q$SELECT public.inscription_etape_noter('', 'a2500000-0000-0000-0000-0000000000a1')$q$,
  '22023', 'etape vide');
SELECT pg_temp.refuse($q$SELECT public.inscription_etape_noter(NULL, 'a2500000-0000-0000-0000-0000000000a1')$q$,
  '22023', 'etape absente');
SELECT pg_temp.refuse($q$SELECT public.inscription_etape_noter('accueil_vue', NULL)$q$,
  '22023', 'visite absente');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) FROM public.inscription_evenements) = 4,
  'les refus n''ecrivent rien');

-- ------------------------------------------------------------------
-- 4. Connecte : le compte est rattache ; la famille et l'enseignant ne lisent rien
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', 'a2500000-0000-0000-0000-000000000002', true);
SELECT set_config('request.jwt.claims',
  '{"sub":"a2500000-0000-0000-0000-000000000002","role":"authenticated","app_metadata":{"role":"guardian"}}', true);
-- La visite a1 (commencee sans compte) continue apres la connexion.
SELECT pg_temp.vrai(
  public.inscription_etape_noter('connexion_reussie', 'a2500000-0000-0000-0000-0000000000a1', false, 'fr'),
  'tuteur : connexion_reussie ecrit');
SELECT pg_temp.vrai(
  public.inscription_etape_noter('i_usage', 'a2500000-0000-0000-0000-0000000000a1', false, 'fr'),
  'tuteur : i_usage ecrit');
SELECT pg_temp.vrai(pg_temp.lignes() = 0, 'tuteur : la RLS ne lui laisse lire aucune ligne');
SELECT pg_temp.refuse('SELECT * FROM public.inscription_entonnoir()', '42501', 'tuteur : lire l''entonnoir');
SELECT pg_temp.refuse('UPDATE public.inscription_evenements SET etape = ''accueil_vue''', '42501', 'tuteur : modifier');
SELECT pg_temp.refuse('DELETE FROM public.inscription_evenements', '42501', 'tuteur : purger');
RESET ROLE;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', 'a2500000-0000-0000-0000-000000000003', true);
SELECT set_config('request.jwt.claims',
  '{"sub":"a2500000-0000-0000-0000-000000000003","role":"authenticated","app_metadata":{"role":"teacher"}}', true);
SELECT pg_temp.vrai(pg_temp.lignes() = 0, 'enseignant : aucune ligne lue');
SELECT pg_temp.refuse('SELECT * FROM public.inscription_entonnoir()', '42501', 'enseignant : lire l''entonnoir');
-- Connecte sans role applicatif : NULL ne passe pas la porte.
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claims', '{"role":"authenticated"}', true);
SELECT pg_temp.refuse('SELECT * FROM public.inscription_entonnoir()', '42501', 'sans role : lire l''entonnoir');
RESET ROLE;

SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.inscription_evenements WHERE compte = 'a2500000-0000-0000-0000-000000000002') = 2,
  'les deux lignes du tuteur portent son compte');

-- ------------------------------------------------------------------
-- 5. La direction lit
-- ------------------------------------------------------------------
SELECT set_config('mesure.n_etapes', (SELECT count(*)::text FROM private.inscription_etapes()), true);
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', 'a2500000-0000-0000-0000-000000000001', true);
SELECT set_config('request.jwt.claims',
  '{"sub":"a2500000-0000-0000-0000-000000000001","role":"authenticated","aal":"aal2","app_metadata":{"role":"admin"}}', true);
SELECT pg_temp.vrai(pg_temp.lignes() = 6, 'direction : lit les six lignes de la table');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.inscription_entonnoir()) = current_setting('mesure.n_etapes')::bigint,
  'direction : une ligne d''entonnoir par etape de la liste blanche');
-- Personnes distinctes : a1 (devenue le compte du tuteur), a2, a3 = 3 personnes a l'accueil.
SELECT pg_temp.vrai(
  (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'accueil_vue') = 3
  AND (SELECT visites_7j FROM public.inscription_entonnoir() WHERE etape = 'accueil_vue') = 3
  AND (SELECT integre_30j FROM public.inscription_entonnoir() WHERE etape = 'accueil_vue') = 1
  AND (SELECT comptes_30j FROM public.inscription_entonnoir() WHERE etape = 'accueil_vue') = 1,
  'entonnoir : accueil_vue = 3 personnes, 1 integre, 1 avec compte (la visite a1 rattachee)');
SELECT pg_temp.vrai(
  (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'mode_courriel') = 1
  AND (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'connexion_reussie') = 1
  AND (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'q_recap') = 0
  AND (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'courriel_envoye') = 0,
  'entonnoir : etapes atteintes et etapes a zero');
-- Direction : ni modification ni purge non plus.
SELECT pg_temp.refuse('UPDATE public.inscription_evenements SET etape = ''accueil_vue''', '42501', 'direction : modifier');
SELECT pg_temp.refuse('DELETE FROM public.inscription_evenements', '42501', 'direction : purger');
RESET ROLE;

-- ------------------------------------------------------------------
-- 6. 7 jours / 30 jours : une ligne ancienne de 10 jours ne compte que sur 30 ; 40 jours, nulle part
-- ------------------------------------------------------------------
INSERT INTO public.inscription_evenements (cree_le, etape, visite, integre, langue) VALUES
  (now() - interval '10 days', 'q_prenom', 'a2500000-0000-0000-0000-0000000000b1', false, 'fr'),
  (now() - interval '40 days', 'q_prenom', 'a2500000-0000-0000-0000-0000000000b2', false, 'fr');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', 'a2500000-0000-0000-0000-000000000001', true);
SELECT set_config('request.jwt.claims',
  '{"sub":"a2500000-0000-0000-0000-000000000001","role":"authenticated","aal":"aal2","app_metadata":{"role":"admin"}}', true);
SELECT pg_temp.vrai(
  (SELECT visites_7j FROM public.inscription_entonnoir() WHERE etape = 'q_prenom') = 0
  AND (SELECT visites_30j FROM public.inscription_entonnoir() WHERE etape = 'q_prenom') = 1,
  'entonnoir : 10 jours = sur 30 jours seulement ; 40 jours = nulle part');
RESET ROLE;

-- ------------------------------------------------------------------
-- 7. Plafond par visite : 80 par heure, le 81e est ecarte sans erreur
-- ------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claims', '{"role":"anon"}', true);
SELECT pg_temp.vrai(
  (SELECT count(*) FROM generate_series(1, 80) g
    WHERE public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000c1')) = 80,
  'plafond par visite : 80 evenements acceptes');
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000c1') = false,
  'plafond par visite : le 81e est ecarte (faux, sans erreur)');
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000c2'),
  'plafond par visite : une autre visite reste acceptee');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.inscription_evenements WHERE visite = 'a2500000-0000-0000-0000-0000000000c1') = 80,
  'plafond par visite : 80 lignes, pas une de plus');

-- ------------------------------------------------------------------
-- 8. Plafond global : seau a fuite de public.rate_limits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT tokens FROM public.rate_limits WHERE bucket = 'entonnoir:global') BETWEEN 80 AND 200,
  'seau global : une ligne, quelques points debites (un par ligne ecrite, moins la fuite)');
-- Seau plein : tout est ecarte, rien n'est ecrit.
UPDATE public.rate_limits SET tokens = 6000, updated_at = clock_timestamp() WHERE bucket = 'entonnoir:global';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000d1') = false,
  'seau global plein : ecarte (faux, sans erreur)');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.inscription_evenements WHERE visite = 'a2500000-0000-0000-0000-0000000000d1') = 0,
  'seau global plein : rien d''ecrit');
-- Une heure plus tard, le seau s'est vide : l'ecriture reprend.
UPDATE public.rate_limits SET updated_at = clock_timestamp() - interval '1 hour' WHERE bucket = 'entonnoir:global';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(
  public.inscription_etape_noter('accueil_vue', 'a2500000-0000-0000-0000-0000000000d1'),
  'seau global : une heure plus tard, l''ecriture reprend');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.rate_limits WHERE bucket = 'entonnoir:global') = 1,
  'seau global : une seule ligne de rate_limits');

ROLLBACK;
\o
\echo 'INSCRIPTION-MESURE : scenarios VERTS'
