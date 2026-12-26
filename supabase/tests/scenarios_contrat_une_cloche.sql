-- CONTRAT, UNE SEULE CLOCHE (migration 20261226398900, 25/12/2026) : quand une nouvelle version part, la demande d'avant,
-- restée sans signature, est rangée, jamais effacée.
-- 1. qui a signé : sa demande, sa signature et ses papiers ne bougent pas ; 2. qui n'a pas signé : une seule cloche, la nouvelle
-- date limite, et l'ancienne demande dit pourquoi elle est rangée ; 3. ce qui n'est pas visé ne bouge pas : une demande que la
-- personne a écartée, un compte désactivé, l'autre contrat ; 4. les envois au téléphone de l'ancienne demande ne partent plus ;
-- 5. un second passage ne change rien ; 6. une troisième version ne réécrit pas la trace de la première.
-- Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('cloche-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p))::text, true);
END $$;
-- La demande d'une personne pour une version, et son envoi au téléphone, tels qu'ils sont.
CREATE FUNCTION pg_temp.demande(p text, p_version text, p_sorte text DEFAULT 'family_service_contract') RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(n) FROM public.notifications n WHERE n.destinataire = pg_temp.u(p) AND n.evenement = 'contrat_a_signer'
     AND n.params ->> 'source_id' = 'contrat:' || p_sorte || ':' || p_version $$;
CREATE FUNCTION pg_temp.envoi(p text, p_version text, p_sorte text DEFAULT 'family_service_contract') RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(s) FROM public.push_sortants s WHERE s.notification_id = (pg_temp.demande(p, p_version, p_sorte) ->> 'id')::uuid $$;
-- Ce que la cloche lit pour cette personne, avec ses droits à elle : la date limite de chaque demande encore devant elle.
CREATE FUNCTION pg_temp.cloche(p text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p));
  SET LOCAL ROLE authenticated;
  SELECT string_agg(n.params ->> 'avant', ', ' ORDER BY n.cree_le) INTO v FROM public.notifications n
   WHERE n.evenement = 'contrat_a_signer' AND (n.lu_le IS NULL OR (n.geste_requis AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL));
  RESET ROLE;
  RETURN coalesce(v, 'rien');
END $$;
CREATE FUNCTION pg_temp.tout() RETURNS text LANGUAGE sql AS $$
  SELECT md5((SELECT jsonb_agg(to_jsonb(n) ORDER BY n.id) FROM public.notifications n)::text
          || (SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM public.push_sortants s)::text
          || (SELECT jsonb_agg(to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v)::text) $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'cl-' || x || '@test.invalid'
  FROM unnest(ARRAY['adm', 'prof', 'signe', 'jamais', 'lue', 'ecarte', 'parti']) x;
INSERT INTO auth.users (id, email) SELECT pg_temp.u('e-' || x), 'cl-e-' || x || '@test.invalid'
  FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) SELECT pg_temp.u('f-' || x), pg_temp.u(x), 'Europe/Paris'
  FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'CL-ADM-0001', 'admin', NULL, 'Direction', 'CL', 'active', 'male'),
  (pg_temp.u('prof'), 'CL-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple', 'active', 'male');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT pg_temp.u(x), 'CL-TUT-000' || n, 'guardian', pg_temp.u('f-' || x), 'Amina', 'Exemple', 'active', 'female'
    FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) WITH ORDINALITY v(x, n);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT pg_temp.u('e-' || x), 'CL-ELV-000' || n, 'student', pg_temp.u('f-' || x), 'Nour', 'Exemple', 'active', 'female'
    FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) WITH ORDINALITY v(x, n);
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) SELECT pg_temp.u('e-' || x), 'minor', 'child'
  FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) x;
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, pays_residence) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris', 'SA');
SELECT set_config('session_replication_role', 'origin', true);
-- Chacune a un téléphone qui reçoit.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
  SELECT pg_temp.u(x), 'https://fcm.googleapis.com/fcm/send/cloche-' || x, repeat('A', 87), repeat('B', 22)
    FROM unnest(ARRAY['prof', 'signe', 'jamais', 'lue', 'ecarte', 'parti']) x;

-- La veille. Les deux contrats sont en vigueur, chacune a sa demande.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.demande(x, '2026-12-23') IS NOT NULL AND pg_temp.envoi(x, '2026-12-23') ->> 'statut' = 'en_attente')
  FROM unnest(ARRAY['signe', 'jamais', 'lue', 'ecarte', 'parti']) x), 'la veille : une demande et un envoi pour chaque famille');
