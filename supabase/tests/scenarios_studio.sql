-- Le Studio (22/12/2026, migration 20261224100000).
-- Prouve :
--   1. confier en trois choix : la mission, l'objectif, une notification ; recommencer ne fait que régler combien ;
--   2. « À faire » : les dossiers à étudier de son côté, le plus ancien d'abord ; ni l'autre côté, ni sa propre
--      candidature, ni les dossiers acceptés dont elle n'est pas responsable ;
--   3. laisser la direction décider : le dossier sort de la file, la direction est prévenue et le lit, une seule fois ;
--   4. compter : une décision par dossier et par jour, jamais une lecture ;
--   5. le retour : la raison est obligatoire pour reprendre, la tâche revient en premier, la décision suivante la ferme ;
--   6. l'entretien : seulement si la direction l'a rendue responsable ;
--   7. les ressources : ajoutées et retirées par la direction, lues selon sa mission ; une adresse non sûre est refusée ;
--   8. les portes : ni un tuteur, ni la direction dans mon_studio, ni une personne invitée dans le suivi, ni anon.
-- Annule tout à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', pg_catalog.json_build_object(
    'sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
    'app_metadata', pg_catalog.json_build_object('role', p_role))::text, true);
END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'STUDIO ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5d100000-0000-4000-8000-0000000000' || CASE p_n WHEN 'a1' THEN '01' WHEN 'a2' THEN '02' WHEN 'h1' THEN '11'
    WHEN 'h2' THEN '12' WHEN 'h3' THEN '13' WHEN 'g1' THEN '14' WHEN 'M1' THEN '21' WHEN 'M2' THEN '22' WHEN 'M3' THEN '23'
    WHEN 'F1' THEN '24' WHEN 'C1' THEN '25' END)::uuid $$;
CREATE FUNCTION pg_temp.d(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5d10cccc-0000-4000-8000-0000000000' || CASE p_n WHEN 'M1' THEN '01' WHEN 'M2' THEN '02' WHEN 'M3' THEN '03'
    WHEN 'F1' THEN '04' WHEN 'S1' THEN '05' WHEN 'C1' THEN '06' END)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5d10aaaa-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.role_de(p_n text) RETURNS text LANGUAGE sql AS $$
  SELECT role::text FROM public.profiles WHERE id = pg_temp.u(p_n) $$;
CREATE FUNCTION pg_temp.en(p_n text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_n), pg_temp.role_de(p_n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.refus(p_n text, p_sql text, p_code text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_code text := 'aucun refus';
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_n), pg_temp.role_de(p_n));
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
  END;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'STUDIO ROUGE : % (% au lieu de %)', p_label, v_code, p_code;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.u(text), pg_temp.d(text), pg_temp.k(integer) TO authenticated;
CREATE FUNCTION pg_temp.studio(p_n text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(p_n, 'SELECT public.mon_studio(''Europe/Paris'')') $$;
CREATE FUNCTION pg_temp.file(p_n text) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(x.t ->> 'nature' || ':' || (x.t ->> 'nom'), ' ' ORDER BY x.n), '')
    FROM jsonb_array_elements(pg_temp.studio(p_n) -> 'taches') WITH ORDINALITY AS x(t, n) $$;
CREATE FUNCTION pg_temp.evenement(p_auteur text, p_dossier text, p_geste text, p_type text DEFAULT 'transition')
RETURNS bigint LANGUAGE sql AS $$
  INSERT INTO public.candidature_evenements (candidature_id, type, auteur_id, details, cree_le)
  VALUES (pg_temp.d(p_dossier), p_type, pg_temp.u(p_auteur), jsonb_build_object('geste', p_geste), clock_timestamp())
  RETURNING id $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(s), 'studio-' || lower(s) || '@test.invalid'
  FROM unnest(ARRAY['a1', 'a2', 'h1', 'h2', 'h3', 'g1', 'M1', 'M2', 'M3', 'F1', 'C1']) s;
INSERT INTO public.households (id, timezone) VALUES ('5d10ffff-ffff-4fff-8fff-000000000001', 'Europe/Paris');
-- Les signatures d'un enseignant ne sont pas l'objet de ce fichier.
ALTER TABLE public.profiles DISABLE TRIGGER profiles_guard_teacher_activation_signatures;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'ST-ADM-0001', 'admin', NULL, 'Direction', 'Homme', 'active', 'male'),
 (pg_temp.u('a2'), 'ST-ADM-0002', 'admin', NULL, 'Direction', 'Femme', 'active', 'female'),
 (pg_temp.u('h1'), 'ST-ENS-0001', 'teacher', NULL, 'Idriss', 'Un', 'active', 'male'),
 (pg_temp.u('h2'), 'ST-ASS-0002', 'associe', NULL, 'Hafsa', 'Deux', 'active', 'female'),
 (pg_temp.u('h3'), 'ST-ENS-0003', 'teacher', NULL, 'Sans', 'Mission', 'active', 'male'),
 (pg_temp.u('g1'), 'ST-TUT-0001', 'guardian', '5d10ffff-ffff-4fff-8fff-000000000001', 'Tuteur', 'Essai', 'active', 'female');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.u(s), 'ST-CAN-' || s, 'teacher', 'Candidat', s, 'pending_kyc',
       CASE WHEN s = 'F1' THEN 'female' ELSE 'male' END::public.gender
  FROM unnest(ARRAY['M1', 'M2', 'M3', 'F1', 'C1']) s;
