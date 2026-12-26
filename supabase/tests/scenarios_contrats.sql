-- CONTRATS (migrations 20261225100000 et 20261225110100 à 110600, textes réécrits 20261226120100 à 120600, contrat de la famille 20261226370100 à 370300 et 399000, contrat de l'enseignant 399300) : 1. droits ; 2. posé, rien n'est demandé ; 3. la direction met en
-- vigueur ; 4. lire dans trois langues, chaque nombre vient d'un réglage ; 5. signer ce qui a été lu ; 6. l'exemplaire ;
-- 7. un réglage ou une version suivante ne change pas le signé ; 8. la famille ; 9. les papiers ; 10. le compte effacé.
-- Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('contrats-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(p::text, ''), true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p)
    )::text, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;
CREATE FUNCTION pg_temp.piece(p jsonb, p_piece text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT x ->> 'texte' FROM jsonb_array_elements(p) x WHERE x ->> 'piece' = p_piece $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'ct-' || x || '@test.invalid'
  FROM unnest(ARRAY['adm', 'ass', 'prof', 'arabe', 'cand', 'mere', 'e1', 'solo']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.u('f'), pg_temp.u('mere'), 'Europe/Paris'),
  (pg_temp.u('fs'), pg_temp.u('solo'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'CT-ADM-0001', 'admin', NULL, 'Direction', 'CT', 'active', 'male'),
  (pg_temp.u('ass'), 'CT-ASS-0001', 'associe', NULL, 'Collaborateur', 'CT', 'active', 'male'),
  (pg_temp.u('prof'), 'CT-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple Test', 'active', 'male'),
  (pg_temp.u('arabe'), 'CT-ENS-0002', 'teacher', NULL, 'إدريس', 'مثال', 'active', 'male'),
  (pg_temp.u('cand'), 'CT-ENS-0003', 'teacher', NULL, 'Bilal', 'Candidat', 'pending_kyc', 'male'),
  (pg_temp.u('mere'), 'CT-TUT-0001', 'guardian', pg_temp.u('f'), 'Amina', 'Exemple', 'active', 'female'),
  (pg_temp.u('e1'), 'CT-ELV-0001', 'student', pg_temp.u('f'), 'Nour', 'Exemple', 'active', 'female'),
  (pg_temp.u('solo'), 'CT-TUT-0002', 'guardian', pg_temp.u('fs'), 'Sara', 'Sans Famille', 'active', 'female');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) VALUES (pg_temp.u('e1'), 'minor', 'child');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, pays_residence) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris', 'SA'),
  (pg_temp.u('arabe'), ARRAY['arabe'], 10, 'approved', 'Asia/Riyadh', NULL),
  (pg_temp.u('cand'), ARRAY['francais'], 10, 'pending', 'Europe/Paris', NULL);
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source) VALUES
  (pg_temp.u('c'), 'famille', pg_temp.u('mere'), 'female', 'Amina Exemple', 'confirmee', 'en_cours', 'lien_public');
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version, accepted_at, signer_name) VALUES
  (pg_temp.u('prof'), 'teacher_nda', '2026-10-jur', '2026-10-20 08:00:00+00', 'Idris Exemple Test');
SELECT set_config('session_replication_role', 'origin', true);
CREATE TEMP TABLE avant AS SELECT (SELECT count(*) FROM public.notifications) AS notifs,
  (SELECT count(*) FROM public.contract_acceptances) AS accords, (SELECT string_agg(r::text, '|' ORDER BY r::text) FROM public.contract_required_versions r) AS exigees;

-- 1. Droits.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['public.contrat_lire(text)', 'public.contrat_identite()',
  'public.contrat_identite_enregistrer(jsonb)', 'public.contrat_signer(text,text,text,text,jsonb)', 'public.contrat_relire(uuid,text)',
  'public.contrat_imprimer(uuid,text,text,text[])', 'public.emettre_attestation_collaboration(uuid,text,text[])',
  'public.emettre_releve_activite(uuid,date,date,text,text[])', 'public.emettre_releve_versements(uuid,date,date,text,text[])',
  'public.contrats_personne(uuid)', 'public.contrats_direction()', 'public.contrat_apercu(text,text,text)',
  'public.contrat_mettre_en_vigueur(text,text,text,text)']) f WHERE has_function_privilege('anon', f, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', f, 'EXECUTE')), '1. rien pour le visiteur, tout pour un compte');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'private' AND p.proname ~ '^contrats?_' AND (has_function_privilege('authenticated', p.oid, 'EXECUTE')
    OR has_function_privilege('anon', p.oid, 'EXECUTE'))), '1. les fonctions internes ne s''appellent pas');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['private.contrats_modeles', 'private.contrats_versions',
  'private.contrats_signatures', 'private.contrats_identites']) o, unnest(ARRAY['anon', 'authenticated', 'service_role']) r
  WHERE has_table_privilege(r, o, 'SELECT') OR has_table_privilege(r, o, 'INSERT') OR has_table_privilege(r, o, 'UPDATE')),
  '1. aucune table ne se lit ni ne s''écrit');

