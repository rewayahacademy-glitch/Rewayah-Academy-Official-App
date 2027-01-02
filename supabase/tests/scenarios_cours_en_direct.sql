-- COURS EN DIRECT (01/01/2027) : la direction entre dans toutes les salles et remplace l'enseignant pendant le cours.
-- Migration 20261227100000 ; plan et chaines : docs/current/COURS-EN-DIRECT-2027-01-01.md.
-- Personnes : TA, TF (femme), TB, TC enseignants ; D1, D2 direction (hommes) ; E1 (classe A), E2 (classe F), E3 (classe L).
-- Classes : M (titulaire TD, eleve E4), A (titulaire TA), F (titulaire TF), commencees il y a dix minutes ; L (titulaire TC), il y a 32 minutes.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'COURS EN DIRECT ROUGE : %', p_label; END IF;
  RAISE NOTICE 'COURS EN DIRECT OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('cd000000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.ev(p_seance text, p_qui text, p_type text, p_ts timestamptz DEFAULT clock_timestamp()) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), p_type::public.session_event_type, p_ts, 'livekit_webhook') $$;
CREATE FUNCTION pg_temp.qui(p_qui text, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_sub text := CASE WHEN p_qui IS NULL THEN '' ELSE pg_temp.u(p_qui)::text END;
        v_jwt text := CASE WHEN p_qui IS NULL THEN '' ELSE format('{"app_metadata":{"role":"%s"}}', p_role) END;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_sub, true); PERFORM set_config('test.uid', v_sub, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true); PERFORM set_config('test.jwt', v_jwt, true);
