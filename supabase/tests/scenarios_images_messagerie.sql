-- IMAGES-MESSAGERIE (16/11/2026) : images de messagerie et coeurs, partie serveur.
-- RLS (un non-participant est refuse), mineur refuse, limite de 20 par heure,
-- confirmation signee, coeur pose / retire / compte, image expiree lue comme
-- supprimee, purge reservee au role de service.
-- A rejouer sur une base NEUVE apres toutes les migrations (fixtures annulees).
\o /dev/null
BEGIN;

-- ------------------------------------------------------------
-- Outils de test (schema temporaire de la session)
-- ------------------------------------------------------------
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_build_object('role', p_role))::text;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.ok(p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('test.com_n',
    (coalesce(nullif(pg_catalog.current_setting('test.com_n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  PERFORM pg_temp.ok(p_label);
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
  PERFORM pg_temp.ok(p_label);
END $$;

GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.ok(text),
  pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text) TO authenticated, agent_ro;

-- ------------------------------------------------------------
-- Fixtures (donnees inventees)
-- ------------------------------------------------------------
INSERT INTO auth.users(id, email) VALUES
 ('c0000000-0000-4000-8000-0000000000a1','com-admin@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000a2','com-compta@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000a3','com-ctrl@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000b1','com-t1@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000b2','com-t2@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000b3','com-td@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000d1','com-g1@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000d2','com-g1b@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000d3','com-g2@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000d4','com-g4@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000e1','com-e1@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000e2','com-e2@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000e3','com-s3@test.invalid'),
 ('c0000000-0000-4000-8000-0000000000e4','com-e4@test.invalid');
INSERT INTO public.households(id, timezone) VALUES
 ('c0000000-0000-4000-8000-0000000000f1','Europe/Paris'),
 ('c0000000-0000-4000-8000-0000000000f2','Europe/Paris'),
 ('c0000000-0000-4000-8000-0000000000f3','Europe/Paris'),
 ('c0000000-0000-4000-8000-0000000000f4','Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('c0000000-0000-4000-8000-0000000000a1','COM-ADM-0001','admin',NULL,'Direction','Com','active','female'),
 ('c0000000-0000-4000-8000-0000000000a2','COM-CPT-0001','accountant',NULL,'Comptable','Com','active','male'),
 ('c0000000-0000-4000-8000-0000000000a3','COM-CTL-0001','controller',NULL,'Controleur','Com','active','male'),
 ('c0000000-0000-4000-8000-0000000000b1','COM-ENS-0001','teacher',NULL,'Maryam','Exemple','provisional_active','female'),
 ('c0000000-0000-4000-8000-0000000000b2','COM-ENS-0002','teacher',NULL,'Ibrahim','Exemple','provisional_active','male'),
 ('c0000000-0000-4000-8000-0000000000b3','COM-ENS-0003','teacher',NULL,'Desactive','Exemple','provisional_active','male'),
 ('c0000000-0000-4000-8000-0000000000d1','COM-TUT-0001','guardian','c0000000-0000-4000-8000-0000000000f1','Amina','Foyer1','active','female'),
 ('c0000000-0000-4000-8000-0000000000d2','COM-TUT-0002','guardian','c0000000-0000-4000-8000-0000000000f1','Karim','Foyer1','active','male'),
 ('c0000000-0000-4000-8000-0000000000d3','COM-TUT-0003','guardian','c0000000-0000-4000-8000-0000000000f2','Sara','Foyer2','active','female'),
 ('c0000000-0000-4000-8000-0000000000d4','COM-TUT-0004','guardian','c0000000-0000-4000-8000-0000000000f4','Nadia','Foyer4','active','female'),
 ('c0000000-0000-4000-8000-0000000000e1','COM-ELV-0001','student','c0000000-0000-4000-8000-0000000000f1','Yasmine','Foyer1','active','female'),
 ('c0000000-0000-4000-8000-0000000000e2','COM-ELV-0002','student','c0000000-0000-4000-8000-0000000000f2','Adam','Foyer2','active','male'),
 ('c0000000-0000-4000-8000-0000000000e3','COM-ELV-0003','student','c0000000-0000-4000-8000-0000000000f3','Hamza','Adulte','active','male'),
 ('c0000000-0000-4000-8000-0000000000e4','COM-ELV-0004','student','c0000000-0000-4000-8000-0000000000f4','Lina','Foyer4','active','female');
-- E1 est mineur en interface standard : la regle tient sans l'interface guidee.
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 ('c0000000-0000-4000-8000-0000000000e1','minor','standard'),
 ('c0000000-0000-4000-8000-0000000000e2','minor','child'),
 ('c0000000-0000-4000-8000-0000000000e3','autonomous','standard'),
 ('c0000000-0000-4000-8000-0000000000e4','minor','child');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 ('c0000000-0000-4000-8000-0000000000c1','c0000000-0000-4000-8000-0000000000b1','enfant',5,'An-Nour Test',1,9,'Europe/Paris'),
 ('c0000000-0000-4000-8000-0000000000c2','c0000000-0000-4000-8000-0000000000b2','enfant',5,'Al-Fajr Test',2,10,'Europe/Paris'),
 ('c0000000-0000-4000-8000-0000000000c3','c0000000-0000-4000-8000-0000000000b3','enfant',5,'Ad-Duha Test',3,11,'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 ('c0000000-0000-4000-8000-0000000000c1','c0000000-0000-4000-8000-0000000000e1'),
 ('c0000000-0000-4000-8000-0000000000c1','c0000000-0000-4000-8000-0000000000e2'),
 ('c0000000-0000-4000-8000-0000000000c1','c0000000-0000-4000-8000-0000000000e3'),
 ('c0000000-0000-4000-8000-0000000000c2','c0000000-0000-4000-8000-0000000000e4');


-- Le secret de confirmation (le meme que celui de la bibliotheque, fixture de test).
INSERT INTO private.library_upload_confirmation_secrets(singleton, secret)
VALUES (true, 'secret-de-test-images-messagerie-0123456789')
ON CONFLICT (singleton) DO UPDATE SET secret = EXCLUDED.secret;

CREATE FUNCTION pg_temp.signature(p_id uuid, p_sha text, p_octets bigint) RETURNS text
LANGUAGE sql AS $$
  SELECT pg_catalog.encode(extensions.hmac(
    pg_catalog.convert_to('message-image-v1' || E'\n' || p_id::text || E'\n' || p_sha || E'\n' || p_octets::text, 'UTF8'),
    pg_catalog.convert_to('secret-de-test-images-messagerie-0123456789', 'UTF8'), 'sha256'), 'hex')
$$;
GRANT EXECUTE ON FUNCTION pg_temp.signature(uuid, text, bigint) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.ok(text),
  pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text) TO service_role;

-- ------------------------------------------------------------
-- 1. Droits : RLS, aucun privilege d'ecriture, fonctions fermees
-- ------------------------------------------------------------
DO $acl$
DECLARE f regprocedure;
BEGIN
  IF NOT (SELECT c.relrowsecurity FROM pg_class c WHERE c.oid = 'public.com_message_images'::regclass)
     OR NOT (SELECT c.relrowsecurity FROM pg_class c WHERE c.oid = 'public.com_message_coeurs'::regclass) THEN
    RAISE EXCEPTION 'ROUGE : RLS absente';
  END IF;
  IF has_table_privilege('authenticated', 'public.com_message_images', 'INSERT,UPDATE,DELETE')
     OR has_table_privilege('authenticated', 'public.com_message_coeurs', 'INSERT,UPDATE,DELETE')
     OR has_table_privilege('anon', 'public.com_message_images', 'SELECT')
     OR has_table_privilege('service_role', 'public.com_message_images', 'INSERT,UPDATE,DELETE')
     OR has_table_privilege('agent_ro', 'public.com_message_images', 'SELECT,INSERT,UPDATE,DELETE')
     OR has_table_privilege('agent_ro', 'public.com_message_coeurs', 'SELECT,INSERT,UPDATE,DELETE')
     OR has_column_privilege('authenticated', 'public.com_message_images', 'cle_r2', 'SELECT')
     OR has_column_privilege('authenticated', 'public.com_message_images', 'cle_miniature', 'SELECT') THEN
    RAISE EXCEPTION 'ROUGE : privilege de table ou de colonne inattendu';
  END IF;
  PERFORM pg_temp.ok('RLS active, aucune ecriture directe, cles R2 illisibles par un client');
  FOREACH f IN ARRAY ARRAY[
    'public.message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)'::regprocedure,
    'public.message_image_lire_depot(uuid)'::regprocedure,
    'public.message_image_confirmer(uuid,text,text,text,text)'::regprocedure,
    'public.message_image_annuler(uuid)'::regprocedure,
    'public.message_images_a_signer(uuid,uuid)'::regprocedure,
    'public.aimer_message(uuid)'::regprocedure,
    'public.ne_plus_aimer_message(uuid)'::regprocedure] LOOP
    IF NOT has_function_privilege('authenticated', f, 'EXECUTE')
       OR has_function_privilege('anon', f, 'EXECUTE')
       OR has_function_privilege('service_role', f, 'EXECUTE')
       OR has_function_privilege('agent_ro', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'ROUGE : ACL EXECUTE de %', f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid = f AND p.prosecdef
                   AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'ROUGE : % sans DEFINER a search_path vide', f;
    END IF;
  END LOOP;
  PERFORM pg_temp.ok('RPC clientes : authenticated seul, DEFINER a search_path vide');
  FOREACH f IN ARRAY ARRAY[
    'public.message_images_purge_lire(integer)'::regprocedure,
    'public.message_images_purge_marquer(uuid[])'::regprocedure] LOOP
    IF has_function_privilege('authenticated', f, 'EXECUTE')
       OR has_function_privilege('anon', f, 'EXECUTE')
       OR has_function_privilege('agent_ro', f, 'EXECUTE')
       OR NOT has_function_privilege('service_role', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'ROUGE : ACL EXECUTE de %', f;
    END IF;
  END LOOP;
  PERFORM pg_temp.ok('RPC de purge : role de service seul');
  IF has_function_privilege('authenticated', 'private.com_image_droits(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'private.com_coeur_poser(uuid,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'ROUGE : predicat prive executable par un client';
  END IF;
  PERFORM pg_temp.ok('predicats prives fermes aux clients');
END $acl$;

-- ------------------------------------------------------------
-- 2. Un fil, des messages
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $fil$
DECLARE v_fil jsonb; v jsonb;
BEGIN
  v_fil := public.com_ouvrir_conversation('classe','c0000000-0000-4000-8000-0000000000c1',
                                          'c0000000-0000-4000-8000-0000000000b1');
  PERFORM set_config('test.f1', v_fil ->> 'id', true);
  v := public.com_envoyer_message((v_fil ->> 'id')::uuid, 'Voici la page.', 'c0000000-0000-4000-8000-000000000201');
  PERFORM set_config('test.m1', v ->> 'id', true);
  v := public.com_envoyer_message((v_fil ->> 'id')::uuid, 'Et la suivante.', 'c0000000-0000-4000-8000-000000000202');
  PERFORM set_config('test.m2', v ->> 'id', true);
  PERFORM pg_temp.ok('fixture : un fil et deux messages de la tutrice');
END $fil$;
RESET ROLE;

-- ------------------------------------------------------------
-- 3. Mineur refuse, non-participant refuse
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000e1','student');
SET LOCAL ROLE authenticated;
DO $mineur$
DECLARE v_msg text;
BEGIN
  BEGIN
    PERFORM public.message_image_demander(current_setting('test.m1')::uuid, 'image/jpeg', 1000, 'image/jpeg', 100, 800, 600, NULL);
    RAISE EXCEPTION 'ROUGE : un mineur a depose une image';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    PERFORM pg_temp.vrai(SQLSTATE = '42501' AND v_msg = 'ImageMineurRefuse', 'eleve mineur : refus net ImageMineurRefuse');
  END;
END $mineur$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d3','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m1')::uuid, 'image/jpeg', 1000, 'image/jpeg', 100, 800, 600, NULL)$$,
  '42501', 'non-participant : depot refuse');
SELECT pg_temp.refus($$SELECT public.message_images_a_signer(current_setting('test.f1')::uuid, NULL)$$,
  '42501', 'non-participant : lecture des images refusee');
SELECT pg_temp.refus($$SELECT public.aimer_message(current_setting('test.m1')::uuid)$$,
  '42501', 'non-participant : coeur refuse');
SELECT pg_temp.refus($$SELECT public.ne_plus_aimer_message(current_setting('test.m1')::uuid)$$,
  '42501', 'non-participant : retrait de coeur refuse');
RESET ROLE;

-- ------------------------------------------------------------
-- 4. Depot, relecture, confirmation signee (la tutrice)
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $depot$
DECLARE v jsonb; v2 jsonb; v_id uuid; v_sha text := repeat('ab', 32);
BEGIN
  v := public.message_image_demander(current_setting('test.m1')::uuid, 'image/jpeg', 150000, 'image/webp', 8000, 800, 600, '#A1B2C3');
  v_id := (v ->> 'image_id')::uuid;
  PERFORM set_config('test.i1', v ->> 'image_id', true);
  PERFORM pg_temp.vrai((v ->> 'cle_r2') = 'fils/' || current_setting('test.f1') || '/' || (v ->> 'image_id') || '.jpg'
    AND (v ->> 'cle_miniature') = 'fils/' || current_setting('test.f1') || '/' || (v ->> 'image_id') || '-min.webp',
    'cles fabriquees par le serveur : fils/<fil>/<uuid>.jpg et -min.webp');
  v2 := public.message_image_demander(current_setting('test.m1')::uuid, 'image/jpeg', 150001, 'image/webp', 8000, 800, 600, '#a1b2c3');
  PERFORM pg_temp.vrai(v2 ->> 'image_id' = v ->> 'image_id', 'redemande du meme depot : meme image, memes cles');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m1')::uuid, 'image/png', 1000, 'image/webp', 8000, 800, 600, NULL)$$,
    '23505', 'une seule image par message (autre type : refus)');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m2')::uuid, 'image/gif', 1000, 'image/webp', 8000, 800, 600, NULL)$$,
    '22023', 'type GIF refuse');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m2')::uuid, 'image/jpeg', 2097153, 'image/webp', 8000, 800, 600, NULL)$$,
    '22023', 'image de plus de 2 Mo refusee');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m2')::uuid, 'image/jpeg', 1000, 'image/webp', 102401, 800, 600, NULL)$$,
    '22023', 'miniature de plus de 100 Ko refusee');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander(current_setting('test.m2')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 800, 600, 'rouge')$$,
    '22023', 'couleur moyenne invalide refusee');
  PERFORM pg_temp.refus($$SELECT public.message_image_demander('c0000000-0000-4000-8000-00000000dead', 'image/jpeg', 1000, 'image/webp', 100, 800, 600, NULL)$$,
    '42501', 'message inconnu : refus');
  v2 := public.message_image_lire_depot(v_id);
  PERFORM pg_temp.vrai(v2 ->> 'cle_r2' = v ->> 'cle_r2' AND (v2 ->> 'octets')::int = 150001,
    'relecture du depot par son auteur');
  -- Avant confirmation : l'autre tuteur du foyer ne voit pas l'image en attente.
  PERFORM pg_temp.refus(format($$SELECT public.message_image_confirmer('%s', '%s', 'image/jpeg', 'image/webp', '%s')$$,
      v_id, v_sha, repeat('0', 64)),
    '42501', 'confirmation : signature fausse refusee');
  PERFORM pg_temp.refus(format($$SELECT public.message_image_confirmer('%s', 'pasunsha', 'image/jpeg', 'image/webp', '%s')$$,
      v_id, repeat('0', 64)),
    '42501', 'confirmation : empreinte mal formee refusee');
END $depot$;
RESET ROLE;

-- Le second tuteur du foyer : en attente, il ne voit rien ; il ne confirme pas.
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d2','guardian');
SET LOCAL ROLE authenticated;
DO $attente$
DECLARE v jsonb; m jsonb;
BEGIN
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1');
  -- IMAGES-CORRECTIF : le message dont l'image n'est pas confirmee n'est rendu qu'a son auteur.
  PERFORM pg_temp.vrai(m IS NULL
    AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1')),
    'lecture du fil : le message dont l''image est en attente n''est pas rendu a l''autre tuteur');
  PERFORM pg_temp.vrai((v ->> 'non_lus')::int = 1,
    'lecture du fil : le message dont l''image est en attente ne compte pas dans les non lus');
  PERFORM pg_temp.vrai(public.message_images_a_signer(current_setting('test.f1')::uuid, NULL) = '[]'::jsonb,
    'liste des images : une image en attente n''est pas rendue a l''autre tuteur');
  PERFORM pg_temp.refus(format($$SELECT public.message_image_confirmer('%s', '%s', 'image/jpeg', 'image/webp', '%s')$$,
      current_setting('test.i1'), repeat('ab', 32), pg_temp.signature(current_setting('test.i1')::uuid, repeat('ab', 32), 150001)),
    '42501', 'confirmation par un autre que l''auteur refusee');
END $attente$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $confirmer$
DECLARE v jsonb; m jsonb;
BEGIN
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1');
  PERFORM pg_temp.vrai(m -> 'image' ->> 'etat' = 'en_attente' AND (m -> 'image' ->> 'largeur')::int = 800,
    'l''auteur voit son image en attente dans la lecture du fil');
  PERFORM pg_temp.refus(format($$SELECT public.message_image_confirmer('%s', '%s', 'image/png', 'image/webp', '%s')$$,
      current_setting('test.i1'), repeat('ab', 32), pg_temp.signature(current_setting('test.i1')::uuid, repeat('ab', 32), 150001)),
    '22023', 'confirmation : type reel different du type annonce refuse');
  v := public.message_image_confirmer(current_setting('test.i1')::uuid, repeat('ab', 32), 'image/jpeg', 'image/webp',
         pg_temp.signature(current_setting('test.i1')::uuid, repeat('ab', 32), 150001));
  PERFORM pg_temp.vrai(v ->> 'etat' = 'confirmee', 'confirmation signee : etat confirmee');
  PERFORM pg_temp.refus(format($$SELECT public.message_image_confirmer('%s', '%s', 'image/jpeg', 'image/webp', '%s')$$,
      current_setting('test.i1'), repeat('ab', 32), pg_temp.signature(current_setting('test.i1')::uuid, repeat('ab', 32), 150001)),
    '42501', 'confirmation rejouee : refusee');
END $confirmer$;
RESET ROLE;

-- ------------------------------------------------------------
-- 5. Lecture : metadonnees dans le fil, cles en une fois, RLS de la table
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d2','guardian');
SET LOCAL ROLE authenticated;
DO $lecture$
DECLARE v jsonb; m jsonb; l jsonb;
BEGIN
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1');
  PERFORM pg_temp.vrai(m -> 'image' ->> 'id' = current_setting('test.i1')
    AND m -> 'image' ->> 'etat' = 'confirmee'
    AND (m -> 'image' ->> 'largeur')::int = 800 AND (m -> 'image' ->> 'hauteur')::int = 600
    AND m -> 'image' ->> 'couleur_moyenne' = '#a1b2c3'
    AND NOT (m -> 'image' ? 'cle_r2') AND NOT (m::text LIKE '%fils/%'),
    'lecture du fil : id, largeur, hauteur, couleur_moyenne, etat ; aucune cle R2');
  l := public.message_images_a_signer(current_setting('test.f1')::uuid, NULL);
  PERFORM pg_temp.vrai(jsonb_array_length(l) = 1 AND l -> 0 ->> 'etat' = 'confirmee'
    AND l -> 0 ->> 'cle' LIKE 'fils/%-min.webp' AND l -> 0 ->> 'mime' = 'image/webp',
    'liste : la miniature du fil, en un seul appel');
  l := public.message_images_a_signer(current_setting('test.f1')::uuid, current_setting('test.i1')::uuid);
  PERFORM pg_temp.vrai(jsonb_array_length(l) = 1 AND l -> 0 ->> 'cle' LIKE 'fils/%.jpg'
    AND l -> 0 ->> 'cle' NOT LIKE '%-min.%' AND l -> 0 ->> 'mime' = 'image/jpeg',
    'image precise : la cle de l''image complete');
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.com_message_images) = 1,
    'RLS : un participant lit la ligne de l''image');
  PERFORM pg_temp.refus($$SELECT cle_r2 FROM public.com_message_images$$, '42501',
    'la cle R2 n''est pas une colonne lisible par un client');
  PERFORM pg_temp.refus($$INSERT INTO public.com_message_images(message_id) VALUES (gen_random_uuid())$$, '42501',
    'aucune ecriture directe dans la table des images');
END $lecture$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d3','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT count(*) FROM public.com_message_images) = 0
  AND (SELECT count(*) FROM public.com_message_coeurs) = 0,
  'RLS : un non-participant ne lit aucune image ni aucun coeur');
