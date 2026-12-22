-- Documents verifiables : la carte de membre de bout en bout, cote serveur.
--   1. installation : registre ferme a tous, cle du sceau illisible, seule la verification est ouverte au visiteur ;
--   2. lire n'ecrit rien ; emettre sa carte ; le double toucher ne cree pas de seconde carte ;
--   3. le tuteur emet celle de son enfant ; l'enfant voit la sienne sans pouvoir la creer ; un autre foyer est refuse ;
--   4. refaire remplace l'ancienne ; une seule carte valide par personne et par espace ;
--   5. qui n'est pas membre n'a pas de carte (candidat, eleve parti, adulte seul qui n'est le tuteur de personne) ;
--   6. la verification : contenu minimal, code mal saisi lu quand meme, code inconnu, remplacee, annulee, expiree ;
--   7. un registre retouche a la main se voit (sceau altere) ; la garde refuse toute modification ;
--   8. un depart ou un compte efface ferme la carte, et le nom part avec le compte ;
--   9. le plafond de verifications par visiteur, puis au total.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Un echec leve 'DOCUMENTS ROUGE : ...'.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'DOCUMENTS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- L'appelant, comme le jeton d'un client : son role et son foyer.
CREATE FUNCTION pg_temp.etre(p_qui uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE v_jwt text;
BEGIN
  SELECT pg_catalog.json_build_object('app_metadata', pg_catalog.json_build_object(
           'role', p.role, 'household_id', p.household_id))::text INTO v_jwt
    FROM public.profiles p WHERE p.id = p_qui;
  PERFORM set_config('request.jwt.claim.sub', coalesce(p_qui::text, ''), true);
  PERFORM set_config('test.uid', coalesce(p_qui::text, ''), true);
  PERFORM set_config('request.jwt.claims', coalesce(v_jwt, '{}'), true);
  PERFORM set_config('test.jwt', coalesce(v_jwt, '{}'), true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE || ' ' || SQLERRM;
END $$;
-- Le visiteur, sans compte, depuis une adresse.
CREATE FUNCTION pg_temp.verifier(p_code text, p_adresse text DEFAULT '203.0.113.1') RETURNS jsonb
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.headers',
    pg_catalog.json_build_object('cf-connecting-ip', p_adresse)::text, true);
  RETURN public.verifier_document(p_code);
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.etre(uuid), pg_temp.refus(text),
  pg_temp.verifier(text, text) TO authenticated, anon;

-- Deux familles, un adulte seul, un enseignant, un candidat, la direction. Noms d'exemple.
INSERT INTO auth.users (id, email)
SELECT ('dc000000-0000-4000-8000-0000000000' || n)::uuid, 'doc-' || n || '@example.test'
  FROM unnest(ARRAY['01','02','03','04','05','06','07','08']) n;
INSERT INTO public.households (id, timezone) VALUES
  ('dc00ffff-0000-4000-8000-000000000001', 'Europe/Paris'),
  ('dc00ffff-0000-4000-8000-000000000002', 'Europe/Paris'),
  ('dc00ffff-0000-4000-8000-000000000003', 'Europe/Paris');
INSERT INTO public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  ('dc000000-0000-4000-8000-000000000001', 'DOCDIRECTION1', 'admin', NULL,
   'Fixture', 'Direction', 'active', 'male'),
  ('dc000000-0000-4000-8000-000000000002', 'DOCTUTEUR0001', 'guardian', 'dc00ffff-0000-4000-8000-000000000001',
   'Maryam', 'Exemple', 'active', 'female'),
  ('dc000000-0000-4000-8000-000000000003', 'DOCENFANT0001', 'student', 'dc00ffff-0000-4000-8000-000000000001',
   'Bilal', 'Exemple', 'active', 'male'),
  ('dc000000-0000-4000-8000-000000000004', 'DOCTUTEUR0002', 'guardian', 'dc00ffff-0000-4000-8000-000000000002',
   'Autre', 'Famille', 'active', 'male'),
  ('dc000000-0000-4000-8000-000000000005', 'DOCENFANT0002', 'student', 'dc00ffff-0000-4000-8000-000000000002',
   'Safa', 'Famille', 'active', 'female'),
  ('dc000000-0000-4000-8000-000000000006', 'DOCADULTE0001', 'guardian', 'dc00ffff-0000-4000-8000-000000000003',
   'Adam', 'Seul', 'active', 'male'),
  ('dc000000-0000-4000-8000-000000000007', 'DOCENSEIGN001', 'teacher', NULL,
   'Idris', 'Enseigne', 'provisional_active', 'male'),
  ('dc000000-0000-4000-8000-000000000008', 'DOCCANDIDAT01', 'teacher', NULL,
   'Candidat', 'Attente', 'pending_kyc', 'male');
UPDATE public.households SET primary_guardian_id = 'dc000000-0000-4000-8000-000000000002'
 WHERE id = 'dc00ffff-0000-4000-8000-000000000001';
UPDATE public.households SET primary_guardian_id = 'dc000000-0000-4000-8000-000000000004'
 WHERE id = 'dc00ffff-0000-4000-8000-000000000002';
UPDATE public.households SET primary_guardian_id = 'dc000000-0000-4000-8000-000000000006'
 WHERE id = 'dc00ffff-0000-4000-8000-000000000003';
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, titulaire_profile_id) VALUES
  ('dc000000-0000-4000-8000-000000000003', 'minor', 'child', NULL),
  ('dc000000-0000-4000-8000-000000000005', 'minor', 'child', NULL),
  ('dc000000-0000-4000-8000-000000000006', 'autonomous', 'standard', 'dc000000-0000-4000-8000-000000000006');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana) VALUES
  ('dc000000-0000-4000-8000-000000000007', ARRAY['francais'], 10, 'approved', 'Europe/Paris'),
  ('dc000000-0000-4000-8000-000000000008', ARRAY['francais'], 10, 'pending', 'Europe/Paris');

