-- LA DEMANDE DE CONTRAT DANS « À FAIRE » (migration 20261226399200, 25/12/2026).
-- 1. les demandes déjà parties passent dans « À faire » : une ligne par personne, comptée une fois ; aucune autre notification ne
-- change de place, rien n'est envoyé ; 2. lue sans être signée, elle y reste ; 3. signer depuis le Compte la ferme partout, chez
-- la personne qui signe et chez elle seule ; 4. une nouvelle version remplace la demande, et signer ne dit pas « faite » celle
-- qui a été remplacée ; 5. la règle ne change que pour cette demande ; 6. rejouée, elle ne change rien.
-- À lancer depuis la racine du dépôt. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('a-faire-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p))::text, true);
END $$;
CREATE FUNCTION pg_temp.demande(p text, p_version text, p_sorte text DEFAULT 'family_service_contract') RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(n) FROM public.notifications n WHERE n.destinataire = pg_temp.u(p) AND n.evenement = 'contrat_a_signer'
     AND n.params ->> 'source_id' = 'contrat:' || p_sorte || ':' || p_version $$;
-- Ce que la cloche lit pour cette personne, avec ses droits à elle (lib/core/capacites/notifications_supabase.dart) : le nombre
-- de la cloche, celui de « À faire », et les lignes montrées une fois les deux lectures réunies.
CREATE FUNCTION pg_temp.cloche(p text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p));
  SET LOCAL ROLE authenticated;
  WITH non_lues AS (SELECT n.id FROM public.notifications n WHERE n.destinataire = auth.uid() AND n.lu_le IS NULL),
       a_faire AS (SELECT n.id FROM public.notifications n WHERE n.destinataire = auth.uid() AND n.geste_requis
                      AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL)
  SELECT format('cloche %s, à faire %s, lignes %s', (SELECT count(*) FROM non_lues), (SELECT count(*) FROM a_faire),
    (SELECT count(*) FROM (SELECT id FROM non_lues UNION SELECT id FROM a_faire) x)) INTO v;
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.envois() RETURNS text LANGUAGE sql AS $$
  SELECT (SELECT count(*) FROM public.push_sortants) || ' ' || (SELECT count(*) FROM public.courriels_sortants) $$;
CREATE FUNCTION pg_temp.les_autres() RETURNS text LANGUAGE sql AS $$
  SELECT md5(coalesce(string_agg(to_jsonb(n)::text, '|' ORDER BY n.id), '')) FROM public.notifications n WHERE n.evenement <> 'contrat_a_signer' $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'af-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'prof', 'mere', 'tante', 'signee', 'ecarte']) x;
INSERT INTO auth.users (id, email) SELECT pg_temp.u('e-' || x), 'af-e-' || x || '@test.invalid' FROM unnest(ARRAY['mere', 'tante', 'signee', 'ecarte']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) SELECT pg_temp.u('f-' || x), pg_temp.u(x), 'Europe/Paris'
  FROM unnest(ARRAY['mere', 'tante', 'signee', 'ecarte']) x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'AF-ADM-0001', 'admin', NULL, 'Direction', 'AF', 'active', 'male'),
  (pg_temp.u('prof'), 'AF-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple', 'active', 'male');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT pg_temp.u(x), 'AF-TUT-000' || n, 'guardian', pg_temp.u('f-' || x), 'Amina', 'Exemple', 'active', 'female'
    FROM unnest(ARRAY['mere', 'tante', 'signee', 'ecarte']) WITH ORDINALITY v(x, n);
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT pg_temp.u('e-' || x), 'AF-ELV-000' || n, 'student', pg_temp.u('f-' || x), 'Nour', 'Exemple', 'active', 'female'
    FROM unnest(ARRAY['mere', 'tante', 'signee', 'ecarte']) WITH ORDINALITY v(x, n);
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) SELECT pg_temp.u('e-' || x), 'minor', 'child'
  FROM unnest(ARRAY['mere', 'tante', 'signee', 'ecarte']) x;
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, pays_residence) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris', 'SA');
SELECT set_config('session_replication_role', 'origin', true);
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
  SELECT pg_temp.u(x), 'https://fcm.googleapis.com/fcm/send/a-faire-' || x, repeat('A', 87), repeat('B', 22) FROM unnest(ARRAY['prof', 'mere']) x;
CREATE FUNCTION pg_temp.signer(p text, p_version text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p));
  PERFORM public.contrat_signer(p_version, 'fr', 'Amina Exemple', public.contrat_lire('fr') ->> 'empreinte', '{"religion": true, "debut_immediat": false}');
END $$;