RESET ROLE;

-- ------------------------------------------------------------
-- 5 bis. IMAGES-CORRECTIF : confirmee_le, depot annule, liste des fils
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $corr1$
DECLARE v jsonb; m jsonb; v_id uuid; l jsonb;
BEGIN
  PERFORM pg_temp.vrai((SELECT confirmee_le IS NOT NULL FROM public.com_message_images
                         WHERE id = current_setting('test.i1')::uuid),
    'la confirmation pose confirmee_le');
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1');
  PERFORM pg_temp.vrai(m IS NOT NULL, 'l''auteur voit son message une fois l''image confirmee');
  -- Un message dont le depot est annule : rendu a personne, pas meme a son auteur.
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000203');
  PERFORM set_config('test.m3', v ->> 'id', true);
  v := public.message_image_demander(current_setting('test.m3')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  v_id := (v ->> 'image_id')::uuid;
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m3');
  PERFORM pg_temp.vrai(m IS NOT NULL AND m -> 'image' ->> 'etat' = 'en_attente',
    'l''auteur voit son message dont l''image est en attente');
  l := public.com_lister_fils();
  PERFORM pg_temp.vrai((SELECT e -> 'messages' -> -1 ->> 'id' FROM jsonb_array_elements(l) e
                         WHERE e ->> 'id' = current_setting('test.f1')) = current_setting('test.m3'),
    'liste des fils : l''auteur voit son message en attente comme dernier message');
  -- C3, verification du 04/12, point 2 : l'age du depot se juge a l'horloge
  -- de la base ; sous 10 minutes, il ne s'abandonne pas.
  PERFORM pg_catalog.set_config('test.i3', v_id::text, true);
  PERFORM pg_temp.vrai((public.message_image_lire_depot(v_id) ->> 'age_s')::bigint BETWEEN 0 AND 60,
    'lire_depot rend l''age du depot, calcule par la base');
  PERFORM pg_temp.refus(pg_catalog.format('SELECT public.message_image_annuler(%L::uuid)', v_id),
    '55000', 'un depot de moins de 10 minutes ne s''abandonne pas (ImageDepotEnCours)');
END $corr1$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT etat FROM public.com_message_images
                      WHERE id = current_setting('test.i3')::uuid) = 'en_attente',
  'refuse : le depot reste en attente');