END $$;
-- Un appel, sous le role et l'identite d'une personne : son resultat, ou {"refus": nom du refus}.
CREATE FUNCTION pg_temp.fait(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  BEGIN
    EXECUTE 'SELECT to_jsonb(' || p_sql || ')' INTO v;
  EXCEPTION WHEN OTHERS THEN v := jsonb_build_object('refus', SQLERRM);
  END;
  RESET ROLE;
  PERFORM pg_temp.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.jeton(p_seance text, p_qui text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.autoriser_jeton_video(pg_temp.u(p_seance), pg_temp.u(p_qui), 'wss://cloud.invalid', 'wss://local.invalid');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('refus', SQLERRM);
END $$;
CREATE FUNCTION pg_temp.entre_direction(p_seance text, p_qui text, p_role text DEFAULT 'admin_visible') RETURNS jsonb
LANGUAGE sql AS $$
  SELECT pg_temp.fait(p_qui, 'admin', format('public.entrer_observation(%L, %L)', pg_temp.u(p_seance), p_role)) $$;
CREATE FUNCTION pg_temp.confie(p_seance text, p_ens text, p_motif text DEFAULT 'absent', p_hors boolean DEFAULT false,
                               p_ok boolean DEFAULT false, p_qui text DEFAULT 'd1') RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(x ->> 'etat', x ->> 'refus') FROM pg_temp.fait(p_qui, 'admin', format(
    'public.confier_cours(%L, %L, gen_random_uuid(), %L, %L, %L)', pg_temp.u(p_seance), pg_temp.u(p_ens), p_motif, p_hors, p_ok)) x $$;
CREATE FUNCTION pg_temp.donne(p_seance text, p_qui text DEFAULT 'd1') RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(x ->> 'etat', x ->> 'refus') FROM pg_temp.fait(p_qui, 'admin', format(
    'public.donner_ce_cours(%L, gen_random_uuid())', pg_temp.u(p_seance))) x $$;
CREATE FUNCTION pg_temp.tient(p_seance text) RETURNS uuid LANGUAGE plpgsql AS $$
BEGIN RETURN private.salle_enseignant_effectif(pg_temp.u(p_seance)); END $$;
-- La carte, lue a l'instant meme (la lecture publique s'arrete a now(), fige dans cette transaction).
CREATE FUNCTION pg_temp.carte(p_seance text, p_plus interval DEFAULT '0') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('d1', 'admin');
  v := private.cours_en_direct_json(pg_temp.u(p_seance), clock_timestamp() + p_plus);
  PERFORM pg_temp.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.avis(p_qui text, p_evenement text, p_seance text) RETURNS SETOF jsonb LANGUAGE sql AS $$
  SELECT n.params FROM public.notifications n WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;

INSERT INTO auth.users (id, email)
SELECT pg_temp.u(q), 'cd-' || q || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','a3','a4','a5','a6','d1','d2','e1','e2','e3','e4','b1','b2','b3','b4']) q;
INSERT INTO public.households (id, timezone) SELECT pg_temp.u(f), 'Europe/Paris' FROM unnest(ARRAY['f1','f2','f3','f4']) f;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'CD-TA', 'teacher', NULL, 'Alpha', 'Un', 'provisional_active', 'male'),
 (pg_temp.u('a2'), 'CD-TF', 'teacher', NULL, 'Fatou', 'Deux', 'provisional_active', 'female'),
 (pg_temp.u('a3'), 'CD-TB', 'teacher', NULL, 'Bara', 'Trois', 'provisional_active', 'male'),
 (pg_temp.u('a4'), 'CD-TC', 'teacher', NULL, 'Cheikh', 'Quatre', 'provisional_active', 'male'),
 (pg_temp.u('a5'), 'CD-TD', 'teacher', NULL, 'Demba', 'Cinq', 'provisional_active', 'male'),
 (pg_temp.u('a6'), 'CD-TE', 'teacher', NULL, 'Elimane', 'Six', 'provisional_active', 'male'),
 (pg_temp.u('d1'), 'CD-D1', 'admin', NULL, 'Dir', 'Un', 'active', 'male'),
 (pg_temp.u('d2'), 'CD-D2', 'admin', NULL, 'Dir', 'Deux', 'active', 'male'),
 (pg_temp.u('b1'), 'CD-P1', 'guardian', pg_temp.u('f1'), 'Parent', 'Un', 'active', 'female'),
 (pg_temp.u('b2'), 'CD-P2', 'guardian', pg_temp.u('f2'), 'Parent', 'Deux', 'active', 'female'),
 (pg_temp.u('b3'), 'CD-P3', 'guardian', pg_temp.u('f3'), 'Parent', 'Trois', 'active', 'female'),
 (pg_temp.u('b4'), 'CD-P4', 'guardian', pg_temp.u('f4'), 'Parent', 'Quatre', 'active', 'female'),
 (pg_temp.u('e4'), 'CD-E4', 'student', pg_temp.u('f4'), 'Eleve', 'Quatre', 'active', 'male'),
 (pg_temp.u('e1'), 'CD-E1', 'student', pg_temp.u('f1'), 'Eleve', 'Un', 'active', 'male'),
 (pg_temp.u('e2'), 'CD-E2', 'student', pg_temp.u('f2'), 'Eleve', 'Deux', 'active', 'female'),
 (pg_temp.u('e3'), 'CD-E3', 'student', pg_temp.u('f3'), 'Eleve', 'Trois', 'active', 'male');