-- ===========================================================================
-- 1. Installation
-- ===========================================================================
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r,
                            unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE']) d
               WHERE has_table_privilege(r, 'public.documents_emis', d))
  AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.documents_emis'::regclass)
  AND NOT EXISTS (SELECT 1 FROM pg_policy WHERE polrelid = 'public.documents_emis'::regclass),
  '1. le registre : RLS active, aucune politique, aucun droit de table pour aucun role');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'private' AND p.proname LIKE 'documents\_%'
      AND (has_function_privilege('anon', p.oid, 'EXECUTE') OR has_function_privilege('authenticated', p.oid, 'EXECUTE')
           OR has_function_privilege('service_role', p.oid, 'EXECUTE'))) = 0,
  '1. la cle, le sceau et l''inscription au registre ne s''appellent d''aucun role');
SELECT pg_temp.vrai(
  has_function_privilege('anon', 'public.verifier_document(text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.carte_membre_lire(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.emettre_carte_membre(uuid,text,text,boolean,boolean)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.annuler_document(text,text)', 'EXECUTE'),
  '1. le visiteur ne peut que verifier');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refus('SELECT 1 FROM public.documents_emis') LIKE '42501%',
  '1. le visiteur ne lit pas le registre');
RESET ROLE;

-- ===========================================================================
-- 2. Lire n'ecrit rien ; sa propre carte ; le double toucher
-- ===========================================================================
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000002');
SET LOCAL ROLE authenticated;
SELECT set_config('test.lu', public.carte_membre_lire()::text, true);
SELECT pg_temp.vrai(current_setting('test.lu')::jsonb #>> '{personne,prenom}' = 'Maryam'
  AND current_setting('test.lu')::jsonb ->> 'droit' = 'soi'
  AND current_setting('test.lu')::jsonb -> 'cartes' @> '[{"espace": "tuteur", "carte": null}]'
  AND jsonb_array_length(current_setting('test.lu')::jsonb -> 'cartes') = 1,
  '2. le tuteur lit ses faits, sans carte encore');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) FROM public.documents_emis) = 0, '2. lire n''a rien ecrit');