UPDATE public.com_message_images SET cree_le = cree_le - interval '11 minutes'
 WHERE id = current_setting('test.i3')::uuid;
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $corr1b$
DECLARE v jsonb; l jsonb; v_id uuid := current_setting('test.i3')::uuid;
BEGIN
  PERFORM pg_temp.vrai((public.message_image_lire_depot(v_id) ->> 'age_s')::bigint >= 600,
    'passe 10 minutes, l''age rendu le dit');
  PERFORM pg_temp.vrai(public.message_image_annuler(v_id), 'depot annule');
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m3')),
    'depot annule (supprimee sans confirmee_le) : le message n''est rendu a personne, pas meme a son auteur');
  l := public.com_lister_fils();
  PERFORM pg_temp.vrai((SELECT e -> 'messages' -> -1 ->> 'id' FROM jsonb_array_elements(l) e
                         WHERE e ->> 'id' = current_setting('test.f1')) = current_setting('test.m2'),
    'liste des fils : le message annule n''est plus le dernier message');
END $corr1b$;
RESET ROLE;

-- Un message dont l'image est en attente n'est jamais le dernier message de la liste de l'autre tuteur.
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $corr2$
DECLARE v jsonb;
BEGIN
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000204');
  PERFORM set_config('test.m4', v ->> 'id', true);
  PERFORM public.message_image_demander(current_setting('test.m4')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
END $corr2$;
RESET ROLE;
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d2','guardian');
SET LOCAL ROLE authenticated;
DO $corr3$
DECLARE l jsonb;
BEGIN
  l := public.com_lister_fils();
  PERFORM pg_temp.vrai((SELECT e -> 'messages' -> -1 ->> 'id' FROM jsonb_array_elements(l) e
                         WHERE e ->> 'id' = current_setting('test.f1')) = current_setting('test.m2')
     AND (SELECT (e ->> 'non_lus')::int FROM jsonb_array_elements(l) e
           WHERE e ->> 'id' = current_setting('test.f1')) = 2,
    'liste des fils : l''autre tuteur ne voit ni dernier message ni non lu pour une image en attente');
END $corr3$;
RESET ROLE;

-- ------------------------------------------------------------
-- 5 ter. C3, revue adverse finale du 04/12, point 1 : un contenu refuse par
-- le serveur a la confirmation s'abandonne SANS le delai de 10 minutes, par
-- une RPC reservee a la cle de service (message_image_abandonner_contenu_refuse).
-- ------------------------------------------------------------
SELECT set_config('test.i4', (SELECT id::text FROM public.com_message_images
                               WHERE message_id = current_setting('test.m4')::uuid), true);
SELECT pg_temp.vrai(
  NOT has_function_privilege('authenticated', 'public.message_image_abandonner_contenu_refuse(uuid, uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.message_image_abandonner_contenu_refuse(uuid, uuid)', 'EXECUTE')
  AND NOT has_function_privilege('public', 'public.message_image_abandonner_contenu_refuse(uuid, uuid)', 'EXECUTE')
  AND has_function_privilege('service_role', 'public.message_image_abandonner_contenu_refuse(uuid, uuid)', 'EXECUTE')
  AND (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""'] FROM pg_catalog.pg_proc p
        WHERE p.oid = 'public.message_image_abandonner_contenu_refuse(uuid, uuid)'::regprocedure),
  'abandon du contenu refuse : service_role seulement, DEFINER, search_path vide');
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus(pg_catalog.format(
    'SELECT public.message_image_abandonner_contenu_refuse(%L::uuid, %L::uuid)',
    current_setting('test.i4'), 'c0000000-0000-4000-8000-0000000000d1'),
  '42501', 'un compte n''appelle pas l''abandon du contenu refuse, meme pour son propre depot');
RESET ROLE;
SET LOCAL ROLE service_role;
SELECT pg_temp.refus($$SELECT public.message_image_abandonner_contenu_refuse(NULL, NULL)$$,
  '22023', 'abandon du contenu refuse : parametres nuls refuses');
SELECT pg_temp.vrai(NOT public.message_image_abandonner_contenu_refuse(
    current_setting('test.i4')::uuid, 'c0000000-0000-4000-8000-0000000000d2'),
  'abandon du contenu refuse : sans effet pour un autre que l''auteur');
SELECT pg_temp.vrai(public.message_image_abandonner_contenu_refuse(
    current_setting('test.i4')::uuid, 'c0000000-0000-4000-8000-0000000000d1')
  AND NOT public.message_image_abandonner_contenu_refuse(
    current_setting('test.i4')::uuid, 'c0000000-0000-4000-8000-0000000000d1'),
  'abandon du contenu refuse : passe sous 10 minutes, une fois, sans effet ensuite');
RESET ROLE;
SELECT pg_temp.vrai((SELECT etat = 'supprimee' AND supprimee_le IS NOT NULL AND confirmee_le IS NULL
    AND cree_le > clock_timestamp() - interval '10 minutes'
    FROM public.com_message_images WHERE id = current_setting('test.i4')::uuid),
  'abandon du contenu refuse : depot de moins de 10 minutes passe a supprimee');
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.com_lire_fil(current_setting('test.f1')::uuid) -> 'messages') e
     WHERE e ->> 'id' = current_setting('test.m4')),
  'abandon du contenu refuse : le message n''est plus rendu, pas meme a son auteur');
