-- LIENS-PROMOTION (migration 20261222600000) : ce que rejoue ce scénario.
--   1. droits : le visiteur ajoute un passage et rien d'autre ; la lecture et la création sont à la direction ;
--   2. passages : visite et clic comptés par jour, fin inconnue acceptée puis plafonnée, valeur folle sans erreur ;
--   3. création : une fin prise est refusée, une fin déjà partagée garde ses passages ;
--   4. lecture : compte neuf compté, ancien compte ignoré, candidat à part, élèves et paiement du foyer, sans lien ;
--   5. période ; 6. ranger. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('liens-promotion-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(p::text, ''), true);
  PERFORM set_config('request.jwt.claims',
    CASE WHEN p IS NULL THEN '{}' ELSE json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
      json_build_object('role', (SELECT x.role FROM public.profiles x WHERE x.id = p)))::text END, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;
CREATE FUNCTION pg_temp.lien(p_ref text, p_jours integer DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM jsonb_array_elements(public.liens_promotion(p_jours) -> 'liens') x WHERE x ->> 'ref' = p_ref $$;

INSERT INTO auth.users (id, email, created_at) VALUES
  (pg_temp.u('adm'), 'lp-adm@test.invalid', now() - interval '200 days'),
  (pg_temp.u('mere'), 'lp-mere@test.invalid', now()),
  (pg_temp.u('ancienne'), 'lp-ancienne@test.invalid', now() - interval '90 days'),
  (pg_temp.u('prof'), 'lp-prof@test.invalid', now()),
  (pg_temp.u('debut'), 'lp-debut@test.invalid', now()),
  (pg_temp.u('seule'), 'lp-seule@test.invalid', now()),
  (pg_temp.u('vieux'), 'lp-vieux@test.invalid', now() - interval '40 days'),
  (pg_temp.u('e1'), 'lp-e1@test.invalid', now() - interval '300 days'),
  (pg_temp.u('e2'), 'lp-e2@test.invalid', now() - interval '300 days');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'LP-ADM-0001', 'admin', NULL, 'Direction', 'LP', 'active', 'female'),
  (pg_temp.u('mere'), 'LP-TUT-0001', 'guardian', pg_temp.u('f1'), 'Amina', 'LP', 'active', 'female'),
  (pg_temp.u('ancienne'), 'LP-TUT-0002', 'guardian', pg_temp.u('f2'), 'Awa', 'LP', 'active', 'female'),
  (pg_temp.u('prof'), 'LP-ENS-0001', 'teacher', NULL, 'Omar', 'LP', 'provisional_active', 'male'),
  (pg_temp.u('e1'), 'LP-ELV-0001', 'student', pg_temp.u('f1'), 'Nour', 'LP', 'active', 'female'),
  (pg_temp.u('e2'), 'LP-ELV-0002', 'student', pg_temp.u('f1'), 'Bilal', 'LP', 'active', 'male');

-- 1. Droits.
SELECT pg_temp.vrai(has_function_privilege('anon', 'public.lien_promotion_passage(text,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.liens_promotion(integer)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.liens_promotion_creer(jsonb,text,text,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.lien_promotion_ranger(text,boolean)', 'EXECUTE')
  AND NOT has_table_privilege('authenticated', 'private.liens_promotion', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'private.liens_promotion_jours', 'SELECT'), '1. droits');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.liens_promotion()') = '42501', '1. une famille ne lit pas');
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.liens_promotion_creer('[{"ref":"lp-a","nom":"A"}]', 'autre')$s$) = '42501',
  '1. une famille ne crée pas');

-- 2. Passages, sans compte.
SELECT pg_temp.qui(NULL);
SET LOCAL ROLE anon;
SELECT public.lien_promotion_passage('lp-mosquee'), public.lien_promotion_passage('lp-mosquee', 'visite'),
       public.lien_promotion_passage('lp-mosquee', 'inscription');
RESET ROLE;
SELECT pg_temp.vrai((SELECT visites = 2 AND clics = 1 FROM private.liens_promotion_jours WHERE ref = 'lp-mosquee'),
  '2. deux visites et un clic');
SELECT pg_temp.vrai(NOT public.lien_promotion_passage('LP Maj') AND NOT public.lien_promotion_passage(NULL)
  AND NOT public.lien_promotion_passage('lp-mosquee', 'autre'), '2. une valeur folle rend faux, sans erreur');
INSERT INTO private.liens_promotion_jours (ref, jour, visites)
SELECT 'lp-invente-' || n, current_date - 400, 1 FROM generate_series(1, 300) n;
SELECT pg_temp.vrai(NOT public.lien_promotion_passage('lp-de-trop'), '2. au-delà de 300 fins inconnues, rien');
SELECT pg_temp.vrai(public.lien_promotion_passage('lp-mosquee'), '2. une fin déjà vue compte toujours');
SELECT pg_temp.vrai(public.lien_promotion_passage('facebook'), '2. un lien créé compte toujours');

-- 3. Création.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(public.liens_promotion_creer('[{"ref":"lp-mosquee","nom":"  Mosquée de Lyon "}]', 'organisation',
  'familles', 'ar', ' Inscriptions 2027 ') = '["lp-mosquee"]', '3. une fin déjà partagée se nomme');