ALTER TABLE public.profiles ENABLE TRIGGER profiles_guard_teacher_activation_signatures;
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status)
SELECT pg_temp.u(s), 'SA', ARRAY[]::text[], 'pending' FROM unnest(ARRAY['h1', 'h3', 'M1', 'M2', 'M3', 'F1', 'C1']) s
ON CONFLICT (profile_id) DO NOTHING;
INSERT INTO public.candidatures (id, profile_id, type_code, genre, nom_complet, etape, etat, issue, en_pause, source, recue_le)
SELECT pg_temp.d(v.n), pg_temp.u(v.p), 'enseignant', v.g::public.gender, v.n, v.e,
       CASE v.e WHEN 'verifications' THEN 'entretien_a_planifier' WHEN 'prequalification' THEN 'en_examen' END, 'en_cours', false, 'lien_public',
       now() - v.j * interval '1 day'
  FROM (VALUES ('M1', 'M1', 'male', 'prequalification', 2), ('M2', 'M2', 'male', 'prequalification', 5),
               ('M3', 'M3', 'male', 'verifications', 9), ('F1', 'F1', 'female', 'prequalification', 4),
               ('S1', 'h1', 'male', 'confirmee', 8), ('C1', 'C1', 'male', 'confirmee', 7)) v(n, p, g, e, j);

-- 1.
SELECT pg_temp.refus('a1', format('SELECT public.studio_confier(%L, ''etudier'', 5, 4, %L)', pg_temp.u('h1'), pg_temp.k(1)),
  '22023', 'par semaine, au moins autant que par jour');
SELECT pg_temp.vrai(pg_temp.file('h3') = '' AND pg_temp.studio('h3') -> 'travaux' = '[]'::jsonb
  AND pg_temp.studio('h3') -> 'objectif' = 'null'::jsonb, 'sans mission : un Studio vide, sans objectif');
SELECT set_config('test.att', pg_temp.en('a1', format('SELECT to_jsonb(public.studio_confier(%L, ''etudier'', 5, 20, %L))',
  pg_temp.u('h1'), pg_temp.k(2))) #>> '{}', true);
-- Deux ordres : une requete ne voit pas ce que ses propres fonctions viennent d'ecrire.
SELECT set_config('test.att2', pg_temp.en('a1', format('SELECT to_jsonb(public.studio_confier(%L, ''etudier'', 4, 16, %L))',
  pg_temp.u('h1'), pg_temp.k(3))) #>> '{}', true);
SELECT pg_temp.vrai(current_setting('test.att2') = current_setting('test.att')
  AND (SELECT count(*) FROM private.mission_attributions WHERE profile_id = pg_temp.u('h1')) = 1
  AND (SELECT par_jour || '/' || par_semaine FROM private.studio_objectifs WHERE attribution_id = current_setting('test.att')::uuid) = '4/16',
  'confier de nouveau le meme travail ne fait que regler combien');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('h1') AND evenement = 'studio'
  AND params ->> 'sujet' = 'mission' AND destination = '/admin/studio') = 1, 'la personne est prevenue une fois');

-- 2.
SELECT pg_temp.vrai(pg_temp.file('h1') = 'etudier:M2 etudier:M1', 'a etudier, le plus ancien d''abord (' || pg_temp.file('h1') || ')');
SELECT pg_temp.vrai(pg_temp.studio('h1') -> 'objectif' = '{"jour": 4, "semaine": 16}'::jsonb
  AND pg_temp.studio('h1') ->> 'total' = '2' AND pg_temp.studio('h1') ->> 'prenom' = 'Idriss', 'objectif, total et prenom');