RESET ROLE;

-- ------------------------------------------------------------
-- 6. Coeurs
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $coeurs1$
DECLARE v jsonb;
BEGIN
  v := public.aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 1 AND (v ->> 'aime_par_moi')::boolean, 'coeur pose : 1, aime_par_moi');
  v := public.aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 1, 'coeur repose : sans effet (toujours 1)');
END $coeurs1$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000b1','teacher');
SET LOCAL ROLE authenticated;
DO $coeurs2$
DECLARE v jsonb;
BEGIN
  v := public.aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 2 AND (v ->> 'aime_par_moi')::boolean, 'l''enseignante pose le sien : 2 coeurs');
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  PERFORM pg_temp.vrai((SELECT (e ->> 'coeurs')::int = 2 AND (e ->> 'aime_par_moi')::boolean
      FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1')),
    'lecture du fil : coeurs = 2, aime_par_moi vrai pour elle');
END $coeurs2$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $coeurs3$
DECLARE v jsonb;
BEGIN
  v := public.ne_plus_aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 1 AND NOT (v ->> 'aime_par_moi')::boolean, 'coeur retire : 1, plus aime');
  v := public.ne_plus_aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 1 AND NOT (v ->> 'aime_par_moi')::boolean, 'retrait repete : sans effet');
  v := public.aimer_message(current_setting('test.m1')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 2 AND (v ->> 'aime_par_moi')::boolean, 'coeur repose apres retrait : 2');
  v := public.ne_plus_aimer_message(current_setting('test.m2')::uuid);
  PERFORM pg_temp.vrai((v ->> 'coeurs')::int = 0, 'retirer un coeur jamais donne : sans effet');
  -- On ne touche pas au coeur d'un autre : aucune ecriture directe.
  PERFORM pg_temp.refus($$UPDATE public.com_message_coeurs SET retire_le = now()$$, '42501',
    'aucune ecriture directe dans la table des coeurs');