SET LOCAL ROLE authenticated;
SELECT set_config('test.tuteur1', public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000002', 'tuteur', 'ar', true) ->> 'code', true);
SELECT pg_temp.vrai(public.emettre_carte_membre('dc000000-0000-4000-8000-000000000002', 'tuteur', 'ar', true)
  ->> 'code' = current_setting('test.tuteur1'), '2. le double toucher rend la meme carte');
SELECT pg_temp.vrai(current_setting('test.tuteur1') ~ '^[0-9A-HJKMNP-TV-Z]{12}$'
  AND (public.carte_membre_lire() #>> '{cartes,0,carte,code}') = current_setting('test.tuteur1')
  AND (public.carte_membre_lire() #>> '{cartes,0,carte,a_refaire}') = 'false'
  AND (public.carte_membre_lire() #>> '{cartes,0,carte,imprime,langue}') = 'ar'
  AND (public.carte_membre_lire() #>> '{cartes,0,carte,imprime,photo}') = 'false',
  '2. la carte creee est rendue ; sans photo posee, aucune photo n''est annoncee');
SELECT pg_temp.vrai(pg_temp.refus($q$SELECT public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000002', 'tuteur', 'xx')$q$) LIKE '22023%', '2. une langue inconnue est refusee');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) FROM public.documents_emis) = 1
  AND (SELECT expire_le = make_timestamptz(extract(year FROM private.ge_jour())::integer + 2, 1, 1, 0, 0, 0,
                                           private.documents_fuseau())
          AND imprime ->> 'valable_jusqu_au' = (extract(year FROM private.ge_jour())::integer + 1)::text || '-12-31'
         FROM public.documents_emis)
  AND EXISTS (SELECT 1 FROM public.audit_logs WHERE action = 'carte_membre_emise'),
  '2. une seule ligne, valable jusqu''au 31 decembre de l''annee suivante, journalisee');

-- ===========================================================================
-- 3. L'enfant : son tuteur l'emet, lui la voit, un autre foyer est refuse
-- ===========================================================================
SET LOCAL ROLE authenticated;
SELECT set_config('test.enfant1', public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000003', 'eleve', 'fr', false) ->> 'code', true);
SELECT pg_temp.vrai(public.carte_membre_lire('dc000000-0000-4000-8000-000000000003') ->> 'droit' = 'tuteur'
  AND (public.carte_membre_lire('dc000000-0000-4000-8000-000000000003') #>> '{personne,mineur}') = 'true',
  '3. le tuteur emet et lit la carte de son enfant');
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000003');
SELECT pg_temp.vrai(public.carte_membre_lire() ->> 'droit' = 'lecture'
  AND public.carte_membre_lire() #>> '{cartes,0,carte,code}' = current_setting('test.enfant1'),
  '3. l''enfant voit la sienne');
SELECT pg_temp.vrai(pg_temp.refus($q$SELECT public.emettre_carte_membre(
    'dc000000-0000-4000-8000-000000000003', 'eleve', 'fr', false, true)$q$) LIKE '42501%'
  AND pg_temp.refus(format('SELECT public.annuler_document(%L)', current_setting('test.enfant1'))) LIKE '42501%',
  '3. l''enfant ne la cree pas et ne l''annule pas');
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000004');
SELECT pg_temp.vrai(
  pg_temp.refus($q$SELECT public.carte_membre_lire('dc000000-0000-4000-8000-000000000003')$q$) LIKE '42501%'
  AND pg_temp.refus($q$SELECT public.emettre_carte_membre(
    'dc000000-0000-4000-8000-000000000003', 'eleve', 'fr')$q$) LIKE '42501%'
  AND pg_temp.refus(format('SELECT public.annuler_document(%L)', current_setting('test.enfant1'))) LIKE '42501%'
  AND pg_temp.refus($q$SELECT public.annuler_document('000000000000')$q$)
      = pg_temp.refus(format('SELECT public.annuler_document(%L)', current_setting('test.enfant1'))),
  '3. un autre foyer ne lit, ne cree et n''annule rien ; un code inconnu repond pareil');
-- Un enseignant n'a pas la main sur la carte d'une famille.
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000007');
SELECT pg_temp.vrai(
  pg_temp.refus($q$SELECT public.carte_membre_lire('dc000000-0000-4000-8000-000000000003')$q$) LIKE '42501%',
  '3. un enseignant ne lit pas la carte d''un eleve');
SELECT pg_temp.vrai(public.emettre_carte_membre('dc000000-0000-4000-8000-000000000007', 'enseignant', 'fr')
  #>> '{imprime,fait}' = 'enseignant', '3. il a la sienne');

-- La direction emet et annule pour une personne ; le motif est obligatoire pour elle.
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000001');
SELECT set_config('test.enfant_b', public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000005', 'eleve', 'en') ->> 'code', true);
SELECT pg_temp.vrai(public.carte_membre_lire('dc000000-0000-4000-8000-000000000005') ->> 'droit' = 'direction'
  AND public.emettre_carte_membre('dc000000-0000-4000-8000-000000000001', 'direction', 'fr')
      #>> '{imprime,fait}' = 'direction',
  '3. la direction emet celle d''un eleve, et la sienne');
SELECT pg_temp.vrai(
  pg_temp.refus(format('SELECT public.annuler_document(%L)', current_setting('test.enfant_b'))) LIKE '22023%',
  '3. la direction doit dire pourquoi elle annule');

-- ===========================================================================
-- 4. Refaire remplace l'ancienne
-- ===========================================================================
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000002');
SELECT set_config('test.enfant2', public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000003', 'eleve', 'fr', false, true) ->> 'code', true);
RESET ROLE;
SELECT pg_temp.vrai(current_setting('test.enfant2') <> current_setting('test.enfant1')
  AND (SELECT etat = 'remplace' AND clos_le IS NOT NULL FROM public.documents_emis
        WHERE code = current_setting('test.enfant1'))
  AND (SELECT n.remplace_id = a.id FROM public.documents_emis n, public.documents_emis a
        WHERE n.code = current_setting('test.enfant2') AND a.code = current_setting('test.enfant1'))
  AND (SELECT count(*) FROM public.documents_emis
        WHERE titulaire_id = 'dc000000-0000-4000-8000-000000000003' AND etat = 'valide') = 1,
  '4. la nouvelle carte remplace l''ancienne, une seule reste valide');
UPDATE public.profiles SET first_name = 'Bilel' WHERE id = 'dc000000-0000-4000-8000-000000000003';
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  public.carte_membre_lire('dc000000-0000-4000-8000-000000000003') #>> '{cartes,0,carte,a_refaire}' = 'true',
  '4. un prenom corrige se voit : la carte est a refaire');
RESET ROLE;

-- ===========================================================================
-- 5. Qui n'est pas membre n'a pas de carte
-- ===========================================================================
SELECT pg_temp.vrai(
  (SELECT array_agg(e.espace) FROM private.documents_espaces('dc000000-0000-4000-8000-000000000006') e)
    = ARRAY['eleve'],
  '5. un adulte qui suit seul ses cours est eleve, le tuteur de personne');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM private.documents_espaces('dc000000-0000-4000-8000-000000000008')),
  '5. un candidat pas encore accepte n''a aucune carte');
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000006');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.refus($q$SELECT public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000006', 'direction', 'fr')$q$) LIKE 'P0002%',
  '5. personne ne se donne un espace qu''il n''a pas');
SELECT set_config('test.adulte', public.emettre_carte_membre(
  'dc000000-0000-4000-8000-000000000006', 'eleve', 'fr') ->> 'code', true);
RESET ROLE;

-- ===========================================================================
-- 6. La verification publique
-- ===========================================================================
SELECT pg_temp.etre(NULL);
SET LOCAL ROLE anon;
SELECT set_config('test.vu', pg_temp.verifier(current_setting('test.enfant2'))::text, true);
SELECT pg_temp.vrai(current_setting('test.vu')::jsonb ->> 'etat' = 'authentique'
  AND current_setting('test.vu')::jsonb ->> 'prenom' = 'Bilal'
  AND current_setting('test.vu')::jsonb ->> 'initiale' = 'E'
  AND current_setting('test.vu')::jsonb ->> 'fait' = 'eleve'
  AND length(current_setting('test.vu')::jsonb ->> 'empreinte') = 12,
  '6. la carte d''un enfant est authentique, telle qu''elle a ete imprimee');
SELECT pg_temp.vrai((SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(current_setting('test.vu')::jsonb) k)
  = ARRAY['clos_le', 'emis_le', 'empreinte', 'etat', 'fait', 'fonction', 'genre', 'initiale', 'matricule',
          'prenom', 'type', 'valable_jusqu_au']
  AND current_setting('test.vu') NOT LIKE '%Exemple%',
  '6. rien de plus : ni nom entier, ni photo, ni age, ni classe');
SELECT pg_temp.vrai(pg_temp.verifier(lower(left(current_setting('test.enfant2'), 4)) || '-'
  || substr(current_setting('test.enfant2'), 5, 4) || ' ' || right(current_setting('test.enfant2'), 4)) ->> 'etat'
  = 'authentique', '6. le code se lit en minuscules, avec des tirets ou des espaces');
SELECT pg_temp.vrai(pg_temp.verifier('ZZZZZZZZZZZZ') = '{"etat": "inconnu"}'::jsonb
  AND pg_temp.verifier('n''importe quoi') = '{"etat": "inconnu"}'::jsonb
  AND pg_temp.verifier(NULL) = '{"etat": "inconnu"}'::jsonb, '6. un code inconnu ou mal forme');
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.enfant1')) ->> 'etat' = 'remplace'
  AND NOT pg_temp.verifier(current_setting('test.enfant1')) ? 'prenom'
  AND pg_temp.verifier(current_setting('test.enfant1')) ->> 'clos_le' IS NOT NULL,
  '6. une carte remplacee le dit, sans nommer personne');
RESET ROLE;
SELECT pg_temp.etre('dc000000-0000-4000-8000-000000000001');
SET LOCAL ROLE authenticated;
SELECT public.annuler_document(current_setting('test.enfant_b'), 'Carte signalee perdue');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.enfant_b')) ->> 'etat' = 'annule'
  AND pg_temp.verifier(current_setting('test.enfant_b'))::text NOT LIKE '%perdue%',
  '6. une carte annulee le dit, sans donner le motif');
RESET ROLE;
-- Un document echu, inscrit par la meme porte, avec une echeance toute proche.
SELECT set_config('test.echu', (private.documents_inscrire('attestation_niveau', NULL,
  'dc000000-0000-4000-8000-000000000006', NULL, clock_timestamp() + interval '100 milliseconds',
  '{"prenom": "Adam", "nom": "Seul", "fait": "eleve", "valable_jusqu_au": "2026-01-01"}'::jsonb, NULL)).code, true);
SELECT pg_sleep(0.2);
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.echu')) ->> 'etat' = 'expire'
  AND pg_temp.verifier(current_setting('test.echu')) ->> 'prenom' = 'Adam',
  '6. un document echu est vrai, et le dit echu');
RESET ROLE;

-- ===========================================================================
-- 7. Un registre retouche a la main se voit ; la garde refuse
-- ===========================================================================
SELECT pg_temp.vrai(
  pg_temp.refus($q$UPDATE public.documents_emis SET imprime = imprime || '{"nom": "Faux"}'$q$) LIKE '42501%'
  AND pg_temp.refus($q$UPDATE public.documents_emis SET expire_le = expire_le + interval '1 year'$q$) LIKE '42501%'
  AND pg_temp.refus($q$UPDATE public.documents_emis SET etat = 'valide', clos_le = NULL, clos_par = NULL,
    clos_motif = NULL WHERE etat <> 'valide'$q$) LIKE '42501%',
  '7. la garde refuse de modifier un document emis ou de rouvrir un document clos, meme au proprietaire');
ALTER TABLE public.documents_emis DISABLE TRIGGER documents_emis_garde;
UPDATE public.documents_emis SET imprime = jsonb_set(imprime, '{prenom}', '"Faussaire"')
 WHERE code = current_setting('test.adulte');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.adulte')) = '{"etat": "altere"}'::jsonb,
  '7. un contenu retouche : altere, et rien d''autre');
RESET ROLE;
-- Un faussaire qui recalcule l'empreinte ne peut pas refaire le sceau.
UPDATE public.documents_emis d SET empreinte = private.documents_empreinte(d)
 WHERE code = current_setting('test.adulte');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.adulte')) = '{"etat": "altere"}'::jsonb,
  '7. l''empreinte refaite sans la cle : toujours altere');