SELECT pg_temp.qui(pg_temp.u('signe'));
SELECT public.contrat_signer('2026-12-23', 'fr', 'Amina Exemple', public.contrat_lire('fr') ->> 'empreinte', '{"religion": true, "debut_immediat": false}');
SELECT pg_temp.vrai(pg_temp.demande('signe', '2026-12-23') ->> 'geste_fait_le' IS NOT NULL, 'la veille : elle a signé');
-- « jamais » a aussi une demande de l'autre contrat, d'un temps où elle enseignait.
SELECT private.push1_ajouter(pg_temp.u('jamais'), 'contrat_a_signer', '{"sorte": "teacher_service_contract", "avant": "2026-12-01"}'::jsonb,
  '/compte/contrat', 'contrat:teacher_service_contract:2026-12-22');
-- Deux jours passent : la demande est lue, ou écartée ; les envois en sont à des points différents.
SELECT set_config('session_replication_role', 'replica', true);
UPDATE public.notifications SET cree_le = now() - interval '2 days', params = params || '{"avant": "2027-01-06"}',
    geste_fait_le = CASE WHEN geste_fait_le IS NOT NULL THEN now() - interval '1 day' END,
    lu_le = CASE WHEN destinataire IN (pg_temp.u('lue'), pg_temp.u('ecarte'), pg_temp.u('signe')) THEN now() - interval '1 day' END,
    ecartee_le = CASE WHEN destinataire = pg_temp.u('ecarte') THEN now() - interval '1 day' END
 WHERE evenement = 'contrat_a_signer' AND destinataire IN (SELECT pg_temp.u(x) FROM unnest(ARRAY['prof', 'signe', 'jamais', 'lue', 'ecarte', 'parti']) x);
UPDATE public.push_sortants s SET cree_le = now() - interval '2 days', prochaine_tentative = now() - interval '2 days'
 WHERE s.evenement = 'contrat_a_signer';
UPDATE public.push_sortants SET statut = 'envoye', envoye_le = now() - interval '2 days' WHERE destinataire = pg_temp.u('signe');
UPDATE public.push_sortants SET tentatives = 2, derniere_erreur = '503' WHERE destinataire = pg_temp.u('lue');
UPDATE public.push_sortants SET statut = 'envoi', tentatives = 1, reserve_le = now() - interval '11 minutes' WHERE destinataire = pg_temp.u('ecarte');
UPDATE public.profiles SET account_status = 'disabled' WHERE id = pg_temp.u('parti');
SELECT set_config('session_replication_role', 'origin', true);
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('jamais')) AND pg_temp.cloche('jamais') = '2027-01-06, 2027-01-06'
  AND pg_temp.cloche('signe') = 'rien', 'la veille : ce que chacune a devant elle');
CREATE TEMP TABLE avant AS SELECT x, v.sorte, v.version, pg_temp.demande(x, v.version, v.sorte) AS demande, pg_temp.envoi(x, v.version, v.sorte) AS envoi
  FROM unnest(ARRAY['prof', 'signe', 'jamais', 'lue', 'ecarte', 'parti']) x, private.contrats_versions v;
SELECT set_config('t.nombre', (SELECT count(*) FROM public.notifications)::text, true);
SELECT set_config('t.signatures', (SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id)::text FROM private.contrats_signatures s), true);
SELECT set_config('t.papiers', (SELECT md5(coalesce(jsonb_agg(to_jsonb(d) ORDER BY d.id), '[]')::text) FROM public.documents_emis d), true);

-- La direction met la nouvelle version en vigueur, depuis son écran, avec ses droits.
SELECT pg_temp.qui(pg_temp.u('adm'));
SET LOCAL ROLE authenticated;
SELECT set_config('t.v', public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Nom Essai', 'directeur')::text, true);
RESET ROLE;
SELECT set_config('t.date', (SELECT signer_avant::text FROM private.contrats_versions WHERE sorte = 'family_service_contract' AND version = '2026-12-25'), true);

-- 1. Elle a signé l'ancienne version : rien ne bouge chez elle, et la nouvelle demande arrive.
SELECT pg_temp.vrai(pg_temp.demande('signe', '2026-12-23') = (SELECT demande FROM avant WHERE x = 'signe' AND sorte = 'family_service_contract' AND version = '2026-12-23')
  AND pg_temp.envoi('signe', '2026-12-23') = (SELECT envoi FROM avant WHERE x = 'signe' AND sorte = 'family_service_contract' AND version = '2026-12-23'),
  '1. la demande signée ne bouge pas, ni son envoi');
SELECT pg_temp.vrai((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id)::text FROM private.contrats_signatures s) = current_setting('t.signatures')
  AND (SELECT md5(coalesce(jsonb_agg(to_jsonb(d) ORDER BY d.id), '[]')::text) FROM public.documents_emis d) = current_setting('t.papiers'),
  '1. aucune signature ni aucun papier ne bouge');