END $coeurs3$;
RESET ROLE;

-- ------------------------------------------------------------
-- 7. Limite de 20 images par heure et par personne
-- ------------------------------------------------------------
INSERT INTO public.com_messages(fil_id, auteur_id, cle_idempotence, texte)
SELECT current_setting('test.f1')::uuid, 'c0000000-0000-4000-8000-0000000000d1',
       ('c0000000-0000-4000-8000-00000000' || lpad(g::text, 4, '0'))::uuid, 'lot ' || g
FROM generate_series(1000, 1024) g;

SELECT set_config('test.lots', (SELECT string_agg(id::text, ',' ORDER BY texte) FROM public.com_messages WHERE texte LIKE 'lot %'), true);
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $limite$
DECLARE r record; n integer := 0; v_msg text;
BEGIN
  -- Trois depots comptent deja (message 1 et IMAGES-CORRECTIF m3, m4) : 17 de plus passent, la 20e (21e) est refusee.
  FOR r IN SELECT x::uuid AS id FROM unnest((string_to_array(current_setting('test.lots'), ','))[1:17]) x LOOP
    PERFORM public.message_image_demander(r.id, 'image/png', 1000, 'image/png', 100, 100, 100, NULL);
    n := n + 1;
  END LOOP;
  PERFORM pg_temp.vrai(n = 17, '20 images dans l''heure acceptees (17 de plus que les trois premieres)');
  BEGIN
    PERFORM public.message_image_demander((string_to_array(current_setting('test.lots'), ','))[25]::uuid,
      'image/png', 1000, 'image/png', 100, 100, 100, NULL);
    RAISE EXCEPTION 'ROUGE : la 21e image de l''heure a ete acceptee';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
    PERFORM pg_temp.vrai(SQLSTATE = '54000' AND v_msg = 'ImageLimiteHoraire', '21e image de l''heure : refus ImageLimiteHoraire');
  END;
END $limite$;
RESET ROLE;

-- Une heure plus tard, la personne depose de nouveau.
UPDATE public.com_message_images SET cree_le = cree_le - interval '2 hours' WHERE auteur = 'c0000000-0000-4000-8000-0000000000d1';
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((public.message_image_demander((string_to_array(current_setting('test.lots'), ','))[25]::uuid,
  'image/png', 1000, 'image/png', 100, 100, 100, NULL) ->> 'image_id') IS NOT NULL,
  'une heure plus tard : le compteur est reparti');
-- Annuler un depot qu'on ne confirmera pas (cree il y a plus de 10 minutes :
-- C3, verification du 04/12, point 2).
RESET ROLE;
UPDATE public.com_message_images SET cree_le = cree_le - interval '11 minutes'
 WHERE message_id = (string_to_array(current_setting('test.lots'), ','))[1]::uuid;
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.message_image_annuler((SELECT i.id FROM public.com_message_images i
    WHERE i.message_id = (string_to_array(current_setting('test.lots'), ','))[1]::uuid)) IS TRUE
  AND NOT public.message_image_annuler((SELECT i.id FROM public.com_message_images i
    WHERE i.message_id = (string_to_array(current_setting('test.lots'), ','))[1]::uuid)),
  'depot annule : etat supprimee, un second appel est sans effet');
RESET ROLE;

-- ------------------------------------------------------------
-- 7 bis. CONVERSATIONS-PARTOUT : rattrapage de confirmee_le (migration 20261129300000)
-- ------------------------------------------------------------
UPDATE public.com_message_images SET confirmee_le = NULL
 WHERE id = current_setting('test.i1')::uuid;