UPDATE public.households h SET primary_guardian_id = p.id FROM public.profiles p
 WHERE p.household_id = h.id AND p.role = 'guardian' AND p.immutable_id LIKE 'CD-P%';
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, 'approved', ARRAY['fr'] FROM public.profiles p WHERE p.immutable_id LIKE 'CD-T%';
DO $contrats$
DECLARE v_t record; v_ens text; v_avis text;
BEGIN
  SELECT version INTO v_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id, right(id::text, 2) AS q FROM public.profiles WHERE immutable_id LIKE 'CD-T%' LOOP
    PERFORM pg_temp.qui(v_t.q, 'teacher');
    PERFORM public.signer_contrat(v_ens, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version) VALUES
      (v_t.id, 'recording_and_control_notice', v_avis),
      (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
  PERFORM pg_temp.qui(NULL, NULL);
END $contrats$;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u(x.g), pg_temp.u(x.t), 'enfant', 5, x.nom,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, x.h, 'Europe/Paris', x.genre, now() - interval '1 day'
  FROM (VALUES ('c1','a1','CD classe A',18,'hommes'), ('c2','a2','CD classe F',19,'femmes'), ('c4','a4','CD classe L',16,'hommes'), ('c5','a5','CD classe M',15,'hommes')) x(g, t, nom, h, genre);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
 (pg_temp.u('c1'), pg_temp.u('e1'), now() - interval '1 day'), (pg_temp.u('c2'), pg_temp.u('e2'), now() - interval '1 day'),
  (pg_temp.u('c4'), pg_temp.u('e3'), now() - interval '1 day'), (pg_temp.u('c5'), pg_temp.u('e4'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 (pg_temp.u('51'), pg_temp.u('a1'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('c1')),
 (pg_temp.u('52'), pg_temp.u('a2'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('c2')),
 (pg_temp.u('54'), pg_temp.u('a4'), date_trunc('second', now()) - interval '32 minutes', date_trunc('second', now()) + interval '28 minutes', 'planned', 'standard', pg_temp.u('c4')),
 (pg_temp.u('56'), pg_temp.u('a5'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('c5')),
 (pg_temp.u('55'), pg_temp.u('a1'), date_trunc('second', now()) + interval '7 days', date_trunc('second', now()) + interval '7 days 1 hour', 'planned', 'standard', pg_temp.u('c1'));
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE 'cd000000-%';
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('51'), pg_temp.u('52'), pg_temp.u('54'), pg_temp.u('56'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('51'), pg_temp.u('52'), pg_temp.u('54'), pg_temp.u('56'));

-- ===== Les portes =====
SELECT pg_temp.vrai(
  pg_temp.fait('a1', 'teacher', 'public.cours_en_direct()') ? 'refus'
  AND pg_temp.fait('e1', 'student', format('public.confier_cours(%L,%L,gen_random_uuid())', pg_temp.u('51'), pg_temp.u('a3'))) ->> 'refus' = 'RemplacementNonAutorise'
  AND pg_temp.fait('a1', 'teacher', format('public.enseignant_du_cours(%L)', pg_temp.u('51'))) ? 'refus'
  AND NOT has_function_privilege('anon', 'public.cours_en_direct(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.donner_ce_cours(uuid,uuid)', 'EXECUTE'),
  'portes : ni enseignant, ni eleve, ni anonyme ne lisent la carte ou ne confient un cours');

-- ===== 1. Cours normal : la direction entre, visible, et ne change rien =====
SELECT pg_temp.jeton('51', 'a1'); SELECT pg_temp.ev('51', 'a1', 'joined', now() - interval '9 minutes');
SELECT pg_temp.jeton('51', 'e1'); SELECT pg_temp.ev('51', 'e1', 'joined', now() - interval '8 minutes');
SELECT pg_temp.vrai(pg_temp.entre_direction('51', 'd1') ->> 'autorise' = 'true', '1 : la direction entre');
CREATE TEMP TABLE jd AS SELECT pg_temp.jeton('51', 'd1') AS j;
SELECT pg_temp.ev('51', 'd1', 'joined');
SELECT pg_temp.vrai((SELECT j ->> 'role' = 'admin_visible' AND j ->> 'identity' = 'direction-' || pg_temp.u('d1')
    AND (j #>> '{capabilities,can_publish}')::boolean AND (j #>> '{capabilities,can_publish_video}')::boolean
    AND (j #>> '{capabilities,can_intervene}')::boolean AND NOT (j #>> '{capabilities,can_moderate}')::boolean AND (j ->> 'direction')::boolean AND NOT (j #>> '{capabilities,hidden}')::boolean FROM jd)
  AND pg_temp.tient('51') = pg_temp.u('a1'),
  '1 : visible, micro et camera possibles, peut couper et faire sortir ; Alpha tient toujours le cours');
SELECT pg_temp.vrai((SELECT c #>> '{tenu_par,role}' = 'titulaire' AND (c #>> '{tenu_par,present}')::boolean
    AND c ->> 'eleves_presents' = '1' AND c ->> 'urgence' = '1' AND jsonb_array_length(c -> 'direction') = 1
    AND NOT (c ->> 'peut_donner')::boolean AND (c ->> 'peut_remplacer')::boolean FROM pg_temp.carte('51') c),
  '1 : la carte dit qui tient le cours, un eleve present, la direction dans la salle');
SELECT pg_temp.vrai(pg_temp.donne('51') = 'SeanceTenue', '1 : "Je donne ce cours" refuse tant que l''enseignant est la');
SELECT pg_temp.vrai((SELECT count(*) = 3 FROM jsonb_array_elements(pg_temp.fait('d1', 'admin', 'public.cours_en_direct()')) e
    WHERE (e ->> 'session_id')::uuid IN (pg_temp.u('51'), pg_temp.u('52'), pg_temp.u('54')))
  AND pg_temp.fait('d1', 'admin', 'public.cours_en_direct()') #>> '{0,urgence}' = '2',
  '11 : les cours en cours ensemble, le plus en difficulte d''abord');

-- ===== 3. Alpha, instable mais "present", est remplace =====
SELECT pg_temp.vrai(pg_temp.confie('51', 'a3', 'connexion') = 'SeanceTenue', '3 : present, il faut confirmer');
SELECT pg_temp.vrai(pg_temp.confie('51', 'a3', 'connexion', p_ok => true) = 'confie' AND pg_temp.tient('51') = pg_temp.u('a3'),
  '3 : confirme, Bara tient le cours');
SELECT pg_temp.vrai(pg_temp.jeton('51', 'a1') ? 'refus'
  AND public.motif_refus_salle(pg_temp.u('51'), pg_temp.u('a1'), NULL) ->> 'motif' = 'confiee_direction'
  AND public.motif_refus_salle(pg_temp.u('51'), pg_temp.u('a1'), NULL) ->> 'tenu_par' = 'Bara'
  AND (public.motif_refus_salle(pg_temp.u('51'), pg_temp.u('a1'), NULL) ->> 'titulaire')::boolean,
  '3 : Alpha ne rentre plus et lit que Bara tient ce cours, sa classe reste la sienne');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(x ->> 'portee' = 'remplace' AND x ->> 'nom' = 'Bara') FROM pg_temp.avis('a1', 'remplacement_pris', '51') x),
  '3 : Alpha recoit un seul avis, avec le nom de Bara');
SELECT pg_temp.vrai(pg_temp.carte('51', '3 minutes') ->> 'proposer_autre' = 'true'
  AND pg_temp.carte('51') ->> 'proposer_autre' = 'false',
  '10 : Bara n''entre pas ; passe deux minutes, la carte propose un autre nom');
SELECT pg_temp.vrai(pg_temp.jeton('51', 'a3') ->> 'role' = 'teacher', '3 : Bara entre comme enseignant');
SELECT pg_temp.ev('51', 'a1', 'left'); SELECT pg_temp.ev('51', 'a3', 'joined');
SELECT pg_temp.vrai(pg_temp.carte('51', '3 minutes') ->> 'designe_entre' = 'true'
  AND pg_temp.carte('51') #>> '{tenu_par,role}' = 'remplacant', '3 : la carte suit l''entree de Bara');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('a1') AND n.evenement LIKE '%avertissement%'),
  '3 : aucun avertissement pour une connexion en panne');

-- ===== 4. La classe est rendue a Alpha ; la famille n'est pas prevenue une deuxieme fois =====
SELECT pg_temp.vrai((SELECT count(*) FROM pg_temp.avis('b1', 'remplacant_arrive', '51')) <= 1, '3 : un avis au plus a la famille');
SELECT pg_temp.vrai((SELECT e ->> 'lien' = 'titulaire' AND (e ->> 'libre')::boolean FROM jsonb_array_elements(
    pg_temp.fait('d1', 'admin', format('public.enseignants_pour_cours(%L)', pg_temp.u('51'))) -> 'enseignants') e WHERE (e ->> 'id')::uuid = pg_temp.u('a1')),
  '4 : Alpha est encore dans la liste, comme titulaire');
CREATE TEMP TABLE n_avant AS SELECT count(*) AS n FROM pg_temp.avis('b1', 'remplacant_arrive', '51');
SELECT pg_temp.vrai(pg_temp.confie('51', 'a1', p_ok => true) = 'confie' AND pg_temp.tient('51') = pg_temp.u('a1')
  AND pg_temp.jeton('51', 'a1') ->> 'role' = 'teacher' AND pg_temp.jeton('51', 'a3') ? 'refus'
  , '4 : rendu a Alpha, qui rentre ; Bara ne rentre plus');
SELECT pg_temp.vrai((SELECT motif FROM public.remplacements_seance WHERE session_id = pg_temp.u('51') ORDER BY cree_le DESC LIMIT 1) = 'retour',
  '4 : le journal dit "retour"');
SELECT pg_temp.vrai((SELECT count(*) FROM pg_temp.avis('b1', 'remplacant_arrive', '51')) = (SELECT n FROM n_avant),
  '4 : aucun nouvel avis a la famille quand le titulaire revient');
SELECT pg_temp.ev('51', 'a3', 'left'); SELECT pg_temp.ev('51', 'a1', 'joined');

-- ===== 6. "Les prochains" pendant le cours ne touche pas au cours en direct =====
SELECT pg_temp.vrai(NOT (pg_temp.fait('d1', 'admin', format('public.changer_enseignant_classe(%L,%L,%L,gen_random_uuid())',
    pg_temp.u('c1'), pg_temp.u('a3'), 'Essai')) ? 'refus')
  AND pg_temp.tient('51') = pg_temp.u('a1') AND pg_temp.tient('55') = pg_temp.u('a3'),
  '6 : les prochains cours passent a Bara, le cours en direct reste a Alpha');

-- ===== 7. Le cours d'une enseignante =====
SELECT pg_temp.vrai(pg_temp.entre_direction('52', 'd1', 'admin_masked') ? 'refus'
  AND pg_temp.entre_direction('52', 'd1') ->> 'autorise' = 'true' AND pg_temp.carte('52') ->> 'regarder_permis' = 'false',
  '7 : un homme de la direction y entre visible, jamais sans etre vu');

-- ===== 9. L'eleve bloque dehors : la carte dit pourquoi =====
INSERT INTO public.salle_exclusions (session_id, profile_id, exclu_par) VALUES (pg_temp.u('54'), pg_temp.u('e3'), pg_temp.u('a4'));
SELECT pg_temp.vrai(pg_temp.carte('54') #>> '{eleves,0,etat}' = 'bloque' AND pg_temp.carte('54') #>> '{eleves,0,motif}' = 'exclu',
  '9 : la carte nomme l''eleve dehors et la raison');
UPDATE public.salle_exclusions SET readmis_le = now(), readmis_par = pg_temp.u('a4') WHERE session_id = pg_temp.u('54');

-- ===== T+30 : L, commencee il y a 32 minutes, sans enseignant, avec la direction et un eleve =====
SELECT pg_temp.vrai(pg_temp.confie('54', 'a3', p_ok => true) = 'SeanceIndisponible', 'T+30 : une salle vide ne se confie plus');
SELECT pg_temp.entre_direction('54', 'd1'); SELECT pg_temp.jeton('54', 'd1');
SELECT pg_temp.ev('54', 'd1', 'joined'); SELECT pg_temp.ev('54', 'e3', 'joined');

-- ===== 13. Reuni avec l'absence annoncee (20261226402200) et le nomme pendant le cours (20261226402300) =====
SELECT pg_temp.vrai(pg_temp.fait('d1', 'admin', 'public.cours_en_direct()')::text LIKE '%CD classe M%', '13 : sans enseignant, la classe M est sur la carte');
INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, notee_par)
VALUES (pg_temp.u('e4'), current_date - 1, current_date + 1, 'Europe/Paris', now() - interval '1 day', now() + interval '1 day', pg_temp.u('d1'));
SELECT pg_temp.vrai(pg_temp.fait('d1', 'admin', 'public.cours_en_direct()')::text NOT LIKE '%CD classe M%'
  AND pg_temp.fait('d1', 'admin', format('public.cours_en_direct(NULL, %L)', pg_temp.u('56')))::text LIKE '%CD classe M%',
  '13 : tous ses eleves ont prevenu, aucune alerte ; la direction peut encore ouvrir la salle');
UPDATE public.absences_eleve SET annulee_le = now(), annulee_par = pg_temp.u('d1') WHERE eleve_id = pg_temp.u('e4');
SELECT pg_temp.vrai(NOT (pg_temp.fait('d1', 'admin', format('public.changer_enseignant_classe(%L,%L,%L,gen_random_uuid())',
    pg_temp.u('c5'), pg_temp.u('a6'), 'Essai')) ? 'refus') AND pg_temp.tient('56') = pg_temp.u('a6')
  AND coalesce(pg_temp.jeton('56', 'a5') ->> 'role', '') <> 'teacher',
  '13 : la classe changee pendant le cours vacant, Elimane le tient et Demba ne rentre pas');
SELECT pg_temp.ev('56', 'a5', 'joined', now() - interval '5 minutes'); SELECT pg_temp.ev('56', 'a5', 'left', now() - interval '4 minutes');
SELECT pg_temp.vrai(pg_temp.tient('56') = pg_temp.u('a6'), '13 : l''ancien ne reprend pas le cours de lui-meme');
SELECT pg_temp.vrai(pg_temp.confie('56', 'a5', p_ok => true) = 'confie' AND pg_temp.tient('56') = pg_temp.u('a5')
  AND pg_temp.jeton('56', 'a5') ->> 'role' = 'teacher', '13 : la direction rend ce cours a Demba, il rentre');

-- ===== 2, 8 et 5. Personne ne tient le cours F : la direction entre, donne le cours =====
SELECT pg_temp.vrai(pg_temp.donne('52', 'd2') = 'DirectionHorsDeLaSalle', '5 : "Je donne ce cours" se fait depuis la salle');
SELECT pg_temp.jeton('52', 'e2'); SELECT pg_temp.ev('52', 'e2', 'joined');
SELECT pg_temp.vrai((SELECT c ->> 'urgence' = '3' AND (c ->> 'peut_donner')::boolean AND c ->> 'personne_depuis' IS NOT NULL
    FROM pg_temp.carte('52') c), '2 : un eleve attend, personne ne tient le cours, la carte passe en tete');
SELECT pg_temp.jeton('52', 'd1'); SELECT pg_temp.ev('52', 'd1', 'joined');
SELECT pg_temp.entre_direction('52', 'd2');
SELECT pg_temp.vrai(pg_temp.jeton('52', 'd2') ->> 'identity' = 'direction-' || pg_temp.u('d2')
  AND pg_temp.tient('52') = pg_temp.u('a2'), '8 : deux comptes de la direction, deux places distinctes ; Fatou tient toujours le cours');
SELECT pg_temp.vrai(private.direction_garde_la_salle(pg_temp.u('52'), clock_timestamp()), '5 : avec un eleve, le report attend');
SELECT pg_temp.vrai(pg_temp.donne('52') = 'confie' AND pg_temp.tient('52') = pg_temp.u('d1') AND pg_temp.donne('52') = 'deja',
  '5 : la direction donne ce cours (un second appui ne change rien)');
SELECT pg_temp.vrai((SELECT j ->> 'role' = 'teacher' AND j ->> 'identity' = pg_temp.u('d1')::text FROM pg_temp.jeton('52', 'd1') j)
  AND pg_temp.jeton('52', 'd2') ->> 'role' = 'admin_visible', '5 : elle recoit la place de l''enseignant, l''autre compte reste visiteur');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(x ->> 'tenu_par' = 'direction') FROM pg_temp.avis('b2', 'remplacant_arrive', '52') x),
  '5 : un avis a la famille, qui dit que la direction donne le cours');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (pg_temp.u('52'), pg_temp.u('e2'), 'student')
  ON CONFLICT DO NOTHING;
SELECT pg_temp.vrai(pg_temp.fait('e2', 'student', format('(SELECT jsonb_build_object(''titre'', remplacant_titre, ''prenom'', remplacant_first_name, ''matricule'', remplacant_immutable_id) FROM public.mes_seances_v WHERE session_id = %L)', pg_temp.u('52')))
    = '{"titre": "direction", "prenom": null, "matricule": null}'::jsonb, '5 : l''eleve lit "direction", jamais un prenom');
SELECT pg_temp.vrai(private.snt_seance_tenue(pg_temp.u('52'), (SELECT started_at + interval '31 minutes' FROM public.sessions WHERE id = pg_temp.u('52'))),
  '5 : a T+30 le cours compte comme tenu');
SELECT private.remplacement_auto_passer((SELECT started_at + interval '31 minutes' FROM public.sessions WHERE id = pg_temp.u('52')));
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.seances_reportees WHERE session_id = pg_temp.u('52')), '5 : aucun report a T+30');
SELECT pg_temp.vrai(NOT (pg_temp.fait('d1', 'admin', format('public.brouillon_cahier(%L)', pg_temp.u('52'))) ? 'refus'),
  '5 : le cahier se demande a la direction');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('d1') AND evenement = 'remplacement_avertissement'),
  '5 : la direction ne recoit jamais l''avertissement d''un enseignant');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.h13_mesures(pg_temp.u('52')) m WHERE to_jsonb(m)::text LIKE '%' || pg_temp.u('d1') || '%'),
  '5 : aucune ligne de paie pour la direction');
