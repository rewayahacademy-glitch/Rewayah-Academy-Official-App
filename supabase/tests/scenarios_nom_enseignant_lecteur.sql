-- LE NOM DE L'ENSEIGNANT, SELON QUI LE LIT (25/12/2026 ; regle du 18/12, H21-FICHE-ENSEIGNANT.md).
-- La famille, l'eleve adulte et le candidat recoivent « prenom + initiale », jamais le nom de famille entier, par toutes les
-- lectures des messages et des annonces, fils anciens compris. La direction et l'enseignant gardent le nom entier.
-- A rejouer sur une base NEUVE (les fixtures sont inserees puis annulees).
\o /dev/null
BEGIN;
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


CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Tout ce qu'une personne recoit : liste, resume, fil entier, page du fil, conversations possibles, annonces.
CREATE FUNCTION pg_temp.recu(p_fil uuid, p_annonce uuid) RETURNS text[]
LANGUAGE sql AS $$
  SELECT ARRAY[public.com_lister_fils()::text, public.com_lister_fils_resume(50, NULL, NULL)::text,
               public.com_lire_fil(p_fil)::text, public.com_lire_fil_page(p_fil, NULL, 50)::text,
               public.com_conversations_pour_objet('classe', '7e700000-0000-4000-8000-0000000000c1')::text,
               public.com_annonces_de_classe('7e700000-0000-4000-8000-0000000000c1')::text, public.com_annonce_lire(p_annonce)::text] $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.recu(uuid, uuid) TO authenticated;

INSERT INTO auth.users(id, email) VALUES
 ('7e700000-0000-4000-8000-0000000000a1','nom-admin@test.invalid'), ('7e700000-0000-4000-8000-0000000000b1','nom-ens@test.invalid'), ('7e700000-0000-4000-8000-0000000000b2','nom-candidat@test.invalid'),
 ('7e700000-0000-4000-8000-0000000000d1','nom-tut@test.invalid'), ('7e700000-0000-4000-8000-0000000000e1','nom-enfant@test.invalid'), ('7e700000-0000-4000-8000-0000000000e3','nom-adulte@test.invalid');