SELECT pg_temp.vrai((SELECT confirmee_le IS NULL FROM public.com_message_images
                      WHERE id = current_setting('test.i1')::uuid),
  'fixture : une image confirmee avant la migration n''a pas de date');
-- L'instruction de la migration, mot pour mot.
UPDATE public.com_message_images
   SET confirmee_le = cree_le
 WHERE etat = 'confirmee'
   AND confirmee_le IS NULL;
SELECT pg_temp.vrai((SELECT confirmee_le = cree_le FROM public.com_message_images
                      WHERE id = current_setting('test.i1')::uuid)
  AND NOT EXISTS (SELECT 1 FROM public.com_message_images
                   WHERE etat = 'confirmee' AND confirmee_le IS NULL),
  'rattrapage : toute image confirmee a une date (celle du depot), rejouable');

-- ------------------------------------------------------------
-- 8. Expiration a 90 jours : lue comme supprimee, puis purgee
-- ------------------------------------------------------------
SELECT pg_temp.vrai((SELECT expire_le BETWEEN clock_timestamp() + interval '89 days 23 hours' AND clock_timestamp() + interval '90 days 1 hour'
    FROM public.com_message_images WHERE id = current_setting('test.i1')::uuid),
  'expire_le = depot + 90 jours');
UPDATE public.com_message_images SET expire_le = clock_timestamp() - interval '1 day'
 WHERE id = current_setting('test.i1')::uuid;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d2','guardian');
SET LOCAL ROLE authenticated;
DO $expire$
DECLARE v jsonb; m jsonb; l jsonb;
BEGIN
  v := public.com_lire_fil(current_setting('test.f1')::uuid);
  SELECT e INTO m FROM jsonb_array_elements(v -> 'messages') e WHERE e ->> 'id' = current_setting('test.m1');
  PERFORM pg_temp.vrai(m -> 'image' ->> 'etat' = 'supprimee', 'image expiree : lue comme supprimee dans le fil');
  l := public.message_images_a_signer(current_setting('test.f1')::uuid, current_setting('test.i1')::uuid);
  PERFORM pg_temp.vrai(jsonb_array_length(l) = 1 AND l -> 0 ->> 'etat' = 'supprimee' AND NOT (l -> 0 ? 'cle'),
    'image expiree : un etat, aucune cle a signer');
END $expire$;
RESET ROLE;

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.message_images_purge_lire(200)$$, '42501', 'un client ne lit pas la liste de purge');
SELECT pg_temp.refus($$SELECT public.message_images_purge_marquer(ARRAY[gen_random_uuid()])$$, '42501', 'un client ne marque pas la purge');
RESET ROLE;

SELECT set_config('test.ilot1', (SELECT i.id::text FROM public.com_message_images i
  WHERE i.message_id = (string_to_array(current_setting('test.lots'), ','))[1]::uuid), true);
SET LOCAL ROLE service_role;
DO $purge$
DECLARE l jsonb; v_n integer; v_n2 integer;
BEGIN
  l := public.message_images_purge_lire(200);
  PERFORM pg_temp.vrai(l @> jsonb_build_array(jsonb_build_object('id', current_setting('test.i1')))
    OR EXISTS (SELECT 1 FROM jsonb_array_elements(l) e WHERE e ->> 'id' = current_setting('test.i1')),
    'purge : l''image expiree est dans le lot');
  -- Revue adverse finale 2 du 04/12, point 4 : les depots abandonnes plus
  -- haut (annules apres 10 minutes : i3 et le lot 1 ; contenu refuse : i4),
  -- dont le dernier lien a expire, sont relus une fois pour retirer leurs
  -- objets. Les depots encore en attente ne sont pas dus.
  PERFORM pg_temp.vrai((SELECT array_agg(e ->> 'id' ORDER BY e ->> 'id') FROM jsonb_array_elements(l) e)
      = (SELECT array_agg(x ORDER BY x) FROM unnest(ARRAY[
          current_setting('test.i1'), current_setting('test.i3'), current_setting('test.i4'),
          current_setting('test.ilot1')]) x),
    'purge : l''image expiree et les trois depots abandonnes, rien d''autre');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(l) e
      WHERE e ->> 'id' = current_setting('test.i1')
        AND e ->> 'cle_r2' LIKE 'fils/%.jpg' AND e ->> 'cle_miniature' LIKE 'fils/%-min.webp'),
    'purge : les deux cles a retirer de R2 sont rendues');
  v_n := public.message_images_purge_marquer(ARRAY(SELECT (e ->> 'id')::uuid FROM jsonb_array_elements(l) e));
  v_n2 := public.message_images_purge_marquer(ARRAY(SELECT (e ->> 'id')::uuid FROM jsonb_array_elements(l) e));
  PERFORM pg_temp.vrai(v_n = 4 AND v_n2 = 0 AND public.message_images_purge_lire(200) = '[]'::jsonb,
    'purge : marquees une fois, sans effet ensuite, plus relues');
END $purge$;
RESET ROLE;

SELECT pg_temp.vrai((SELECT etat = 'supprimee' AND supprimee_le IS NOT NULL AND objets_retires_le IS NOT NULL
    FROM public.com_message_images WHERE id = current_setting('test.i1')::uuid)
  AND (SELECT supprimee_le < objets_retires_le FROM public.com_message_images
        WHERE id = current_setting('test.i3')::uuid),
  'la ligne reste, etat supprimee, supprimee_le renseigne ; un depot deja supprime garde son heure');
-- Un depot jamais confirme depuis plus d'un jour est aussi du.
UPDATE public.com_message_images SET cree_le = clock_timestamp() - interval '2 days'
 WHERE etat = 'en_attente' AND id = (SELECT id FROM public.com_message_images WHERE etat = 'en_attente' LIMIT 1);
SET LOCAL ROLE service_role;
SELECT pg_temp.vrai(jsonb_array_length(public.message_images_purge_lire(200)) = 1,
  'purge : un depot jamais confirme depuis plus d''un jour est du');
SELECT public.message_images_purge_marquer(ARRAY(
  SELECT (e ->> 'id')::uuid FROM jsonb_array_elements(public.message_images_purge_lire(200)) e));
RESET ROLE;

