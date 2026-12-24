-- ECRIRE-A-LA-CLASSE (23/12/2026), migration 20261226370600_ecrire_a_la_classe.sql : l'enseignant effectif ecrit pendant sa
-- seance ; les inscrits lisent ; retirer ou remplacer garde tout dans l'historique ; personne d'autre. Tout est annule.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('ec1a0000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;

-- Joue p_sql comme p_qui ; rend la valeur, ou le code d'erreur.
CREATE FUNCTION pg_temp.comme(p_qui text, p_role text, p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE r text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.u(p_qui), 'role', 'authenticated',
    'app_metadata', jsonb_strip_nulls(jsonb_build_object('role', p_role,
      'household_id', (SELECT household_id FROM public.profiles WHERE id = pg_temp.u(p_qui)))))::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN
    EXECUTE p_sql INTO r;
  EXCEPTION WHEN OTHERS THEN
    r := SQLSTATE;
  END;
  RESET ROLE;
  RETURN r;
END $$;

CREATE FUNCTION pg_temp.ecrire(p_qui text, p_texte text, p_cle text, p_seance text DEFAULT '201') RETURNS text
LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, 'teacher', format('SELECT public.phrase_classe_envoyer(%L,%L,%L) -> ''phrase'' ->> ''texte''',
    pg_temp.u(p_seance), p_texte, pg_temp.u(p_cle))) $$;

CREATE FUNCTION pg_temp.lire(p_qui text, p_role text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, p_role, format(
    'SELECT coalesce(e -> ''phrase'' ->> ''texte'', ''rien'') || '' '' || (e ->> ''peut_ecrire'') FROM public.phrase_classe_etat(%L) e',
    pg_temp.u('201'))) $$;

CREATE FUNCTION pg_temp.relire(p_qui text, p_role text, p_eleve text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.comme(p_qui, p_role, format(
    'SELECT (h -> ''seances'' -> 0 -> ''phrases'')::text FROM public.historique_seances_eleve(%L) h', pg_temp.u(p_eleve))) $$;

CREATE FUNCTION pg_temp.egal(p_lu text, p_attendu text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_lu IS DISTINCT FROM p_attendu THEN
    RAISE EXCEPTION 'ECRIRE-A-LA-CLASSE ROUGE : % (lu « % », attendu « % »)', p_label, p_lu, p_attendu;
  END IF;
  RAISE NOTICE 'ok : %', p_label;
END $$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id) SELECT pg_temp.u(x) FROM unnest(ARRAY['1','2','11','12','13','14','21','22','23','31']) x;
INSERT INTO public.households (id) VALUES (pg_temp.u('901')), (pg_temp.u('902')), (pg_temp.u('903'));
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('1'), 'EC-T1', 'teacher', 'Titulaire', 'Ec', 'active', 'male'),
  (pg_temp.u('2'), 'EC-T2', 'teacher', 'Remplacant', 'Ec', 'active', 'male'),
  (pg_temp.u('31'), 'EC-A1', 'admin', 'Direction', 'Ec', 'active', 'male');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, household_id) VALUES
  (pg_temp.u('11'), 'EC-E1', 'student', 'Present', 'Ec', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('12'), 'EC-E2', 'student', 'Absent', 'Ec', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('13'), 'EC-E3', 'student', 'Ailleurs', 'Ec', 'active', 'male', pg_temp.u('903')),
  (pg_temp.u('14'), 'EC-E4', 'student', 'Camarade', 'Ec', 'active', 'male', pg_temp.u('903')),
  (pg_temp.u('21'), 'EC-G1', 'guardian', 'Parent', 'Ec', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('23'), 'EC-G3', 'guardian', 'Appareil', 'Ec', 'active', 'male', pg_temp.u('901')),
  (pg_temp.u('22'), 'EC-G2', 'guardian', 'Etranger', 'Ec', 'active', 'male', pg_temp.u('902'));