-- 1. La veille : les demandes sont parties sans la marque « à faire », comme celles du 24/12. « signee » a signé sans jamais
-- ouvrir la cloche ; « ecarte » a écarté la sienne ; « mere » a aussi une notification d'un autre sujet.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT public.contrat_mettre_en_vigueur('teacher_service_contract', '2026-12-23', 'Nom Essai', 'directeur');
SELECT pg_temp.signer('signee', '2026-12-23');
INSERT INTO public.notifications (destinataire, evenement, params, destination) VALUES
  (pg_temp.u('mere'), 'demande_recue', '{}', '/tuteur/demandes'), (pg_temp.u('prof'), 'message_recu', '{}', '/enseignant/messages/' || pg_temp.u('fil'));
SELECT set_config('session_replication_role', 'replica', true);
UPDATE public.notifications n SET geste_requis = false, lu_le = NULL WHERE n.evenement = 'contrat_a_signer';
-- Écarter pose les deux marques, comme l'application.
UPDATE public.notifications n SET ecartee_le = now(), lu_le = now() WHERE n.evenement = 'contrat_a_signer' AND n.destinataire = pg_temp.u('ecarte');
SELECT set_config('session_replication_role', 'origin', true);
SELECT pg_temp.vrai(pg_temp.cloche('mere') = 'cloche 2, à faire 0, lignes 2' AND pg_temp.cloche('prof') = 'cloche 2, à faire 1, lignes 2'
  AND pg_temp.cloche('signee') = 'cloche 1, à faire 0, lignes 1', 'la veille : aucune demande de contrat dans « À faire »');
SELECT set_config('t.envois', pg_temp.envois(), true), set_config('t.autres', pg_temp.les_autres(), true),
       set_config('t.ecarte', pg_temp.demande('ecarte', '2026-12-23')::text, true);
\i supabase/migrations/20261226399200_contrat_a_faire.sql
SELECT pg_temp.vrai(pg_temp.cloche('mere') = 'cloche 2, à faire 1, lignes 2' AND pg_temp.cloche('tante') = 'cloche 1, à faire 1, lignes 1'
  AND pg_temp.cloche('prof') = 'cloche 2, à faire 2, lignes 2', '1. la demande est dans « À faire », sur une seule ligne, et la cloche compte pareil');
SELECT pg_temp.vrai(pg_temp.cloche('signee') = 'cloche 0, à faire 0, lignes 0', '1. déjà signée : la ligne se ferme');
SELECT pg_temp.vrai(pg_temp.demande('ecarte', '2026-12-23')::text = current_setting('t.ecarte'), '1. écartée par la personne : elle ne revient pas');
SELECT pg_temp.vrai(pg_temp.envois() = current_setting('t.envois'), '1. aucun courriel ni aucun envoi au téléphone de plus');
SELECT pg_temp.vrai(pg_temp.les_autres() = current_setting('t.autres'), '1. aucune autre notification ne bouge');

-- 2. Lue sans être signée : la cloche s'éteint, « À faire » la garde.
SELECT pg_temp.qui(pg_temp.u('tante'));
SET LOCAL ROLE authenticated;
UPDATE public.notifications SET lu_le = now() WHERE destinataire = auth.uid() AND evenement = 'contrat_a_signer';
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.cloche('tante') = 'cloche 0, à faire 1, lignes 1', '2. lue, pas signée : elle reste à faire');

-- 3. « mere » signe depuis le Compte, sans ouvrir la cloche. Sa ligne se ferme ; celles des autres ne bougent pas.
SELECT set_config('t.tante', pg_temp.demande('tante', '2026-12-23')::text, true), set_config('t.prof', pg_temp.demande('prof', '2026-12-23', 'teacher_service_contract')::text, true);
SELECT pg_temp.signer('mere', '2026-12-23');
SELECT pg_temp.vrai(pg_temp.cloche('mere') = 'cloche 1, à faire 0, lignes 1' AND pg_temp.demande('mere', '2026-12-23') ->> 'geste_fait_le' IS NOT NULL
  AND pg_temp.demande('mere', '2026-12-23') ->> 'lu_le' IS NOT NULL, '3. signée : faite et lue ; il ne reste que l''autre sujet');
SELECT pg_temp.vrai(pg_temp.demande('tante', '2026-12-23')::text = current_setting('t.tante')
  AND pg_temp.demande('prof', '2026-12-23', 'teacher_service_contract')::text = current_setting('t.prof') AND pg_temp.les_autres() = current_setting('t.autres'),
  '3. personne d''autre ne voit sa ligne bouger');
-- Lue avant de signer : l'heure de sa lecture reste la sienne.
SELECT set_config('session_replication_role', 'replica', true);
UPDATE public.notifications SET lu_le = now() - interval '1 day' WHERE destinataire = pg_temp.u('tante') AND evenement = 'contrat_a_signer';
SELECT set_config('session_replication_role', 'origin', true);

-- 4. Une nouvelle version part : une demande neuve, à faire. « tante » la signe. Celle qu'elle remplace n'est pas dite faite.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.contrat_mettre_en_vigueur('family_service_contract', '2026-12-25', 'Nom Essai', 'directeur');
SELECT pg_temp.vrai(pg_temp.demande('tante', '2026-12-25') ->> 'geste_requis' = 'true' AND pg_temp.cloche('tante') = 'cloche 1, à faire 1, lignes 1'
  AND pg_temp.cloche('mere') = 'cloche 2, à faire 1, lignes 2' AND pg_temp.cloche('ecarte') = 'cloche 1, à faire 1, lignes 1',
  '4. une seule demande à faire chacune : la nouvelle');
