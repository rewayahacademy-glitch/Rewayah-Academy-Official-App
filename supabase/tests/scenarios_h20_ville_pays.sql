-- H20 « la ville choisie et le pays declare disent la meme chose » (directeur, 18/12/2026 : « [un candidat] que je
-- pense Gambien mais le systeme lit son pays "Costa-Rica" »). Migration 20261219700000_h20_ville_pays.
--
-- Ce qui est prouve, sur des donnees fabriquees (aucune personne reelle) :
--   1. l'ecart se lit au serveur : ville hors du pays declare (Liberia, au Costa Rica, pour un pays declare LR) ;
--      sans ville, le pays du fuseau de la candidature ; fuseau generique : pas d'ecart ; ville dans le pays : pas
--      d'ecart ; une famille : rien ;
--   2. « Oui, c'est ma ville » (confirmer_ma_ville) ecrit la reponse sur le lieu, avec la date ; l'ecart n'est plus
--      a corriger ; meme ville : la ville n'est pas reenregistree (la verification de la direction reste) ;
--   3. une autre ville efface la reponse ; un autre pays declare la rend caduque ;
--   4. le fuseau de la candidature suit la ville que la personne choisit (et seulement a son geste) ;
--   5. la direction lit l'ecart dans le dossier, dans sa portee (genre), sans aucune ecriture ;
--   6. les refus (famille, compte desactive, pays inconnu, ville inconnue, compte non connecte) et les droits.
-- A rejouer sur une base NEUVE apres stub_auth.sql et toutes les migrations ; tout est annule a la fin.
-- Chaque controle reussi ecrit « H20 OK » ; un echec leve 'H20 ROUGE : ...'.
\set ON_ERROR_STOP on
BEGIN;

CREATE FUNCTION pg_temp.u(k text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('d2000000-0000-4000-8000-' || pg_catalog.substr(pg_catalog.md5('h20' || k), 1, 12))::uuid
$$;

CREATE FUNCTION pg_temp.en_tant(p_uid uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void
LANGUAGE sql AS $f$
  SELECT set_config('request.jwt.claim.sub', coalesce(p_uid::text, ''), true),
         set_config('test.uid', coalesce(p_uid::text, ''), true),
         set_config('request.jwt.claims', pg_catalog.json_build_object('sub', p_uid, 'role', 'authenticated',
           'aal', 'aal2', 'app_metadata',
           pg_catalog.json_build_object('role', p_role)::jsonb
             || coalesce(pg_catalog.jsonb_build_object('household_id', p_foyer), '{}'::jsonb))::text, true),
         set_config('test.jwt', pg_catalog.json_build_object('app_metadata',
           pg_catalog.json_build_object('role', p_role)::jsonb
             || coalesce(pg_catalog.jsonb_build_object('household_id', p_foyer), '{}'::jsonb))::text, true);
$f$;

-- La migration n'a ecrit aucune reponse.
DO $z$
BEGIN
  IF EXISTS (SELECT 1 FROM public.lieux l WHERE l.pays_confirme_le IS NOT NULL) THEN
    RAISE EXCEPTION 'H20 ROUGE : une reponse existe avant tout geste';
  END IF;
  RAISE NOTICE 'H20 OK : aucune reponse ecrite par la migration';
END
$z$;

-- Les personnes (noms inventes).
INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u('c1'), 'h20-c1@test.invalid'), (pg_temp.u('c2'), 'h20-c2@test.invalid'),
  (pg_temp.u('c3'), 'h20-c3@test.invalid'), (pg_temp.u('t1'), 'h20-t1@test.invalid'),
  (pg_temp.u('g1'), 'h20-g1@test.invalid'), (pg_temp.u('a1'), 'h20-a1@test.invalid'),
  (pg_temp.u('a2'), 'h20-a2@test.invalid');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, household_id)