-- 2. Posé, rien n'est demandé.
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(public.contrat_lire('fr') = '{"sorte": "teacher_service_contract", "a_signer": false, "signature": null}'::jsonb,
  '2. l''enseignant actif n''a rien à signer');
SELECT pg_temp.vrai(pg_temp.refus($$SELECT public.contrat_signer('2026-12-23', 'fr', 'Idris Exemple Test', 'x', '{"religion": true}')$$) = 'PT409',
  '2. une version pas encore en vigueur ne se signe pas');
SELECT pg_temp.vrai((SELECT notifs FROM avant) = (SELECT count(*) FROM public.notifications)
  AND (SELECT exigees FROM avant) IS NOT DISTINCT FROM (SELECT string_agg(r::text, '|' ORDER BY r::text) FROM public.contract_required_versions r),
  '2. aucune notification, aucune version exigée ne change');
SELECT pg_temp.qui(pg_temp.u('cand'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.contrat_lire()') = '42501', '2. un candidat n''est pas concerné');

-- 3. La direction lit, puis signe pour l'académie.
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.refus(q) = '42501') FROM unnest(ARRAY['SELECT public.contrats_direction()',
    $$SELECT public.contrat_apercu('teacher_service_contract', '2026-12-23', 'fr')$$,
    $$SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur')$$]) q,
    LATERAL (SELECT pg_temp.qui(pg_temp.u(x)) FROM unnest(ARRAY['prof', 'mere', 'ass']) x) s), '3. la direction seule');
SELECT pg_temp.qui(pg_temp.u('ass'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.contrats_direction()') = '42501', '3. pas un collaborateur');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(x #>> '{versions,0,etat}' = 'prete' AND (SELECT string_agg((v ->> 'version') || ' ' || (v ->> 'etat'), ',' ORDER BY v ->> 'version', v ->> 'sorte')
       FROM jsonb_array_elements(x -> 'versions') v) = '2026-12-22 remplacee,2026-12-22 remplacee,2026-12-23 prete,2026-12-23 prete,2026-12-24 remplacee,2026-12-25 prete,2026-12-25 prete'
  AND (SELECT count(*) FROM jsonb_array_elements(x -> 'personnes') p WHERE p ->> 'profil_id' IN (pg_temp.u('prof')::text, pg_temp.u('arabe')::text)) = 2
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(x -> 'personnes') p WHERE p ->> 'profil_id' IN (pg_temp.u('cand')::text, pg_temp.u('solo')::text))
  AND (SELECT p ->> 'ancien_version' FROM jsonb_array_elements(x -> 'personnes') p WHERE p ->> 'profil_id' = pg_temp.u('prof')::text) = '2026-10-jur',
  '3. les versions prêtes, les précédentes remplacées sans avoir servi ; les personnes concernées seulement') FROM (SELECT public.contrats_direction() AS x) r;
SELECT pg_temp.vrai(pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%[nom de la personne qui signe pour l''académie]%'
  AND jsonb_array_length(x -> 'pieces') = 5, '3. l''aperçu dit ce qui viendra')
  FROM (SELECT public.contrat_apercu('teacher_service_contract', '2026-12-23', 'fr') AS x) r;
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.refus(format(
    'SELECT public.contrat_mettre_en_vigueur(%L, %L, %L, %L)', 'teacher_service_contract', '2026-12-23', n, f)) = '22023')
  FROM (VALUES ('', 'directeur'), ('{nom}', 'directeur'), ('إدريس', 'directeur'), ('Nom Essai', 'roi')) v(n, f)),
  '3. un nom et une fonction valables');
SET LOCAL ROLE authenticated;
SELECT set_config('t.v', public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', '  Nom   Essai ', 'fondateur_directeur')::text, true);
RESET ROLE;
SELECT pg_temp.vrai((x ->> 'prevenus')::int = (SELECT count(*) FROM private.contrat_concernes('teacher_service_contract'))
  AND (SELECT v ->> 'signataire_nom' FROM jsonb_array_elements(x -> 'versions') v WHERE v ->> 'sorte' = 'teacher_service_contract' AND v ->> 'version' = '2026-12-23') = 'Nom Essai',
  '3. en vigueur, les enseignants actifs prévenus') FROM (SELECT current_setting('t.v')::jsonb AS x) r;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications n WHERE n.evenement = 'contrat_a_signer'
    AND n.destinataire IN (pg_temp.u('prof'), pg_temp.u('arabe')) AND n.destination = '/compte/contrat'
    AND (n.params ->> 'avant')::date = private.ge_jour() + 14) = 2
  AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'contrat_a_signer'
    AND n.destinataire IN (pg_temp.u('cand'), pg_temp.u('mere'), pg_temp.u('solo'))), '3. eux seuls, une fois, avec la date');
SELECT pg_temp.vrai(NOT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Autre Nom', 'directeur') ? 'prevenus'
  AND (SELECT signataire_nom FROM private.contrats_versions WHERE sorte = 'teacher_service_contract' AND version = '2026-12-23') = 'Nom Essai',
  '3. un second toucher ne change rien');