-- ------------------------------------------------------------
-- 8 bis. C3, revue adverse finale 2 du 04/12 : l'intention d'abandon posee en
-- base (point 1), l'age depuis le dernier lien signe (point 2), la purge qui
-- repasse apres l'expiration du dernier lien (point 4).
-- ------------------------------------------------------------
SELECT pg_temp.vrai(
  has_function_privilege('authenticated', 'public.message_image_poser_abandon(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.message_image_poser_abandon(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('public', 'public.message_image_poser_abandon(uuid)', 'EXECUTE')
  AND (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""'] FROM pg_catalog.pg_proc p
        WHERE p.oid = 'public.message_image_poser_abandon(uuid)'::regprocedure),
  'intention d''abandon : authenticated seul, DEFINER, search_path vide');

SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $intention1$
DECLARE v jsonb; m jsonb;
BEGIN
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000205');
  PERFORM set_config('test.m5', v ->> 'id', true);
  v := public.message_image_demander(current_setting('test.m5')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  PERFORM set_config('test.i5', v ->> 'image_id', true);
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000206');
  PERFORM set_config('test.m6', v ->> 'id', true);
  v := public.message_image_demander(current_setting('test.m6')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  PERFORM set_config('test.i6', v ->> 'image_id', true);
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000207');
  PERFORM set_config('test.m7', v ->> 'id', true);
  v := public.message_image_demander(current_setting('test.m7')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  PERFORM set_config('test.i7', v ->> 'image_id', true);
  PERFORM pg_temp.refus($$SELECT public.message_image_poser_abandon(NULL)$$,
    '22023', 'intention d''abandon : identifiant nul refuse');
END $intention1$;
RESET ROLE;

-- Un autre auteur (le second tuteur, partie du fil) : refuse, sans effet.
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d2','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus(pg_catalog.format('SELECT public.message_image_poser_abandon(%L::uuid)', current_setting('test.i5')),
  '42501', 'intention d''abandon : un autre que l''auteur est refuse');
RESET ROLE;
SELECT pg_temp.vrai((SELECT abandon_demande_le IS NULL FROM public.com_message_images
                      WHERE id = current_setting('test.i5')::uuid),
  'intention d''abandon refusee : rien n''est enregistre');

-- Point 1 : l'auteur pose l'intention sous 10 minutes.
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT v ->> 'etat' = 'en_attente' AND (v ->> 'abandon_demande')::boolean
                      FROM public.message_image_poser_abandon(current_setting('test.i5')::uuid) v),
  'intention d''abandon : rendue avec l''etat de la ligne (en attente, abandon demande)');
RESET ROLE;
SELECT set_config('test.i5_intention', (SELECT abandon_demande_le::text FROM public.com_message_images
                                         WHERE id = current_setting('test.i5')::uuid), true);
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT (v ->> 'abandon_demande')::boolean
                      FROM public.message_image_poser_abandon(current_setting('test.i5')::uuid) v),
  'intention d''abandon reposee : rendue de nouveau');
RESET ROLE;
SELECT pg_temp.vrai((SELECT abandon_demande_le = current_setting('test.i5_intention')::timestamptz
                      FROM public.com_message_images WHERE id = current_setting('test.i5')::uuid),
  'intention d''abandon reposee : sans effet, l''heure ne change pas');
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $intention2$
BEGIN
  PERFORM pg_temp.vrai(NOT EXISTS (
      SELECT 1 FROM jsonb_array_elements(public.com_lire_fil(current_setting('test.f1')::uuid) -> 'messages') e
       WHERE e ->> 'id' = current_setting('test.m5')),
    'intention d''abandon : le message n''est plus rendu a son auteur (fil relu, autre appareil)');
  PERFORM pg_temp.vrai((public.message_image_lire_depot(current_setting('test.i5')::uuid) ->> 'abandon_demande')::boolean,
    'intention d''abandon : la lecture du depot la dit');
  PERFORM pg_temp.refus(pg_catalog.format(
      'SELECT public.message_image_confirmer(%L::uuid, %L, ''image/jpeg'', ''image/webp'', %L)',
      current_setting('test.i5'), repeat('ab', 32),
      pg_temp.signature(current_setting('test.i5')::uuid, repeat('ab', 32), 1000)),
    '42501', 'intention puis confirmation (signature juste) : refusee');
  PERFORM pg_temp.refus(pg_catalog.format(
      'SELECT public.message_image_demander(%L::uuid, ''image/jpeg'', 1000, ''image/webp'', 100, 80, 60, NULL)',
      current_setting('test.m5')),
    '23505', 'intention puis redemande d''un lien : refusee');
END $intention2$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT etat = 'en_attente' AND confirmee_le IS NULL FROM public.com_message_images
                      WHERE id = current_setting('test.i5')::uuid),
  'intention puis confirmation refusee : le depot n''est pas confirme');

-- Point 4 (lecture de la purge) : rien sous 10 minutes, puis le depot abandonne.
SET LOCAL ROLE service_role;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.message_images_purge_lire(200)) e
                                 WHERE e ->> 'id' = current_setting('test.i5')),
  'intention sous 10 minutes : la purge ne la lit pas (le lien signe est encore valable)');
RESET ROLE;
UPDATE public.com_message_images SET cree_le = cree_le - interval '11 minutes'
 WHERE id = current_setting('test.i5')::uuid;
SET LOCAL ROLE service_role;
DO $intention3$
DECLARE l jsonb; v_n integer; v_n2 integer;
BEGIN
  l := public.message_images_purge_lire(200);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(l) e WHERE e ->> 'id' = current_setting('test.i5')),
    'intention puis 10 minutes : la purge lit le depot');
  v_n := public.message_images_purge_marquer(ARRAY[current_setting('test.i5')::uuid]);
  v_n2 := public.message_images_purge_marquer(ARRAY[current_setting('test.i5')::uuid]);
  l := public.message_images_purge_lire(200);
  PERFORM pg_temp.vrai(v_n = 1 AND v_n2 = 0
      AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(l) e WHERE e ->> 'id' = current_setting('test.i5')),
    'intention puis purge : marque une fois, plus relu');
END $intention3$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT etat = 'supprimee' AND objets_retires_le IS NOT NULL AND confirmee_le IS NULL
                      FROM public.com_message_images WHERE id = current_setting('test.i5')::uuid),
  'intention puis purge : supprimee, objets retires');

-- Point 2 : une relance apres 10 minutes remet l'age a zero.
UPDATE public.com_message_images SET cree_le = cree_le - interval '11 minutes'
 WHERE id = current_setting('test.i6')::uuid;
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $relance$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.vrai((public.message_image_lire_depot(current_setting('test.i6')::uuid) ->> 'age_s')::bigint >= 600,
    'relance : avant, le depot a plus de 10 minutes');
  v := public.message_image_demander(current_setting('test.m6')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  PERFORM pg_temp.vrai(v ->> 'image_id' = current_setting('test.i6')
      AND (public.message_image_lire_depot(current_setting('test.i6')::uuid) ->> 'age_s')::bigint BETWEEN 0 AND 60,
    'relance apres 10 minutes : meme depot, l''age repart du nouveau lien');
  PERFORM pg_temp.refus(pg_catalog.format('SELECT public.message_image_annuler(%L::uuid)', current_setting('test.i6')),
    '55000', 'relance : l''abandon est refuse tant que le nouveau lien est valable');
  v := public.message_image_poser_abandon(current_setting('test.i6')::uuid);
  PERFORM pg_temp.vrai((v ->> 'abandon_demande')::boolean, 'relance : l''intention se pose a tout age');
END $relance$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT cree_le < clock_timestamp() - interval '10 minutes'
                       AND derniere_demande_le > clock_timestamp() - interval '1 minute'
                       AND etat = 'en_attente'
                      FROM public.com_message_images WHERE id = current_setting('test.i6')::uuid),
  'relance : cree_le ne bouge pas, derniere_demande_le est a l''heure de la base');
