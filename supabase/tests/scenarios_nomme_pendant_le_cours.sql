-- NOMME-TOUT-DE-SUITE (20261226402300) : la direction change l'enseignant d'une classe pendant un cours.
--   K1 l'ancienne est entree puis sortie  -> le cours passe au nomme a l'instant ; l'ancienne n'y rentre plus, rien ne
--      compte dans son assiduite ni dans le bilan ; la famille lit « un remplacant arrive »
--   K2 l'ancienne est dans la salle       -> elle finit ce cours, le nomme commence au prochain ; la reponse le dit
--   K3 aucun cours en cours               -> comme avant
--   K4 le cours dure depuis 35 minutes    -> il passe quand meme au nomme (pas la limite des 30 minutes du remplacement)
--   K6 B par erreur, puis C, puis retour a A : chacun son tour tient le cours, les autres sont refuses
--   K7 a T + 27, il reste trois minutes pour entrer : rien n'est confie ni promis
--   K5 une designation ordinaire (feuille « designer un remplacant ») compte toujours dans l'assiduite
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'NOMME ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'NOMME OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('ab600000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.debut(p text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.statut(p text) RETURNS text
LANGUAGE sql AS $$ SELECT status::text FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.qui(p text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := pg_temp.u(p)::text;
  v_foyer text := (SELECT household_id::text FROM public.profiles WHERE id = pg_temp.u(p));
  v_jwt text := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_strip_nulls(pg_catalog.json_build_object('role', p_role, 'household_id', v_foyer)))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_id, true);
  PERFORM set_config('test.uid', v_id, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;


INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'nomme-' || x || '@test.invalid'
  FROM unnest(ARRAY['1','2','3','4','5','6','7','8','9','10','13','11','12','21','22','31','32','41','42','51','52','14','15','16','17','18','19','61','62','71','72']) AS x;
INSERT INTO public.households (id, timezone) SELECT pg_temp.u('90' || x), 'Europe/Paris' FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x), 'NOMM-' || x, 'teacher'::public.app_role, NULL::uuid, 'Enseignant' || x, 'Essai', 'provisional_active'::public.account_status, 'male'::public.gender
  FROM unnest(ARRAY['1','2','3','4','5','6','7','8','9','10','14','15','16','17','18','19']) AS x
UNION ALL SELECT pg_temp.u('13'), 'NOMM-13', 'admin', NULL, 'Direction', 'Essai', 'active', 'female'
UNION ALL SELECT pg_temp.u(x || '1'), 'NOMM-' || x || '1', 'guardian', pg_temp.u('90' || x), 'Tuteur' || x, 'Essai', 'active', 'female' FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x
UNION ALL SELECT pg_temp.u(x || '2'), 'NOMM-' || x || '2', 'student', pg_temp.u('90' || x), 'Eleve' || x, 'Essai', 'active', 'male' FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(x || '1') FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x WHERE h.id = pg_temp.u('90' || x);
INSERT INTO public.student_profiles (profile_id) SELECT id FROM public.profiles WHERE id::text LIKE 'ab600000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status) SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'ab600000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'ab600000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_nda, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_notice) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
END
$contrats$;
SELECT pg_temp.personne();
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(CASE x WHEN '6' THEN '14' WHEN '7' THEN '17' ELSE x END), 'enfant', 5, 'Classe essai ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 12 + x::int, 'Europe/Paris', 'hommes', now() - interval '1 day'
  FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x || '2'), now() - interval '1 day' FROM unnest(ARRAY['1','2','3','4','5','6','7']) AS x;
-- K1, K2, K5 : commence il y a 19 minutes ; K4 : il y a 35.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(CASE x WHEN '6' THEN '14' WHEN '7' THEN '17' ELSE x END), now() - make_interval(mins => m), now() + make_interval(mins => 60 - m), 'planned', 'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM (VALUES ('1', 19), ('2', 19), ('4', 35), ('5', 19), ('6', 10), ('7', 27)) v(x, m);
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u('20' || x), pg_temp.u(x || '2'), 'student' FROM unnest(ARRAY['1','2','4','5','6','7']) AS x;
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('201'), pg_temp.u('202'), pg_temp.u('204'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('201'), pg_temp.u('202'), pg_temp.u('204'));
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  (pg_temp.u('201'), pg_temp.u('1'), 'joined', now() - interval '18 minutes', 'livekit_webhook'),
  (pg_temp.u('201'), pg_temp.u('1'), 'left', now() - interval '5 minutes', 'livekit_webhook'),
  (pg_temp.u('202'), pg_temp.u('2'), 'joined', now() - interval '18 minutes', 'livekit_webhook'),
  (pg_temp.u('204'), pg_temp.u('4'), 'joined', now() - interval '35 minutes', 'livekit_webhook'),
  (pg_temp.u('204'), pg_temp.u('4'), 'left', now() - interval '4 minutes', 'livekit_webhook');