RESET ROLE;
ALTER TABLE public.documents_emis ENABLE TRIGGER documents_emis_garde;

-- ===========================================================================
-- 8. Un depart, puis un compte efface
-- ===========================================================================
INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
SELECT 'dc000000-0000-4000-8000-000000000003', 'dc00ffff-0000-4000-8000-000000000001',
       'depart_famille',
       private.ge_jour(), 'Fixture', 'dc000000-0000-4000-8000-000000000001';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.enfant2')) ->> 'etat' = 'annule'
  AND NOT pg_temp.verifier(current_setting('test.enfant2')) ? 'prenom',
  '8. la carte d''un eleve parti n''est plus valable');
RESET ROLE;
UPDATE public.profiles SET first_name = 'Compte', last_name = 'supprimé', account_status = 'disabled'
 WHERE id = 'dc000000-0000-4000-8000-000000000002';
SELECT pg_temp.vrai(
  (SELECT imprime = '{}'::jsonb AND efface_le IS NOT NULL AND etat = 'annule' FROM public.documents_emis
    WHERE code = current_setting('test.tuteur1')),
  '8. le compte efface emporte le nom imprime');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier(current_setting('test.tuteur1')) ->> 'etat' = 'annule',
  '8. son ancienne carte se lit annulee, jamais alteree');