-- Une mission qui lit toutes les étapes : le dossier d'un autre, jamais le sien.
SELECT set_config('test.lecture', pg_temp.en('a1', format('SELECT to_jsonb(public.creer_mission(''Lecture'', ARRAY[''lire''], %L))',
  pg_temp.k(20))) #>> '{}', true);
SELECT pg_temp.en('a1', format('SELECT to_jsonb(public.accorder_mission(%L, %L, ''{}'', NULL, NULL, %L))', pg_temp.u('h1'),
  current_setting('test.lecture'), pg_temp.k(21)));
SELECT pg_temp.vrai(pg_temp.en('h1', format('SELECT public.lire_candidature(%L)', pg_temp.d('C1'))) ->> 'nomComplet' = 'C1'
  AND NOT coalesce(pg_temp.en('h1', format('SELECT public.lire_candidature(%L)', pg_temp.d('S1'))) ? 'nomComplet', false),
  'le dossier d''un autre, jamais sa propre candidature');
SELECT pg_temp.refus('h1', format('SELECT public.studio_laisser(%L, NULL, %L)', pg_temp.d('S1'), pg_temp.k(9)), '42501',
  'jamais sa propre candidature dans le Studio');
SELECT pg_temp.refus('h1', format('SELECT public.studio_laisser(%L, NULL, %L)', pg_temp.d('F1'), pg_temp.k(9)), '42501',
  'jamais un dossier de l''autre cote');

SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en('h1', 'SELECT public.capacites_candidatures()') #> '{listes,complementSalleExamen}') > 5
  AND pg_temp.en('h1', 'SELECT public.capacites_candidatures()') #> '{listes,canauxPrevenu}' = '[]'::jsonb,
  'demander une precision vient avec sa liste ; un geste non confie, sans rien');

-- 3.
SELECT pg_temp.vrai(pg_temp.en('h1', format('SELECT public.studio_laisser(%L, ''  Il hésite.  '', %L)', pg_temp.d('M2'), pg_temp.k(4)))
  ->> 'rejoue' = 'false', 'laisser la direction decider');
SELECT pg_temp.vrai(pg_temp.en('h1', format('SELECT public.studio_laisser(%L, NULL, %L)', pg_temp.d('M2'), pg_temp.k(5)))
  ->> 'rejoue' = 'true' AND (SELECT count(*) FROM private.studio_remises) = 1, 'une seule remise a la fois');
SELECT pg_temp.vrai(pg_temp.file('h1') = 'etudier:M1', 'le dossier laisse sort de la file');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('a1') AND evenement = 'studio'
  AND params ->> 'sujet' = 'laisse' AND destination = '/admin/equipe/studio') = 1, 'la direction est prevenue');