CREATE FUNCTION pg_temp.changer(p_classe text, p_qui text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('13', 'admin');
  v := public.changer_enseignant_classe(pg_temp.u(p_classe), pg_temp.u(p_qui), 'La classe change d''enseignant', gen_random_uuid());
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- La porte de la salle : 'oui', ou le refus.
CREATE FUNCTION pg_temp.porte(p_seance text, p_qui text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := 'oui';
BEGIN
  PERFORM pg_temp.qui(p_qui, 'teacher');
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u(p_seance), pg_temp.u(p_qui), 'essai', 'cloud');
  EXCEPTION WHEN OTHERS THEN v := SQLERRM; END;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.horloge(p_classe text, p_qui text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := 'oui';
BEGIN
  PERFORM pg_temp.qui(p_qui, 'teacher');
  BEGIN
    PERFORM public.horloge_classe(pg_temp.u(p_classe));
  EXCEPTION WHEN insufficient_privilege THEN v := 'non'; END;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;

SELECT pg_temp.vrai(pg_temp.changer('101', '6') #>> '{donnees,seanceEnCours}' = 'maintenant', 'K1 : la direction lit que le nomme peut entrer maintenant');
SELECT pg_temp.vrai(private.c29_enseignant_effectif_session(pg_temp.u('201')) = pg_temp.u('6')
  AND (SELECT teacher_id FROM public.groupes WHERE id = pg_temp.u('101')) = pg_temp.u('6')
  AND (SELECT count(*) = 1 FROM public.remplacements_seance WHERE session_id = pg_temp.u('201') AND origine = 'changement_classe' AND evenement = 'remplacement_designe_admin'),
  'K1 : la classe et le cours en cours sont a lui, par un seul evenement du remplacement');
SELECT pg_temp.vrai(pg_temp.porte('201', '1') LIKE 'non inscrit%' , 'K1 : l''ancien ne reprend pas ce cours, meme s''il revient avant le nomme');
SELECT pg_temp.vrai(pg_temp.porte('201', '6') = 'oui' AND pg_temp.horloge('101', '6') = 'oui', 'K1 : la salle et l''horloge s''ouvrent au nomme');
SELECT pg_temp.qui('1', 'teacher');
SELECT pg_temp.vrai(public.motif_refus_salle(pg_temp.u('201'), pg_temp.u('1'), NULL) ->> 'motif' IN ('confiee_autre', 'remplacant_entre'), 'K1 : l''ancien lit pourquoi, a la porte');
SELECT pg_temp.qui('6', 'teacher');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.mes_seances_enseignant_v WHERE session_id = pg_temp.u('201')), 'K1 : le cours est dans la journee du nomme');
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT params ->> 'portee' = 'remplacant_maintenant' FROM public.notifications WHERE destinataire = pg_temp.u('6') AND evenement = 'remplacement_pris' AND params ->> 'session_id' = pg_temp.u('201')::text)
  AND pg_temp.n('12', 'remplacant_arrive', '201') = 1, 'K1 : le nomme recoit « entrez maintenant », l''eleve « un remplacant arrive »');
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE enseignant_id = pg_temp.u('1'))
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.remplacements_direction(now() - interval '1 day', now() + interval '1 day') -> 'par_enseignant') x WHERE x ->> 'titulaire_id' = pg_temp.u('1')::text)
  AND EXISTS (SELECT 1 FROM jsonb_array_elements(public.remplacements_direction(now() - interval '1 day', now() + interval '1 day') -> 'seances') x WHERE x ->> 'seance_id' = pg_temp.u('201')::text AND x ->> 'etat' = 'remplacee'),
  'K1 : ni assiduite, ni bilan ; le planning dit qui donne le cours');
SELECT pg_temp.personne();