RESET ROLE;

-- ===========================================================================
-- 9. Les plafonds
-- ===========================================================================
SELECT pg_temp.vrai(
  pg_temp.refus($q$UPDATE public.app_config SET value = '0'
    WHERE key = 'documents.verifications_par_heure'$q$) LIKE '22023%', '9. un plafond nul est refuse');
UPDATE public.app_config SET value = '2' WHERE key = 'documents.verifications_par_heure_par_visiteur';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.7') ->> 'etat' = 'inconnu'
  AND pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.7') ->> 'etat' = 'inconnu', '9. deux essais passent');
SELECT pg_temp.vrai(
  pg_temp.refus($q$SELECT pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.7')$q$) LIKE 'PT429%'
  AND pg_temp.refus($q$SELECT pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.7')$q$) LIKE 'PT429%',
  '9. le troisieme est refuse (HTTP 429)');
SELECT pg_temp.vrai(pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.8') ->> 'etat' = 'inconnu',
  '9. un autre visiteur n''en souffre pas');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.rate_limits WHERE bucket LIKE '%198.51%'),
  '9. aucune adresse de visiteur n''est gardee');
UPDATE public.app_config SET value = '1' WHERE key = 'documents.verifications_par_heure';
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(
  pg_temp.refus($q$SELECT pg_temp.verifier('ZZZZZZZZZZZZ', '198.51.100.9')$q$) LIKE 'PT429%',
  '9. le plafond total tient aussi');
RESET ROLE;

ROLLBACK;