VALUES
  (pg_temp.u('c1'), 'H20-C1', 'teacher', 'Fixture', 'Candidat Un', 'pending_kyc', 'male', NULL),
  (pg_temp.u('c2'), 'H20-C2', 'teacher', 'Fixture', 'Candidat Deux', 'pending_kyc', 'male', NULL),
  (pg_temp.u('c3'), 'H20-C3', 'teacher', 'Fixture', 'Candidat Trois', 'pending_kyc', 'male', NULL),
  (pg_temp.u('t1'), 'H20-T1', 'teacher', 'Fixture', 'Enseignant', 'provisional_active', 'male', NULL),
  (pg_temp.u('g1'), 'H20-G1', 'guardian', 'Fixture', 'Tuteur', 'active', 'male', pg_temp.u('f1')),
  (pg_temp.u('a1'), 'H20-A1', 'admin', 'Fixture', 'Direction', 'active', 'male', NULL),
  (pg_temp.u('a2'), 'H20-A2', 'admin', 'Fixture', 'Direction', 'active', 'female', NULL);
UPDATE public.households SET primary_guardian_id = pg_temp.u('g1') WHERE id = pg_temp.u('f1');
INSERT INTO public.teacher_profiles (profile_id, country, languages, weekly_hours_cap, kyc_status, timezone_iana,
                                     pays_residence)
VALUES
  (pg_temp.u('c1'), NULL, ARRAY['francais'], 40, 'pending', 'Europe/Paris', NULL),
  (pg_temp.u('c2'), NULL, ARRAY['francais'], 40, 'pending', 'Europe/Paris', NULL),
  (pg_temp.u('c3'), NULL, ARRAY['francais'], 40, 'pending', 'Europe/Paris', NULL),
  (pg_temp.u('t1'), NULL, ARRAY['francais'], 40, 'approved', 'Europe/Paris', 'SA');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, pays_residence, fuseau_iana)
VALUES
  (pg_temp.u('k1'), 'enseignant', pg_temp.u('c1'), 'male', 'Fixture Candidat Un', 'lien_public', 'LR', NULL),
  (pg_temp.u('k2'), 'enseignant', pg_temp.u('c2'), 'male', 'Fixture Candidat Deux', 'lien_public', 'GM', 'Africa/Dakar'),
  (pg_temp.u('k3'), 'enseignant', pg_temp.u('c3'), 'male', 'Fixture Candidat Trois', 'lien_public', 'GM', 'UTC');

DO $v$
DECLARE
  v_liberia bigint; v_monrovia bigint; v_dakar bigint; v_riyadh bigint; v_banjul bigint;
BEGIN
  SELECT id INTO v_liberia FROM public.villes_ref WHERE nom_recherche = 'liberia' AND pays_code = 'CR' ORDER BY milliers DESC LIMIT 1;
  SELECT id INTO v_monrovia FROM public.villes_ref WHERE nom_recherche = 'monrovia' AND pays_code = 'LR' ORDER BY milliers DESC LIMIT 1;
  SELECT id INTO v_dakar FROM public.villes_ref WHERE nom_recherche = 'dakar' AND pays_code = 'SN' ORDER BY milliers DESC LIMIT 1;
  SELECT id INTO v_riyadh FROM public.villes_ref WHERE nom_recherche = 'riyadh' AND pays_code = 'SA' ORDER BY milliers DESC LIMIT 1;
  SELECT id INTO v_banjul FROM public.villes_ref WHERE nom_recherche = 'banjul' AND pays_code = 'GM' ORDER BY milliers DESC LIMIT 1;
  IF v_liberia IS NULL OR v_monrovia IS NULL OR v_dakar IS NULL OR v_riyadh IS NULL OR v_banjul IS NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : une ville manque a la liste des villes';
  END IF;
  PERFORM set_config('h20.liberia', v_liberia::text, true);
  PERFORM set_config('h20.monrovia', v_monrovia::text, true);
  PERFORM set_config('h20.dakar', v_dakar::text, true);
  PERFORM set_config('h20.riyadh', v_riyadh::text, true);
  PERFORM set_config('h20.banjul', v_banjul::text, true);