SELECT pg_temp.vrai(pg_temp.changer('102', '7') #>> '{donnees,seanceEnCours}' = 'tenue', 'K2 : l''ancien est dans la salle, la reponse le dit');
SELECT pg_temp.vrai(private.c29_enseignant_effectif_session(pg_temp.u('202')) = pg_temp.u('2')
  AND (SELECT teacher_id FROM public.groupes WHERE id = pg_temp.u('102')) = pg_temp.u('7')
  AND (SELECT bool_and(teacher_id = pg_temp.u('7')) FROM public.sessions WHERE groupe_id = pg_temp.u('102') AND started_at > now())
  AND pg_temp.horloge('102', '2') = 'oui' AND pg_temp.horloge('102', '7') = 'oui' AND pg_temp.horloge('102', '8') = 'non',
  'K2 : il finit ce cours (horloge comprise), le nomme a la classe et les cours suivants ; personne d''autre ne lit l''horloge');
SELECT pg_temp.vrai(pg_temp.changer('103', '8') #> '{donnees,seanceEnCours}' = 'null'::jsonb
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r JOIN public.sessions s ON s.id = r.session_id WHERE s.groupe_id = pg_temp.u('103')), 'K3 : aucun cours en cours, comme avant');
SELECT pg_temp.vrai(pg_temp.changer('104', '9') #>> '{donnees,seanceEnCours}' = 'maintenant' AND pg_temp.porte('204', '9') = 'oui', 'K4 : a la 35e minute, le nomme entre aussi');

-- La limite : celle de la regle existante.
SELECT pg_temp.vrai((SELECT (d #>> '{donnees,peutEntrerJusqua}')::timestamptz = pg_temp.debut('206') + interval '30 minutes' AND d #>> '{donnees,seanceEnCours}' = 'maintenant'
                       FROM pg_temp.changer('106', '15') d), 'K6 : A vers B ; il peut entrer jusqu''a T + 30, personne n''a tenu ce cours');
SELECT pg_temp.vrai((pg_temp.changer('106', '16') #>> '{donnees,seanceEnCours}') = 'maintenant'
  AND pg_temp.porte('206', '15') <> 'oui' AND pg_temp.porte('206', '14') <> 'oui' AND pg_temp.porte('206', '16') = 'oui',
  'K6 : B par erreur, puis C : C entre, B et A sont refuses');
DO $raison$
BEGIN
  PERFORM pg_temp.qui('15', 'teacher');
  PERFORM pg_temp.vrai(public.motif_refus_salle(pg_temp.u('206'), pg_temp.u('15'), NULL) ->> 'motif' IN ('confiee_autre', 'remplacant_entre'), 'K6 : B lit pourquoi, a la porte');
  PERFORM pg_temp.personne();
END $raison$;
CREATE TEMP TABLE avis_avant AS SELECT count(*) AS n FROM public.notifications WHERE destinataire = pg_temp.u('62') AND evenement = 'remplacant_arrive';
-- C n'est pas vraiment entre (un jeton, aucune connexion) : la direction annule son geste, A retrouve son cours.
SELECT pg_temp.vrai((pg_temp.changer('106', '14') #>> '{donnees,seanceEnCours}') = 'maintenant', 'K6 : B, puis C, puis A : accepte');
SELECT pg_temp.vrai(private.c29_enseignant_effectif_session(pg_temp.u('206')) = pg_temp.u('14')
  AND pg_temp.porte('206', '14') = 'oui' AND pg_temp.porte('206', '15') <> 'oui' AND pg_temp.porte('206', '16') <> 'oui',
  'K6 : B, puis C, puis A : A retrouve son cours, B et C sont refuses');
SELECT pg_temp.qui('14', 'teacher');
SELECT pg_temp.vrai((SELECT absence_etat IS NULL FROM public.mes_seances_enseignant_v WHERE session_id = pg_temp.u('206'))
  AND NOT EXISTS (SELECT 1 FROM public.seances_prises_en_remplacement() x WHERE x = pg_temp.u('206'))
  AND public.motif_refus_salle(pg_temp.u('206'), pg_temp.u('14'), NULL) IS NULL,
  'K6 : A ne lit ni « un remplacant donne ce cours », ni « remplacement », ni refus');
SELECT pg_temp.qui('62', 'student');
SELECT pg_temp.vrai(public.salle_etat_attente(pg_temp.u('206')) ->> 'etat' = 'attente_titulaire', 'K6 : l''eleve attend son enseignant, pas un remplacant');
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('62') AND evenement = 'remplacant_arrive') = (SELECT n FROM avis_avant)
  AND (SELECT n > 0 FROM avis_avant),
  'K6 : « un remplacant arrive » pour B et C, jamais pour le retour de A');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and((params ->> 'rendu')::boolean) FROM public.notifications WHERE destinataire = pg_temp.u('14') AND evenement = 'remplacement_pris' AND params ->> 'session_id' = pg_temp.u('206')::text)
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire IN (pg_temp.u('15'), pg_temp.u('16'), pg_temp.u('6')) AND params ? 'rendu'), 'K6 : A lit que son cours lui est rendu, B et C non');
-- B puis A, sans C.
SELECT pg_temp.vrai((pg_temp.changer('106', '19') #>> '{donnees,seanceEnCours}') = 'maintenant' AND (pg_temp.changer('106', '14') #>> '{donnees,seanceEnCours}') = 'maintenant', 'K6 : B puis A, accepte');
SELECT pg_temp.vrai(private.c29_enseignant_effectif_session(pg_temp.u('206')) = pg_temp.u('14') AND pg_temp.porte('206', '19') <> 'oui', 'K6 : B puis A');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('206')), 'K6 : aucune marque, pour personne');
-- A, deux fois dans la regle (titulaire et derniere ligne), n'est compte qu'une fois : dix minutes sur trente ne tiennent pas un cours.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  (pg_temp.u('206'), pg_temp.u('14'), 'joined', pg_temp.debut('206'), 'livekit_webhook'),
  (pg_temp.u('206'), pg_temp.u('14'), 'left', pg_temp.debut('206') + interval '9 minutes', 'livekit_webhook');