INSERT INTO public.groupes (id, teacher_id, type_public, weekday, hour_local, timezone_iana, libelle, seuil_max)
VALUES (pg_temp.u('c1'), pg_temp.u('1'), 'adulte', 3, 18, 'Asia/Riyadh', 'EC classe', 6),
  (pg_temp.u('c2'), pg_temp.u('2'), 'adulte', 4, 20, 'Asia/Riyadh', 'EC autre classe', 6);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u('c1'), pg_temp.u(e), now() - interval '30 days' FROM unnest(ARRAY['11','12','14']) e;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (pg_temp.u('c2'), pg_temp.u('13'), now() - interval '30 days');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
  (pg_temp.u('201'), pg_temp.u('1'), now() - interval '30 minutes', now() + interval '30 minutes', 'in_progress', 'standard', pg_temp.u('c1')),
  (pg_temp.u('202'), pg_temp.u('1'), now() + interval '1 day', now() + interval '25 hours', 'planned', 'standard', pg_temp.u('c1'));
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  (pg_temp.u('201'), pg_temp.u('11'), 'student'), (pg_temp.u('201'), pg_temp.u('12'), 'student'),
  (pg_temp.u('201'), pg_temp.u('14'), 'student'),
  (pg_temp.u('201'), pg_temp.u('21'), 'guardian_observer');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('201'), pg_temp.u(e), 'joined', now() - interval '29 minutes', 'livekit_webhook'
  FROM unnest(ARRAY['1','11']) e;
SET LOCAL session_replication_role = origin;

-- Ecrire
SELECT pg_temp.egal(pg_temp.lire('1', 'teacher'), 'rien true', '1 : rien a l ecran, l enseignant peut ecrire');
SELECT pg_temp.egal(pg_temp.ecrire('1', '  Ouvrez la page 42.  ', 'a1'), 'Ouvrez la page 42.', '2 : la phrase part, sans ses espaces');
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Ouvrez la page 42.', 'a1'), 'Ouvrez la page 42.', '3 : double toucher, meme cle');
SELECT pg_temp.egal((SELECT count(*)::text FROM public.phrases_classe WHERE session_id = pg_temp.u('201')), '1', '4 : une seule phrase ecrite');
-- Lire
SELECT pg_temp.egal(pg_temp.lire('11', 'student'), 'Ouvrez la page 42. false', '5 : l eleve lit, sans pouvoir ecrire');
SELECT pg_temp.egal(pg_temp.lire('21', 'guardian'), 'Ouvrez la page 42. false', '6 : le parent qui observe lit la meme');
SELECT pg_temp.egal(pg_temp.lire('23', 'guardian'), 'Ouvrez la page 42. false',
  '6 bis : l enfant suit le cours sur le compte de son parent');
SELECT pg_temp.egal(pg_temp.lire('22', 'guardian'), '42501', '7 : un autre foyer est refuse');
SELECT pg_temp.egal(pg_temp.lire('2', 'teacher'), '42501', '8 : un autre enseignant est refuse');
SELECT pg_temp.egal(pg_temp.lire('13', 'student'), '42501', '8 bis : l eleve d une autre classe est refuse');
SELECT pg_temp.egal(pg_temp.lire('14', 'student'), 'Ouvrez la page 42. false', '8 ter : un camarade de la classe lit');
SELECT pg_temp.egal((SELECT string_agg(f || '=' || has_function_privilege('anon', f, 'EXECUTE'), ' ' ORDER BY f)
    FROM unnest(ARRAY['public.phrase_classe_envoyer(uuid,text,uuid)', 'public.phrase_classe_etat(uuid)',
                      'public.phrase_classe_retirer(uuid,uuid)', 'private.phrase_classe_enseignant(uuid)']) f),
  'private.phrase_classe_enseignant(uuid)=false public.phrase_classe_envoyer(uuid,text,uuid)=false '
  || 'public.phrase_classe_etat(uuid)=false public.phrase_classe_retirer(uuid,uuid)=false',
  '8 quater : sans compte, aucune fonction ne s appelle');
-- Personne d'autre n'ecrit
SELECT pg_temp.egal(pg_temp.comme('11', 'student', format('SELECT public.phrase_classe_envoyer(%L,%L,%L)::text',
  pg_temp.u('201'), 'Bonjour', pg_temp.u('b1'))), '42501', '9 : un eleve n ecrit pas');
SELECT pg_temp.egal(pg_temp.comme('31', 'admin', format('SELECT public.phrase_classe_envoyer(%L,%L,%L)::text',
  pg_temp.u('201'), 'Bonjour', pg_temp.u('b2'))), '42501', '10 : la direction n ecrit pas');