SELECT pg_temp.vrai(pg_temp.cloche('signe') = current_setting('t.date'), '1. elle a une cloche, la nouvelle');

-- 2. Elle n'avait pas signé, qu'elle ait lu la demande ou non : une seule cloche, la nouvelle date limite.
SELECT pg_temp.vrai(pg_temp.cloche('lue') = current_setting('t.date'), '2. lue, pas signée : une seule cloche');
SELECT pg_temp.vrai(pg_temp.cloche('jamais') = '2027-01-06, ' || current_setting('t.date')
  AND pg_temp.demande('jamais', '2026-12-22', 'teacher_service_contract') = (SELECT demande FROM avant WHERE x = 'jamais' AND sorte = 'teacher_service_contract' AND version = '2026-12-22'),
  '2. jamais ouverte : une seule cloche pour ce contrat ; celle de l''autre contrat reste');
-- L'ancienne demande est toujours là. Elle dit quelle version la remplace, quand, et si la personne l'avait lue.
SELECT pg_temp.vrai(bool_and(pg_temp.demande(a.x, '2026-12-23') - ARRAY['params', 'ecartee_le', 'lu_le'] = a.demande - ARRAY['params', 'ecartee_le', 'lu_le']
      AND pg_temp.demande(a.x, '2026-12-23') -> 'params' = (a.demande -> 'params')
          || jsonb_build_object('remplacee_par', '2026-12-25', 'deja_lue', a.x = 'lue')
      AND (pg_temp.demande(a.x, '2026-12-23') ->> 'ecartee_le')::timestamptz = now()
      AND pg_temp.demande(a.x, '2026-12-23') ->> 'geste_fait_le' IS NULL
      AND (pg_temp.demande(a.x, '2026-12-23') ->> 'lu_le')::timestamptz = CASE a.x WHEN 'lue' THEN now() - interval '1 day' ELSE now() END),
    '2. l''ancienne demande est rangée, avec sa raison, et rien d''autre ne change')
  FROM avant a WHERE a.x IN ('jamais', 'lue') AND a.sorte = 'family_service_contract' AND a.version = '2026-12-23';

-- 3. Ce qui n'est pas visé ne bouge pas.
SELECT pg_temp.vrai(pg_temp.demande('ecarte', '2026-12-23') = (SELECT demande FROM avant WHERE x = 'ecarte' AND sorte = 'family_service_contract' AND version = '2026-12-23')
  AND pg_temp.cloche('ecarte') = current_setting('t.date'), '3. écartée par la personne : sa trace reste la sienne, la nouvelle arrive');
SELECT pg_temp.vrai(pg_temp.demande('parti', '2026-12-23') = (SELECT demande FROM avant WHERE x = 'parti' AND sorte = 'family_service_contract' AND version = '2026-12-23')
  AND pg_temp.demande('parti', '2026-12-25') IS NULL, '3. un compte désactivé ne reçoit rien, sa demande ne bouge pas');
SELECT pg_temp.vrai(pg_temp.demande('prof', '2026-12-23', 'teacher_service_contract') = (SELECT demande FROM avant WHERE x = 'prof' AND sorte = 'teacher_service_contract' AND version = '2026-12-23')
  AND pg_temp.envoi('prof', '2026-12-23', 'teacher_service_contract') = (SELECT envoi FROM avant WHERE x = 'prof' AND sorte = 'teacher_service_contract' AND version = '2026-12-23')
  AND pg_temp.cloche('prof') = '2027-01-06', '3. le contrat de l''enseignant ne bouge pas');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications) = current_setting('t.nombre')::bigint + (current_setting('t.v')::jsonb ->> 'prevenus')::bigint
  AND NOT EXISTS (SELECT 1 FROM avant a WHERE a.demande IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.id = (a.demande ->> 'id')::uuid)),
  '3. rien n''est effacé : une ligne de plus par personne prévenue');

-- 4. Aucun envoi de l'ancienne demande ne part plus, quel que soit son état ; le téléphone est toujours réputé recevoir.
SELECT pg_temp.vrai(bool_and(pg_temp.envoi(a.x, '2026-12-23') = a.envoi || '{"statut": "sans_appareil"}'), '4. les envois en attente sortent de la file')
  FROM avant a WHERE a.x IN ('jamais', 'lue', 'ecarte', 'parti') AND a.sorte = 'family_service_contract' AND a.version = '2026-12-23';