SELECT pg_temp.vrai(pg_temp.refus($$UPDATE private.contrats_versions SET signataire_nom = 'Faux Nom' WHERE sorte = 'teacher_service_contract' AND version = '2026-12-23'$$) = '42501'
  AND pg_temp.refus($$UPDATE private.contrats_versions SET signataire_nom = 'Faux Nom' WHERE sorte = 'teacher_service_contract' AND version = '2026-12-22'$$) IN ('42501', '23514')
  AND pg_temp.refus($$UPDATE private.contrats_modeles SET corps = 'x' WHERE langue = 'fr'$$) = '42501', '3. ni la signature ni le texte ne se retouchent');

-- 4. Lire.
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(bool_and(x ->> 'a_signer' = 'true' AND jsonb_array_length(x -> 'pieces') = 5 AND jsonb_array_length(x -> 'points') = 8
    AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(x -> 'pieces') p WHERE p ->> 'texte' ~ '\{[a-z_0-9]+\}')
    AND pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%Idris Exemple Test%' AND pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%CT-ENS-0001%'
    AND pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%Nom Essai%' AND x #>> '{partie,pays}' = 'SA'), '4. trois langues, aucun jeton vide')
  FROM unnest(ARRAY['fr', 'en', 'ar']) l, LATERAL (SELECT public.contrat_lire(l) AS x) r;
SELECT pg_temp.vrai((SELECT count(*) FROM private.contrats_signatures) = 0 AND (SELECT count(*) FROM public.documents_emis) = 0, '4. lire n''écrit rien');
SELECT set_config('t.l', public.contrat_lire('fr')::text, true);
UPDATE public.app_config SET value = '21' WHERE key = 'contrat.preavis_fin_jours';
SELECT pg_temp.vrai(pg_temp.piece(public.contrat_lire('fr') -> 'pieces', 'contrat') LIKE '%Dites-le à la direction 21 jours avant%'
  AND pg_temp.piece(current_setting('t.l')::jsonb -> 'pieces', 'contrat') LIKE '%Dites-le à la direction 14 jours avant%',
  '4. un nombre vient du réglage');
SELECT pg_temp.vrai(pg_temp.refus($$UPDATE public.app_config SET value = '0' WHERE key = 'contrat.preavis_fin_jours'$$) = '22023'
  AND pg_temp.refus($$INSERT INTO public.app_config (key, value) VALUES ('contrat.inconnu', '3')$$) = '22023', '4. les réglages ont des bornes');
SELECT pg_temp.vrai(private.contrat_duree(1, 'jour', 'ar') = 'يوم واحد' AND private.contrat_duree(2, 'jour', 'ar') = 'يومين'
  AND private.contrat_duree(7, 'jour', 'ar') = '7 أيام' AND private.contrat_duree(14, 'jour', 'ar') = '14 يومًا'
  AND private.contrat_duree(100, 'jour', 'ar') = '100 يوم' AND private.contrat_duree(1, 'jour', 'fr') = '1 jour'
  AND private.contrat_duree(2, 'mois', 'fr') = '2 mois' AND private.contrat_duree(1, 'visite', 'en') = '1 visit'
  AND private.contrat_argent(190, 'fr') = U&'1,90\00A0$' AND private.contrat_argent(5500, 'en') = '$55'
  AND private.contrat_argent(1405, 'ar') = '14.05 $' AND private.contrat_part(475, 'fr') = U&'47,5\00A0%', '4. les nombres se lisent dans chaque langue');

-- 5. Signer ce qui a été lu.
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'fr', 'Idris Exemple Test',
    current_setting('t.l')::jsonb ->> 'empreinte', '{"religion": true}')) = 'PT409', '5. le texte a changé depuis la lecture : relire');
SET LOCAL ROLE authenticated;
SELECT set_config('t.l', public.contrat_lire('ar')::text, true);
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'ar', 'Quelqu''un d''autre',
    current_setting('t.l')::jsonb ->> 'empreinte', '{"religion": true}')) = '22023'
  AND pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'ar', 'Idris Exemple Test',
    current_setting('t.l')::jsonb ->> 'empreinte', '{"religion": false}')) = '22023'
  AND pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'fr', 'Idris Exemple Test',
    current_setting('t.l')::jsonb ->> 'empreinte', '{"religion": true}')) = 'PT409', '5. son nom, son accord, la langue lue');
SELECT set_config('t.s', public.contrat_signer('2026-12-23', 'ar', ' idris  exemple test', current_setting('t.l')::jsonb ->> 'empreinte',
  '{"religion": true, "autre": 1}')::text, true);
RESET ROLE;
SELECT pg_temp.vrai(x ->> 'nom' = 'Idris Exemple Test' AND x ->> 'etat' = 'en_cours' AND x -> 'langues' = '["ar", "fr"]'
  AND x -> 'pieces' = '["contrat", "conduite", "cadre", "remuneration", "information"]' AND x ->> 'academie_nom' = 'Nom Essai',
  '5. signé') FROM (SELECT current_setting('t.s')::jsonb AS x) r;
SELECT pg_temp.vrai(public.contrat_signer('2026-12-23', 'fr', 'Idris Exemple Test', 'x', '{"religion": true}') ->> 'id'
  = current_setting('t.s')::jsonb ->> 'id' AND (SELECT count(*) FROM private.contrats_signatures) = 1, '5. un second toucher rend la même signature');