SELECT pg_temp.egal(pg_temp.ecrire('2', 'Bonjour', 'b3'), '42501', '11 : un autre enseignant n ecrit pas');
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Bonjour', 'b4', '202'), '42501', '12 : pas avant la seance');
SELECT pg_temp.egal(pg_temp.ecrire('1', '   ', 'b5'), '22023', '13 : pas de phrase vide');
SELECT pg_temp.egal(pg_temp.ecrire('1', repeat('a', 201), 'b6'), '22023', '14 : pas plus long que le reglage');
SELECT pg_temp.egal(pg_temp.comme('11', 'student', 'SELECT count(*)::text FROM public.phrases_classe'), '42501', '15 : la table est fermee');
-- Remplacer, retirer
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Répétez après moi.', 'a2'), 'Répétez après moi.', '16 : une nouvelle phrase remplace');
SELECT pg_temp.comme('1', 'teacher', format('SELECT public.phrase_classe_retirer(%L,%L)::text', pg_temp.u('201'),
  (SELECT id FROM public.phrases_classe WHERE cle = pg_temp.u('a1'))));
SELECT pg_temp.egal(pg_temp.lire('11', 'student'), 'Répétez après moi. false', '17 : retirer l ancienne ne touche pas la nouvelle');
SELECT pg_temp.egal(pg_temp.comme('11', 'student', format('SELECT public.phrase_classe_retirer(%L,%L)::text', pg_temp.u('201'),
  (SELECT id FROM public.phrases_classe WHERE cle = pg_temp.u('a2')))), '42501', '18 : un eleve ne retire pas');
SELECT pg_temp.comme('1', 'teacher', format('SELECT public.phrase_classe_retirer(%L,%L)::text', pg_temp.u('201'),
  (SELECT id FROM public.phrases_classe WHERE cle = pg_temp.u('a2'))));
SELECT pg_temp.egal(pg_temp.lire('11', 'student'), 'rien false', '19 : retiree, elle quitte l ecran');
-- Le reglage
SET LOCAL session_replication_role = replica;
UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'salle.phrase_classe.max_par_seance';
SET LOCAL session_replication_role = origin;
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Fin.', 'a3'), 'Fin.', '20 : la troisieme');
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Encore.', 'a4'), 'P0001', '21 : le nombre par seance est un reglage');
-- Apres la seance
SET LOCAL session_replication_role = replica;
UPDATE public.sessions SET status = 'ended', ended_at = now() - interval '1 minute' WHERE id = pg_temp.u('201');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.egal(pg_temp.lire('11', 'student'), 'rien false', '22 : seance finie, plus rien a l ecran');
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Tard.', 'a5'), '42501', '23 : seance finie, plus rien ne part');
SELECT pg_temp.egal(pg_temp.relire('21', 'guardian', '11'), '["Ouvrez la page 42.", "Répétez après moi.", "Fin."]', '24 : la famille relit tout, dans l ordre');
SELECT pg_temp.egal(pg_temp.relire('21', 'guardian', '12'), '["Ouvrez la page 42.", "Répétez après moi.", "Fin."]', '25 : la famille de l absent aussi');
SELECT pg_temp.egal(pg_temp.relire('31', 'admin', '11'), '["Ouvrez la page 42.", "Répétez après moi.", "Fin."]', '26 : la direction aussi');
SELECT pg_temp.egal(pg_temp.relire('1', 'teacher', '11'), '["Ouvrez la page 42.", "Répétez après moi.", "Fin."]', '27 : l enseignant aussi');
SELECT pg_temp.egal(pg_temp.relire('22', 'guardian', '11'), '42501', '28 : un autre foyer non');
SELECT pg_temp.egal(pg_temp.relire('14', 'student', '11'), '42501', '28 bis : un camarade ne relit pas l historique d un autre');
SELECT pg_temp.egal(pg_temp.relire('13', 'student', '11'), '42501', '28 ter : l eleve d une autre classe non plus');

-- Le remplacant ecrit, le titulaire remplace n'ecrit plus
SET LOCAL session_replication_role = replica;
UPDATE public.sessions SET status = 'in_progress', started_at = now() - interval '5 minutes', ended_at = now() + interval '1 hour'
 WHERE id = pg_temp.u('202');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le, origine)
VALUES (pg_temp.u('202'), 'remplacement_designe_admin', pg_temp.u('1'), pg_temp.u('2'), pg_temp.u('1'), gen_random_uuid(),
        now(), 'manuelle');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.egal(pg_temp.ecrire('2', 'Bonjour.', 'c1', '202'), 'Bonjour.', '29 : le remplacant ecrit');
SELECT pg_temp.egal(pg_temp.ecrire('1', 'Bonjour.', 'c2', '202'), '42501', '30 : le titulaire remplace n ecrit plus');

ROLLBACK;