END
$v$;

-- =====================================================================
-- (1) Le candidat qui vit au Liberia choisit Liberia (Costa Rica)
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $c1$
DECLARE
  e jsonb;
BEGIN
  PERFORM public.enregistrer_ma_ville(current_setting('h20.liberia')::bigint);
  e := public.mon_ecart_ville_pays();
  IF e ->> 'pays_declare' <> 'LR' OR e ->> 'pays_ville' <> 'CR' OR e ->> 'source' <> 'ville'
     OR e ->> 'ville' <> 'Liberia' OR NOT (e ->> 'ecart')::boolean OR NOT (e ->> 'a_corriger')::boolean
     OR e ->> 'confirme_le' IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : ecart du candidat a Liberia : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : ville hors du pays declare, a corriger (%)', e;
END
$c1$;
RESET ROLE;

DO $c1f$
BEGIN
  IF (SELECT c.fuseau_iana FROM public.candidatures c WHERE c.id = pg_temp.u('k1')) <> 'America/Costa_Rica' THEN
    RAISE EXCEPTION 'H20 ROUGE : le fuseau de la candidature ne suit pas la ville choisie';
  END IF;
  RAISE NOTICE 'H20 OK : le fuseau de la candidature suit la ville choisie';
END
$c1f$;

-- =====================================================================
-- (2) La direction lit l'ecart, dans sa portee, sans rien ecrire
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
DO $a1$
DECLARE
  e jsonb;
BEGIN
  e := public.ecart_ville_pays_direction(pg_temp.u('k1'));
  IF e IS NULL OR NOT (e ->> 'a_corriger')::boolean OR e ->> 'pays_ville' <> 'CR' OR e ->> 'pays_declare' <> 'LR' THEN
    RAISE EXCEPTION 'H20 ROUGE : la direction ne lit pas l''ecart : %', e;
  END IF;
  IF public.ecart_ville_pays_direction(pg_temp.u('inconnue')) IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : une candidature inconnue rend un ecart';
  END IF;
  RAISE NOTICE 'H20 OK : la direction lit l''ecart du dossier';
END
$a1$;
RESET ROLE;

SELECT pg_temp.en_tant(pg_temp.u('a2'), 'admin');
SET LOCAL ROLE authenticated;
DO $a2$
BEGIN
  IF public.ecart_ville_pays_direction(pg_temp.u('k1')) IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : une direction hors portee (genre) lit l''ecart';
  END IF;
  RAISE NOTICE 'H20 OK : hors portee, la direction ne lit rien';
END
$a2$;
RESET ROLE;

SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $a3$
BEGIN
  BEGIN
    PERFORM public.ecart_ville_pays_direction(pg_temp.u('k1'));
    RAISE EXCEPTION 'H20 ROUGE : un candidat lit la porte de la direction';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'H20 OK : la porte de la direction refuse un candidat';
  END;
END
$a3$;
RESET ROLE;

-- La verification de la direction, posee avant la reponse : elle doit rester.
UPDATE public.lieux SET verifie_par = pg_temp.u('a1'), verifie_le = now() WHERE profil_id = pg_temp.u('c1');

-- =====================================================================
-- (3) « Oui, c'est ma ville »
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $oui$
DECLARE
  r jsonb;
  e jsonb;
BEGIN
  r := public.confirmer_ma_ville(current_setting('h20.liberia')::bigint, 'lr');
  IF r ->> 'ville' <> 'Liberia' OR (r ->> 'disponibilites_a_relire')::boolean
     OR (r -> 'ecart' ->> 'a_corriger')::boolean OR r -> 'ecart' ->> 'confirme_le' IS NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : reponse de confirmer_ma_ville : %', r;
  END IF;
  e := public.mon_ecart_ville_pays();
  IF NOT (e ->> 'ecart')::boolean OR (e ->> 'a_corriger')::boolean OR e ->> 'confirme_le' IS NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : l''ecart confirme se montre encore : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : « Oui, c''est ma ville » ecrit la reponse, l''ecart n''est plus a corriger';