SELECT pg_temp.vrai((SELECT s.accords = '{"religion": true}'::jsonb AND s.chiffres ->> 'preavis_fin' = '21'
    AND s.empreintes ->> 'ar' = current_setting('t.l')::jsonb ->> 'empreinte' FROM private.contrats_signatures s), '5. accords et nombres gardés');
SELECT pg_temp.vrai(public.contrat_lire('fr') ->> 'a_signer' = 'false' AND NOT EXISTS (SELECT 1 FROM public.notifications n
  WHERE n.destinataire = pg_temp.u('prof') AND n.evenement = 'contrat_a_signer' AND n.geste_fait_le IS NULL), '5. plus rien à signer');
SELECT pg_temp.vrai((SELECT accords FROM avant) = (SELECT count(*) FROM public.contract_acceptances), '5. les accords d''avant ne bougent pas');

-- 6. L'exemplaire.
SET LOCAL ROLE authenticated;
SELECT set_config('t.p', public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid)::text, true);
RESET ROLE;
SELECT pg_temp.vrai(x ->> 'texte' = pg_temp.piece(current_setting('t.l')::jsonb -> 'pieces', 'contrat')
  AND x #>> '{imprime,langue}' = 'ar' AND x #>> '{imprime,sorte}' = 'teacher_service_contract' AND x #>> '{imprime,version}' = '2026-12-23'
  AND x #>> '{imprime,prenom}' = 'Idris' AND x #>> '{imprime,nom}' = 'Exemple Test' AND x #>> '{imprime,etat_contrat}' = 'en_cours'
  AND x #>> '{imprime,parties,pays}' = 'SA' AND x #> '{imprime,parties,adresse}' IS NULL AND x #> '{imprime,remplace_version}' = 'null'::jsonb
  AND x #>> '{imprime,empreinte_texte}' = encode(extensions.digest(convert_to(x ->> 'texte', 'UTF8'), 'sha256'), 'hex'),
  '6. le texte lu, les deux signatures, les faits') FROM (SELECT current_setting('t.p')::jsonb AS x) r;
SELECT pg_temp.vrai(public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid) ->> 'code' = current_setting('t.p')::jsonb ->> 'code'
  AND public.verifier_document(current_setting('t.p')::jsonb ->> 'code') ->> 'etat' = 'authentique', '6. le même papier garde son code, vérifiable');
SELECT pg_temp.vrai(f ->> 'academie_signataire' = x #>> '{imprime,academie_signataire}' AND f ->> 'etat_contrat' = 'en_cours'
  AND f ->> 'empreinte_texte' = x #>> '{imprime,empreinte_texte}' AND f ->> 'academie_signe_le' ~ '^\d{4}-\d{2}-\d{2}$'
  AND NOT f ?| ARRAY['parties', 'chiffres', 'signataire', 'contrat_id'],
  '6. la page publique dit qui a signé pour l''académie et si le contrat court ; ni les parties, ni les taux')
  FROM (SELECT current_setting('t.p')::jsonb AS x, public.verifier_document(current_setting('t.p')::jsonb ->> 'code') -> 'faits' AS f) r;
SELECT pg_temp.vrai(public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid, 'conduite', 'fr') #>> '{imprime,sorte}' = 'teacher_conduct_code'
  AND pg_temp.refus(format('SELECT public.contrat_imprimer(%L, %L, %L)', current_setting('t.s')::jsonb ->> 'id', 'contrat', 'en')) = 'P0002',
  '6. une annexe s''imprime ; pas une langue jamais gardée');
SELECT pg_temp.vrai(public.contrat_identite_enregistrer('{"nom": "Idris Exemple Test", "naissance": "1990-02-03", "nationalite": "ma",
  "adresse": "Rue des essais 1", "piece_fin": "x123"}') ->> 'piece_fin' = 'X123'
  AND public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid, 'contrat', 'ar', ARRAY['naissance', 'piece_fin'])
    #> '{imprime,parties}' = '{"pays": "SA", "naissance": "1990-02-03", "piece_fin": "X123"}'::jsonb, '6. ce qu''elle choisit, rien d''autre');
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.refus(format('SELECT public.contrat_identite_enregistrer(%L)', j)) = '22023')
  FROM unnest(ARRAY['{"nom": "إدريس"}', '{"nom": ""}', '{"nom": "Idris Exemple", "piece_fin": "12345678"}', '{"nom": "Idris Exemple", "naissance": "hier"}',
    '{"nom": "Idris {contact}"}']) j), '6. jamais un numéro entier, un nom en lettres latines');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.refus(q) = '42501') FROM unnest(ARRAY[
  format('SELECT public.contrat_relire(%L)', current_setting('t.s')::jsonb ->> 'id'),
  format('SELECT public.contrat_imprimer(%L)', current_setting('t.s')::jsonb ->> 'id'),
  format('SELECT public.contrats_personne(%L)', pg_temp.u('prof')), format('SELECT public.emettre_attestation_collaboration(%L)', pg_temp.u('prof')),
  'SELECT public.contrat_identite()']) q), '6. une autre personne ne lit rien');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(public.contrat_relire((current_setting('t.s')::jsonb ->> 'id')::uuid, 'fr') ->> 'langue' = 'fr'
  AND public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid, 'contrat', 'fr', ARRAY['adresse', 'naissance'])
    #> '{imprime,parties}' = '{"pays": "SA"}'::jsonb, '6. la direction relit et imprime, sans ce qui n''est donné que pour la personne');