SELECT pg_temp.vrai(pg_temp.en('a1', 'SELECT public.studio_suivi()') #>> '{laisses,0,remarque}' = 'Il hésite.'
  AND pg_temp.en('a1', 'SELECT public.studio_suivi()') #>> '{laisses,0,nom}' = 'Idriss Un', 'la direction lit le dossier laisse');

-- 4.
SELECT pg_temp.evenement('h1', 'M1', 'lire', 'controle');
SELECT pg_temp.vrai(pg_temp.studio('h1') #>> '{fait,jour}' = '1', 'une lecture ne compte pas');
SELECT set_config('test.ev', pg_temp.evenement('h1', 'M1', 'demander_complement')::text, true);
SELECT pg_temp.evenement('h1', 'M1', 'demander_complement');
SELECT pg_temp.vrai(pg_temp.studio('h1') #>> '{fait,jour}' = '2' AND pg_temp.studio('h1') #>> '{fait,semaine}' = '2'
  AND pg_temp.studio('h1') #>> '{fait,precision}' = '1' AND pg_temp.studio('h1') #>> '{fait,laisser}' = '1',
  'deux dossiers, deux decisions, meme en y revenant');
SELECT pg_temp.vrai(pg_temp.en('a1', 'SELECT public.studio_suivi()') #>> '{personnes,0,jour}' = '2'
  AND pg_temp.en('a1', 'SELECT public.studio_suivi()') #>> '{personnes,0,travail}' = 'etudier'
  AND pg_temp.en('a1', 'SELECT public.studio_suivi()') #>> '{aRelire,0,reponse}' = 'precision', 'la direction suit et relit');

-- 5.
SELECT pg_temp.refus('a1', format('SELECT public.studio_retourner(%s, ''reprendre'', '' '')', current_setting('test.ev')),
  '22023', 'reprendre sans raison : refuse');
SELECT pg_temp.refus('h1', format('SELECT public.studio_retourner(%s, ''bien'', NULL)', current_setting('test.ev')),
  '42501', 'une personne invitee ne se repond pas');
SELECT pg_temp.en('a1', format('SELECT to_jsonb(public.studio_retourner(%s, ''reprendre'', ''Demandez-lui ses soirs.''))',
  current_setting('test.ev')));
SELECT pg_temp.refus('a1', format('SELECT public.studio_retourner(%s, ''bien'', NULL)', current_setting('test.ev')),
  '22023', 'une seule reponse par decision');
SELECT pg_temp.vrai(pg_temp.file('h1') = 'reprendre:M1'
  AND pg_temp.studio('h1') #>> '{taches,0,raison}' = 'Demandez-lui ses soirs.'
  AND pg_temp.studio('h1') #>> '{retour,verdict}' = 'reprendre', 'a reprendre, en premier, avec la raison');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('h1') AND evenement = 'studio'
  AND params ->> 'sujet' = 'reprendre') = 1, 'le retour previent la personne');
SELECT pg_temp.evenement('h1', 'M1', 'admettre_verifications');
SELECT pg_temp.vrai(pg_temp.file('h1') = 'etudier:M1', 'une nouvelle decision ferme la reprise');

-- 6.
SELECT pg_temp.en('a1', format('SELECT to_jsonb(public.studio_confier(%L, ''planifier'', 1, 3, %L))', pg_temp.u('h1'), pg_temp.k(6)));
SELECT pg_temp.vrai(pg_temp.file('h1') = 'etudier:M1' AND pg_temp.studio('h1') -> 'objectif' = '{"jour": 5, "semaine": 19}'::jsonb,
  'un dossier accepte n''entre pas tout seul ; les objectifs s''ajoutent');
UPDATE public.candidatures SET responsable_id = pg_temp.u('h1') WHERE id = pg_temp.d('M3');
SELECT pg_temp.vrai(pg_temp.file('h1') = 'etudier:M1 planifier:M3', 'la direction l''a rendu responsable : l''entretien entre');

-- 7.
SELECT pg_temp.refus('a1', format('SELECT public.studio_ressource_ajouter(''etudier'', ''video'', ''T'', NULL, ''http://x.fr/a'', 2, %L)',
  pg_temp.k(7)), '22023', 'une adresse non sure est refusee');
SELECT pg_temp.refus('h1', format('SELECT public.studio_ressource_ajouter(''etudier'', ''video'', ''T'', NULL, ''https://x.fr/a'', 2, %L)',
  pg_temp.k(7)), '42501', 'la direction seule ajoute');
SELECT set_config('test.res', pg_temp.en('a1', format(
  'SELECT to_jsonb(public.studio_ressource_ajouter(''etudier'', ''video'', '' Pas à pas '', '''', ''https://exemple.fr/v'', 2, %L))',
  pg_temp.k(7))) #>> '{}', true);
SELECT pg_temp.en('a1', format('SELECT to_jsonb(public.studio_ressource_ajouter(NULL, ''lien'', ''Pour tous'', ''Utile'', ''https://exemple.fr/l'', NULL, %L))',
  pg_temp.k(8)));
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en('h1', 'SELECT public.studio_ressources()')) = 2
  AND pg_temp.en('h1', 'SELECT public.studio_ressources()') #>> '{0,titre}' = 'Pas à pas'
  AND jsonb_array_length(pg_temp.en('h3', 'SELECT public.studio_ressources()')) = 1, 'chacun lit ce qui sert a sa mission');
SELECT pg_temp.vrai(pg_temp.en('a1', format('SELECT to_jsonb(public.studio_ressource_retirer(%L))', current_setting('test.res'))) = 'true'::jsonb
  AND jsonb_array_length(pg_temp.en('h1', 'SELECT public.studio_ressources()')) = 1, 'retiree : elle ne s''affiche plus');

-- 8.
SELECT pg_temp.refus('g1', 'SELECT public.mon_studio(NULL)', '42501', 'un tuteur n''a pas de Studio');
SELECT pg_temp.refus('a1', 'SELECT public.mon_studio(NULL)', '42501', 'la direction a sa page');
SELECT pg_temp.refus('h1', 'SELECT public.studio_suivi()', '42501', 'une personne invitee ne suit personne');
SELECT pg_temp.refus('h1', format('SELECT public.studio_confier(%L, ''etudier'', 1, 1, %L)', pg_temp.u('h3'), pg_temp.k(9)), '42501',
  'une personne invitee ne confie rien');
SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_proc p WHERE p.proname IN ('mon_studio', 'studio_laisser', 'studio_ressources', 'studio_suivi',
    'studio_confier', 'studio_retourner', 'studio_ressource_ajouter', 'studio_ressource_retirer')
    AND (has_function_privilege('anon', p.oid, 'EXECUTE') OR has_function_privilege('service_role', p.oid, 'EXECUTE'))),
  'ni anon, ni service_role');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_class c WHERE c.relnamespace = 'private'::regnamespace AND c.relkind = 'r'
  AND c.relname LIKE 'studio%' AND NOT c.relrowsecurity), 'chaque table est fermee');
ROLLBACK;