END
$oui$;
RESET ROLE;

DO $oui_objet$
DECLARE
  l public.lieux%ROWTYPE;
BEGIN
  SELECT * INTO l FROM public.lieux WHERE profil_id = pg_temp.u('c1');
  IF l.pays_confirme_le IS NULL OR l.pays_confirme_ville_id <> current_setting('h20.liberia')::bigint
     OR l.pays_confirme_declare <> 'LR' THEN
    RAISE EXCEPTION 'H20 ROUGE : la reponse n''est pas ecrite sur le lieu';
  END IF;
  IF l.verifie_le IS NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : la confirmation de la meme ville a efface la verification de la direction';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'lieu_pays_confirme'
                                                     AND a.row_id = pg_temp.u('c1')::text) THEN
    RAISE EXCEPTION 'H20 ROUGE : la reponse n''est pas au journal';
  END IF;
  RAISE NOTICE 'H20 OK : reponse sur l''objet (date, ville, pays declare), verification gardee, journal';
END
$oui_objet$;

-- La direction lit la reponse.
SELECT pg_temp.en_tant(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
DO $a4$
DECLARE
  e jsonb := public.ecart_ville_pays_direction(pg_temp.u('k1'));
BEGIN
  IF (e ->> 'a_corriger')::boolean OR e ->> 'confirme_le' IS NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : la direction ne lit pas la reponse : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : la direction lit « confirmee par la personne »';
END
$a4$;
RESET ROLE;

-- =====================================================================
-- (4) Une autre ville, puis le retour : la reponse est a redonner
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $autre$
DECLARE
  e jsonb;
BEGIN
  PERFORM public.enregistrer_ma_ville(current_setting('h20.monrovia')::bigint);
  e := public.mon_ecart_ville_pays();
  IF (e ->> 'ecart')::boolean OR (e ->> 'a_corriger')::boolean OR e ->> 'pays_ville' <> 'LR' THEN
    RAISE EXCEPTION 'H20 ROUGE : Monrovia, au Liberia, rend un ecart : %', e;
  END IF;
  PERFORM public.enregistrer_ma_ville(current_setting('h20.liberia')::bigint);
  e := public.mon_ecart_ville_pays();
  IF NOT (e ->> 'a_corriger')::boolean THEN
    RAISE EXCEPTION 'H20 ROUGE : la reponse d''avant a survecu au changement de ville : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : une ville dans le pays efface l''ecart ; une nouvelle ville se confirme de nouveau';
  PERFORM public.enregistrer_ma_ville(current_setting('h20.monrovia')::bigint);
END
$autre$;
RESET ROLE;

DO $fuseau_suit$
BEGIN
  IF (SELECT c.fuseau_iana FROM public.candidatures c WHERE c.id = pg_temp.u('k1')) <> 'Africa/Monrovia'
     OR (SELECT tp.timezone_iana FROM public.teacher_profiles tp WHERE tp.profile_id = pg_temp.u('c1'))
        <> 'Africa/Monrovia' THEN
    RAISE EXCEPTION 'H20 ROUGE : la correction de la ville ne corrige pas le fuseau';
  END IF;
  RAISE NOTICE 'H20 OK : corriger sa ville corrige le fuseau de la candidature et du profil';
END
$fuseau_suit$;

-- Un autre pays declare rend la reponse caduque.
SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT public.confirmer_ma_ville(current_setting('h20.liberia')::bigint, 'LR') IS NOT NULL AS confirme;
RESET ROLE;
UPDATE public.candidatures SET pays_residence = 'GM' WHERE id = pg_temp.u('k1');
SELECT pg_temp.en_tant(pg_temp.u('c1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $caduque$
DECLARE
  e jsonb := public.mon_ecart_ville_pays();
BEGIN
  IF e ->> 'pays_declare' <> 'GM' OR NOT (e ->> 'a_corriger')::boolean THEN
    RAISE EXCEPTION 'H20 ROUGE : la reponse donnee pour un autre pays declare vaut encore : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : un autre pays declare redemande la reponse';
END
$caduque$;
RESET ROLE;

-- =====================================================================
-- (5) Sans ville : le pays du fuseau ; fuseau generique : rien
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('c2'), 'teacher');
SET LOCAL ROLE authenticated;
DO $c2$
DECLARE
  e jsonb := public.mon_ecart_ville_pays();
  r jsonb;
BEGIN
  IF e ->> 'source' <> 'fuseau' OR e ->> 'pays_ville' <> 'SN' OR e ->> 'pays_declare' <> 'GM'
     OR NOT (e ->> 'a_corriger')::boolean OR e ->> 'ville' IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : ecart par le fuseau : %', e;
  END IF;
  -- Il choisit Banjul : plus d'ecart.
  r := public.confirmer_ma_ville(current_setting('h20.banjul')::bigint, 'GM');
  IF (r -> 'ecart' ->> 'ecart')::boolean OR r -> 'ecart' ->> 'confirme_le' IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : une ville dans le pays declare est confirmee comme un ecart : %', r;
  END IF;
  RAISE NOTICE 'H20 OK : sans ville, le fuseau dit le pays ; une ville du pays efface l''ecart sans reponse';
END
$c2$;
RESET ROLE;

DO $c2l$
BEGIN
  IF EXISTS (SELECT 1 FROM public.lieux l WHERE l.profil_id = pg_temp.u('c2') AND l.pays_confirme_le IS NOT NULL)
     OR (SELECT c.fuseau_iana FROM public.candidatures c WHERE c.id = pg_temp.u('k2')) <> 'Africa/Banjul' THEN
    RAISE EXCEPTION 'H20 ROUGE : reponse ecrite sans ecart, ou fuseau de la candidature non suivi';
  END IF;
  RAISE NOTICE 'H20 OK : aucune reponse sans ecart';
END
$c2l$;

SELECT pg_temp.en_tant(pg_temp.u('c3'), 'teacher');
SET LOCAL ROLE authenticated;
DO $c3$
DECLARE
  e jsonb := public.mon_ecart_ville_pays();
BEGIN
  IF (e ->> 'ecart')::boolean OR e ->> 'pays_ville' IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : un fuseau generique rend un ecart : %', e;
  END IF;
  RAISE NOTICE 'H20 OK : fuseau generique, pas d''ecart';
END
$c3$;
RESET ROLE;

-- Un compte desactive ne confirme rien (la garde du compte de enregistrer_ma_ville, recopiee).
UPDATE public.profiles SET account_status = 'disabled' WHERE id = pg_temp.u('c3');
SELECT pg_temp.en_tant(pg_temp.u('c3'), 'teacher');
SET LOCAL ROLE authenticated;
DO $c3d$
BEGIN
  BEGIN
    PERFORM public.confirmer_ma_ville(current_setting('h20.liberia')::bigint, 'LR');
    RAISE EXCEPTION 'H20 ROUGE : un compte desactive confirme une ville';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H20 OK : un compte desactive ne confirme rien';
END
$c3d$;
RESET ROLE;

-- =====================================================================
-- (6) L'enseignant dans son pays ; les refus ; la famille
-- =====================================================================
SELECT pg_temp.en_tant(pg_temp.u('t1'), 'teacher');
SET LOCAL ROLE authenticated;
DO $t1$
DECLARE
  e jsonb;
BEGIN
  PERFORM public.enregistrer_ma_ville(current_setting('h20.riyadh')::bigint);
  e := public.mon_ecart_ville_pays();
  IF (e ->> 'ecart')::boolean OR e ->> 'pays_declare' <> 'SA' THEN
    RAISE EXCEPTION 'H20 ROUGE : l''enseignant dans son pays a un ecart : %', e;
  END IF;
  BEGIN
    PERFORM public.confirmer_ma_ville(current_setting('h20.riyadh')::bigint, 'XX');
    RAISE EXCEPTION 'H20 ROUGE : pays inconnu accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  BEGIN
    PERFORM public.confirmer_ma_ville(-1, 'SA');
    RAISE EXCEPTION 'H20 ROUGE : ville inconnue acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  RAISE NOTICE 'H20 OK : enseignant dans son pays sans ecart ; pays et ville inconnus refuses';
END
$t1$;
RESET ROLE;

SELECT pg_temp.en_tant(pg_temp.u('g1'), 'guardian', pg_temp.u('f1'));
SET LOCAL ROLE authenticated;
DO $g1$
BEGIN
  IF public.mon_ecart_ville_pays() IS NOT NULL THEN
    RAISE EXCEPTION 'H20 ROUGE : une famille a un ecart';
  END IF;
  BEGIN
    PERFORM public.confirmer_ma_ville(current_setting('h20.dakar')::bigint, 'SN');
    RAISE EXCEPTION 'H20 ROUGE : une famille confirme une ville hors pays';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.ecart_ville_pays_direction(pg_temp.u('k1'));
    RAISE EXCEPTION 'H20 ROUGE : une famille lit la porte de la direction';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H20 OK : rien ne change pour une famille';
END
$g1$;
RESET ROLE;

SELECT pg_temp.en_tant(NULL, 'anon');
SET LOCAL ROLE authenticated;
DO $sans$
BEGIN
  BEGIN
    PERFORM public.mon_ecart_ville_pays();
    RAISE EXCEPTION 'H20 ROUGE : ecart lu sans compte';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.confirmer_ma_ville(current_setting('h20.dakar')::bigint, 'SN');
    RAISE EXCEPTION 'H20 ROUGE : ville confirmee sans compte';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H20 OK : sans compte, tout est refuse';
END
$sans$;
RESET ROLE;

-- =====================================================================
-- (7) Droits
-- =====================================================================
DO $droits$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY['public.mon_ecart_ville_pays()', 'public.confirmer_ma_ville(bigint,text)',
                           'public.ecart_ville_pays_direction(uuid)'] LOOP
    IF has_function_privilege('anon', f, 'EXECUTE') OR NOT has_function_privilege('authenticated', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H20 ROUGE : droits de %', f;
    END IF;
  END LOOP;
  FOREACH f IN ARRAY ARRAY['private.ecart_ville_pays(uuid)', 'private.lieux_candidature_fuseau()',
                           'private.lieux_pays_confirme_suit()'] LOOP
    IF has_function_privilege('anon', f, 'EXECUTE') OR has_function_privilege('authenticated', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H20 ROUGE : % ouverte a un client', f;
    END IF;
  END LOOP;
  IF has_table_privilege('authenticated', 'private.fuseaux_pays', 'SELECT')
     OR has_table_privilege('anon', 'private.fuseaux_pays', 'SELECT')
     OR has_column_privilege('authenticated', 'public.lieux', 'pays_confirme_le', 'UPDATE')
     OR has_column_privilege('anon', 'public.lieux', 'pays_confirme_le', 'SELECT') THEN
    RAISE EXCEPTION 'H20 ROUGE : une table est ouverte a un client';
  END IF;
  IF (SELECT count(*) FROM private.fuseaux_pays) <> 518
     OR (SELECT pays_code FROM private.fuseaux_pays WHERE fuseau = 'America/Costa_Rica') <> 'CR' THEN
    RAISE EXCEPTION 'H20 ROUGE : table des fuseaux incomplete';
  END IF;
  IF EXISTS (SELECT 1 FROM private.fuseaux_pays WHERE fuseau IN ('UTC', 'Etc/UTC', 'GMT')) THEN
    RAISE EXCEPTION 'H20 ROUGE : un fuseau generique a un pays';
  END IF;
  RAISE NOTICE 'H20 OK : droits fermes a anon, porte privee fermee aux clients, 518 fuseaux';
END
$droits$;

ROLLBACK;