-- 7. Un réglage ou une version suivante ne change pas ce qui est signé.
UPDATE public.app_config SET value = '10' WHERE key = 'contrat.preavis_fin_jours';
SELECT pg_temp.vrai(pg_temp.piece(public.contrat_relire((current_setting('t.s')::jsonb ->> 'id')::uuid, 'fr') -> 'textes', 'contrat')
  LIKE '%Dites-le à la direction 21 jours avant%', '7. le texte signé ne bouge pas');
SELECT pg_temp.vrai(pg_temp.refus($$UPDATE private.contrats_signatures SET nom = 'Autre Nom'$$) = '42501'
  AND pg_temp.refus($$UPDATE private.contrats_signatures SET chiffres = '{}'$$) = '42501', '7. une signature ne se retouche pas');
INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
  SELECT m.sorte, '2027-02-01', m.langue, m.corps || E'\n\n31. Essai\nTexte ajouté.', m.points FROM private.contrats_modeles m WHERE m.version = '2026-12-23';
INSERT INTO private.contrats_versions (sorte, version, version_cadre) SELECT v.sorte, '2027-02-01', v.version_cadre FROM private.contrats_versions v
  WHERE v.sorte = 'teacher_service_contract' AND v.version = '2026-12-23';
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2027-02-01', 'Nom Essai', 'directeur');
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(x ->> 'a_signer' = 'true' AND x ->> 'version' = '2027-02-01' AND x #>> '{signature,version}' = '2026-12-23'
  AND x #>> '{signature,etat}' = 'en_cours', '7. l''ancien reste en cours tant que le nouveau n''est pas signé') FROM (SELECT public.contrat_lire('fr') AS x) r;
SELECT set_config('t.s2', public.contrat_signer('2027-02-01', 'fr', 'Idris Exemple Test', public.contrat_lire('fr') ->> 'empreinte', '{"religion": true}')::text, true);
SELECT pg_temp.vrai(public.verifier_document(current_setting('t.p')::jsonb ->> 'code') ->> 'etat' = 'remplace'
  AND private.contrat_etat((current_setting('t.s')::jsonb ->> 'id')::uuid) = 'remplace'
  AND public.contrat_imprimer((current_setting('t.s2')::jsonb ->> 'id')::uuid) #>> '{imprime,remplace_version}' = '2026-12-23', '7. signé, l''ancien papier dit remplacé');
SELECT pg_temp.vrai(public.verifier_document(public.contrat_imprimer((current_setting('t.s')::jsonb ->> 'id')::uuid, 'remuneration') ->> 'code') ->> 'etat' = 'remplace',
  '7. un contrat remplacé s''imprime encore, et le dit');
SELECT pg_temp.vrai(jsonb_array_length(public.contrats_personne() -> 'contrats') = 2, '7. les deux restent dans ses documents');

-- 8. Un enseignant sans nom latin, puis la famille.
SELECT pg_temp.qui(pg_temp.u('arabe'));
SELECT pg_temp.vrai(x #> '{partie,nom}' = 'null'::jsonb AND pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%[nom complet]%'
  AND pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2027-02-01', 'fr', 'إدريس مثال', x ->> 'empreinte', '{"religion": true}')) = '22023',
  '8. sans nom en lettres latines, on ne signe pas') FROM (SELECT public.contrat_lire('fr') AS x) r;
SELECT public.contrat_identite_enregistrer('{"nom": "Idriss Mithal"}');
SELECT pg_temp.vrai(public.contrat_lire('fr') #>> '{partie,nom}' = 'Idriss Mithal', '8. il le donne, le contrat le porte');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications n WHERE n.evenement = 'contrat_a_signer' AND n.destinataire = pg_temp.u('mere')) = 1
  AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'contrat_a_signer' AND n.destinataire IN (pg_temp.u('solo'), pg_temp.u('e1'))),
  '8. la famille inscrite, jamais l''enfant ni un compte sans élève');
SELECT pg_temp.qui(pg_temp.u('e1'));
SELECT pg_temp.vrai(public.contrat_lire('fr') = '{"sorte": null, "a_signer": false, "signature": null}'::jsonb, '8. un enfant n''a rien à signer');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT set_config('t.f', public.contrat_lire('en')::text, true);
SELECT pg_temp.vrai(jsonb_array_length(x -> 'pieces') = 1 AND x #>> '{partie,eleves,0,prenom}' = 'Nour' AND x ->> 'delai_ouvert' = 'true'
  AND pg_temp.piece(x -> 'pieces', 'contrat') LIKE '%The price is $55 a month for a child and $65 a month for an adult%'
  AND pg_temp.piece(x -> 'pieces', 'contrat') !~ '\{[a-z_0-9]+\}', '8. le contrat de la famille') FROM (SELECT current_setting('t.f')::jsonb AS x) r;
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'en', 'Amina Exemple',
  current_setting('t.f')::jsonb ->> 'empreinte', '{"religion": true}')) = '22023', '8. le début des cours pendant les 14 jours se demande à part');