INSERT INTO public.households(id, timezone) VALUES ('7e700000-0000-4000-8000-0000000000f1','Europe/Paris'), ('7e700000-0000-4000-8000-0000000000f3','Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('7e700000-0000-4000-8000-0000000000a1','NOM-ADM-0001','admin',NULL,'Direction','Nom','active','female'),
 ('7e700000-0000-4000-8000-0000000000b1','NOM-ENS-0001','teacher',NULL,'Maryam','zarqa','provisional_active','female'),
 ('7e700000-0000-4000-8000-0000000000b2','NOM-ENS-0002','teacher',NULL,'Ibrahim','Candidat','pending_kyc','male'),
 ('7e700000-0000-4000-8000-0000000000d1','NOM-TUT-0001','guardian','7e700000-0000-4000-8000-0000000000f1','Amina','Foyer','active','female'),
 ('7e700000-0000-4000-8000-0000000000e1','NOM-ELV-0001','student','7e700000-0000-4000-8000-0000000000f1','Yasmine','Foyer','active','female'),
 ('7e700000-0000-4000-8000-0000000000e3','NOM-ELV-0003','student','7e700000-0000-4000-8000-0000000000f3','Hamza','Adulte','active','male');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 ('7e700000-0000-4000-8000-0000000000e1','minor','standard'), ('7e700000-0000-4000-8000-0000000000e3','autonomous','standard');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 ('7e700000-0000-4000-8000-0000000000c1','7e700000-0000-4000-8000-0000000000b1','enfant',5,'An-Nour Test',1,9,'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES ('7e700000-0000-4000-8000-0000000000c1','7e700000-0000-4000-8000-0000000000e1'), ('7e700000-0000-4000-8000-0000000000c1','7e700000-0000-4000-8000-0000000000e3');

-- L'enseignante ecrit a la famille, a l'eleve adulte et a la direction, et publie une annonce.
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000b1','teacher');
SET LOCAL ROLE authenticated;
DO $t$
DECLARE v jsonb; r text[];
BEGIN
  v := public.com_ouvrir_conversation('classe','7e700000-0000-4000-8000-0000000000c1','7e700000-0000-4000-8000-0000000000f1');
  PERFORM set_config('test.f1', v ->> 'id', true);
  PERFORM public.com_envoyer_message((v ->> 'id')::uuid, 'Un mot pour la famille.', gen_random_uuid());
  v := public.com_ouvrir_conversation('classe','7e700000-0000-4000-8000-0000000000c1','7e700000-0000-4000-8000-0000000000e3');
  PERFORM set_config('test.f3', v ->> 'id', true);
  PERFORM public.com_envoyer_message((v ->> 'id')::uuid, 'Un mot pour vous.', gen_random_uuid());
  v := public.com_ouvrir_conversation('classe','7e700000-0000-4000-8000-0000000000c1','administration');
  PERFORM set_config('test.fa', v ->> 'id', true);
  PERFORM public.com_envoyer_message((v ->> 'id')::uuid, 'Un mot pour la direction.', gen_random_uuid());
  PERFORM public.com_annonce_publier('classe:' || '7e700000-0000-4000-8000-0000000000c1', 'Titre', 'Texte', NULL, gen_random_uuid());
  v := public.com_annonces_de_classe('7e700000-0000-4000-8000-0000000000c1') -> 'annonces' -> 0;
  PERFORM set_config('test.an', v ->> 'id', true);
  r := pg_temp.recu(current_setting('test.f1')::uuid, current_setting('test.an')::uuid);
  PERFORM pg_temp.vrai(r[1] LIKE '%"nom": "zarqa"%' AND r[3] LIKE '%"nom": "zarqa"%' AND r[7] LIKE '%"nom": "zarqa"%',
    'l''enseignante lit son nom entier');
END $t$;
RESET ROLE;

DO $lecteurs$
DECLARE v record; r text[]; i integer;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('7e700000-0000-4000-8000-0000000000d1'::uuid, 'guardian', 'test.f1', 'la famille'),
    ('7e700000-0000-4000-8000-0000000000e3'::uuid, 'student', 'test.f3', 'l''eleve adulte')) x(qui, role, fil, nom) LOOP
    PERFORM pg_temp.qui(v.qui, v.role);
    SET LOCAL ROLE authenticated;
    r := pg_temp.recu(current_setting(v.fil)::uuid, current_setting('test.an')::uuid);
    RESET ROLE;
    FOR i IN 1 .. 7 LOOP
      PERFORM pg_temp.vrai(r[i] LIKE '%"prenom": "Maryam"%' AND r[i] LIKE '%"nom": "Z."%' AND r[i] NOT ILIKE '%zarqa%',
        v.nom || ' : prenom et initiale, lecture ' || i);
    END LOOP;
  END LOOP;
END $lecteurs$;

-- Un fil ancien (l'enfant a quitte la classe) suit la meme regle.
UPDATE public.groupe_membres SET left_at = now(), left_by = '7e700000-0000-4000-8000-0000000000a1', left_reason = 'essai'
 WHERE student_id = '7e700000-0000-4000-8000-0000000000e1';
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000d1','guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.com_lire_fil(current_setting('test.f1')::uuid)::text LIKE '%"nom": "Z."%'
  AND NOT (public.com_lister_fils() || public.com_lire_fil(current_setting('test.f1')::uuid))::text ILIKE '%zarqa%',
  'la famille, fil ancien : prenom et initiale');
RESET ROLE;

-- La direction garde le nom entier.
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000a1','admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.com_lister_fils()::text LIKE '%"nom": "zarqa"%'
  AND public.com_lire_fil(current_setting('test.fa')::uuid)::text LIKE '%"nom": "zarqa"%',
  'la direction lit le nom entier');
RESET ROLE;

-- Le droit, role par role : le contexte ouvert decide ; sans role ou candidat, le plus restrictif.
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000b1','teacher');
SELECT pg_temp.vrai(private.com_nom_entier(), 'un enseignant accepte lit le nom de ses collegues');
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000b1','guardian');
SELECT pg_temp.vrai(NOT private.com_nom_entier(), 'la meme personne, dans son espace famille : l''initiale');
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000b2','teacher');
SELECT pg_temp.vrai(NOT private.com_nom_entier(), 'un candidat enseignant : l''initiale');
SELECT pg_temp.qui('7e700000-0000-4000-8000-0000000000b1',NULL);
SELECT pg_temp.vrai(NOT private.com_nom_entier(), 'sans role : l''initiale');
SELECT pg_temp.vrai(private.com_nom_lu('', false) IS NULL AND private.com_nom_lu(NULL, false) IS NULL
  AND private.com_nom_lu(' zarqa', false) = 'Z.' AND private.com_nom_lu('zarqa', true) = 'zarqa', 'l''initiale, et rien sans nom');
ROLLBACK;