SAVEPOINT fin_du_cours;
UPDATE public.sessions SET status = 'ended', ended_at = clock_timestamp() WHERE id = pg_temp.u('52');
SELECT private.avis_seance_terminee_enseignant(pg_temp.u('52'));
SELECT pg_temp.vrai((SELECT destination = '/admin' FROM public.notifications
                      WHERE destinataire = pg_temp.u('d1') AND evenement = 'seance_terminee' AND params ->> 'session_id' = pg_temp.u('52')::text),
  '5 : le cours fini, la direction recoit l''avis du point de fin de seance, qui s''ouvre depuis son accueil');
ROLLBACK TO SAVEPOINT fin_du_cours;
-- Elle confie ensuite a Bara (occupe ailleurs ? non : son cours A est rendu) ; elle redevient visiteuse.
SELECT pg_temp.vrai(pg_temp.confie('52', 'a3', p_hors => true, p_ok => true) = 'confie' AND pg_temp.tient('52') = pg_temp.u('a3')
  AND pg_temp.jeton('52', 'd1') ->> 'role' = 'admin_visible', '2 : elle designe Bara et redevient visiteuse');
SELECT pg_temp.vrai(pg_temp.confie('51', 'a3', p_ok => true) = 'RemplacantOccupe', '11 : Bara, pris par F, ne peut pas prendre A');

-- ===== T+30, suite =====
SELECT private.remplacement_auto_passer(clock_timestamp());
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.seances_reportees WHERE session_id = pg_temp.u('54'))
  AND (pg_temp.carte('54') ->> 'peut_reporter')::boolean AND (pg_temp.carte('54') ->> 'peut_donner')::boolean
  AND (pg_temp.carte('54') ->> 'peut_remplacer')::boolean, 'T+30 : pas de report, la carte propose de donner, confier ou reporter');
SELECT pg_temp.vrai(coalesce(x ->> 'etat', x ->> 'refus') = 'reporte', 'T+30 : "Reporter le cours" reporte : ' || x::text)
  FROM pg_temp.fait('d1', 'admin', format('public.reporter_cours_en_direct(%L)', pg_temp.u('54'))) x;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.seances_reportees WHERE session_id = pg_temp.u('54')), 'T+30 : le report est ecrit');
ROLLBACK;