SELECT pg_temp.vrai(public.contrat_signer('2026-12-23', 'en', 'Amina Exemple', current_setting('t.f')::jsonb ->> 'empreinte',
  '{"religion": true, "debut_immediat": false}') ->> 'etat' = 'en_cours', '8. la famille signe');
SELECT pg_temp.vrai((SELECT s.accords FROM private.contrats_signatures s WHERE s.profile_id = pg_temp.u('mere'))
  = '{"religion": true, "debut_immediat": false}'::jsonb, '8. la réponse est gardée, dans les deux sens');
-- La version du 24/12, corrigée d'une phrase le 25/12 : une séance annulée reste due et se reporte ; le cours individuel y
-- figure, avec ses nombres.
SELECT set_config('t.enseignant', (SELECT jsonb_agg(to_jsonb(v) ORDER BY v.version)::text FROM private.contrats_versions v WHERE v.sorte = 'teacher_service_contract'), true);
SELECT pg_temp.vrai(public.contrat_lire('fr') ->> 'a_signer' = 'false', '8. posée, la nouvelle version ne demande rien');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Nom Essai', 'directeur') ? 'prevenus'
  AND pg_temp.refus($$SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-22', 'Nom Essai', 'directeur')$$) = 'PT409'
  AND pg_temp.refus($$SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-24', 'Nom Essai', 'directeur')$$) = 'PT409',
  '8. la nouvelle version entre en vigueur, une plus ancienne ne revient pas');
SELECT pg_temp.vrai((SELECT jsonb_agg(to_jsonb(v) ORDER BY v.version)::text FROM private.contrats_versions v WHERE v.sorte = 'teacher_service_contract')
  = current_setting('t.enseignant'), '8. le contrat de l''enseignant ne bouge pas');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.contrat_signer(%L, %L, %L, %L, %L)', '2026-12-23', 'en', 'Amina Exemple',
  current_setting('t.f')::jsonb ->> 'empreinte', '{"religion": true, "debut_immediat": false}')) = 'PT409', '8. l''ancien texte ne se signe plus');
UPDATE public.app_config SET value = '9100' WHERE key = 'individuel.prix_mensuel_mineur';
UPDATE public.app_config SET value = '9900' WHERE key = 'individuel.prix_mensuel_adulte_mineur';
UPDATE public.app_config SET value = '40' WHERE key = 'individuel.duree_minutes';
UPDATE public.app_config SET value = '2' WHERE key = 'individuel.seances_par_semaine';
SELECT pg_temp.vrai(bool_and(x ->> 'a_signer' = 'true' AND x ->> 'version' = '2026-12-25' AND x #>> '{signature,etat}' = 'en_cours'
    AND jsonb_array_length(x -> 'points') = 7 AND (x -> 'points')::text !~ '\{[a-z_0-9]+\}'
    AND pg_temp.piece(x -> 'pieces', 'contrat') !~ '\{[a-z_0-9]+\}'
    AND pg_temp.piece(x -> 'pieces', 'contrat') ~ '91' AND pg_temp.piece(x -> 'pieces', 'contrat') ~ '99' AND pg_temp.piece(x -> 'pieces', 'contrat') ~ '40'
    AND (x #>> '{points,1,texte}') ~ '91' AND (x #>> '{points,1,texte}') ~ '99' AND (x #>> '{points,1,texte}') ~ '40'),
  '8. les trois langues disent le cours individuel avec les réglages du jour') FROM unnest(ARRAY['fr', 'en', 'ar']) l,
  LATERAL (SELECT public.contrat_lire(l) AS x) r;
SELECT pg_temp.vrai(t LIKE '%En cours individuel : 91_$ par mois pour un enfant, 99_$ pour un adulte.%'
    AND t LIKE '%2 séances par semaine au plus, de 40 minutes chacune%'
    AND t LIKE '%reste due à l''élève : elle est reportée à une autre date, tant qu''il est inscrit. Passé les 14 jours de l''article 7, son prix n''est pas rendu.%'
    AND t LIKE '%Si vous arrêtez de vous-même avant la nouvelle date, la séance n''est ni reportée ni remboursée.%'
    AND t NOT LIKE '%rend le prix de cette séance%', '8. une séance annulée est reportée, son prix n''est pas rendu')
  FROM (SELECT pg_temp.piece(public.contrat_lire('fr') -> 'pieces', 'contrat') AS t) r;
SELECT pg_temp.vrai(public.contrat_signer('2026-12-25', 'fr', 'Amina Exemple', public.contrat_lire('fr') ->> 'empreinte',
    '{"religion": true, "debut_immediat": false}') ->> 'etat' = 'en_cours', '8. elle signe la nouvelle');
SELECT pg_temp.vrai((SELECT string_agg(s.version || CASE WHEN s.remplacee_le IS NULL THEN '' ELSE ' remplacee' END, ',' ORDER BY s.version)
  FROM private.contrats_signatures s WHERE s.profile_id = pg_temp.u('mere')) = '2026-12-23 remplacee,2026-12-25', '8. l''ancienne signature est gardée');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai((SELECT p ->> 'attendre_delai' FROM jsonb_array_elements(public.contrats_direction() -> 'personnes') p
  WHERE p ->> 'profil_id' = pg_temp.u('mere')::text) = 'true', '8. la direction voit qu''il faut attendre la fin du délai');
SELECT pg_temp.vrai(private.contrat_delai_ouvert(pg_temp.u('mere'), 14), '8. sans paiement ancien, le délai est ouvert');
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat, environnement, confirme_le, termine_le)
VALUES (pg_temp.u('cmd'), 'RCH-CT-1', pg_temp.u('recap'), pg_temp.u('mere'), pg_temp.u('f'), pg_temp.u('cle'), 'USD', 5500, 'completed', 'live',
        now() - interval '15 days', now() - interval '15 days');
SELECT set_config('session_replication_role', 'origin', true);
SELECT pg_temp.vrai(NOT private.contrat_delai_ouvert(pg_temp.u('mere'), 14), '8. quinze jours après le premier paiement, il est fermé');

-- 9. Les papiers : seulement ce qui est mesuré ou noté.
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(public.contrats_personne() -> 'papiers' = '{"nom": "Idris Exemple Test", "attestation": false, "activite_depuis": null, "versements_depuis": null}'::jsonb
  AND pg_temp.refus(format('SELECT public.emettre_attestation_collaboration(%L)', pg_temp.u('prof'))) = 'P0002'
  AND pg_temp.refus(format('SELECT public.emettre_releve_activite(%L, current_date, current_date)', pg_temp.u('prof'))) = 'P0002'
  AND pg_temp.refus(format('SELECT public.emettre_releve_versements(%L, current_date, current_date)', pg_temp.u('prof'))) = 'P0002',
  '9. rien donné, rien versé : aucun papier');
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.u('g'), pg_temp.u('prof'), 'enfant', 5, 'Classe Exemple', 1, 17, 'Europe/Paris');
UPDATE public.profiles SET created_at = now() - interval '70 days' WHERE id = pg_temp.u('prof');
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, status)
  SELECT pg_temp.u('s' || i), CASE i WHEN 4 THEN pg_temp.u('arabe') ELSE pg_temp.u('prof') END, pg_temp.u('g'),
         date_trunc('month', now()) - interval '20 days' + i * interval '1 day', date_trunc('month', now()) - interval '20 days' + i * interval '1 day' + interval '1 hour', 'ended'
    FROM generate_series(1, 4) i;
INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif, duree_source) SELECT pg_temp.u('s' || i), 'v2.3.0', 'normale', 'partagee' FROM generate_series(1, 4) i;
INSERT INTO public.paie_seance_enseignants (session_id, enseignant_id, role, minutes_mesurees, minutes_payees, part_mineur) VALUES
  (pg_temp.u('s1'), pg_temp.u('prof'), 'titulaire', 58, 60, 500), (pg_temp.u('s2'), pg_temp.u('prof'), 'titulaire', 60, 60, 500),
  (pg_temp.u('s3'), pg_temp.u('prof'), 'titulaire', 0, 0, 0), (pg_temp.u('s3'), pg_temp.u('arabe'), 'remplacant', 55, 60, 500),
  (pg_temp.u('s4'), pg_temp.u('prof'), 'remplacant', 30, 30, 250), (pg_temp.u('s4'), pg_temp.u('arabe'), 'titulaire', 30, 30, 250);
INSERT INTO public.versements_paie (id, enseignant_id, montant_minor, devise, verse_le, mois, moyen, reference, cle, saisi_par, annule_le, annule_par, annule_motif) VALUES
  (pg_temp.u('v1'), pg_temp.u('prof'), 7205, 'USD', date_trunc('month', now())::date, (date_trunc('month', now()) - interval '1 month')::date, 'virement_bancaire', 'WISE-1', pg_temp.u('k1'), pg_temp.u('adm'), NULL, NULL, NULL),
  (pg_temp.u('v2'), pg_temp.u('prof'), 9999, 'USD', date_trunc('month', now())::date, (date_trunc('month', now()) - interval '1 month')::date, 'virement_bancaire', 'WISE-2', pg_temp.u('k2'), pg_temp.u('adm'), now(), pg_temp.u('adm'), 'saisi deux fois'),
  (pg_temp.u('v3'), pg_temp.u('arabe'), 5000, 'USD', date_trunc('month', now())::date, (date_trunc('month', now()) - interval '1 month')::date, 'autre', NULL, pg_temp.u('k3'), pg_temp.u('adm'), NULL, NULL, NULL);