SELECT pg_temp.vrai((SELECT x ->> 'nom' = 'Mosquée de Lyon' AND x ->> 'visites' = '3' AND x ->> 'clics' = '1'
                       AND x ->> 'langue' = 'ar' AND x ->> 'promotion' = 'Inscriptions 2027'
                       FROM pg_temp.lien('lp-mosquee') x), '3. elle garde ses passages');
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.liens_promotion_creer('[{"ref":"lp-mosquee","nom":"B"}]', 'autre')$s$)
  = '23505', '3. une fin prise est refusée');
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.liens_promotion_creer('[{"ref":"Lp","nom":"B"}]', 'autre')$s$) = '22023',
  '3. une fin mal formée est refusée');
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.liens_promotion_creer('[{"ref":"lp-b","nom":" "}]', 'autre')$s$) = '23514',
  '3. un nom vide est refusé');
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.liens_promotion_creer('[]', 'autre')$s$) = '22023'
  AND pg_temp.refus($s$SELECT public.liens_promotion_creer((SELECT jsonb_agg(jsonb_build_object('ref', 'lp-n' || n, 'nom', 'N'))
      FROM generate_series(1, 101) n), 'autre')$s$) = '22023', '3. de un à cent liens');
SELECT pg_temp.vrai(public.liens_promotion_creer(
    '[{"ref":"lp-amina","nom":"Amina"},{"ref":"lp-amina","nom":"Amina B."},{"ref":"lp-page","nom":"Page Coran"}]', 'personne')
  = '["lp-amina","lp-amina-2","lp-page"]', '3. une liste : un lien par nom, un homonyme numéroté');

-- 4. Lecture jusqu'au paiement.
INSERT INTO private.sources_inscription (profile_id, source_ref, source_ref_le) VALUES
  (pg_temp.u('mere'), 'lp-mosquee', now()), (pg_temp.u('ancienne'), 'lp-mosquee', now()),
  (pg_temp.u('prof'), 'lp-mosquee', now()), (pg_temp.u('debut'), 'lp-mosquee', now()),
  (pg_temp.u('vieux'), 'lp-mosquee', now() - interval '40 days');
SELECT pg_temp.vrai((SELECT x ->> 'inscriptions' = '3' AND x ->> 'candidats' = '1' AND x ->> 'eleves' = '2'
                       AND x ->> 'payes' = '0' FROM pg_temp.lien('lp-mosquee') x),
  '4. comptes neufs, candidat à part, deux élèves, aucun paiement');
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.commandes_recharge (reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat)
VALUES ('LP-CMD-1', pg_temp.u('r1'), pg_temp.u('mere'), pg_temp.u('f1'), pg_temp.u('c1'), 'USD', 5500, 'stale');
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.vrai(pg_temp.lien('lp-mosquee') ->> 'payes' = '0', '4. un paiement non abouti ne compte pas');
SET LOCAL session_replication_role = 'replica';
UPDATE public.commandes_recharge SET etat = 'completed', confirme_le = now(), termine_le = now() WHERE reference = 'LP-CMD-1';
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.vrai(pg_temp.lien('lp-mosquee') ->> 'payes' = '1', '4. la famille qui a payé compte une fois');
SELECT pg_temp.vrai((SELECT (x ->> 'inscriptions')::int >= 1 FROM (SELECT public.liens_promotion() -> 'sans_lien' AS x) y),
  '4. les inscriptions sans lien se lisent à part');
SELECT pg_temp.vrai((public.liens_promotion() -> 'liens' -> 0 ->> 'ref') = 'lp-mosquee', '4. le lien qui rapporte est premier');

-- 5. Période.
SELECT pg_temp.vrai((SELECT x ->> 'inscriptions' = '2' AND x ->> 'visites' = '3' FROM pg_temp.lien('lp-mosquee', 7) x),
  '5. sept jours');
SELECT pg_temp.vrai(pg_temp.lien('lp-invente-1', 30) IS NULL AND pg_temp.lien('lp-invente-1') IS NOT NULL,
  '5. une fin inconnue sans passage dans la période ne se montre pas');
SELECT pg_temp.vrai(pg_temp.lien('whatsapp-groupes', 7) IS NOT NULL, '5. un lien créé se montre toujours');

-- 6. Ranger.
SELECT pg_temp.vrai(public.lien_promotion_ranger('facebook', true), '6. ranger un lien');
SELECT pg_temp.vrai((pg_temp.lien('facebook') ->> 'range')::boolean, '6. il est rangé');
SELECT pg_temp.vrai(public.lien_promotion_ranger('facebook', false), '6. remettre un lien');
SELECT pg_temp.vrai(NOT (pg_temp.lien('facebook') ->> 'range')::boolean, '6. il est de retour');
SELECT pg_temp.vrai(NOT public.lien_promotion_ranger('lp-absent', true), '6. un lien absent rend faux');
\o
SELECT 'LIENS-PROMOTION : tout est vert' AS resultat;
ROLLBACK;