SELECT set_config('t.remplacee', pg_temp.demande('tante', '2026-12-23')::text, true);
SELECT pg_temp.signer('tante', '2026-12-25');
SELECT pg_temp.vrai(pg_temp.demande('tante', '2026-12-23')::text = current_setting('t.remplacee')
  AND pg_temp.demande('tante', '2026-12-23') ->> 'geste_fait_le' IS NULL AND pg_temp.demande('tante', '2026-12-23') #>> '{params,remplacee_par}' = '2026-12-25'
  AND (pg_temp.demande('tante', '2026-12-23') ->> 'lu_le')::timestamptz = now() - interval '1 day',
  '4. la demande remplacée reste « remplacée », jamais « faite »');
SELECT pg_temp.vrai(pg_temp.demande('tante', '2026-12-25') ->> 'geste_fait_le' IS NOT NULL AND pg_temp.cloche('tante') = 'cloche 0, à faire 0, lignes 0',
  '4. la nouvelle est faite, et la cloche est vide');
-- « ecarte » avait écarté l'ancienne : elle signe la nouvelle, sa trace d'avant reste celle de son propre geste.
SELECT pg_temp.signer('ecarte', '2026-12-25');
SELECT pg_temp.vrai(pg_temp.cloche('ecarte') = 'cloche 0, à faire 0, lignes 0' AND pg_temp.demande('ecarte', '2026-12-23') ->> 'ecartee_le' IS NOT NULL
  AND NOT (pg_temp.demande('ecarte', '2026-12-23') -> 'params') ? 'remplacee_par', '4. écartée puis signée : plus rien à faire');

-- 5. La règle « à faire » répond comme avant pour tous les autres événements, quel que soit le destinataire du fait.
SELECT pg_temp.vrai(strpos(d, ',' || chr(10) || '           -- 25/12/2026 : lire et signer le contrat.' || chr(10) || '           ''contrat_a_signer'')') > 0,
    '5. la règle porte la ligne ajoutée, et elle seule')
  FROM (SELECT pg_get_functiondef('private.notification_geste_requis(text,jsonb)'::regprocedure) AS d) x;
DO $avant$ BEGIN
  EXECUTE replace(replace(pg_get_functiondef('private.notification_geste_requis(text,jsonb)'::regprocedure),
    ',' || chr(10) || '           -- 25/12/2026 : lire et signer le contrat.' || chr(10) || '           ''contrat_a_signer'')', ')'),
    'FUNCTION private.notification_geste_requis', 'FUNCTION pg_temp.regle_avant');
END $avant$;
SELECT pg_temp.vrai(count(*) > 300 AND count(DISTINCT e.evenement) > 100
    AND bool_and(private.notification_geste_requis(e.evenement, p.params) = (pg_temp.regle_avant(e.evenement, p.params) OR e.evenement = 'contrat_a_signer'))
    AND count(*) FILTER (WHERE pg_temp.regle_avant(e.evenement, p.params)) > 20, '5. aucune autre réponse ne change')
  FROM (SELECT DISTINCT m[1] AS evenement FROM regexp_matches((SELECT pg_get_constraintdef(oid) FROM pg_constraint
          WHERE conrelid = 'public.notifications'::regclass AND conname = 'notifications_evenement_check'), '''([a-z_0-9]+)''::text', 'g') m) e,
       (VALUES ('{}'::jsonb), ('{"portee": "direction"}'), ('{"portee": "comptable"}'), ('{"portee": "foyer"}'), ('{"portee": "classe"}')) p(params);

-- 6. Rejouée : rien ne change.
SELECT set_config('t.tout', (SELECT md5(string_agg(to_jsonb(n)::text, '|' ORDER BY n.id)) FROM public.notifications n) || pg_temp.envois()
  || md5(pg_get_functiondef('private.notification_geste_requis(text,jsonb)'::regprocedure) || pg_get_functiondef('public.contrat_signer(text,text,text,text,jsonb)'::regprocedure)), true);
\i supabase/migrations/20261226399200_contrat_a_faire.sql
SELECT pg_temp.vrai((SELECT md5(string_agg(to_jsonb(n)::text, '|' ORDER BY n.id)) FROM public.notifications n) || pg_temp.envois()
  || md5(pg_get_functiondef('private.notification_geste_requis(text,jsonb)'::regprocedure) || pg_get_functiondef('public.contrat_signer(text,text,text,text,jsonb)'::regprocedure))
  = current_setting('t.tout'), '6. rejouée, elle ne change ni une notification, ni un envoi, ni une fonction');
ROLLBACK;
\o
\echo 'CONTRAT A FAIRE OK'