SELECT public.push_consigner((pg_temp.envoi('ecarte', '2026-12-23') ->> 'id')::uuid, false, '503', '{}');
SELECT pg_temp.vrai(pg_temp.envoi('ecarte', '2026-12-23') ->> 'statut' = 'sans_appareil', '4. un envoi qui échoue après coup ne revient pas dans la file');
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('jamais')) AND private.push_marche(pg_temp.u('ecarte')) AND NOT private.push_marche(pg_temp.u('lue')),
  '4. ce que l''on sait de chaque téléphone ne change pas');
SELECT set_config('t.file', public.push_reserver(100)::text, true);
SELECT pg_temp.vrai((SELECT string_agg(n.params ->> 'source_id', ', ' ORDER BY n.params ->> 'source_id', n.id)
    FROM jsonb_array_elements(current_setting('t.file')::jsonb) f JOIN public.push_sortants s ON s.id = (f ->> 'id')::uuid
    JOIN public.notifications n ON n.id = s.notification_id
   WHERE n.evenement = 'contrat_a_signer' AND n.destinataire IN (SELECT pg_temp.u(x) FROM unnest(ARRAY['prof', 'signe', 'jamais', 'lue', 'ecarte', 'parti']) x))
  = 'contrat:family_service_contract:2026-12-25, contrat:family_service_contract:2026-12-25, contrat:family_service_contract:2026-12-25, '
    || 'contrat:family_service_contract:2026-12-25, contrat:teacher_service_contract:2026-12-22, contrat:teacher_service_contract:2026-12-23',
  '4. ce qui part : la nouvelle demande de chaque famille, et l''autre contrat');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'contrat_a_signer'), '4. aucun courriel');

-- 5. Un second passage ne change rien.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT set_config('t.tout', pg_temp.tout(), true);
SELECT pg_temp.vrai(NOT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Nom Essai', 'directeur') ? 'prevenus'
  AND pg_temp.tout() = current_setting('t.tout'), '5. deux touchers : aucune demande de plus, aucune trace réécrite');

-- 6. Une troisième version : « lue » a signé la deuxième, « jamais » non.
SELECT pg_temp.qui(pg_temp.u('lue'));
SELECT public.contrat_signer('2026-12-25', 'fr', 'Amina Exemple', public.contrat_lire('fr') ->> 'empreinte', '{"religion": true, "debut_immediat": false}');
SELECT pg_temp.vrai(pg_temp.cloche('lue') = 'rien' AND pg_temp.demande('lue', '2026-12-25') ->> 'geste_fait_le' IS NOT NULL
  AND pg_temp.demande('lue', '2026-12-23') #>> '{params,remplacee_par}' = '2026-12-25' AND pg_temp.demande('lue', '2026-12-23') ->> 'geste_fait_le' IS NULL,
  '6. signée, la deuxième demande est faite et fermée ; la première dit toujours pourquoi elle est rangée, jamais qu''elle est faite');
SELECT set_config('t.jamais', pg_temp.demande('jamais', '2026-12-23')::text, true), set_config('t.lue', pg_temp.demande('lue', '2026-12-25')::text, true);
INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
  SELECT m.sorte, '2027-02-01', m.langue, m.corps || E'\n\n31. Essai\nTexte ajouté.', m.points FROM private.contrats_modeles m
   WHERE m.sorte = 'family_service_contract' AND m.version = '2026-12-25';
INSERT INTO private.contrats_versions (sorte, version, version_cadre) SELECT v.sorte, '2027-02-01', v.version_cadre FROM private.contrats_versions v
  WHERE v.sorte = 'family_service_contract' AND v.version = '2026-12-25';
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2027-02-01', 'Nom Essai', 'directeur');
SELECT pg_temp.vrai(pg_temp.demande('jamais', '2026-12-23')::text = current_setting('t.jamais')
  AND pg_temp.demande('jamais', '2026-12-25') #>> '{params,remplacee_par}' = '2027-02-01'
  AND pg_temp.demande('jamais', '2027-02-01') #>> '{params,remplacee_par}' IS NULL
  AND pg_temp.demande('lue', '2026-12-25')::text = current_setting('t.lue'), '6. chaque demande garde sa propre trace');
SELECT pg_temp.vrai((SELECT bool_and((SELECT count(*) FROM public.notifications n WHERE n.destinataire = pg_temp.u(x) AND n.evenement = 'contrat_a_signer'
      AND n.params ->> 'sorte' = 'family_service_contract' AND n.lu_le IS NULL AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL) = 1)
  FROM unnest(ARRAY['jamais', 'ecarte', 'signe']) x), '6. toujours une seule demande ouverte');
ROLLBACK;
\o
\echo 'CONTRAT UNE CLOCHE OK'