SET LOCAL ROLE service_role;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.message_images_purge_lire(200)) e
                                 WHERE e ->> 'id' = current_setting('test.i6')),
  'relance puis intention : la purge attend l''expiration du nouveau lien');
RESET ROLE;
UPDATE public.com_message_images SET derniere_demande_le = derniere_demande_le - interval '11 minutes'
 WHERE id = current_setting('test.i6')::uuid;
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.message_image_annuler(current_setting('test.i6')::uuid)
    AND NOT public.message_image_annuler(current_setting('test.i6')::uuid),
  'relance : le nouveau lien expire, l''abandon passe une fois');
RESET ROLE;

-- Point 4 : un contenu refuse sous 10 minutes, puis la purge repasse.
SET LOCAL ROLE service_role;
DO $orphelin$
BEGIN
  PERFORM pg_temp.vrai(public.message_image_abandonner_contenu_refuse(
      current_setting('test.i7')::uuid, 'c0000000-0000-4000-8000-0000000000d1'),
    'orphelin : le contenu refuse passe a supprimee sous 10 minutes');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.message_images_purge_lire(200)) e
                                    WHERE e ->> 'id' = current_setting('test.i7')),
    'orphelin : la purge ne repasse pas tant que le lien PUT est valable');
END $orphelin$;
RESET ROLE;
UPDATE public.com_message_images
   SET cree_le = cree_le - interval '11 minutes', supprimee_le = supprimee_le - interval '11 minutes'
 WHERE id = current_setting('test.i7')::uuid;
SET LOCAL ROLE service_role;
DO $orphelin2$
DECLARE l jsonb; v_n integer; v_n2 integer;
BEGIN
  l := public.message_images_purge_lire(200);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(l) e
      WHERE e ->> 'id' = current_setting('test.i7') AND e ->> 'cle_r2' LIKE 'fils/%.jpg')
      AND EXISTS (SELECT 1 FROM jsonb_array_elements(l) e WHERE e ->> 'id' = current_setting('test.i6')),
    'orphelin : le lien expire, la purge relit le contenu refuse et l''abandon apres relance');
  v_n := public.message_images_purge_marquer(ARRAY[
    current_setting('test.i6')::uuid, current_setting('test.i7')::uuid]);
  v_n2 := public.message_images_purge_marquer(ARRAY[
    current_setting('test.i6')::uuid, current_setting('test.i7')::uuid]);
  l := public.message_images_purge_lire(200);
  PERFORM pg_temp.vrai(v_n = 2 AND v_n2 = 0 AND l = '[]'::jsonb,
    'orphelin : repasse une fois, sans danger une seconde, plus relu');
END $orphelin2$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT etat = 'supprimee' AND supprimee_le < cree_le + interval '600 seconds'
                       AND objets_retires_le IS NOT NULL
                      FROM public.com_message_images WHERE id = current_setting('test.i7')::uuid),
  'orphelin : supprimee pendant la validite du lien, objets retires apres');

-- ------------------------------------------------------------
-- 8 ter. C3, revue adverse finale 3 du 04/12, point 1 : l'ancien client face a
-- la nouvelle base. Son « Supprimer » n'appelle que l'action Edge `annuler`.
-- Sous 10 minutes, message_image_annuler refuse ; la fonction Edge pose alors
-- l'intention au nom du meme appelant (message_image_poser_abandon), et le fil
-- ne rend plus le message a son auteur.
-- ------------------------------------------------------------
SELECT pg_temp.qui('c0000000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
DO $ancien1$
DECLARE v jsonb;
BEGIN
  v := public.com_envoyer_message(current_setting('test.f1')::uuid, '[image]', 'c0000000-0000-4000-8000-000000000208');
  PERFORM set_config('test.m8', v ->> 'id', true);
  v := public.message_image_demander(current_setting('test.m8')::uuid, 'image/jpeg', 1000, 'image/webp', 100, 80, 60, NULL);
  PERFORM set_config('test.i8', v ->> 'image_id', true);
  PERFORM pg_temp.vrai(EXISTS (
      SELECT 1 FROM jsonb_array_elements(public.com_lire_fil(current_setting('test.f1')::uuid) -> 'messages') e
       WHERE e ->> 'id' = current_setting('test.m8')),
    'ancien client : son depot recent en attente lui est rendu');
  PERFORM pg_temp.refus(pg_catalog.format('SELECT public.message_image_annuler(%L::uuid)', current_setting('test.i8')),
    '55000', 'ancien client : « Supprimer » sous 10 minutes, l''abandon est refuse');
  PERFORM pg_temp.vrai(EXISTS (
      SELECT 1 FROM jsonb_array_elements(public.com_lire_fil(current_setting('test.f1')::uuid) -> 'messages') e
       WHERE e ->> 'id' = current_setting('test.m8')),
    'ancien client : sans l''intention, le fil lui rendrait encore la photo');
  PERFORM pg_temp.vrai((SELECT (x ->> 'abandon_demande')::boolean
                         FROM public.message_image_poser_abandon(current_setting('test.i8')::uuid) x),
    'ancien client : la fonction Edge pose l''intention au nom du meme appelant');
  PERFORM pg_temp.vrai(NOT EXISTS (
      SELECT 1 FROM jsonb_array_elements(public.com_lire_fil(current_setting('test.f1')::uuid) -> 'messages') e
       WHERE e ->> 'id' = current_setting('test.m8')),
    'ancien client : apres l''intention, le fil ne rend plus le message a son auteur');
END $ancien1$;
RESET ROLE;
UPDATE public.com_message_images
   SET cree_le = cree_le - interval '11 minutes',
       derniere_demande_le = derniere_demande_le - interval '11 minutes'
 WHERE id = current_setting('test.i8')::uuid;
SET LOCAL ROLE service_role;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(public.message_images_purge_lire(200)) e
                             WHERE e ->> 'id' = current_setting('test.i8')),
  'ancien client : passe la borne, la purge relit le depot abandonne');
RESET ROLE;

DO $fin$
BEGIN
  IF current_setting('test.com_n')::int <> 115 THEN
    RAISE EXCEPTION 'ROUGE : % controles executes, 115 attendus', current_setting('test.com_n');
  END IF;
  RAISE NOTICE 'IMAGES-MESSAGERIE : % controles verts', current_setting('test.com_n');
END $fin$;

ROLLBACK;