SELECT pg_temp.vrai(NOT private.snt_seance_tenue(pg_temp.u('206'), pg_temp.debut('206') + interval '30 minutes'), 'K6 : ses minutes ne comptent qu''une fois');

SELECT pg_temp.vrai((SELECT d #>> '{donnees,seanceEnCours}' = 'trop_tard' AND d #> '{donnees,peutEntrerJusqua}' = 'null'::jsonb FROM pg_temp.changer('107', '18') d), 'K7 : a T + 27, trop tard');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance WHERE session_id = pg_temp.u('207'))
  AND pg_temp.n('18', 'remplacement_pris', '207') = 0 AND (SELECT teacher_id = pg_temp.u('18') FROM public.groupes WHERE id = pg_temp.u('107')),
  'K7 : a T + 27, rien n''est confie ni promis ; la classe, elle, a change d''enseignant');
-- Le nomme de K1 ne vient pas, un collegue le remplace : toujours aucune marque a l'ancien.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('201'), 'remplacement_pris', pg_temp.u('1'), pg_temp.u('3'), pg_temp.u('3'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('201')), 'K1 : un remplacement pris ensuite ne compte pas contre l''ancien');
-- L'ancien se reconnecte avant ce collegue : la decision de la direction tient, c'est le collegue qui entre.
SELECT pg_temp.porte('201', '1') AS ancien \gset
SELECT pg_temp.vrai(:'ancien' <> 'oui' AND pg_temp.porte('201', '3') = 'oui'
  AND private.c29_enseignant_effectif_session(pg_temp.u('201')) = pg_temp.u('3'), 'K8 : B ne vient pas, D est pris : A, revenu le premier, reste refuse ; D entre');
SELECT pg_temp.qui('1', 'teacher');
SELECT pg_temp.vrai(public.motif_refus_salle(pg_temp.u('201'), pg_temp.u('1'), NULL) ->> 'motif' IN ('confiee_autre', 'remplacant_entre'), 'K8 : A lit pourquoi, a la porte');
SELECT pg_temp.personne();
-- Rendu a A, le meme collegue pris ensuite : A garde sa regle d'avant (le premier entre).
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('206'), 'remplacement_pris', pg_temp.u('14'), pg_temp.u('19'), pg_temp.u('19'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(private.a3bis_titulaire_peut_entrer(pg_temp.u('206'), pg_temp.u('14')) AND pg_temp.porte('206', '14') = 'oui', 'K8 : B puis A, puis un remplacant : A peut encore revenir');

SELECT pg_temp.qui('13', 'admin');
SELECT public.designer_remplacant_admin(pg_temp.u('205'), pg_temp.u('10'), gen_random_uuid(), false);
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE enseignant_id = pg_temp.u('5')), 'K5 : une designation ordinaire compte comme avant');
ROLLBACK;