SELECT set_config('session_replication_role', 'origin', true);
SET LOCAL ROLE authenticated;
SELECT set_config('t.a', public.emettre_attestation_collaboration(pg_temp.u('prof'), 'en', ARRAY['pays', 'nationalite'])::text, true);
RESET ROLE;
SELECT pg_temp.vrai((x #>> '{imprime,seances}')::int = 3 AND (x #>> '{imprime,minutes}')::int = 148 AND (x #>> '{imprime,classes}')::int = 1
  AND x #> '{imprime,parties}' = '{"pays": "SA", "nationalite": "MA"}'::jsonb AND x #>> '{imprime,contrat_version}' = '2027-02-01'
  AND (x ->> 'expire_le')::timestamptz > now() + interval '80 days', '9. l''attestation dit les séances tenues, avec un remplacement, sans la séance manquée')
  FROM (SELECT current_setting('t.a')::jsonb AS x) r;
SELECT pg_temp.vrai(public.verifier_document(current_setting('t.a')::jsonb ->> 'code') ->> 'type' = 'attestation_activite'
  AND public.emettre_attestation_collaboration(pg_temp.u('prof'), 'en', ARRAY['pays', 'nationalite']) ->> 'code' = current_setting('t.a')::jsonb ->> 'code'
  AND public.emettre_attestation_collaboration(pg_temp.u('prof'), 'fr') ->> 'code' <> current_setting('t.a')::jsonb ->> 'code'
  AND public.verifier_document(current_setting('t.a')::jsonb ->> 'code') ->> 'etat' = 'authentique',
  '9. une nouvelle attestation ne périme pas la précédente');
SELECT pg_temp.vrai((x #>> '{imprime,seances}')::int = 3 AND (x #>> '{imprime,minutes}')::int = 148 AND jsonb_array_length(x #> '{imprime,lignes}') = 1,
  '9. le relevé d''activité, mois par mois') FROM (SELECT public.emettre_releve_activite(pg_temp.u('prof'), (now() - interval '1 month')::date, now()::date, 'fr') AS x) r;
SELECT pg_temp.vrai(x #> '{imprime,totaux}' = '[{"devise": "USD", "montant_mineur": 7205}]'::jsonb AND x #>> '{imprime,lignes,0,reference}' = 'WISE-1'
  AND public.verifier_document(x ->> 'code') ->> 'type' = 'releve_versements' AND NOT public.verifier_document(x ->> 'code') ?| ARRAY['lignes', 'totaux', 'parties'],
  '9. le relevé des versements, sans l''annulé ni celui d''un autre ; la vérification ne détaille rien')
  FROM (SELECT public.emettre_releve_versements(pg_temp.u('prof'), now()::date, now()::date, 'fr') AS x) r;
SELECT pg_temp.vrai(f -> 'totaux' = '[{"devise": "USD", "montant_mineur": 7205}]'::jsonb AND (f ->> 'nombre_versements')::int >= 1
  AND NOT f ?| ARRAY['lignes', 'parties', 'nom_complet'], '9. la page publique dit la période, combien de versements et le total')
  FROM (SELECT public.verifier_document(public.emettre_releve_versements(pg_temp.u('prof'), now()::date, now()::date, 'fr') ->> 'code') -> 'faits' AS f) r;
SELECT pg_temp.vrai((f ->> 'nombre_seances')::int = 3 AND (f ->> 'duree_minutes')::int = 148 AND f ->> 'sorte' = 'attestation_collaboration'
  AND f ? 'depuis' AND NOT f ?| ARRAY['parties', 'nom_complet'], '9. la page publique dit les séances et les heures de l''attestation')
  FROM (SELECT public.verifier_document(public.emettre_attestation_collaboration(pg_temp.u('prof'), 'en', ARRAY['pays', 'nationalite']) ->> 'code') -> 'faits' AS f) r;
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.refus(format('SELECT public.emettre_releve_activite(%L, %L, %L)', pg_temp.u('prof'), a, b)) = '22023')
  FROM (VALUES ('2026-12-01'::date, '2026-10-01'::date), ('2024-01-01'::date, '2026-10-01'::date), ((now() + interval '2 months')::date, (now() + interval '2 months')::date)) v(a, b)),
  '9. une période valable');
SELECT pg_temp.vrai(public.contrats_personne() -> 'papiers' ->> 'attestation' = 'true' AND public.contrats_personne() #>> '{papiers,versements_depuis}' IS NOT NULL,
  '9. la page sait ce qui se crée');

-- 10. Le compte effacé : le nom et le texte partent, l'empreinte et le matricule restent.
SELECT set_config('session_replication_role', 'origin', true);
UPDATE public.profiles SET first_name = 'Compte', last_name = U&'supprim\00E9', account_status = 'disabled' WHERE id = pg_temp.u('prof');
SELECT pg_temp.vrai((SELECT bool_and(s.nom IS NULL AND s.textes = '{}'::jsonb AND s.parties = '{}'::jsonb AND s.empreintes ? 'fr' AND s.matricule = 'CT-ENS-0001')
    FROM private.contrats_signatures s WHERE s.profile_id = pg_temp.u('prof'))
  AND (SELECT num_nonnulls(i.nom_latin, i.naissance, i.nationalite, i.adresse, i.piece_fin) = 0 FROM private.contrats_identites i WHERE i.profile_id = pg_temp.u('prof'))
  AND NOT EXISTS (SELECT 1 FROM public.documents_emis d WHERE d.titulaire_id = pg_temp.u('prof') AND d.imprime <> '{}'::jsonb)
  AND private.contrat_etat((current_setting('t.s2')::jsonb ->> 'id')::uuid) = 'fini', '10. effacé avec le compte');
\o
SELECT 'CONTRATS : tout est vert' AS resultat;
ROLLBACK;
